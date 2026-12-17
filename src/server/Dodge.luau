-- ModuleScript → Server.Dodge
-- The dodge roll's server half (Config.DodgeRoll, Config.Dodge: the owner's words are there). The
-- body's own burst is the client's (client/Dodge: it simulates its character); what the server
-- says is whether a roll may start, and that nothing lands while it lasts.
--   • Asking: "Dodge" from the client (Main.server), once a press. Granted to someone in play
--     (Status Alive or Lobby) on their own feet with nothing holding them: not in a seat or on
--     anything ridden (a car, a moped, the scooter, the helicopter), not with a pack switched on
--     or the oxygen flying them, not knocked flat, down, tased, snared, grabbed or in the cuffs,
--     not hidden or crawling, not in a cutscene or at the truck's computer, not in a lobby truck,
--     not hauling something heavy they can't run with; and not sooner than Config.Dodge.Cooldown
--     after their last roll ended. Anything else is refused, and counted (`night career dodge`).
--     (Config.DodgeSpam, 2026-12-16: no cooldown, and an ask that comes in a roll's last
--     Dodge.ChainSlack seconds ends that roll and starts the next. Earlier than that: "rolling".)
--   • The window: Config.Dodge.Time from the yes. The player's attribute `Rolls` ticks up (every
--     client turns their body on it: client/Avatar; their own client takes it as the yes), a quiet
--     whoosh goes out, and until it closes Dodge.refuse answers true to whatever asks.
--   • What a window refuses: every line that hurts, knocks, grabs or holds a player asks
--     Dodge.refuse(player, what) first and does nothing on a yes: rounds (Career/Wounds.shot
--     answers "Dodged"), blades, bites and the kill a creature finishes with, the big one's
--     charge, fire and anything that burns, blasts, bolts, beams, the taser and the lance, a bat, a
--     punch or a car that would lay them flat (Items.ragdoll), the cuffs taking hold, and every
--     blow of a town brawl (Career/Brawl.hurt). And an invisible ForceField (Dodge.FIELD) is on
--     the body for as long, so a Humanoid:TakeDamage from a line that doesn't ask does nothing
--     either. It is this module's own, found by its name: the brawl's field is left alone.
--   • What it doesn't: a fall (Career/Body.land looks past this field and takes the health
--     itself; in a brawl, Brawl.hurt lets "Fall" through), bleeding out, drowning in a sunk car,
--     an arrest that already has them (no roll starts in the cuffs), and whatever had them before
--     the roll began.
--   • It ends at its time, or at once if they die, leave their body or sit down. The cooldown
--     runs from the end.
--   Dodge.request(player) -> (boolean, string?)   the client's ask: granted, or why not
--   Dodge.active(player) -> boolean               is their window open?
--   Dodge.refuse(player, what, once?) -> boolean  true: it's open, don't land (`once`: a line that
--                                                 asks every tick counts once a window)
--   Dodge.debug(d)                                night career dodge [state | roll | numbers | ...]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)

local Dodge = {}

Dodge.FIELD = "DodgeField" -- the ForceField's name on a rolling body (Career/Body looks past it)

local D = Config.Dodge
local gs = Net.gameState()

-- Seconds from a roll's end before the next (Config.DodgeSpam: none).
local function cooldown(): number
	return if Config.DodgeSpam then 0 else D.Cooldown
end

type Window = {
	untilT: number, -- os.clock() it closes
	field: ForceField?,
	conns: { RBXScriptConnection },
	once: { [string]: boolean }, -- (a line that asks every tick: counted once)
}
type Tally = {
	asked: number,
	rolls: number,
	denied: { [string]: number }, -- why a roll was refused → how often
	refused: { [string]: number }, -- what a window turned away → how often
}

local open: { [Player]: Window } = {}
local readyAt: { [Player]: number } = {} -- os.clock() their next roll may start
local tallies: { [Player]: Tally } = {}

