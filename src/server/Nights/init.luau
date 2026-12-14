-- ModuleScript → ServerScriptService.Server.Nights
-- The night registry. Each night is its own map + objectives + monster profile, living in
-- Server.Nights.<NightId> (a ModuleScript or a folder-module). Contract: docs/NIGHTS.md.
--
--   Night.build(Game, root: Folder)        once per server, before its first round there (see
--                                          "Building" below); build the map under `root`
--   Night.spawns(): { CFrame }             where survivors start
--   Night.respawns(): { CFrame }?          where a caught survivor with a life left gets back up
--   Night.monster(): Monster.Profile       the monster for this night (see server/Monster)
--   Night.reset(difficulty)                round start (Intro, players frozen); set the stage.
--                                          `difficulty` = this round's copy, mode merged in
--                                          (Lives, CarDamages, Mode: Config.roundDifficulty)
--   Night.start()?                         intro over, players can move
--   Night.stop()                           round over; stop timers/loops, clear spawned stuff
--   Night.onPlayerDied(player, position?)  drop what they carried, etc. (every catch, and quits)
--   Night.onPlayerRespawned(player)?       back on their feet in the same night (server/Round)
--   Night.onRequest(player, action, value)? night input from the client ("Drive")
--   Night.debug: { [string]: (player, a, b) -> any }?   Studio playtest helpers
--
-- Maps are built far apart so nothing overlaps: the lobby at z=1600 (Server.Map), the career
-- mode (the game: x 3000..5000, z -1000..1000) around x=4000 (Nights.ORIGINS). The ground round
-- the origin is empty: the horror game's Night 1 stood there (woods ±730) until it moved to its
-- own repository on 2026-12-13. Night 4 (Camp Sundown, retired: a 4800-stud square, x -2400..2400,
-- z -6400..-1600) had the ground around z=-4000.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Nights = {}

Nights.ORIGINS = {
	Night4 = Vector3.new(0, 0, -4000),
	Career = Vector3.new(4000, 0, 0), -- x 3000..5000, z -1000..1000 (docs/CAREER.md)
}

local Game
local loaded: { [string]: any } = {} -- every night whose module loaded (playable here)
local built: { [string]: boolean } = {}
local arrived: { [Player]: { [string]: boolean } } = {} -- whose client has a night's map
local gs = Net.gameState()

function Nights.get(id: string?): any
	return loaded[id or Config.DefaultNight] or loaded[Config.DefaultNight]
end

-- Can this night be played on this server? (Its module loaded; its map is built on demand.)
function Nights.isBuilt(id: string): boolean
	return loaded[id] ~= nil
end

function Nights.current(): any
	return Nights.get(Game.Round.mode)
end

-- Shared helpers for night modules -----------------------------------------------------------

-- Where to go next: subtle markers on everyone's HUD (client UI/Markers). Each entry is a
-- BasePart (followed if it moves), a Model (its PrimaryPart or first part), a CFrame or a
-- Vector3; nil or {} clears them. Point at a PLACE (the gate, the generator, the exit), never
-- at hidden loot: searching is the game. Replicated as GameState.Markers (ObjectValue /
-- Vector3Value children), rebuilt only when the list actually changes.
export type MarkerTarget = BasePart | Model | CFrame | Vector3

local lastMarkers = ""

local function markerFolder(): Folder
	local f = gs:FindFirstChild("Markers")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Markers"
		f.Parent = gs
	end
	return f :: Folder
end

function Nights.setMarkers(list: { MarkerTarget }?)
	local resolved: { BasePart | Vector3 } = {}
	local keys = {}
	for _, t in list or {} do
		local v: (BasePart | Vector3)? = nil
		if typeof(t) == "Vector3" then
			v = t
		elseif typeof(t) == "CFrame" then
			v = t.Position
		elseif typeof(t) == "Instance" then
			if t:IsA("BasePart") then
				v = t
			elseif t:IsA("Model") then
				v = t.PrimaryPart or t:FindFirstChildWhichIsA("BasePart", true)
			end
		end
		if v ~= nil then
			table.insert(resolved, v)
			table.insert(
				keys,
				if typeof(v) == "Vector3"
					then string.format("%.1f,%.1f,%.1f", v.X, v.Y, v.Z)
					else (v :: BasePart):GetFullName()
			)
		end
	end
	local key = table.concat(keys, "|")
	if key == lastMarkers then
		return
	end
	lastMarkers = key
	local folder = markerFolder()
	folder:ClearAllChildren()
	for i, v in resolved do
		local value: Instance
		if typeof(v) == "Vector3" then
			local vv = Instance.new("Vector3Value")
			vv.Value = v
			value = vv
		else
			local ov = Instance.new("ObjectValue")
			ov.Value = v :: BasePart
			value = ov
		end
		value.Name = "Marker" .. i
		value.Parent = folder
	end
