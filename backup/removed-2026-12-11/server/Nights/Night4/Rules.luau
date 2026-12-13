-- ModuleScript → Server.Nights.Night4.Rules
-- The camp rules, read out over the PA in a cheerful counselor's voice, one at a time, and
-- The killer keeps them:
--   LightsOut   a torch lit OUTDOORS gets you seen from much further, and if you keep it on he
--               comes to look
--   NoSwimming  in the water at all: he hears the splashing from across the lake
--   NoRunning   sprinting INSIDE a building is heard like a slammed door
--   Buddy       (2+ players) anyone left on their own too long gets Stalked
--   Curfew      (playing alone, instead of Buddy) outdoors too long and he comes looking
-- Between rules the PA chatters (schedules, the colour-war standings, a name it shouldn't
-- still be calling). The director's office has the PA rack: pull its plug and the rules stop
-- (Rules.shutOff) — and he is furious about it.
-- They're the camp's rules: only kept on his ground (Sunny.owns). Out past it (back out the
-- gate, over the creek, the island) nobody's checking, except for a swimmer within SWIM_REACH
-- of the shore under "no swimming": he comes down to the water's edge and watches.
--
-- GameState: N4Rule, N4RuleText, N4RuleEnds, N4PA. Client: ("Night4", "PA", text, rule),
-- ("Night4", "RuleBroken", rule) to the breaker.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Sunny = require(script.Parent.Sunny)

local Rules = {}

local Game
local gs = Net.gameState()
local mode: any = nil
local rooms: { { min: Vector3, max: Vector3, name: string } } = {}
local running = false
local paOn = true
local current = ""
local endsAt = 0
local nextAt = math.huge
local token = 0
local strikes: { [Player]: { [string]: number } } = {}
local cooldown: { [Player]: { [string]: number } } = {}
local lastRule = ""
local inWaterFn: ((Player) -> boolean)? = nil
local SWIM_REACH = 320 -- a swimmer this far out from his ground under "no swimming": he comes to the shore

local TEXT = {
	LightsOut = {
		hud = "LIGHTS OUT · no torches outdoors",
		pa = {
			"Lights out, campers. Lights out means lights out.",
			"Lights out. Flashlights off outside. He's watching.",
		},
	},
	NoSwimming = {
		hud = "NO SWIMMING · stay out of the water",
		pa = {
			"The waterfront is closed. No swimming after dark.",
			"No swimming after dark, campers. Remember what happened.",
		},
	},
	NoRunning = {
		hud = "NO RUNNING · walk indoors",
		pa = {
			"No running in the lodge. Walk, campers. Walk.",
			"Indoor voices, indoor feet. No running inside.",
		},
	},
	Buddy = {
		hud = "BUDDY SYSTEM · stay together",
		pa = {
			"Buddy check! Nobody goes anywhere alone.",
			"Buddy system, campers. He checks on the ones who wander.",
		},
	},
	Curfew = {
		hud = "CURFEW · stay indoors",
		pa = {
			"Curfew, campers. Everybody inside. I'll be doing bed check.",
			"Past curfew. Campers outside their cabins will be found.",
		},
	},
}

local CHATTER = {
	"Colour war standings are posted in the lodge. Go, Gold Suns.",
	"Breakfast is at seven. Don't be late, campers.",
	"Eli Hartley, please report to the waterfront. Eli Hartley.",
	"Lifeguard on duty. Lifeguard on duty.",
	"Counselors, please collect your campers for bed check.",
	"Arts and crafts is cancelled. Arts and crafts is cancelled.",
	"Welcome back, counselors. Your cabins are just as you left them.",
	"Remember, campers: he always knows.",
}

local END = { "Thank you, campers.", "That's all, campers. Sweet dreams.", "Good. Very good, campers." }

