-- ModuleScript → ServerScriptService.Server.Struggle
-- The last-chance escapes when a monster catches you (Monster's kill, for night profiles with
-- grabEscape). The server decides; the client (client/UI/Struggle) only draws and reports input.
--   Mash   — grabbed in the open: mash Space (tap the button on touch, A on a gamepad) to fill
--            the bar in time and its grip gives: a full bar always tears you free. Not mashing
--            (or not fast enough) is death.
--   Locker — dragged out of a hiding place: buttons pop up one at a time and each has to be
--            clicked (tapped / its gamepad button pressed) before it closes. Pure skill.
-- Either way a friend can shoot it to break its grip (Struggle.release, from Monster's shot).
-- Protocol: Event "Struggle" (kind, monsterHead, spec) → client; Request "Struggle" ("Press")
-- per mash press, or ("Locker", hits) when the button run ends; Event "StruggleEnd" (escaped).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Struggle = {}

type Entry = {
	kind: string,
	spec: { [string]: any },
	started: number,
	presses: number,
	lastPress: number,
	done: boolean,
	escaped: boolean,
}

local active: { [Player]: Entry } = {}

-- Fastest believable mashing (presses closer together than this don't count).
local MIN_PRESS_GAP = 0.04
-- Network slack on top of the client's own timers.
local SLACK = 0.6

-- Each button pops up `gap` after the last one was hit, and stays open its window.
local function lockerSpan(spec): number
	return spec.first + (spec.window + spec.gap) * (spec.count - 1)
end

-- Someone else broke its grip (a friend's shot: Monster's shot): the struggle ends now, won.
-- True if there was one to end. (Run returns true; the client gets "StruggleEnd" as for a win.)
function Struggle.release(player: Player): boolean
	local entry = active[player]
	if not entry or entry.done then
		return false
	end
	entry.done = true
	entry.escaped = true
	return true
end

-- Yields until the struggle's over; true = they broke free.
function Struggle.run(player: Player, kind: string, head: BasePart?): boolean
	local C = Config.Struggle
	local spec
	if kind == "Locker" then
		-- Random spots so the run can't be memorised: fractions of the screen, kept off the edges.
		local spots = {}
		for i = 1, C.LockerButtons do
			spots[i] = { 0.22 + math.random() * 0.56, 0.24 + math.random() * 0.5 }
		end
		spec = { count = C.LockerButtons, window = C.LockerWindow, first = C.LockerFirst, gap = 0.18, spots = spots }
	else
		kind = "Mash"
		spec = { need = C.MashPresses, time = C.MashTime }
	end
	local entry: Entry = {
		kind = kind,
		spec = spec,
		started = os.clock(),
		presses = 0,
		lastPress = 0,
		done = false,
		escaped = false,
	}
	active[player] = entry
	Net.Event:FireClient(player, "Struggle", kind, head, spec)
	local span = if kind == "Locker" then lockerSpan(spec) else spec.time
	local deadline = entry.started + span + SLACK
	while not entry.done and os.clock() < deadline and player.Parent do
		task.wait(0.03)
	end
	active[player] = nil
	if player.Parent then
		Net.Event:FireClient(player, "StruggleEnd", entry.escaped)
	end
	return entry.escaped
end

function Struggle.onRequest(player: Player, what: any, a: any)
	local entry = active[player]
	if not entry or entry.done then
		return
	end
	local t = os.clock()
	if what == "Press" and entry.kind == "Mash" then
		if t - entry.lastPress < MIN_PRESS_GAP or t - entry.started > entry.spec.time + SLACK then
			return
		end
		entry.lastPress = t
		entry.presses += 1
		if entry.presses >= entry.spec.need then
			entry.done = true
			entry.escaped = true
		end
	elseif what == "Locker" and entry.kind == "Locker" then
		-- The client reports how many buttons it hit; all of them, and not impossibly fast.
		local hits = if typeof(a) == "number" then a else 0
		entry.done = true
		entry.escaped = hits >= entry.spec.count and t - entry.started >= 0.12 * entry.spec.count
	end
end

return Struggle
