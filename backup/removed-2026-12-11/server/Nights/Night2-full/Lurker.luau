-- ModuleScript → Server.Nights.Night2.Lurker
-- The teacher, down the mine (server/TeacherRig): his behaviour here, layered on the shared
-- Monster state machine through its profile hooks (see server/Monster and docs/NIGHTS.md):
--   • He drinks the light. Candles within reach gutter out (yours too), and lanterns die as he
--     passes; they relight later.
--   • He can't abide a beam. A flashlight in his face freezes him (`Frozen`): he roars, shields
--     his eyes and your battery drains fast. Hold it there ~2 s and he flees (`Flee`) to the far
--     side of the mine. Batteries are scarce.
--   • He goes still when watched from behind; stare too long and he comes to see what's looking.
--   • He hunts by sound, splashing most of all (Night 2's objectives emit "Splash" noise), and
--     once he's after you he follows your footsteps out of sight (chaseByEar): crouch, keep
--     still or hide to lose him. Loud jobs (boards, the cart, the ladder) bring him to look.
--   • Once enraged (the blast) he also prowls past the mine's hiding places (outsidePatrol).

local TeacherRig = require(script.Parent.Parent.Parent.TeacherRig)

-- Smaller than at the school: the mine's lowest drifts have ~8.5 studs of headroom.
local SCALE = 1.3

local Lurker = {}

local BEAM_RANGE = 50
local BEAM_COS = math.cos(math.rad(25))
local FLEE_AFTER = 2.1 -- seconds of beam before it bolts
local BURN_DRAIN = 4 -- extra battery %/s while your beam holds it
local SNUFF_RADIUS = 15
local LANTERN_RADIUS = 18
local WATCH_RANGE = 38
local WATCH_COS = math.cos(math.rad(16))
local WATCH_NOTICE = 2.6 -- stared at this long, it comes for you

type Context = {
	patrol: { Vector3 },
	outside: { Vector3 }, -- the fronts of the hiding places it can reach (Objectives.outside)
	lanterns: { any },
	look: { [Player]: { dir: Vector3, t: number } },
	snuff: (Player, string?) -> (),
	snuffLantern: (any) -> (),
	notify: (Player?, string, Color3?) -> (),
}

local Game
local ctx: Context

-- Per-spawn state.
local model: Model? = nil
local lastT = 0
local burnt = 0 -- accumulated beam time
local lastLit = 0
local lastBurner: Player? = nil
local resumeTarget: Player? = nil
local fleeStart = 0
local nextWhisper = 0
local watchedFor = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
pcall(function()
	rayParams.RespectCanCollide = true
end)
local LINES = TeacherRig.lines({
	Patrol = {
		"It's so dark down here.",
		"Your candle won't last.",
		"Nobody hears anything this deep.",
		"Deeper. Come deeper.",
		"I can smell the wick.",
	},
	Investigate = { "Was that water?", "Splashing. I heard splashing." },
	Lost = { "Your light will go out. They always do." },
	Kill = { "LIGHTS OUT." },
	Called = { "I HEARD THAT ALL THE WAY DOWN." },
	-- (Said by this module: close by and unseen, or with your beam in his eyes.)
	Whisper = {
		"So warm...",
		"Little light... give it to me...",
		"Shhh... shhh...",
		"Don't let it go out.",
		"Come down here.",
	},
	Burned = { "GET THAT LIGHT OUT OF MY EYES.", "TURN IT OFF.", "PUT IT DOWN." },
})

local function rootOf(p: Player): BasePart?
	return Game.Survivors.root(p)
end

-- Where his body and head are (what a beam or a stare has to land on).
local function bodyPoints(root: BasePart): (Vector3, Vector3)
	local head = model and model:FindFirstChild("Head")
	local headPos = if head and head:IsA("BasePart")
		then head.Position
		else root.Position + Vector3.new(0, 2.1 * SCALE, 0)
	return root.Position + Vector3.new(0, 0.5, 0), headPos
end

-- Where a player is looking: the camera look their client reports, else body yaw + pitch.
local function lookOf(p: Player): Vector3?
	local rep = ctx.look[p]
	if rep and os.clock() - rep.t < 0.8 then
		return rep.dir
	end
	local r = rootOf(p)
	if not r then
		return nil
	end
	local pitch = p:GetAttribute("LookPitch") or 0
	local f = r.CFrame.LookVector
	f = Vector3.new(f.X, 0, f.Z)
	if f.Magnitude < 1e-3 then
		return nil
	end
	f = f.Unit
	return f * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)
end

local function eyeOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("Head") :: BasePart?
end