local function tallyOf(p: Player): Tally
	local t = tallies[p]
	if not t then
		t = { asked = 0, rolls = 0, denied = {}, refused = {} }
		tallies[p] = t
	end
	return t
end

local function bodyOf(p: Player): (Model?, Humanoid?, BasePart?)
	local c = p.Character
	if not c then
		return nil, nil, nil
	end
	local root = c:FindFirstChild("HumanoidRootPart")
	return c, c:FindFirstChildOfClass("Humanoid"), if root and root:IsA("BasePart") then root else nil
end

-- Why `p` can't roll now, whatever the cooldown says (nil: they can).
local function cannot(p: Player): string?
	local status = p:GetAttribute("Status")
	if status ~= "Alive" and status ~= "Lobby" then
		return "not in play"
	end
	local _, h, root = bodyOf(p)
	if not h or not root or h.Health <= 0 then
		return "no body"
	end
	if
		h.SeatPart
		or h.Sit
		or p:GetAttribute("Riding")
		or p:GetAttribute("FreeCarSeat")
		or p:GetAttribute("ChopperSeat")
	then
		return "in a seat"
	end
	if p:GetAttribute("CareerScooter") then
		return "on the scooter" -- (Space in the air is its trick: client Career/Scooter)
	end
	if CareerShared.packOn(p) or CareerShared.flying(p) then
		return "flying" -- (a pack that's on takes the jump, and Space is its way up: client Career/Flight)
	end
	if p:GetAttribute("CareerDowned") then
		return "down"
	end
	if p:GetAttribute("Ragdoll") then
		return "knocked flat"
	end
	if
		p:GetAttribute("Grabbed")
		or p:GetAttribute("Snared")
		or p:GetAttribute("CareerTased")
		or p:GetAttribute("CareerCuffing")
		or root.Anchored
	then
		return "held" -- (in the cuffs Space is the struggle: client Career/Cops)
	end
	if p:GetAttribute("Hidden") or p:GetAttribute("Crawling") then
		return "hidden"
	end
	if
		p:GetAttribute("InCutscene")
		or p:GetAttribute("AtComputer")
		or (status == "Alive" and gs:GetAttribute("Phase") == "Intro")
	then
		return "in a scene"
	end
	if p:GetAttribute("Tent") then
		return "in a truck" -- (the lobby's: a jump there is the way out, client UI/Tents)
	end
	-- (Something heavy in both hands that they can't run with: client/Controls' careerLegs. A
	-- roll would carry it faster than the walk it's held to.)
	if
		status == "Alive"
		and gs:GetAttribute("Mode") == "Career"
		and gs:GetAttribute("CareerPhase") == "Heist"
		and p:GetAttribute("CarryingHeavy") == true
		and CareerShared.heavyLevel(p) < 2
	then
		return "hauling something heavy"
	end
	return nil
end

local function close(p: Player, w: Window)
	if open[p] ~= w then
		return
	end
	open[p] = nil
	for _, c in w.conns do
		c:Disconnect()
	end
	if w.field then
		w.field:Destroy()
	end
	readyAt[p] = os.clock() + cooldown()
end

-- The window, `seconds` long (Config.Dodge.Time; a test's own).
local function start(p: Player, seconds: number)
	local c, h, root = bodyOf(p)
	if not c or not h or not root then
		return
	end
	local w: Window = { untilT = os.clock() + seconds, field = nil, conns = {}, once = {} }
	open[p] = w
	readyAt[p] = w.untilT + cooldown()
	local field = Instance.new("ForceField")
	field.Name = Dodge.FIELD
	field.Visible = false
	field.Parent = c
	w.field = field
	local function done()
		close(p, w)
	end
	table.insert(w.conns, h.Died:Connect(done))
	table.insert(
		w.conns,
		h.Seated:Connect(function(sat: boolean)
			if sat then
				done()
			end
		end)
	)
	table.insert(
		w.conns,
		c.AncestryChanged:Connect(function(_, parent)
			if not parent then
				done()
			end
		end)
	)
	task.delay(seconds, done)
	tallyOf(p).rolls += 1
	p:SetAttribute("Rolls", (tonumber(p:GetAttribute("Rolls")) or 0) + 1) -- (everyone sees the roll)
	Net.Event:FireAllClients("Sfx", "Swing", root.Position, {
		Volume = D.Whoosh,
		PlaybackSpeed = D.WhooshPitch,
		RollOffMaxDistance = 45,
	})
end

-- May `p` roll now? Opens their window if so. (`seconds`: a test's own length.)
function Dodge.request(p: Player, seconds: number?): (boolean, string?)
	local t = tallyOf(p)
	t.asked += 1
	local why: string? = nil
	local going = open[p]
	if not Config.DodgeRoll then
		why = "DodgeRoll is off"
	elseif going and Config.DodgeSpam and going.untilT - os.clock() <= D.ChainSlack then
		-- (Config.DodgeSpam: the ask for the next roll, come as this one ends or a moment before.
		-- This one closes here and the next opens: no step between them, and never two at once.)
		why = cannot(p)
		if not why then
			close(p, going)
		end
	elseif going then
		why = "rolling"
	else
		why = cannot(p)
		local left = (readyAt[p] or 0) - os.clock()
		if not why and left > 0 then
			why = "cooldown"
		end
	end
	if why then
		t.denied[why] = (t.denied[why] or 0) + 1
		return false, why
	end
	start(p, seconds or D.Time)
	return true, nil
end

function Dodge.active(p: Player): boolean
	local w = open[p]
	return w ~= nil and os.clock() < w.untilT
end

-- `what` is about to land on `p`: true if their window's open (it doesn't), counted by what.
function Dodge.refuse(p: any, what: string, once: boolean?): boolean
	local w = open[p]
	if not w or os.clock() >= w.untilT then
		return false
	end
	if once then
		if w.once[what] then
			return true
		end
		w.once[what] = true
	end
	local t = tallyOf(p)
	t.refused[what] = (t.refused[what] or 0) + 1
	return true
end

-- Studio ----------------------------------------------------------------------------------------------

local function counts(list: { [string]: number }): (number, string)
	local names, n = {}, 0
	for what, count in list do
		table.insert(names, string.format("%s ×%d", what, count))
		n += count
	end
	table.sort(names)
	return n, table.concat(names, ", ")
end

local function report(p: Player): string
	local t = tallyOf(p)
	local now = os.clock()
	local w = open[p]
	local wait = (readyAt[p] or 0) - now
	local denied, deniedBy = counts(t.denied)
	local refused, refusedBy = counts(t.refused)
	local _, h = bodyOf(p)
	return string.format(
		"dodge %s · window %s · next roll %s · rolls %d of %d asked%s · hits refused %d%s · health %s · now: %s",
		if Config.DodgeRoll then "on" else "OFF (Config.DodgeRoll)",
		if w and now < w.untilT then string.format("OPEN, %.2f s left", w.untilT - now) else "closed",
		if wait > 0 then string.format("in %.2f s", wait) else "ready",
		t.rolls,
		t.asked,
		if denied > 0 then string.format(" (refused %d: %s)", denied, deniedBy) else "",
		refused,
		if refused > 0 then " (" .. refusedBy .. ")" else "",
		if h then string.format("%.0f / %.0f", h.Health, h.MaxHealth) else "none",
		if w and now < w.untilT then "rolling" elseif wait > 0 then "cooldown" else (cannot(p) or "may roll")
	)
end

local WAYS: { [string]: Vector3 } = {
	forward = Vector3.new(0, 0, -1),
	back = Vector3.new(0, 0, 1),
	left = Vector3.new(-1, 0, 0),
	right = Vector3.new(1, 0, 0),
}

-- night career dodge                    the first player's state: the window, the cooldown, the counts
-- night career dodge "roll [seconds] [forward|back|left|right]"
--                                       a roll from here, by every rule a press goes by (so a second
--                                       one too soon is refused: the cooldown). `seconds`: its window
--                                       stays open that long (a test's: the body still rolls for
--                                       Config.Dodge.Time). A way: they roll that way by their own
--                                       facing, whatever they're doing (else as a press: the way
--                                       they're going, or the way they face).
-- night career dodge numbers            Config.Dodge
-- night career dodge "raw [hp]"         a bare Humanoid:TakeDamage on them, as a line that never
--                                       asks Dodge.refuse would deal it (the field's own test)
-- night career dodge "hold <0..1> [seconds]"   their body held at that point of the roll's turn on
--                                       every screen, for a picture (6 s; no window, no burst)
function Dodge.debug(d: { [string]: any })
	d.dodge = function(p: Player, arg: any): string
		local words = string.split(string.lower(tostring(arg or "state")), " ")
		local sub = words[1]
		if sub == "" or sub == "state" then
			return report(p)
		elseif sub == "numbers" then
			-- (The burst's reach on open ground: flat out for the first of it, then down to a walk.)
			local hold = D.Time * (1 - D.Ease)
			local reach = D.Speed * hold + (D.Speed + Config.WalkSpeed) / 2 * (D.Time - hold)
			return string.format(
				"dodge numbers · time %.2f s · speed %.0f studs/s, down to a walk's %d over the last %.0f%% · about %.1f studs on open ground · cooldown %.2f s · whoosh %.2f at pitch %.2f · press kept %.2f s · unconfirmed %.2f s · phone tap %.2f s · duck %.2f",
				D.Time,
				D.Speed,
				Config.WalkSpeed,
				D.Ease * 100,
				reach,
				D.Cooldown,
				D.Whoosh,
				D.WhooshPitch,
				D.Keep,
				D.Confirm,
				D.Tap,
				D.Duck
			)
		elseif sub == "roll" then
			local seconds: number? = nil
			local way: Vector3? = nil
			for i = 2, #words do
				local n = tonumber(words[i])
				if n then
					seconds = math.clamp(n, 0.1, 60)
				elseif WAYS[words[i]] then
					way = WAYS[words[i]]
				end
			end
			local _, _, root = bodyOf(p)
			-- (Read by their client as the roll starts, then forgotten: client/Dodge.)
			p:SetAttribute("RollWay", if way and root then root.CFrame:VectorToWorldSpace(way) else nil)
			local ok, why = Dodge.request(p, seconds)
			if not ok then
				p:SetAttribute("RollWay", nil)
				return "no roll: " .. tostring(why) .. " · " .. report(p)
			end
			return "rolling · " .. report(p)
		elseif sub == "raw" then
			local _, h = bodyOf(p)
			if not h then
				return "no body"
			end
			local hp = math.clamp(tonumber(words[2]) or 10, 1, 1000)
			local before = h.Health
			h:TakeDamage(hp)
			return string.format(
				"TakeDamage(%d): health %.0f → %.0f (%s) · window %s",
				hp,
				before,
				h.Health,
				if h.Health < before then "it landed" else "nothing",
				if Dodge.active(p) then "open" else "closed"
			)
		elseif sub == "hold" then
			local u = math.clamp(tonumber(words[2]) or 0.5, 0, 1)
			local seconds = math.clamp(tonumber(words[3]) or 6, 0.5, 60)
			p:SetAttribute("RollHold", u)
			task.delay(seconds, function()
				if p.Parent and p:GetAttribute("RollHold") == u then
					p:SetAttribute("RollHold", nil)
				end
			end)
			return string.format("held at %.2f of the turn for %.1f s", u, seconds)
		end
		return "dodge state | roll [seconds] [forward|back|left|right] | numbers | raw [hp] | hold <0..1> [seconds]"
	end
end

function Dodge.init(_game: any)
	Players.PlayerRemoving:Connect(function(p)
		local w = open[p]
		if w then
			close(p, w)
		end
		open[p] = nil
		readyAt[p] = nil
		tallies[p] = nil
	end)
end

return Dodge