local function pick(list: { string }): string
	return list[math.random(1, #list)]
end

local function announce(text: string, rule: string?)
	Net.Event:FireAllClients("Night4", "PA", text, rule)
end
Rules.announce = announce

local function indoors(pos: Vector3): boolean
	for _, b in rooms do
		if
			pos.X > b.min.X
			and pos.X < b.max.X
			and pos.Y > b.min.Y - 1
			and pos.Y < b.max.Y + 1
			and pos.Z > b.min.Z
			and pos.Z < b.max.Z
		then
			return true
		end
	end
	return false
end
Rules.indoors = indoors

local function setRule(rule: string)
	current = rule
	if rule == "" then
		gs:SetAttribute("N4Rule", "")
		gs:SetAttribute("N4RuleText", "")
		gs:SetAttribute("N4RuleEnds", 0)
		return
	end
	endsAt = os.clock() + (mode.RuleTime or 75)
	gs:SetAttribute("N4Rule", rule)
	gs:SetAttribute("N4RuleText", TEXT[rule].hud)
	gs:SetAttribute("N4RuleEnds", workspace:GetServerTimeNow() + (mode.RuleTime or 75))
	announce(pick(TEXT[rule].pa), rule)
end

local function pool(): { string }
	local list = { "LightsOut", "NoSwimming", "NoRunning" }
	if #Game.Nights.participants() >= 2 then
		table.insert(list, "Buddy")
	else
		table.insert(list, "Curfew")
	end
	return list
end

local function nextRule(): string
	local list = pool()
	local choice = lastRule
	for _ = 1, 6 do
		choice = list[math.random(1, #list)]
		if choice ~= lastRule then
			break
		end
	end
	lastRule = choice
	return choice
end

local function broke(p: Player, rule: string, pos: Vector3)
	cooldown[p] = cooldown[p] or {}
	local t = os.clock()
	if (cooldown[p][rule] or 0) > t then
		return
	end
	cooldown[p][rule] = t + 20
	Net.Event:FireClient(p, "Night4", "RuleBroken", rule)
	if rule == "Buddy" or rule == "Curfew" then
		if not Sunny.stalk(p) then
			Sunny.drawTo(pos)
		end
	elseif rule == "NoRunning" then
		Game.Noise.emit(pos, 140, "Rule", p)
		Sunny.drawTo(pos)
	elseif rule == "NoSwimming" then
		Game.Noise.emit(pos, mode.SwimHeard or 700, "Rule", p)
		Sunny.drawTo(pos, SWIM_REACH)
	else
		Game.Noise.emit(pos, 120, "Rule", p)
		Sunny.drawTo(pos)
	end
end

local function strike(p: Player, rule: string, dt: number): number
	strikes[p] = strikes[p] or {}
	local s = (strikes[p][rule] or 0) + dt
	strikes[p][rule] = s
	return s
end

local function clearStrike(p: Player, rule: string)
	if strikes[p] then
		strikes[p][rule] = 0
	end
end

local function check(dt: number)
	if current == "" then
		return
	end
	local alive = Game.Survivors.alivePlayers()
	for _, p in alive do
		local r = Game.Survivors.root(p)
		if not r or p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") then
			continue
		end
		local pos = r.Position
		-- (Off his ground the camp's rules don't reach: only the lake, under "no swimming".)
		local reach = if current == "NoSwimming" then SWIM_REACH else 0
		if not Sunny.owns(pos, reach) then
			clearStrike(p, current)
			continue
		end
		local inside = indoors(pos)
		if current == "LightsOut" then
			if p:GetAttribute("FlashlightOn") and not inside then
				if strike(p, current, dt) > 4 then
					clearStrike(p, current)
					broke(p, current, pos)
				end
			else
				clearStrike(p, current)
			end
		elseif current == "NoSwimming" then
			if inWaterFn and inWaterFn(p) then
				if strike(p, current, dt) > 0.6 then
					clearStrike(p, current)
					broke(p, current, pos)
				end
			end
		elseif current == "NoRunning" then
			if inside and p:GetAttribute("Sprinting") then
				if strike(p, current, dt) > 0.8 then
					clearStrike(p, current)
					broke(p, current, pos)
				end
			else
				clearStrike(p, current)
			end
		elseif current == "Buddy" then
			local near = false
			for _, q in alive do
				local qr = q ~= p and Game.Survivors.root(q)
				if qr and (qr.Position - pos).Magnitude < (mode.BuddyRadius or 45) then
					near = true
					break
				end
			end
			if not near then
				if strike(p, current, dt) > (mode.BuddyTime or 14) then
					clearStrike(p, current)
					broke(p, current, pos)
				end
			else
				clearStrike(p, current)
			end
		elseif current == "Curfew" then
			if not inside then
				if strike(p, current, dt) > (mode.BuddyTime or 14) * 1.6 then
					clearStrike(p, current)
					broke(p, current, pos)
				end
			else
				clearStrike(p, current)
			end
		end
	end
end

-- He sees further while a rule is being broken in plain view.
local function sight(p: Player, r: number): number
	-- Headlights carry (FreeCar flags riders of a lit car); Shared.Vehicles' own ×2 is tuned for
	-- open roads, so take a gentler share of it in the woods.
	if p:GetAttribute("CarLights") then
		r *= 1.4
	end
	if current == "LightsOut" and p:GetAttribute("FlashlightOn") then
		local root = Game.Survivors.root(p)
		if root and not indoors(root.Position) then
			return r * 1.7
		end
	elseif current == "NoSwimming" and inWaterFn and inWaterFn(p) then
		return r * 1.5
	end
	return r
end

local function loop(my: number)
	local last = os.clock()
	while running and token == my do
		task.wait(0.4)
		if not running or token ~= my then
			break
		end
		local t = os.clock()
		local dt = math.min(t - last, 1)
		last = t
		if not paOn then
			continue
		end
		if current ~= "" then
			check(dt)
			if t > endsAt then
				announce(pick(END))
				setRule("")
				local g = mode.RuleGap or { 55, 85 }
				nextAt = t + math.random(g[1], g[2])
				-- And something to fill the quiet, halfway through the gap.
				task.delay((nextAt - t) * 0.5, function()
					if running and token == my and paOn and current == "" then
						announce(pick(CHATTER))
					end
				end)
			end
		elseif t > nextAt then
			setRule(nextRule())
		end
	end
end

-- Part 2 begins: the PA starts keeping rules.
function Rules.start()
	if running then
		return
	end
	running = true
	paOn = true
	gs:SetAttribute("N4PA", true)
	token += 1
	nextAt = os.clock() + (mode.RuleFirstDelay or 25)
	task.spawn(loop, token)
end

function Rules.stop()
	running = false
	token += 1
	setRule("")
	table.clear(strikes)
	table.clear(cooldown)
end

function Rules.reset(difficulty)
	mode = difficulty
	Rules.stop()
	paOn = true
	lastRule = ""
	gs:SetAttribute("N4PA", true)
end

-- The plug's been pulled: no more rules (and no more voice over the camp).
function Rules.shutOff()
	paOn = false
	setRule("")
	gs:SetAttribute("N4PA", false)
end

function Rules.isOn(): boolean
	return paOn
end

function Rules.current(): string
	return current
end

-- Debug: force a rule now ("" clears).
function Rules.force(rule: string)
	if rule == "" or TEXT[rule] then
		setRule(rule)
		if rule == "" then
			nextAt = os.clock() + 30
		end
	end
end

function Rules.init(game_, out, inWater: (Player) -> boolean)
	Game = game_
	rooms = out.Indoors or {}
	inWaterFn = inWater
	Sunny.setSightHook(sight)
end

return Rules