-- Is p looking at a point within `cos` of their view, with nothing in between?
local function looksAt(p: Player, points: { Vector3 }, range: number, cos: number): boolean
	local h = eyeOf(p)
	local look = lookOf(p)
	if not h or not look or not model then
		return false
	end
	for _, tp in points do
		local off = tp - h.Position
		local d = off.Magnitude
		if d > 0.1 and d < range and look:Dot(off / d) > cos then
			rayParams.FilterDescendantsInstances = { p.Character :: Model, model :: Model }
			if not workspace:Raycast(h.Position, off, rayParams) then
				return true
			end
		end
	end
	return false
end

local function burners(root: BasePart): { Player }
	local body, head = bodyPoints(root)
	local list = {}
	for _, p in Game.Survivors.alivePlayers() do
		if
			p:GetAttribute("FlashlightOn")
			and not p:GetAttribute("Hidden")
			and Game.Items.equipped(p) == "Flashlight"
			and looksAt(p, { head, body }, BEAM_RANGE, BEAM_COS)
		then
			table.insert(list, p)
		end
	end
	return list
end

local function flee(api, t: number, from: Player?)
	local _, humanoid, root = api.parts()
	if not root or not humanoid then
		return
	end
	burnt = 0
	resumeTarget = nil
	local fromPos = (from and rootOf(from) and (rootOf(from) :: BasePart).Position) or root.Position
	local best, bestD = nil, -1
	for _, pt in ctx.patrol do
		local d = (pt - fromPos).Magnitude
		if d > bestD and (pt - root.Position).Magnitude < 260 then
			best, bestD = pt, d
		end
	end
	api.setState("Flee")
	fleeStart = t
	if best then
		api.setGoal(best, true)
	end
	humanoid.WalkSpeed = api.mode().MonsterChaseSpeed + 3
	if model then
		model:SetAttribute("Fled", t)
	end
	if from then
		ctx.notify(from, "He roars, shields his eyes and staggers off...", Color3.fromRGB(200, 220, 255))
	end
end

-- Profile hook: every 0.1 s while active. Returns true to skip the default AI.
local function tick(api, t: number): boolean
	local m, humanoid, root = api.parts()
	if not m or not humanoid or not root then
		return false
	end
	model = m
	local dt = math.clamp(t - lastT, 0, 0.5)
	lastT = t
	local st = api.state()

	-- The beam. Fleeing gives it a moment's immunity.
	local fleeing = st == "Flee" and t - fleeStart < 1.6
	local lit = if fleeing then {} else burners(root)
	if #lit > 0 then
		lastLit = t
		lastBurner = lit[1]
		burnt += dt
		for _, p in lit do
			p:SetAttribute("Battery", math.max(0, (p:GetAttribute("Battery") or 0) - BURN_DRAIN * dt))
		end
		if st ~= "Frozen" then
			resumeTarget = if st == "Chase" then api.target() else nil
			api.setState("Frozen")
			m:SetAttribute("Burned", t)
			api.say("Burned")
		end
		api.setGoal(nil)
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(root.Position)
		if burnt >= FLEE_AFTER then
			flee(api, t, lastBurner)
		end
		return true
	end
	if st == "Frozen" then
		humanoid.WalkSpeed = 0
		if t - lastLit > 0.45 then
			-- Out of the light: straight back at whoever it was after, or to the light's source.
			local back = resumeTarget
			resumeTarget = nil
			if back and Game.Survivors.isAlive(back) then
				api.startChase(back)
			elseif lastBurner and rootOf(lastBurner) then
				api.investigate((rootOf(lastBurner) :: BasePart).Position)
			else
				api.startPatrol()
			end
		end
		return true
	end
	burnt = math.max(0, burnt - dt * 0.25)
	if st == "Flee" then
		humanoid.WalkSpeed = api.mode().MonsterChaseSpeed + 3
		api.followPath()
		if api.arrived(7) or t - fleeStart > 9 then
			api.startPatrol()
		end
		return true
	end

	-- It drinks the light around it.
	local body = bodyPoints(root)
	for _, p in Game.Survivors.alivePlayers() do
		if p:GetAttribute("CandleLit") and Game.Items.equipped(p) == "Candle" then
			local r = rootOf(p)
			if
				r
				and (
					(r.Position - body).Magnitude < SNUFF_RADIUS
					or (r.Position - root.Position).Magnitude < SNUFF_RADIUS * 0.8
				)
			then
				ctx.snuff(p, "cold")
				m:SetAttribute("Fed", t)
			end
		end
	end
	for _, lan in ctx.lanterns do
		if lan.lit and lan.light and (lan.pos - body).Magnitude < LANTERN_RADIUS then
			ctx.snuffLantern(lan)
			m:SetAttribute("Fed", t)
		end
	end

	-- Anyone in reach is caught, whatever else is going on (the default AI does the kill).
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r and not p:GetAttribute("Hidden") and (r.Position - root.Position).Magnitude < 4.5 then
			return false
		end
	end

	-- Watched from behind while he lurks: he goes still.
	if st == "Patrol" or st == "Investigate" or st == "Search" then
		local bodyPt, headPt = bodyPoints(root)
		local watcher: Player? = nil
		for _, p in Game.Survivors.alivePlayers() do
			if
				not p:GetAttribute("Hidden")
				and not api.canSee(p)
				and looksAt(p, { headPt, bodyPt }, WATCH_RANGE, WATCH_COS)
			then
				watcher = p
				break
			end
		end
		if watcher then
			watchedFor += dt
			if m:GetAttribute("WatchedBy") ~= watcher.UserId then
				m:SetAttribute("WatchedBy", watcher.UserId)
			end
			if watchedFor > WATCH_NOTICE then
				watchedFor = 0
				m:SetAttribute("WatchedBy", 0)
				local wr = rootOf(watcher)
				if wr then
					api.investigate(wr.Position)
				end
				return false
			end
			humanoid.WalkSpeed = 0
			humanoid:MoveTo(root.Position)
			return true
		elseif watchedFor > 0 then
			watchedFor = math.max(0, watchedFor - dt * 2)
			if m:GetAttribute("WatchedBy") ~= 0 then
				m:SetAttribute("WatchedBy", 0)
			end
		end
	end

	-- A whisper now and then when someone is close enough to hear it.
	if t >= nextWhisper and (st == "Patrol" or st == "Investigate" or st == "Search") then
		for _, p in Game.Survivors.alivePlayers() do
			local r = rootOf(p)
			if r and (r.Position - root.Position).Magnitude < 45 then
				nextWhisper = t + 30 + math.random() * 35
				api.say("Whisper")
				break
			end
		end
	end
	return false
