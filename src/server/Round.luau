-- Lobby → Intro → Playing → Results → (the next night | Lobby).
-- A night starts for one party: the players who got into a lobby tent together (server/Tents),
-- with the host's mode (Config.Modes) merged over the night's difficulty. In a live game the
-- party plays in its own reserved server (server/Party); in Studio, or if teleporting fails,
-- right here in this one.
--
-- Lives: every survivor starts with the mode's Lives. Caught with one to spare, you're back on
-- your feet when you ask to be (the "GetUp" request, from Config.RespawnMin after you fell; on
-- your own after Config.RespawnDelay only if that's set: 0 = you lie there till you ask) with
-- everything you carried (nights only drop what you
-- had when it's the end: Round.isRespawning). Attacked (the teacher, a creature: the "Attacked"
-- attribute), it thought you were dead and left (Monster, Minions.leave): you come to where you
-- fell. Anything else (a fall, the water) puts you at the night's safest spawn. Out of lives,
-- you spectate and what you had drops where you fell. The night ends
-- when nobody's left in play (escaped, or out of lives) or when its time runs out.
--
-- Then the results card asks the party what's next:
--   * Someone got out: the next night (or this one again if the next isn't open to them) or back
--     to camp. One choice for everyone: most votes win, ties go to the host, no pick = camp.
--   * Nobody got out (a wipe): TRY AGAIN or BACK TO CAMP, each player for themselves. It closes
--     once everyone still here has picked, or after RETRY_VOTE_TIME (no pick = camp). Whoever
--     picked TRY AGAIN starts the same night on the same mode together, through startRound like
--     a fresh start from a tent; the rest go back to camp.
--
-- GameState attributes: Phase, Mode (the night id), Difficulty ("Easy" | "Medium" | "Hard"),
--   EndEnds (server time the vote closes; 0 = no vote), EndFailed (true = the wipe vote),
--   EndOption ("Next" | "Retry"), EndNight (what that option plays), EndHost (UserId),
--   EndChoice ("" while open; then "Next" | "Lobby", or after a wipe "Retry" (someone goes
--   again) | "Lobby" (nobody does)).
-- Player attributes: Lives, LivesMax, Respawning, RespawnFrom (server time: they can ask to get
--   up from then), RespawnAt (server time: up on their own then; unset when nothing gets them
--   up but themselves, Config.RespawnDelay 0), EndVoter, EndVote
--   ("Next" | "Lobby"; after a wipe "Retry" | "Lobby").
--
-- Career (a night whose Difficulty has Career = true, docs/CAREER.md): a session of heists, not a
-- night you win or lose. No time limit; everyone out (caught with no lives left) asks the night
-- to call the heist early (Night.allOut) instead of ending it; Round.revive puts survivors back
-- on their feet at base each morning; Round.leave sends one survivor back to camp, and the last
-- one out ends the session (no results card).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Round = {}
Round.mode = Config.DefaultNight -- the night being played (its id)
Round.difficultyName = Config.DefaultMode -- and its mode
Round.phase = "Lobby"
Round.host = nil :: number? -- UserId of the party's host (breaks ties in the end-of-night vote)

local Game
local gs = Net.gameState()
local earned: { [Player]: number } = {}
local roundStart = 0
local token = 0
local roundDifficulty: { [string]: any }? = nil
local noRespawn = 0 -- = token once a night's time is up: nobody gets back up after that

local WARM = Color3.fromRGB(255, 214, 160)
local RED = Color3.fromRGB(255, 80, 80)

-- Seconds the party has to pick TRY AGAIN / BACK TO CAMP after a night nobody got out of.
local RETRY_VOTE_TIME = 25

local function setPhase(p: string)
	Round.phase = p
	gs:SetAttribute("Phase", p)
	-- Objective markers only belong to a night in progress.
	if p ~= "Playing" and Game and Game.Nights then
		Game.Nights.setMarkers(nil)
	end
	-- A night's weather lasts through its results, never into the lobby or the next intro.
	if p == "Lobby" or p == "Intro" then
		gs:SetAttribute("Rain", 0)
	end
end

local function lobbyPlayers(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Status") == "Lobby" then
			table.insert(list, p)
		end
	end
	return list
end

local function participants(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if Game.Survivors.inMatch(p) then
			table.insert(list, p)
		end
	end
	return list
end

-- The difficulty table this round runs with: the night's, with its mode merged over it.
function Round.difficulty()
	if not roundDifficulty then
		-- (Before the first night: the defaults, built once; read every frame by Survivors.)
		roundDifficulty = Config.roundDifficulty(Round.mode, Round.difficultyName)
	end
	return roundDifficulty :: { [string]: any }
end

-- A career session (docs/CAREER.md) rather than a night to escape.
local function isCareer(): boolean
	return Round.difficulty().Career == true
end
Round.isCareer = isCareer

function Round.reward(player: Player, amount: number, reason: string)
	local mult = Round.difficulty().CoinMult or 1
	local n = math.max(1, math.floor(amount * mult + 0.5))
	Game.Data.addCoins(player, n)
	earned[player] = (earned[player] or 0) + n
	Net.Event:FireClient(player, "Coins", n, reason)
end

-- LoadCharacter yields and throws if they leave meanwhile; a throw mid-loop would strand the
-- round (stuck in Intro / Results), so every call goes through here.
local function loadCharacter(player: Player): boolean
	if player.Parent ~= Players then
		return false
	end
	local old = player.Character
	local ok, err = pcall(player.LoadCharacter, player)
	if not ok and player.Parent == Players then
		warn("[Round] LoadCharacter failed:", player.Name, err)
	end
	-- The old body (and every per-character connection on it) goes for good, not just out of
	-- the world: respawns every night would otherwise pile them up.
	if old and old ~= player.Character then
		old:Destroy()
	end
	return ok and player.Parent == Players
end

local function spawnInLobby(player: Player)
	loadCharacter(player)
end

-- Runs a night hook without letting a broken one stop the round flow.
local function guarded(what: string, fn: any, ...): (boolean, any)
	if typeof(fn) ~= "function" then
		return false, nil
	end
	local ok, res = pcall(fn, ...)
	if not ok then
		warn("[Round] night " .. what .. " failed:", res)
	end
	return ok, res
end

-- The monster's display name for this round ("<NAME> WINS", kill feed...); nil = it has none.
local monsterName: string? = nil

function Round.night(): any
	return Game.Nights.get(Round.mode)
end

-- Bumps every round start/end; lets delayed work tell if its round is still running.
function Round.token(): number
	return token
end

-- Start ---------------------------------------------------------------------------------------

type StartOpts = { night: string?, mode: string?, players: { Player }?, host: number? }

local function startRound(opts: StartOpts): boolean
	if Round.phase ~= "Lobby" then
		return false
	end
	local players = {}
	local cap = Config.partySize(opts.night or Config.DefaultNight)
	for _, p in opts.players or lobbyPlayers() do
		if p.Parent == Players and p:GetAttribute("Status") == "Lobby" and #players < cap then
			table.insert(players, p)
		end
	end
	if #players == 0 then
		return false
	end
	token += 1
	gs:SetAttribute("Countdown", 0)
	Round.mode = if opts.night and Game.Nights.isBuilt(opts.night) then opts.night else Config.DefaultNight
	-- (Live servers build a night's map the first time it's played there: Nights "Building".)
	if not Game.Nights.ensure(Round.mode) then
		Round.mode = Config.DefaultNight
	end
	Round.difficultyName = if opts.mode and Config.Modes[opts.mode] then opts.mode else Config.DefaultMode
	Round.host = opts.host or players[1].UserId
	roundDifficulty = Config.roundDifficulty(Round.mode, Round.difficultyName)
	local difficulty = roundDifficulty :: { [string]: any }
	local night = Game.Nights.get(Round.mode)
	if not night then
		-- (Its module didn't load, or its map failed to build: with one night there is no other to
		-- fall back on. Everyone stays in the lobby.)
		warn("[Round] no night to start:", Round.mode)
		return false
	end
	gs:SetAttribute("Mode", Round.mode)
	gs:SetAttribute("Difficulty", Round.difficultyName)
	setPhase("Intro")
	table.clear(earned)
	-- Nobody goes in before their client has the whole map (no falling through a floor that
	-- hasn't arrived yet). Instant when it was built long ago.
	Game.Nights.awaitClients(Round.mode, players, 25)

	local lives = math.max(1, math.floor(difficulty.Lives or 1))
	for _, p in players do
		Game.Survivors.resetAttributes(p)
		p:SetAttribute("Battery", difficulty.StartBattery or Config.BatteryMax)
		p:SetAttribute("Status", "Alive")
		p:SetAttribute("Lives", lives)
		p:SetAttribute("LivesMax", lives)
		p:SetAttribute("Respawning", nil)
		p:SetAttribute("RespawnAt", nil)
		earned[p] = 0
	end

	Game.Minions.clear()
	Game.Nights.clearStage() -- (last night's goal and thought don't carry over)
	-- (Each night hook is guarded: one that throws must not leave the party frozen in Intro.)
	local _, profile = guarded("monster", night.monster)
	monsterName = if typeof(profile) == "table" and typeof(profile.name) == "string" then profile.name else nil
	guarded("monster spawn", Game.Monster.spawn, difficulty, if typeof(profile) == "table" then profile else nil)
	guarded("reset", night.reset, difficulty)

	local _, spawnList = guarded("spawns", night.spawns)
	local spawns: { CFrame } = if typeof(spawnList) == "table" then spawnList else {}
	local myToken = token
	-- The intro card goes up before anyone is moved, so nobody sees the night's start early.
	-- Only the party sees it: anyone else in this server stays at the campfire.
	for _, p in players do
		if p.Parent == Players then
			Net.Event:FireClient(p, "Intro", Round.mode)
		end
	end
	for i, p in players do
		if p.Parent ~= Players then
			continue -- left while an earlier body loaded
		end
		-- A lobby death waits 2.5 s to respawn; don't carry that corpse into the night.
		local old = p.Character
		local oldHumanoid = old and old:FindFirstChildOfClass("Humanoid")
		if not old or not old:FindFirstChild("HumanoidRootPart") or not oldHumanoid or oldHumanoid.Health <= 0 then
			loadCharacter(p)
		end
		local c = p.Character
		if c and p.Parent == Players then
			local h = c:FindFirstChildOfClass("Humanoid")
			if h then
				h.Health = h.MaxHealth
			end
			if #spawns > 0 then
				c:PivotTo(spawns[(i - 1) % #spawns + 1])
			end
			Game.Survivors.freeze(p, true)
		end
	end
	task.delay(Config.introTime(Round.mode), function()
		if myToken ~= token then
			return
		end
		for _, p in participants() do
			Game.Survivors.freeze(p, false)
		end
		roundStart = os.clock()
		setPhase("Playing")
		if night.start then
			guarded("start", night.start)
		end
		Round.checkEnd()
	end)
	return true
end

-- A tent's party (or a party server's arrivals) goes in: settings = { night, mode, host }.
function Round.startParty(players: { Player }, settings: { [string]: any }): boolean
	return startRound({ night = settings.night, mode = settings.mode, players = players, host = settings.host })
end

-- Studio test hook: start `night` right now with whoever is in the lobby (mode optional).
function Round.forceStart(night: string, mode: string?): boolean
	return startRound({ night = night, mode = mode })
end

-- Lives -----------------------------------------------------------------------------------------

local handledDeath: { [Player]: number } = {}
-- Last known spot of every living survivor (fallback drop point when a body is gone).
local lastPos: { [Player]: Vector3 } = {}
-- Caught with a life to spare: the respawn that's coming (a serial, so a stale one never fires).
local respawnPending: { [Player]: number } = {}
local gettingUp: { [Player]: number } = {} -- (the fall, respawnPending's serial, they're getting up from now)
local respawnSerial = 0
-- Attacked with a life to spare: where they fell (they come to there).
local fellAt: { [Player]: Vector3 } = {}
local raisedBy: { [Player]: string } = {} -- (Round.buyBack's `by`: who is standing them up, for the line they read)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = false
groundParams.RespectCanCollide = true

-- Solid, level-enough ground under `p` (not water): where to stand someone back up, or nil.
local function groundAt(p: Vector3): CFrame?
	local ignore: { Instance } = {}
	for _, q in Players:GetPlayers() do
		if q.Character then
			table.insert(ignore, q.Character)
		end
	end
	for _, name in { "Minions", "MinionDrops" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	for _, m in Game.Monster.models() do
		table.insert(ignore, m)
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(p + Vector3.new(0, 5, 0), Vector3.new(0, -16, 0), groundParams)
	if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.6 then
		return nil
	end
	return CFrame.new(hit.Position + Vector3.new(0, 3.2, 0))
end

-- Still part of the night: alive, or down with a life to spare.
local function inPlay(p: Player): boolean
	if Game.Survivors.isAlive(p) then
		return true
	end
	if p:GetAttribute("Status") ~= "Dead" or noRespawn == token then
		return false
	end
	if respawnPending[p] then
		return true
	end
	-- Caught a moment ago: the monster marks you Dead a second before it rips you apart, and
	-- the life comes off when that's handled.
	return handledDeath[p] ~= token and (p:GetAttribute("Lives") or 1) > 1
end
Round.inPlay = inPlay

-- Anyone caught who's coming back (a night waiting on its survivors can wait for them too).
function Round.isRespawning(p: Player): boolean
	return respawnPending[p] ~= nil
end

-- The night's spawn point farthest from its monster (Night.respawns() if it has its own list
-- for getting back up, e.g. not the posts you started tied to; else Night.spawns()).
local function safeSpawn(night): CFrame?
	local spawns = if night.respawns then night.respawns() else nil
	if typeof(spawns) ~= "table" or #spawns == 0 then
		spawns = night.spawns()
	end
	if #spawns == 0 then
		return nil
	end
	local m = Game.Monster.model()
	local from = m and m:GetPivot().Position
	if not from then
		return spawns[math.random(1, #spawns)]
	end
	local best, bestD = spawns[1], -1
	for _, cf in spawns do
		local d = (cf.Position - from).Magnitude
		if d > bestD then
			best, bestD = cf, d
		end
	end
	return best
end

local function clearRespawn(p: Player)
	respawnPending[p] = nil
	gettingUp[p] = nil
	fellAt[p] = nil
	raisedBy[p] = nil
	if p.Parent == Players then
		p:SetAttribute("Respawning", nil)
		p:SetAttribute("RespawnAt", nil)
		p:SetAttribute("RespawnFrom", nil)
	end
end

local function respawn(player: Player, serial: number): boolean?
	-- (Once per fall: they asked to get up, and the timer came round while the body loaded.)
	if respawnPending[player] ~= serial or gettingUp[player] == serial then
		return nil
	end
	gettingUp[player] = serial
	local stillOn = player.Parent == Players
		and player:GetAttribute("Status") == "Dead"
		and noRespawn ~= token
		and (Round.phase == "Playing" or Round.phase == "Intro")
	local night = Round.night()
	-- Left for dead: where they fell, if there's ground to stand on there. Else the safest spawn.
	local fell = fellAt[player]
	fellAt[player] = nil
	local raiser = raisedBy[player]
	raisedBy[player] = nil
	local cameTo = if fell then groundAt(fell) else nil
	local ok, cf = true, cameTo
	if not cf then
		ok, cf = pcall(safeSpawn, night)
	end
	if not stillOn or not ok or not cf then
		if not ok then
			warn("[Round] no respawn point:", cf)
		end
		clearRespawn(player)
		Round.checkEnd()
		return nil
	end
	local battery = player:GetAttribute("Battery")
	local myToken = token
	-- (Survivors frees any hiding spot on death; make sure, or the locker stays taken.)
	Game.Survivors.unhide(player, true)
	local loaded = loadCharacter(player)
	-- LoadCharacter yields: the night may have ended (or they left) while the body loaded.
	if respawnPending[player] ~= serial or myToken ~= token or player.Parent ~= Players then
		return nil
	end
	local c = player.Character
	if not loaded or not c then
		clearRespawn(player)
		Round.checkEnd()
		return nil
	end
	handledDeath[player] = nil
	c:PivotTo(cf :: CFrame)
	-- A fresh body in the same night: everything transient is off. What the night didn't drop
	-- (and the flashlight's charge) stays with you.
	for _, attr in { "FlashlightOn", "Winding", "Sprinting", "Crouching", "Hidden", "InBush", "Ragdoll" } do
		player:SetAttribute(attr, false)
	end
	player:SetAttribute("Equipped", "Flashlight")
	player:SetAttribute("DeathCause", nil)
	player:SetAttribute("Attacked", nil)
	player:SetAttribute("Riding", nil)
	player:SetAttribute("Battery", battery)
	-- A fresh start for its senses too: it hasn't half-noticed this body yet.
	Game.Monster.setAwareness(player, 0)
	player:SetAttribute("Status", "Alive")
	clearRespawn(player)
	-- Back up in the middle of a cutscene that had them: hold still with everyone else
	-- (Nights.cutscene lets them go when it ends).
	if player:GetAttribute("InCutscene") then
		Game.Survivors.freeze(player, true)
	end
	if night.onPlayerRespawned then
		guarded("onPlayerRespawned", night.onPlayerRespawned, player)
	end
	local left = player:GetAttribute("Lives") or 1
	local livesLeft = if left <= 1 then "Last life." else string.format("%d lives left.", left)
	if raiser then
		-- (Round.buyBack's `by`: a crew mate got them up, where they fell if there's ground there)
		Net.Event:FireClient(player, "Notify", raiser .. " got you back up. " .. livesLeft, WARM)
	elseif cameTo then
		Net.Event:FireClient(player, "Notify", "Something attacked you. " .. livesLeft, WARM)
		Net.Event:FireClient(player, "Thought", "It thought I was dead. It just left me here.")
	else
		Net.Event:FireClient(
			player,
			"Notify",
			if left <= 1 then "You crawled back out of the dark. Last life." else "You crawled back out. " .. livesLeft,
			WARM
		)
	end
	Net.Event:FireAllClients("Feed", player.DisplayName .. " is back on their feet.")
	return true -- (stood up by this call: Round.buyBack asks. Every other way out returns nothing)
end

function Round.onPlayerDied(player: Player)
	if
		Round.phase == "Lobby"
		or Round.phase == "Results"
		or handledDeath[player] == token
		or player.Parent ~= Players -- they left: PlayerRemoving already dropped their things
	then
		return
	end
	handledDeath[player] = token
	player:SetAttribute("Status", "Dead")
	-- A life comes off; with one to spare they'll be back. Decided before the night hears about
	-- it, so its handler can tell (Round.isRespawning / Round.inPlay).
	local lives = math.max(0, (player:GetAttribute("Lives") or 1) - 1)
	player:SetAttribute("Lives", lives)
	-- (For testing: what got them, and where. The cause is cleared once they're back up.)
	local root = Game.Survivors.root(player)
	print(
		string.format(
			"[Round] a survivor went down (%s) at %s: %d %s left",
			tostring(player:GetAttribute("DeathCause") or "no cause set"),
			if root then string.format("(%.0f, %.0f, %.0f)", root.Position.X, root.Position.Y, root.Position.Z) else "?",
			lives,
			if lives == 1 then "life" else "lives"
		)
	)
	local comeBack = lives > 0 and noRespawn ~= token and (Round.phase == "Playing" or Round.phase == "Intro")
	local serial = 0
	if comeBack then
		respawnSerial += 1
		serial = respawnSerial
		respawnPending[player] = serial
		player:SetAttribute("Respawning", true)
		local t = workspace:GetServerTimeNow()
		player:SetAttribute("RespawnFrom", t + Config.RespawnMin)
		-- (No RespawnDelay: nothing gets them up but their own "GetUp". The body lies there.)
		player:SetAttribute("RespawnAt", if Config.RespawnDelay > 0 then t + Config.RespawnDelay else nil)
	end
	local r = Game.Survivors.root(player)
	local night = Round.night()
	local at = Game.Survivors.deathPositions[player] or (r and r.Position) or lastPos[player]
	local fell = if comeBack and player:GetAttribute("Attacked") and at then at else nil
	if fell and typeof(night.comeToAt) == "function" then
		-- (A night can say no, and they get up where any catch does: Career's old house, where
		-- whatever did it is still waiting.)
		local ok, v = pcall(night.comeToAt, player, fell)
		if ok then
			fell = if typeof(v) == "Vector3" then v else nil
		end
	end
	fellAt[player] = fell
	if night.onPlayerDied then
		-- A broken night handler must not stop the round from ending. (It drops what they had only
		-- when they're out of lives: Round.isRespawning.)
		local ok, err = pcall(night.onPlayerDied, player, at)
		if not ok then
			warn("[Round] onPlayerDied failed:", err)
		end
	end
	Game.Survivors.deathPositions[player] = nil
	if comeBack and Config.RespawnDelay > 0 then
		task.delay(Config.RespawnDelay, respawn, player, serial)
	end
	Net.Event:FireClient(player, "Died", comeBack)
	Round.checkEnd()
end

-- Career's revive fee (Shared.Economy's REVIVE_FEE; Career/Revive) ------------------------------

-- Is `player` out for the night: caught with no life left (the catch handled, nothing to get up
-- on), in a night that still stands people up?
function Round.isOut(player: Player): boolean
	return player.Parent == Players
		and player:GetAttribute("Status") == "Dead"
		and handledDeath[player] == token
		and respawnPending[player] == nil
		and noRespawn ~= token
		and (Round.phase == "Playing" or Round.phase == "Intro")
end

-- `player`, out for the night, is given `lives` (1) and stood up as a life to spare would have
-- stood them up (respawn: the same place, the same lines, the night's onPlayerRespawned). In play
-- again from this moment (Round.inPlay), on their feet once the body's loaded: it yields for
-- that. True if they're up; false if they weren't out, or the body didn't load (then they're out
-- again, with no life).
-- (`at` and `by`, Shared.Economy's REVIVE_BY_MATE: a crew mate stands them up where they fell,
-- `at`, if there's ground to stand on there, and `by` is the name in the line they read.)
function Round.buyBack(player: Player, lives: number?, at: Vector3?, by: string?): boolean
	if not Round.isOut(player) then
		return false
	end
	respawnSerial += 1
	local serial = respawnSerial
	respawnPending[player] = serial
	fellAt[player] = at
	raisedBy[player] = by
	player:SetAttribute("Lives", math.max(1, math.floor(lives or 1)))
	if respawn(player, serial) == true then
		return true
	end
	if player.Parent ~= Players then
		return false
	end
	if respawnPending[player] == serial then
		clearRespawn(player) -- (the night moved on while the body loaded: nothing's coming)
	end
	if player:GetAttribute("Status") == "Dead" then
		player:SetAttribute("Lives", 0)
	end
	return false
end

-- Career: back on their feet at base each morning -----------------------------------------------

-- `player` stands up at `cf` with `lives` lives (LivesMax too): a fresh body if they're down
-- (caught with none left, or waiting to get back up), else just moved there. False if they're
-- not in this session any more.
function Round.revive(player: Player, cf: CFrame, lives: number?): boolean
	if player.Parent ~= Players or not Game.Survivors.inMatch(player) then
		return false
	end
	if Round.phase ~= "Playing" and Round.phase ~= "Intro" then
		return false
	end
	local n = math.max(1, math.floor(lives or player:GetAttribute("LivesMax") or 1))
	clearRespawn(player)
	Game.Survivors.unhide(player, true)
	local myToken = token
	if not Game.Survivors.isAlive(player) then
		local battery = player:GetAttribute("Battery")
		if not loadCharacter(player) or myToken ~= token or not player.Character then
			return false
		end
		for _, attr in { "FlashlightOn", "Winding", "Sprinting", "Crouching", "Hidden", "InBush", "Ragdoll" } do
			player:SetAttribute(attr, false)
		end
		player:SetAttribute("Equipped", "Flashlight")
		player:SetAttribute("Riding", nil)
		player:SetAttribute("Battery", battery)
		Game.Monster.setAwareness(player, 0)
	end
	handledDeath[player] = nil
	player:SetAttribute("DeathCause", nil)
	player:SetAttribute("Attacked", nil)
	player:SetAttribute("Status", "Alive")
	player:SetAttribute("Lives", n)
	player:SetAttribute("LivesMax", n)
	local c = player.Character
	if c then
		local h = c:FindFirstChildOfClass("Humanoid")
		if h then
			h.Health = h.MaxHealth
		end
		c:PivotTo(cf)
	end
	local night = Round.night()
	if night.onPlayerRespawned then
		guarded("onPlayerRespawned", night.onPlayerRespawned, player)
	end
	return true
end

-- End of the night + the vote -----------------------------------------------------------------

type Vote = {
	voters: { Player },
	night: string,
	option: string,
	ends: number,
	choice: string?,
	-- Nobody got out: each voter picks for themselves ("Retry" | "Lobby"), nobody is outvoted.
	failed: boolean,
	picks: { [Player]: string }?, -- (failed) what each voter had picked when it closed
}
local vote: Vote? = nil

-- What the "go on" button plays: the next night if it's open to this party, else this one again.
local function nextNight(voters: { Player }): (string, string)
	local i = table.find(Config.Nights, Round.mode) or 1
	local nxt = Config.Nights[i + 1]
	if nxt and Config.isPlayable(nxt) and Game.Nights.isBuilt(nxt) then
		if Game.Data.allNightsOpen() then
			return nxt, "Next"
		end
		for _, p in voters do
			if Game.Data.nightsBeaten(p) >= i then
				return nxt, "Next"
			end
		end
	end
	return Round.mode, "Retry"
end

local function clearVote()
	vote = nil
	gs:SetAttribute("EndEnds", 0)
	gs:SetAttribute("EndChoice", "")
	gs:SetAttribute("EndFailed", false)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("EndVoter", nil)
		p:SetAttribute("EndVote", nil)
	end
end

local function backToLobby(list: { Player }, respawnThem: boolean)
	for _, p in list do
		if p.Parent ~= Players then
			continue
		end
		clearRespawn(p)
		p:SetAttribute("Status", "Lobby")
		Game.Survivors.resetAttributes(p)
		p:SetAttribute("Lives", nil)
		p:SetAttribute("LivesMax", nil)
		if respawnThem then
			spawnInLobby(p)
		end
	end
end

-- In a party server, going back to camp means the main camp: everyone in `list` travels there
-- together. If that fails they're at this server's own campfire, whose tents start nights here.
local function toMainCamp(list: { Player })
	if not Game.Party.isReserved or #list == 0 then
		return
	end
	task.spawn(function()
		if not Game.Party.toLobby(list) then
			for _, p in list do
				if p.Parent == Players then
					Net.Event:FireClient(p, "Notify", "Couldn't reach the main lobby. Use a truck here.", WARM)
				end
			end
		end
	end)
end

-- The session's over for everyone (the last one left the base, or quit): no results card.
local function endSession()
	if Round.phase ~= "Playing" and Round.phase ~= "Intro" then
		return
	end
	token += 1
	Game.Minions.clear()
	guarded("stop", Round.night().stop)
	Game.Monster.despawn()
	for _, p in participants() do
		clearRespawn(p)
	end
	backToLobby(participants(), true)
	setPhase("Lobby")
end

-- Career: `player` heads back to camp from the base ("Back to the lobby"). Whatever they carried
-- stays behind (the night's onPlayerDied, as if they'd quit), and the session carries on for
-- everyone else; the last one out ends it. Then the night's onPlayerLeft(player), if it has one:
-- whatever of the night is still on them comes off (still their old body, before the lobby).
function Round.leave(player: Player)
	if (Round.phase ~= "Playing" and Round.phase ~= "Intro") or not Game.Survivors.inMatch(player) then
		return
	end
	local r = Game.Survivors.root(player)
	local night = Round.night()
	if night.onPlayerDied then
		guarded("onPlayerDied (leave)", night.onPlayerDied, player, if r then r.Position else lastPos[player])
	end
	guarded("onPlayerLeft", night.onPlayerLeft, player)
	handledDeath[player] = nil
	backToLobby({ player }, true)
	Net.Event:FireAllClients("Feed", player.DisplayName .. " headed back to the lobby.")
	toMainCamp({ player })
	if #participants() == 0 then
		endSession()
	end
end

-- `players` go into `night` on this round's mode, from the top: startRound, exactly as a tent's
-- START does (fresh lives, fresh map, fresh monster, the intro). Anyone it can't take goes back
-- to the campfire.
local function playAgain(players: { Player }, night: string, host: number?)
	backToLobby(players, false)
	setPhase("Lobby")
	if #players == 0 then
		return
	end
	local hostId = host
	local hostIn = false
	for _, p in players do
		hostIn = hostIn or p.UserId == hostId
	end
	if not hostIn then
		hostId = players[1].UserId
	end
	if not startRound({ night = night, mode = Round.difficultyName, players = players, host = hostId }) then
		for _, p in players do
			spawnInLobby(p)
		end
	end
end

-- After a wipe: whoever picked TRY AGAIN goes again together; everyone else (no pick included)
-- goes back to camp.
local function splitAfterWipe(v: Vote)
	local again, camp = {}, {}
	local picks = v.picks or {}
	for _, p in v.voters do
		if p.Parent == Players then
			table.insert(if picks[p] == "Retry" then again else camp, p)
		end
	end
	-- (A party server's own campfire, i.e. a member who only got here once the night had begun,
	-- goes along with the party: into the night if anyone's going, else to the main camp.)
	if Game.Party.isReserved then
		for _, p in Players:GetPlayers() do
			if not table.find(v.voters, p) then
				table.insert(if #again > 0 then again else camp, p)
			end
		end
	end
	backToLobby(camp, false)
	-- Their campfire bodies load alongside the night starting (once startRound has the phase).
	for _, p in camp do
		task.defer(spawnInLobby, p)
	end
	toMainCamp(camp)
	playAgain(again, v.night, Round.host)
end

local function finishVote(v: Vote, choice: string)
	if vote ~= v or v.choice then
		return
	end
	v.choice = choice
	if v.failed then
		-- Picks are final from here (they're cleared with the vote in a moment).
		local picks = {}
		for _, p in v.voters do
			local c = p.Parent == Players and p:GetAttribute("EndVote")
			if typeof(c) == "string" then
				picks[p] = c
			end
		end
		v.picks = picks
	end
	gs:SetAttribute("EndChoice", choice)
	local myToken = token
	task.delay(1.5, function()
		if myToken ~= token or vote ~= v then
			return
		end
		Net.Event:FireAllClients("ResultsClose")
		clearVote()
		Game.Monster.despawn()
		if v.failed then
			splitAfterWipe(v)
			return
		end
		-- The party: whoever was in the night (and in a party server, everyone in it).
		local party = {}
		for _, p in (if Game.Party.isReserved then Players:GetPlayers() else v.voters) do
			if p.Parent == Players then
				table.insert(party, p)
			end
		end
		if choice == "Next" then
			playAgain(party, v.night, Round.host)
			return
		end
		backToLobby(party, true)
		setPhase("Lobby")
		toMainCamp(party)
	end)
end

local function tally(v: Vote): (number, number, number, string?)
	local yes, no, total, hostVote = 0, 0, 0, nil
	for _, p in v.voters do
		if p.Parent ~= Players then
			continue
		end
		total += 1
		local c = p:GetAttribute("EndVote")
		if c == "Next" then
			yes += 1
		elseif c == "Lobby" then
			no += 1
		end
		if p.UserId == Round.host then
			hostVote = c
		end
	end
	return yes, no, total, hostVote
end

-- Most votes win (as soon as it's a majority, or once everyone's voted); a tie goes to the host;
-- at the timeout an undecided vote goes back to camp.
local function decide(v: Vote, final: boolean): string?
	local yes, no, total, hostVote = tally(v)
	if total == 0 then
		return "Lobby"
	end
	if yes * 2 > total then
		return "Next"
	elseif no * 2 > total then
		return "Lobby"
	end
	if yes + no == total or final then
		if yes ~= no then
			return if yes > no then "Next" else "Lobby"
		end
		return if hostVote == "Next" then "Next" else "Lobby"
	end
	return nil
end

-- After a wipe nobody is outvoted: it closes once everyone still here has picked (players who
-- left don't count), or at the timeout, where no pick means camp. "Retry" = someone goes again.
local function decideWipe(v: Vote, final: boolean): string?
	local again, picked, total = 0, 0, 0
	for _, p in v.voters do
		if p.Parent ~= Players then
			continue
		end
		total += 1
		local c = p:GetAttribute("EndVote")
		if c == "Retry" or c == "Lobby" then
			picked += 1
			if c == "Retry" then
				again += 1
			end
		end
	end
	if total == 0 then
		return "Lobby"
	end
	if picked < total and not final then
		return nil
	end
	return if again > 0 then "Retry" else "Lobby"
end

-- `failed`: nobody got out, so it's TRY AGAIN / BACK TO CAMP, each for themselves.
local function openVote(voters: { Player }, failed: boolean)
	local night, option = Round.mode, "Retry"
	if not failed then
		night, option = nextNight(voters)
	end
	local v: Vote = {
		voters = voters,
		night = night,
		option = option,
		failed = failed,
		ends = workspace:GetServerTimeNow() + (if failed then RETRY_VOTE_TIME else math.max(5, Config.ResultsTime - 2)),
	}
	vote = v
	gs:SetAttribute("EndFailed", failed)
	gs:SetAttribute("EndOption", option)
	gs:SetAttribute("EndNight", night)
	gs:SetAttribute("EndHost", Round.host or 0)
	gs:SetAttribute("EndChoice", "")
	for _, p in voters do
		p:SetAttribute("EndVote", nil)
		p:SetAttribute("EndVoter", true)
	end
	gs:SetAttribute("EndEnds", v.ends)
	task.spawn(function()
		while vote == v and not v.choice do
			local final = workspace:GetServerTimeNow() >= v.ends
			local c = if v.failed then decideWipe(v, final) else decide(v, final)
			if c then
				finishVote(v, c)
				return
			end
			task.wait(0.25)
		end
	end)
end

local function endRound()
	if Round.phase ~= "Playing" and Round.phase ~= "Intro" then
		return
	end
	token += 1
	setPhase("Results")
	Game.Minions.clear()
	local ok, err = pcall(Round.night().stop)
	if not ok then
		warn("[Round] night stop failed:", err)
	end
	local results = {}
	local escaped = 0
	local voters = participants()
	for _, p in voters do
		clearRespawn(p)
		Round.reward(p, Config.Rewards.Participate, "Played a round")
		local status = p:GetAttribute("Status")
		if status == "Escaped" then
			escaped += 1
			Game.Data.markBeaten(p, Round.mode)
		end
		table.insert(results, {
			Name = p.DisplayName,
			UserId = p.UserId,
			Status = status,
			Cause = p:GetAttribute("DeathCause"),
			Coins = earned[p] or 0,
		})
	end
	-- ("Caught": a nameless monster's card just says nobody made it out.)
	local outcome = if escaped > 0 then "Escaped" else monsterName or "Caught"
	-- Only the party gets the card (anyone at the campfire meanwhile wasn't in this night).
	for _, p in voters do
		Net.Event:FireClient(p, "Results", results, outcome, Round.mode)
	end
	-- Nobody got out: TRY AGAIN / BACK TO CAMP instead of the next night.
	openVote(voters, escaped == 0)
end

-- The night's final moments (time's up, the boat left, the van drove off): nobody caught from
-- here on gets back up, and anyone waiting to stays down. Call it before ripping apart
-- whoever's left behind, so their death card doesn't promise a respawn the ending won't keep.
function Round.lastCall()
	if Round.phase ~= "Playing" and Round.phase ~= "Intro" then
		return
	end
	noRespawn = token
	for p in respawnPending do
		clearRespawn(p)
	end
end

function Round.checkEnd(force: boolean?)
	if Round.phase ~= "Playing" then
		return
	end
	if force then
		task.delay(0, endRound)
		return
	end
	local function anyone(): boolean
		for _, p in Players:GetPlayers() do
			if inPlay(p) then
				return true
			end
		end
		return false
	end
	if not anyone() then
		task.delay(2.5, function()
			if Round.phase ~= "Playing" or anyone() then
				return
			end
			if isCareer() then
				-- A session goes on while anyone's in it: everyone caught calls the heist early
				-- (they're all back on their feet at base); nobody left in it ends it.
				if #participants() == 0 then
					endSession()
				else
					guarded("allOut", Round.night().allOut)
				end
				return
			end
			endRound()
		end)
	end
end

-- Requests + players -----------------------------------------------------------------------------

-- Heads-up before the night runs out (seconds left -> line), once per round.
local TIME_WARNINGS = {
	{ at = 300, text = "Something's losing patience. Not long now." },
	{ at = 60, text = "It's done waiting. Get out. NOW." },
}
local warnedAt: { [number]: number } = {}

-- "EndVote" from the results card: "Next" | "Lobby", or after a wipe "Retry" | "Lobby". A pick
-- can change until the vote closes.
function Round.onRequest(player: Player, action: string, value: any)
	if action == "GetUp" then
		-- Down with a life to spare, and they've chosen to get back up (client Spectate).
		local serial = respawnPending[player]
		local from = player:GetAttribute("RespawnFrom")
		if
			serial
			and gettingUp[player] ~= serial
			and typeof(from) == "number"
			and workspace:GetServerTimeNow() >= from - 0.25
		then
			task.spawn(respawn, player, serial)
		end
	elseif action == "EndVote" then
		local v = vote
		if not v or v.choice or not player:GetAttribute("EndVoter") then
			return
		end
		local pick = value
		if v.failed and pick == "Next" then
			pick = "Retry" -- (the "go on" button's old word, e.g. from the debug hook)
		end
		local valid = if v.failed then pick == "Retry" or pick == "Lobby" else pick == "Next" or pick == "Lobby"
		if valid then
			player:SetAttribute("EndVote", pick)
		end
	end
end

function Round.onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				if player:GetAttribute("Status") == "Lobby" then
					task.delay(2.5, function()
						if player:GetAttribute("Status") == "Lobby" and player.Character == character then
							spawnInLobby(player)
						end
					end)
				end
			end)
		end
	end)
	spawnInLobby(player)
	if Round.phase ~= "Lobby" then
		Net.Event:FireClient(
			player,
			"Notify",
			"Night in progress: you'll join the next.",
			Color3.fromRGB(200, 200, 255)
		)
	end
end

function Round.init(game_)
	Game = game_
	setPhase("Lobby")
	gs:SetAttribute("Mode", Config.DefaultNight)
	gs:SetAttribute("Difficulty", Config.DefaultMode)
	gs:SetAttribute("Countdown", 0)
	clearVote()
	Players.PlayerRemoving:Connect(function(p)
		earned[p] = nil
		respawnPending[p] = nil
		gettingUp[p] = nil
		-- Quitting mid-round counts as dying for the night's objectives: whatever they carried
		-- (keys, the only crowbar...) is dropped where they stood, so nobody gets soft-locked.
		-- That includes quitting while being caught: the monster marks you Dead a moment before
		-- it rips you apart, and by then your body (and its position) is gone.
		local status = p:GetAttribute("Status")
		if
			(Round.phase == "Playing" or Round.phase == "Intro")
			and handledDeath[p] ~= token
			and (status == "Alive" or status == "Dead")
		then
			local r = Game.Survivors.root(p)
			local pos = Game.Survivors.deathPositions[p] or (if r then r.Position else lastPos[p])
			p:SetAttribute("Status", "Dead")
			local night = Round.night()
			if night.onPlayerDied then
				local ok, err = pcall(night.onPlayerDied, p, pos)
				if not ok then
					warn("[Round] onPlayerDied (leave) failed:", err)
				end
			end
		end
		handledDeath[p] = nil
		Game.Survivors.deathPositions[p] = nil
		lastPos[p] = nil
		task.defer(Round.checkEnd)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in Game.Survivors.alivePlayers() do
				local r = Game.Survivors.root(p)
				if r then
					lastPos[p] = r.Position
				end
			end
			if Round.phase ~= "Playing" or isCareer() then
				continue -- (a career session has no time limit: its heists end at 7 AM)
			end
			local maxTime = Round.difficulty().MaxRoundTime or Config.MaxRoundTime
			local left = maxTime - (os.clock() - roundStart)
			for _, w in TIME_WARNINGS do
				if left <= w.at and warnedAt[w.at] ~= token then
					warnedAt[w.at] = token
					-- Only the players in the night (not someone who joined mid-round in the lobby).
					for _, p in participants() do
						Net.Event:FireClient(p, "Notify", w.text, RED)
					end
				end
			end
			if left < 0 then
				for _, p in participants() do
					Net.Event:FireClient(
						p,
						"Notify",
						"Time's up... " .. (monsterName or "something") .. " got bored of waiting.",
						RED
					)
				end
				Round.lastCall()
				for _, p in Game.Survivors.alivePlayers() do
					Game.Survivors.ripApart(p)
				end
				Round.checkEnd(true)
			end
		end
	end)
end

return Round