end

-- The HUD's objective panel: `title` is the big caption (defaults to the stage id upper-cased).
-- `where` (optional) also sets the stage's markers (see setMarkers); leave it out to keep them.
function Nights.setStage(stage: string, objective: string, title: string?, where: { MarkerTarget }?)
	gs:SetAttribute("Stage", stage)
	gs:SetAttribute("Objective", objective)
	gs:SetAttribute("StageTitle", title or string.upper(stage))
	if where then
		Nights.setMarkers(where)
	end
end

-- The HUD's objective, top left: a short GOAL that stays up ("Search the school"), and a THOUGHT
-- when it changes, the survivors' own words for what they're doing and why, on screen a few
-- seconds and then gone ("Maybe somebody at the school can help."). gs "Goal", "Thought" and
-- "ThoughtN" (a counter: the HUD shows each new one once). A stage's detailed text (gs
-- "Objective", setStage) is only what the HUD falls back on when a night sets no goal.
--
-- The HUD draws the goals as a handwritten checklist (client UI/HUD), so they're kept as one
-- here too. Goals never say they're done, so it's inferred: a new goal ticks off the one before
-- it, except that
--   • going back to a goal just ticked off re-opens it, and drops the one that came after it
--     (that wasn't done after all: someone sat in the driver's seat and got out again, so "Try
--     the engine" goes and "Get in the driver's seat" is unticked);
--   • a goal whose text only changes in its numbers is the same item, updated in place
--     ("Fuses 1/3 · ..." → "Fuses 2/3 · ...");
--   • no goal (nil) ticks the last one off and leaves nothing open;
--   • a goal nobody could have seen yet (set under the intro card or a cutscene: Night 1 seats
--     you in the car during its opening) is replaced, not ticked: nothing you never saw gets
--     crossed off;
--   • clearStage (every round start) wipes the list.
-- Published as gs "Checklist", JSON { n = a counter, items = { { id, text, done, t? } } }: oldest
-- first, the open goal (if any) last, at most CHECKLIST_DONE ticked ones (`t`: the server time
-- each was ticked off; the HUD lets them go after a while). gs "Goal" stays the plain current goal.
local HttpService = game:GetService("HttpService")
local CHECKLIST_DONE = 3
type CheckItem = { id: number, text: string, done: boolean, t: number?, seen: boolean? }
local checklist: { CheckItem } = {}
local checkIds = 0
local checkN = 0

-- A goal without its running count ("Check the hood and tires (1/2)" → "Check the hood and
-- tires", "Take the dynamite (2 more)" → "Take the dynamite", "Fuses 3/4 into the box" → "Fuses
-- into the box"): how a ticked-off one reads, since the stage can move on before its count
-- catches up.
local function bare(text: string): string
	local s = string.gsub(text, "%s*%([^()]*%d[^()]*%)", "")
	s = string.gsub(s, "%s*%d+/%d+", "")
	return s
end

-- The same item, whatever its counts say (ticked ones have lost theirs).
local function sameItem(a: string, b: string): boolean
	return (string.gsub(bare(a), "%d+", "#")) == (string.gsub(bare(b), "%d+", "#"))
end

local function tick(item: CheckItem, now: number)
	item.done, item.t, item.text = true, now, bare(item.text)
end

-- Can the survivors see the HUD right now (in play, nobody held in a cutscene)?
local function hudVisible(): boolean
	if gs:GetAttribute("Phase") ~= "Playing" then
		return false
	end
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InCutscene") then
			return false
		end
	end
	return true
end

-- The open goal's been on screen (a beat after the intro or a cutscene ends).
local function markSeen()
	local last = checklist[#checklist]
	if last and not last.done and hudVisible() then
		last.seen = true
	end
end
gs:GetAttributeChangedSignal("Phase"):Connect(function()
	task.delay(1.5, markSeen)
end)

local function publishChecklist()
	checkN += 1
	gs:SetAttribute("Checklist", HttpService:JSONEncode({ n = checkN, items = checklist }))
end

local function updateChecklist(goal: string?)
	local last = checklist[#checklist]
	local open = if last and not last.done then last else nil
	local now = workspace:GetServerTimeNow()
	if not goal then
		if not open then
			return
		end
		if open.seen then
			tick(open, now)
		else
			table.remove(checklist, #checklist)
		end
	elseif open and sameItem(open.text, goal) then
		if open.text == goal then
			return
		end
		open.text = goal -- (a count went up)
	else
		local reopened: CheckItem? = nil
		for i = #checklist, 1, -1 do
			local item = checklist[i]
			if item.done and sameItem(item.text, goal) then
				reopened = table.remove(checklist, i)
				break
			end
		end
		if open then
			if reopened or not open.seen then
				table.remove(checklist, #checklist) -- (`open`: still the last one)
			else
				tick(open, now)
			end
		end
		if reopened then
			reopened.done, reopened.t, reopened.text, reopened.seen = false, nil, goal, true
			table.insert(checklist, reopened)
		else
			checkIds += 1
			table.insert(checklist, { id = checkIds, text = goal, done = false, seen = hudVisible() })
		end
	end
	-- Only the last few ticked-off goals stay on the paper.
	local kept = 0
	for i = #checklist, 1, -1 do
		if checklist[i].done then
			kept += 1
			if kept > CHECKLIST_DONE then
				table.remove(checklist, i)
			end
		end
	end
	publishChecklist()
end

local lastThought: string? = nil
function Nights.setGoal(goal: string?, thought: string?)
	if gs:GetAttribute("Goal") ~= goal then
		gs:SetAttribute("Goal", goal)
		updateChecklist(if typeof(goal) == "string" and goal ~= "" then goal else nil)
	end
	if thought and thought ~= "" and thought ~= lastThought then
		lastThought = thought
		gs:SetAttribute("Thought", thought)
		gs:SetAttribute("ThoughtN", (gs:GetAttribute("ThoughtN") or 0) + 1)
	end
end

-- Countdown on the HUD (0 hides it). `urgent` paints it red.
function Nights.setTimer(seconds: number, urgent: boolean?)
	gs:SetAttribute("Timer", math.max(0, math.floor(seconds)))
	gs:SetAttribute("TimerUrgent", urgent == true)
end

function Nights.clearStage()
	Nights.setMarkers(nil)
	gs:SetAttribute("Stage", "None")
	gs:SetAttribute("Objective", "")
	gs:SetAttribute("Goal", nil)
	table.clear(checklist) -- (a fresh page for the next night)
	publishChecklist()
	gs:SetAttribute("Thought", nil)
	lastThought = nil
	gs:SetAttribute("StageTitle", nil)
	gs:SetAttribute("Timer", 0)
	gs:SetAttribute("TimerUrgent", false)
end

-- What you say finding a candy bar (Config.Items.Snack: Search loot `{ item = "Snack", text = }`).
local SNACK_LINES = {
	"A candy bar, still in its wrapper.",
	"A chocolate bar. Squashed flat, but sealed.",
	"A candy bar, gone a little soft. It'll do.",
	"A peanut bar, the wrapper faded. Still sealed.",
}
function Nights.snackLine(rng: Random?): string
	local r = rng or Random.new()
	return SNACK_LINES[r:NextInteger(1, #SNACK_LINES)]
end

function Nights.notify(player: Player?, text: string, color: Color3?)
	if player then
		Net.Event:FireClient(player, "Notify", text, color)
	else
		Net.Event:FireAllClients("Notify", text, color)
	end
end

function Nights.feed(text: string)
	Net.Event:FireAllClients("Feed", text)
end

-- Everyone still in the round (alive, dead or escaped).
function Nights.participants(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if Game.Survivors.inMatch(p) then
			table.insert(list, p)
		end
	end
	return list
end

-- A survivor made it out. `subject` (a model with a PrimaryPart) is what their camera follows
-- afterwards (a boat, a lift cage...); nil keeps the camera where it is. `text` is the line on
-- their "YOU ESCAPED" card and `sound` a Sounds name played as it shows.
function Nights.escape(player: Player, subject: Instance?, text: string?, sound: string?)
	if not Game.Survivors.isAlive(player) then
		return
	end
	player:SetAttribute("Status", "Escaped")
	Game.Data.addEscape(player)
	Game.Round.reward(player, Config.Rewards.Escape, "Escaped")
	Net.Event:FireAllClients("Feed", player.DisplayName .. " escaped!")
	Net.Event:FireClient(player, "Escaped", subject, text, sound)
	if Game.Survivors.lockerOf(player) then
		Game.Survivors.unhide(player, true) -- or the locker stays taken for everyone else
	end
	if player.Character then
		player.Character:Destroy()
	end
	Game.Round.checkEnd()
end

-- Who the running cutscenes froze. The newest scene owns a survivor until it ends, so an older
-- one finishing first can't let them walk off mid-scene (two friends finishing objectives at
-- once); anyone already pinned before it (tied up by the night...) stays pinned afterwards.
local held: { [Player]: { cut: number, pinned: boolean } } = {}
local cutCount = 0

-- A skippable scene (a night's opening): everyone it froze has to click Skip (client/Cutscene);
-- alone, that's one click. Then it ends for everyone at once, as if it had run out.
type SkipState = { id: number, list: { Player }, votes: { [Player]: boolean }, skipped: boolean, release: () -> () }
local skipping: SkipState? = nil
-- Tag for whatever a scene puts in the world only for its shots (the opening's moonlight on the
-- school...): a skip clears it, since nobody's looking through that camera any more.
Nights.CUTSCENE_ONLY = "CutsceneOnly"

local function skipVotes(state: SkipState): (number, number)
	local n, need = 0, 0
	for _, p in state.list do
		if p.Parent == Players then
			need += 1
			if state.votes[p] then
				n += 1
			end
		end
	end
	return n, need
end

-- A survivor clicked Skip on cutscene `id`.
function Nights.skipCutscene(player: Player, id: any)
	local state = skipping
	if not state or state.skipped or state.id ~= id or not table.find(state.list, player) then
		return
	end
	state.votes[player] = true
	local n, need = skipVotes(state)
	if n < need then
		for _, p in state.list do
			if p.Parent == Players then
				Net.Event:FireClient(p, "CutsceneSkipVotes", n, need)
			end
		end
		return
	end
	state.skipped = true
	skipping = nil
	for _, p in Nights.participants() do
		Net.Event:FireClient(p, "CutsceneSkip", state.id)
	end
	for _, inst in CollectionService:GetTagged(Nights.CUTSCENE_ONLY) do
		inst:Destroy()
	end
	-- (The clients take ~1 s to hand the camera back: let them go with it.)
	task.delay(0.8, state.release)
end

-- A short in-engine cutscene for everyone in the round (client/Cutscene has the shot format):
--   Nights.cutscene({ { from = cf, to = cf, time = 3, text = "...", sound = "..." }, ... })
-- Survivors are frozen and the monster + minions hold still until it ends (unless
-- opts.monsterActive). Returns its length in seconds; opts.wait = true yields until it's over
-- (or until it's skipped). opts.skippable = true (a night's opening): a Skip button.
function Nights.cutscene(shots: { { [string]: any } }, opts: { [string]: any }?): number
	local o = opts or {}
	local total = 0
	for _, shot in shots do
		total += shot.time or 3
	end
	local roundToken = Game.Round.token and Game.Round.token() or nil
	cutCount += 1
	local myCut = cutCount
	local list = {}
	for _, p in Nights.participants() do
		-- Hidden players are already pinned in their hiding spot; leave them be.
		if Game.Survivors.isAlive(p) and not Game.Survivors.lockerOf(p) then
			local prev = held[p]
			local r = Game.Survivors.root(p)
			held[p] = { cut = myCut, pinned = if prev then prev.pinned else (r ~= nil and r.Anchored) }
			Game.Survivors.freeze(p, true)
			p:SetAttribute("InCutscene", true)
			table.insert(list, p)
		end
		Net.Event:FireClient(p, "Cutscene", shots, if o.skippable then { skip = myCut } else nil)
	end
	if not o.monsterActive then
		Game.Monster.pauseFor(total + 0.5)
		if Game.Minions then
			Game.Minions.pauseFor(total + 0.5)
		end
	end
	local skipState: SkipState? = nil
	local function release()
		if skipping and skipping == skipState then
			skipping = nil
		end
		for _, p in list do
			local h = held[p]
			if not h or h.cut ~= myCut then
				continue -- a later cutscene took them over; it lets them go when it ends
			end
			held[p] = nil
			p:SetAttribute("InCutscene", false)
			task.delay(1, markSeen) -- (the goal on the paper now counts as read)
			local stillOn = roundToken == nil or (Game.Round.token and Game.Round.token() == roundToken)
			if
				stillOn
				and not h.pinned
				and Game.Survivors.isAlive(p)
				and Game.Round.phase == "Playing"
				and not Game.Survivors.lockerOf(p)
			then
				Game.Survivors.freeze(p, false)
			end
		end
	end
	if o.skippable and #list > 0 then
		skipState = { id = myCut, list = list, votes = {}, skipped = false, release = release }
		skipping = skipState
	end
	if o.wait then
		local t0 = os.clock()
		while os.clock() - t0 < total + 0.3 and not (skipState and skipState.skipped) do
			task.wait(0.1)
		end
		if skipState and skipState.skipped then
			task.wait(0.8) -- (Nights.skipCutscene lets everyone go after this long)
		end
		release()
	else
		task.delay(total + 0.3, release)
	end
	return total
end

-- Building ------------------------------------------------------------------------------------------
-- Every client downloads everything under workspace, so a server only builds the nights it will
-- run. Live, that's none at the main lobby (tents send parties to their own servers) and, on a
-- party's server, the party's night (built when they arrive) plus any they pick next. In Studio
-- they're all built at boot, for testing; set workspace attribute LazyNights to try the live way.
-- A built night's root carries "Parts" (its descendant count) so clients can tell when they have
-- all of it (client/NightReady), and they say so ("NightLoaded").

local function lazy(): boolean
	return not RunService:IsStudio() or workspace:GetAttribute("LazyNights") == true
end

local function build(id: string): boolean
	if built[id] then
		return true
	end
	local night = loaded[id]
	if not night then
		return false
	end
	built[id] = true
	if not night.build then
		return true
	end
	local map = workspace:FindFirstChild("Map") or workspace
	local root = Instance.new("Folder")
	root.Name = id
	root.Parent = map
	local t0 = os.clock()
	local ok, err = pcall(night.build, Game, root)
	if not ok then
		warn("[Nights] failed to build", id, err)
		root:Destroy()
		loaded[id] = nil
		return false
	end
	local n = #root:GetDescendants()
	root:SetAttribute("Parts", n)
	print(string.format("[Nights] %s built in %.2fs (%d parts)", id, os.clock() - t0, n))
	return true
end

-- Build `id` now if this server hasn't yet. False when it can't be played here.
function Nights.ensure(id: string): boolean
	return build(id)
end

function Nights.onLoaded(player: Player, id: any)
	if typeof(id) == "string" and loaded[id] then
		arrived[player] = arrived[player] or {}
		(arrived[player] :: any)[id] = true
	end
end

-- Wait (at most `timeout` s) until every one of `players` has the whole of `id`'s map.
function Nights.awaitClients(id: string, players: { Player }, timeout: number)
	local night = loaded[id]
	if not night or not night.build then
		return -- (a night with no map of its own to build: every client has all there is from the start)
	end
	local t0 = os.clock()
	while os.clock() - t0 < timeout do
		local all = true
		for _, p in players do
			if p.Parent == Players and not (arrived[p] and (arrived[p] :: any)[id]) then
				all = false
				break
			end
		end
		if all then
			return
		end
		task.wait(0.2)
	end
	warn("[Nights] not every client had " .. id .. " after " .. timeout .. "s; starting anyway")
end

-- Boot -----------------------------------------------------------------------------------------

function Nights.init(game_)
	Game = game_
	Players.PlayerRemoving:Connect(function(p)
		held[p] = nil
		arrived[p] = nil
	end)
	for _, id in Config.Nights do
		local mod = script:FindFirstChild(id)
		if not mod then
			continue
		end
		local ok, night = pcall(require, mod)
		if not ok or typeof(night) ~= "table" then
			warn("[Nights] failed to load", id, night)
			continue
		end
		loaded[id] = night
		if not night.build then
			built[id] = true -- (no build hook: nothing of its own to build)
		end
	end
	if not lazy() then
		for _, id in Config.Nights do
			if loaded[id] then
				build(id)
			end
		end
	end
end

return Nights