end

function Lurker.init(game_, context: Context)
	Game = game_
	ctx = context
end

-- (No `territory`, on purpose: the whole mine is his, his patrol covers every open drift, and a
-- box edge would cut across the tunnels where nobody could see it; the shared AI's clamp into the
-- box could also put a goal inside the rock. His breathers are the beam, the hides, and
-- Night2/Attention sending nothing while he's close. docs/NIGHTS.md, Night 2.)
function Lurker.profile(spawnAt: Vector3): any
	return {
		id = "Night2",
		build = TeacherRig.builder("Teacher", SCALE),
		spawn = spawnAt,
		patrol = ctx.patrol,
		outsidePatrol = ctx.outside,
		chaseByEar = true,
		grabEscape = true,
		-- After a run-in he gives the ones involved a breather, then the pressure builds again
		-- (Monster pacing, Config.Monster.Pacing), as on Night 1.
		pacing = true,
		lines = LINES,
		agent = { AgentRadius = 1.4, AgentHeight = 6, Costs = { Water = 2 } },
		attributes = TeacherRig.attributes({
			CaughtTitle = "SNUFFED OUT",
			CaughtText = "Nobody will ever find you down here.",
			Fed = 0,
			Burned = 0,
			Fled = 0,
			WatchedBy = 0,
		}),
		namelessKillText = "was dragged into the dark",
		-- A lit candle gives you away almost as badly as a flashlight; darkness hides you.
		sightRange = function(player: Player, r: number): number
			if player:GetAttribute("CandleLit") and Game.Items.equipped(player) == "Candle" then
				r *= 1.55
			end
			return r
		end,
		tick = tick,
		onHear = function(_, _, kind: string): boolean
			if model then
				local st = model:GetAttribute("State")
				if st == "Frozen" or st == "Flee" then
					return true
				end
			end
			return kind == "Locker" and math.random() < 0.5
		end,
		onKill = function(player: Player)
			ctx.snuff(player, "kill")
			if model then
				model:SetAttribute("Fed", os.clock())
			end
		end,
		onSpawn = function(m: Model)
			model = m
			TeacherRig.animate(m)
			lastT = os.clock()
			burnt = 0
			lastLit = 0
			lastBurner = nil
			resumeTarget = nil
			watchedFor = 0
			nextWhisper = os.clock() + 40
			local h = m:FindFirstChildOfClass("Humanoid")
			if h then
				-- No climbing the ladderway after you.
				h:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
			end
		end,
	}
end

-- Studio helper: how long the beam has been on him and how long he's been watched.
function Lurker.debugState(): { [string]: any }
	return { burnt = burnt, watchedFor = watchedFor }
end

return Lurker
