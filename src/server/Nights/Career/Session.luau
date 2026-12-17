-- ModuleScript → Server.Nights.Career.Session
-- A career session (docs/CAREER.md, part A): base → a job → back at 7 AM → base, for as long as
-- the crew likes. GameState attributes (the client's clock, job picker and fades read them):
--   CareerPhase    "Base" (the yard, the truck parked), "Heist" (out on a job, the clock running)
--                  or "Return" (the fade home at 7 AM)
--   CareerClock    game minutes since midnight (a job runs 11 PM → 7 AM over
--                  Config.Career.HeistMinutes real minutes)
--   CareerDawnAt   server time the truck leaves (0 at base)
--   CareerHeist    the job's id ("Rural") while one runs
--   CareerDeparts  server time the truck pulls out after someone picked a job, or, on a job, heads
--                  home early from the board or the menu (END_EARLY) (0 = not leaving)
--   CareerEndMenu  true while a job or a town brawl can be ended from the menu (END_MENU: client
--                  Session's MENU chip and its key are there only while this is)
--   CareerNights   jobs done this session
-- Client events: "CareerFade" (a black fade with a line or two), "CareerJobs" (open the job
-- picker), "CareerEndAsk" (on a job: the board's "end the night?", END_EARLY), "CareerShop" (open
-- the shop computer: player attribute AtComputer while you're on it).
--
-- Out and back. Picking a job (anyone, from the board in the truck) gives everyone a few seconds,
-- then the screens go black with the truck's engine: the truck parks at the job's TruckSpot, a car
-- waits at its CarSpot (Server.Vehicles.FreeCar), the houses fill with loot and people, and the
-- crew stands at Arrive. At 7 AM (or once nobody's left out there) it's black again: whatever is in
-- the truck comes back and is unloaded behind it at base (loot models, Loot.spawnAt), everyone is
-- back on their feet in the truck with their lives back, and everything out there is cleared.
-- Selling: carry things into the crate and pull the lever. The sum is split evenly between
-- everyone in the session (the one who pulled gets the odd coins).
-- A different town every heist (docs/CAREER.md, phase 2d): on the way home, once everyone's back
-- in the truck at base and the haul's off it, the town is torn down and built again with a new
-- seed (init.luau's rebuildTown, through ctx) while the screens stay black, so the job board
-- reopens on the next one.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Haul = require(ReplicatedStorage.Shared.CareerHaul) -- (2026-12-16: the bag comes home on you)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Session = {}

local GROUP = "Career"
local START = Config.Career.StartClock
local LENGTH = ((Config.Career.EndClock - START) % 1440) -- game minutes in a job (480)
local DAWN_NOTICE = ((Config.Career.DawnNotice - START) % 1440) -- minutes into it (465)
local WARM = Color3.fromRGB(255, 214, 160)
local PALE = Color3.fromRGB(220, 214, 200)
local FADE_IN = 0.8 -- (client: black in this long, then `hold`, then out over FADE_OUT)
-- END_EARLY (2026-12-16, the owner: "also add a way to reset the night", "also you can end the
-- night early if you want by going to the truck and leaving on the bulletin board"; a friend out
-- of hearts on a first night could do nothing until 7 AM). true: on a job the board in the truck
-- reads "End the night" (E held END_HOLD seconds). Whoever is on their feet at it is asked once
-- (client Session's panel: HEAD HOME / NOT YET), and HEAD HOME gives the whole crew the notice
-- that picking a job gives (Config.Career.DepartDelay seconds, GameState CareerDeparts, "Heading
-- home in 6" where the clock is, who did it in the feed). During it the board reads "Call it
-- off" and anyone on their feet at it stops it. Nobody does: the truck goes home by the way it
-- goes at 7 AM (returnToBase, nothing of its own): the load and the bags of whoever is up come
-- home, whoever is out of hearts loses their bag (Shared.Economy's OUT_AT_SEVEN_LOSES_BAG),
-- everyone is back on their feet in the truck at base camp with their hearts back, the town is
-- built again and the board picks the next job. Anyone in the crew may, not only the host: the
-- host may be the one lying out there. Not in a town brawl (its board stays off: the match ends
-- at its count or at 7 AM). With the whole crew out nobody can reach the board: the truck's own
-- wait (Session.allOut, Career/Revive.hold) is as it was, and takes over a notice that's running.
-- `false`: the board on a job is exactly as it was: its prompt off from the moment a job is
-- picked till the truck is home, nothing asked, nothing to call off.
local END_EARLY = true
-- END_MENU (2026-12-16, the owner: "also so players dont have to go to the truck to end the night,
-- make it so there's some way or thing they can click to see the options, so they can end the
-- night from some menu pop up"). true: while a job runs GameState CareerEndMenu is true, and
-- client Session shows its MENU chip (a click, a tap, its key or a pad's Select opens a small
-- pop-up: END THE NIGHT / KEEP PLAYING). The menu only asks ("Drive" { career = "EndNight", menu
-- = true }); what happens is END_EARLY's, by the same lines: the same question first (what comes
-- home and what's lost), the same notice to the whole crew, the same truck home. From the menu
-- it needs no walk to the board, and during the notice anyone in the crew stops it from the menu
-- ("Drive" { career = "EndNightOff" }) as E at the board does. So one of several can't take the
-- rest home on a misclick: two presses to ask, then the notice everybody sees and anybody stops;
-- and whoever's notice somebody else called off waits END_AGAIN seconds before asking again.
-- Whoever may not is told why (down or out of hearts: somebody on their feet has to call it; a
-- notice already running; asked again too soon). In a town brawl too (the board itself stays off
-- there): it ends the brawl, the truck home with the score as it stands.
-- `false`: CareerEndMenu is never set, so there is no chip and no key, and a request from the
-- menu is refused: the truck's board only. (With END_EARLY false there is neither.)
local END_MENU = true
local END_AGAIN = 20 -- seconds before someone whose notice another called off may ask again
local END_HOLD = 0.6 -- seconds E is held on "End the night" (picking a job: Base's 0.25)
local END_REACH = 16 -- studs from the board the request is taken from (the client shuts its panel there)

local gs = Net.gameState()
local Game: any = nil
local ctx: any = nil -- (init.luau: root, out, profile)
local mods: { [string]: any } = {}
local order: { string } = {} -- (the parts, in init.luau's PARTS order)
local Base: any = nil
local B: any = nil -- Base.build's output
local FreeCar: any = nil

local logOffAll: () -> () -- (below: everyone off the truck's computer, before the truck moves)
local S = {
	phase = "Base",
	token = 0,
	departing = false,
	heist = nil :: string?,
	t0 = 0, -- os.clock() at 11 PM
	dawnNoted = false,
	car = nil :: any,
	folder = nil :: Folder?,
	baseLoot = {} :: { Model },
	nights = 0,
	diff = nil :: { [string]: any }?,
	selling = false,
	brawl = false, -- (this job is the town brawl, Shared's PVP: server Career/Brawl has the fight)
	leaving = false, -- (END_EARLY: the notice before the truck heads home early is running)
	leaveSerial = 0, -- (which notice: one called off and asked again is another)
	leaveBy = nil :: Player?, -- (who asked for it)
}
-- (END_MENU: os.clock before which each may not ask again: their notice was called off by another.)
local askAgain: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
-- (END_EARLY: the board's prompt as Base made it, "Pick a job", put back at base camp.)
local BOARD = { action = "Pick a job", hold = 0.25 }

-- Helpers --------------------------------------------------------------------------------------------

-- `mods[name][fn](...)`, if teammates' module has it (pcall'd: a broken part never stops the session).
local function call(name: string, fn: string, ...): any
	local m = mods[name]
	local f = m and m[fn]
	if typeof(f) ~= "function" then
		return nil
	end
	local ok, res = pcall(f, ...)
	if not ok then
		warn(string.format("[Career] %s.%s failed: %s", name, fn, tostring(res)))
		return nil
	end
	return res
end

local function has(name: string, fn: string): boolean
	local m = mods[name]
	return m ~= nil and typeof(m[fn]) == "function"
end

-- The phase-1 names some parts still use for a heist's start and its end (docs/CAREER.md).
local LEGACY_START = { Loot = "spawnHeist", Residents = "spawn" }
local LEGACY_CLEAR = { Loot = "clearHeist" }

-- Each part's `fns` that it has, in PARTS order: one call per distinct function (a part whose
-- `start` is its `spawn` gets it once).
local function eachPart(fns: (name: string) -> { string }, ...)
	for _, name in order do
		local m = mods[name]
		if not m then
			continue
		end
		local done = {}
		for _, fn in fns(name) do
			local f = m[fn]
			if typeof(f) == "function" and not done[f] then
				done[f] = true
				call(name, fn, ...)
			end
		end
	end
end

-- A heist's start: every part's start(out) (after Loot.spawnHeist / Residents.spawn).
local function startParts(out: any)
	-- (A town brawl starts all but Shared.Brawl.Skip: nobody home, nothing to take, nobody coming.)
	local skip = if S.brawl and Shared.Brawl then Shared.Brawl.Skip else nil
	eachPart(function(name)
		if skip and skip[name] then
			return {}
		end
		local legacy = LEGACY_START[name]
		return if legacy then { legacy, "start" } else { "start" }
	end, out)
end

-- 7 AM (and a session's end): every part's clear() and stop() (after Loot.clearHeist). The
-- session's end leaves `stop` to init.luau's own round of Night.stop.
local function clearParts(withStop: boolean)
	eachPart(function(name)
		local list = {}
		if LEGACY_CLEAR[name] then
			table.insert(list, LEGACY_CLEAR[name])
		end
		table.insert(list, "clear")
		if withStop then
			table.insert(list, "stop")
		end
		return list
	end)
end

local function setPhase(p: string?)
	S.phase = p or "Base"
	gs:SetAttribute("CareerPhase", p)
end

local function participants(): { Player }
	return Game.Nights.participants()
end

-- (END_EARLY) What the board's prompt reads and how long E is held on it. Whether it's there at
-- all stays Base.setJobsOpen's.
local function boardReads(action: string, hold: number)
	local p = B and B.jobPrompt
	if p then
		p.ActionText = action
		p.HoldDuration = hold
	end
end

local function notify(player: Player?, text: string, color: Color3?)
	Game.Nights.notify(player, text, color or PALE)
end

local function heistInfo(id: string?): { [string]: any }?
	for _, h in Shared.Heists do
		if h.id == id then
			return h
		end
	end
	return nil
end

-- (`subFor`: a player's own line under the title in place of `sub`: returnToBase's, for somebody
-- whose bag stays out there.)
local function fade(hold: number, title: string?, sub: string?, sound: string?, subFor: { [Player]: string }?)
	for _, p in participants() do
		local mine = (subFor and subFor[p]) or sub
		Net.Event:FireClient(p, "CareerFade", { t = FADE_IN, hold = hold, title = title, sub = mine, sound = sound })
	end
end

local function sfx(name: string, at: any, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

-- The truck's back rolling up: two seconds of a boxcar door (the roll, then the clunk as it
-- stops), faded off at the end (client Audio's FadeAfter).
local DOOR_SFX = {
	Volume = 0.55,
	PlaybackRegionsEnabled = true,
	PlaybackRegion = NumberRange.new(1.7, 3.8),
	FadeAfter = 2.1,
}

local function clockText(minutes: number): string
	local m = math.floor(minutes) % 1440
	local h = m // 60
	local ampm = if h < 12 then "AM" else "PM"
	local h12 = h % 12
	if h12 == 0 then
		h12 = 12
	end
	return string.format("%d:%02d %s", h12, m % 60, ampm)
end

local function setClock(minutes: number)
	gs:SetAttribute("CareerClock", math.floor(minutes) % 1440)
end

local function rate(): number
	return LENGTH / (math.max(1, Config.Career.HeistMinutes) * 60) -- game minutes a real second
end

local function freezeAll(on: boolean)
	for _, p in participants() do
		if Game.Survivors.isAlive(p) then
			Game.Survivors.freeze(p, on)
		end
	end
end

local function clearBaseLoot()
	for _, m in S.baseLoot do
		if m.Parent then
			m:Destroy()
		end
	end
	table.clear(S.baseLoot)
end

local function baseLootLeft(): number
	local n = 0
	for i = #S.baseLoot, 1, -1 do
		local m = S.baseLoot[i]
		if m.Parent then
			n += 1
		else
			table.remove(S.baseLoot, i)
		end
	end
	return n
end

local function baseGoal()
	-- (Shared.CareerHaul, 2026-12-16: what's in the crew's bags at base camp is to sell too)
	if baseLootLeft() > 0 or (tonumber(call("Storage", "toSell")) or 0) > 0 then
		Game.Nights.setMarkers({ B.crateModel })
		Game.Nights.setGoal(
			"Sell the haul: into the crate, then the lever",
			"Everything into the crate, then pull the lever."
		)
	else
		Game.Nights.setMarkers(nil)
		Game.Nights.setGoal("Pick a job on the board in the truck", "The board up front. Pick a job.")
	end
end

-- The heist's car (Cars/FamilyCar from the Creator Store), parked at the job's CarSpot.
local function spawnCar(at: CFrame)
	if not FreeCar then
		return
	end
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local cars = lib and lib:FindFirstChild("Cars")
	local tpl = cars and cars:FindFirstChild("FamilyCar")
	if not tpl or not tpl:IsA("Model") then
		warn("[Career] no CreatorStore.Cars.FamilyCar: no car on this job")
		return
	end
	local ok, car = pcall(FreeCar.spawn, tpl, at, {
		group = GROUP,
		parent = S.folder,
		offroadMult = 0.6,
		engineOn = true,
		respawnPoints = { at },
		noiseScale = 1,
	})
	if not ok or not car then
		warn("[Career] FreeCar.spawn failed:", car)
		return
	end
	S.car = car
	local m = car.Model
	m.Name = "CareerCar"
	CollectionService:AddTag(m, "CareerCar")
	call("Storage", "attachCar", m)
	if Base and Base.bareUnder then
		pcall(Base.bareUnder, m, 4) -- (no grass up through it where it's parked)
	end
end

local function dropCar()
	if not FreeCar then
		return
	end
	for _, p in participants() do
		local c = FreeCar.carOf(p)
		if c then
			pcall(c.unboard, p)
		end
	end
	pcall(FreeCar.stopAll, GROUP)
	S.car = nil
end

-- The town torn down and built again (a new seed) behind the return fade: the black is sent again
-- (the same lines, the engine) before it would lift, until the build's done. `fadeUntil` is when
-- the screens clear (os.clock); returns the new one.
local function rebuildBehind(
	tok: number,
	fadeUntil: number,
	title: string,
	sub: string,
	subFor: { [Player]: string }? -- (as fade's)
): number
	if not ctx.rebuildTown then
		return fadeUntil
	end
	local building = true
	task.spawn(function()
		while building and S.token == tok do
			if fadeUntil - os.clock() < 1.4 then
				for _, p in participants() do
					Net.Event:FireClient(p, "CareerFade", {
						t = 0.1,
						hold = 4,
						title = title,
						sub = (subFor and subFor[p]) or sub,
						sound = "CareerTruckIdle",
					})
				end
				fadeUntil = os.clock() + 4.1
			end
			task.wait(0.2)
		end
	end)
	local ok, res, why = pcall(ctx.rebuildTown)
	building = false
	if not ok then
		warn("[Career] the town's rebuild failed:", res)
	elseif not res then
		warn("[Career] no new town tonight:", why)
	end
	return fadeUntil
end

local function respawnMonster()
	-- Back to standing still somewhere out there (Inactive) until the next job.
	local ok, profile = pcall(ctx.profile)
	local p = if ok and typeof(profile) == "table" then profile else nil
	local ok2, err = pcall(Game.Monster.spawn, Game.Round.difficulty(), p)
	if not ok2 then
		warn("[Career] monster respawn failed:", err)
	end
end

-- A job ---------------------------------------------------------------------------------------------

local returnToBase: (why: string) -> ()

local function clockLoop(tok: number)
	while S.token == tok and S.phase == "Heist" do
		local e = (os.clock() - S.t0) * rate()
		setClock(START + math.min(e, LENGTH))
		if e >= DAWN_NOTICE and not S.dawnNoted then
			S.dawnNoted = true
			for _, p in if S.brawl then {} else participants() do -- (a brawl has nothing to load)
				notify(p, "Quarter to seven. Get what you can into the truck.", WARM)
			end
		end
		if e >= LENGTH then
			returnToBase("dawn")
			return
		end
		task.wait(0.5)
	end
end

local function startHeist(id: string)
	local out = ctx.out
	local info = heistInfo(id)
	if not info or not out or typeof(out.TruckSpot) ~= "CFrame" then
		S.departing = false
		gs:SetAttribute("CareerDeparts", 0)
		Base.setJobsOpen(true)
		notify(nil, "That job's off tonight. (The town isn't built.)", WARM)
		return
	end
	S.token += 1
	local tok = S.token
	local hold = 3.4
	-- (The town brawl: the same trip, and GameState's CareerBrawl from here to the fade home.)
	S.brawl = Shared.Brawl ~= nil and mods.Brawl ~= nil and info.brawl == true
	gs:SetAttribute("CareerBrawl", if S.brawl then true else nil)
	-- (A day brawl, Shared's BRAWL_DAY: the job's clock runs as ever and is shown twelve hours on.)
	local shown = if S.brawl and call("Brawl", "day") == true then START + Shared.Brawl.DayShift else START
	fade(hold, string.upper(info.name), clockText(shown), "CareerTruckIdle")
	sfx("CareerTruckStart", B.truck.PrimaryPart, { Volume = 0.8 })
	Base.setDoor(false, true)
	task.wait(FADE_IN + 0.1)
	if S.token ~= tok then
		return
	end
	local t0 = os.clock()
	freezeAll(true)
	logOffAll() -- (off the computer before the truck goes anywhere)
	-- Out there: the truck, the car, the houses' loot and people, the creatures.
	local folder = Instance.new("Folder")
	folder.Name = "Heist"
	folder.Parent = ctx.root
	S.folder = folder
	Base.moveTruck(out.TruckSpot)
	Base.setDoor(false, false)
	Base.setLamp(true)
	if typeof(out.CarSpot) == "CFrame" and not S.brawl then -- (a brawl: the car stays at base)
		spawnCar(out.CarSpot)
	end
	call("Neighborhood", "resetDoors") -- (every house shut again, locks and all, each heist)
	startParts(out) -- (loot, people, security, cops, creatures: PARTS order)
	-- The crew, at the truck.
	local arrive = if typeof(out.Arrive) == "table" and #out.Arrive > 0 then out.Arrive else Base.truckSpawns()
	if S.brawl then
		arrive = call("Brawl", "arrive", participants()) or arrive -- (apart, out in the town)
	end
	-- (2026-12-16, the owner: "the 3 hearts in easy mode is per rural town, not the entire game".
	-- Every job starts with the mode's hearts again, whatever went at camp since the truck came
	-- home with them; the brawl has its own rule, Career/Brawl.)
	local hearts = (S.diff and S.diff.Lives) or 1
	for i, p in participants() do
		if Game.Survivors.isAlive(p) then
			Game.Survivors.unhide(p, true)
			local c = p.Character
			if c then
				c:PivotTo(arrive[(i - 1) % #arrive + 1])
			end
			p:SetAttribute("Battery", Config.BatteryMax)
			if not S.brawl then
				local lives = mods.Upgrades.lives(p, hearts)
				p:SetAttribute("Lives", lives)
				p:SetAttribute("LivesMax", lives)
			end
		end
	end
	S.heist = id
	S.departing = false
	S.dawnNoted = false
	S.t0 = os.clock()
	gs:SetAttribute("CareerHeist", id)
	gs:SetAttribute("CareerDeparts", 0)
	gs:SetAttribute("CareerDawnAt", workspace:GetServerTimeNow() + LENGTH / rate())
	setClock(START)
	setPhase("Heist")
	task.spawn(clockLoop, tok)
	-- The teacher wakes a while in.
	local delay = (S.diff and S.diff.MonsterActivateDelay) or 60
	task.delay(delay, function()
		if S.token == tok and S.phase == "Heist" and not S.brawl then
			Game.Monster.activate()
		end
	end)
	task.wait(math.max(0, hold - (os.clock() - t0)))
	if S.token ~= tok then
		return
	end
	freezeAll(false)
	Base.setDoor(true, true)
	gs:SetAttribute("CareerEndMenu", if END_EARLY and END_MENU then true else nil)
	if S.brawl then
		Game.Nights.setMarkers(nil)
		-- (The count as the host left it, and the hour it ends at as the clock shows it: a day brawl's is PM.)
		local count = tonumber(gs:GetAttribute("BrawlTarget")) or Shared.Brawl.Kills
		local ends = if gs:GetAttribute("BrawlDay") == true then "7 PM" else "7 AM"
		-- (A tester on their own: the targets' line, Career/Brawl's practice.)
		Game.Nights.setGoal(call("Brawl", "goalLine") or string.format("Town brawl: first to %d, or %s", count, ends))
		return
	end
	if END_EARLY then
		-- (the board, shut since the job was picked, is back as the way home early)
		boardReads("End the night", END_HOLD)
		Base.setJobsOpen(true)
	end
	Game.Nights.setMarkers({ B.truck.PrimaryPart })
	Game.Nights.setGoal("Load the truck before 7 AM", "The truck leaves at seven. Whatever's in it comes with us.")
end

-- Everything the truck brought home, heaped behind it (or, without the loot code, sold off it).
local function unload(items: { any })
	if #items == 0 then
		return
	end
	if not has("Loot", "spawnAt") then
		local total = 0
		for _, it in items do
			total += tonumber(typeof(it) == "table" and it.value) or 0
		end
		Session.payOut(nil, total, #items)
		return
	end
	local spots = Base.heapSpots(#items)
	-- (Shared.CareerHaul's TRUNK_COMES_HOME, 2026-12-16: what came home loose is stood on the pad
	-- behind the ramp, Storage.heapHome; `spots` are for what that had no room for.)
	local stood = if Haul.TRUNK_COMES_HOME then call("Storage", "heapHome", items) else nil
	for i, it in items do
		if typeof(it) == "table" and it.gear ~= nil then
			continue -- (gear is never loot to sell: Storage.settleGear handed it back)
		end
		if typeof(it) == "table" and typeof(it.rode) == "Instance" then
			-- (2026-12-15, Shared.CareerTruck's RIDES_HOME: it came home lying in the truck, the
			-- object it was. Career/TruckLoad. Kept as the haul's, not laid out again.)
			if it.rode.Parent and not table.find(S.baseLoot, it.rode) then
				table.insert(S.baseLoot, it.rode)
			end
			continue
		end
		local m = (typeof(stood) == "table" and stood[it]) or call("Loot", "spawnAt", it, spots[i])
		if typeof(m) ~= "Instance" and typeof(it) == "table" and it.id then
			m = call("Loot", "spawnAt", it.id, spots[i]) -- (in case it wants the id)
		end
		if typeof(m) == "Instance" and m:IsA("Model") then
			table.insert(S.baseLoot, m)
		end
	end
end

-- How much didn't make it into the truck (bags, the car), for the line at base.
local function leftBehind(): number
	local n = 0
	local HttpService = game:GetService("HttpService")
	for _, p in participants() do
		local raw = p:GetAttribute("Bag")
		if typeof(raw) == "string" and raw ~= "" then
			local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
			if ok and typeof(list) == "table" then
				n += #list
			end
		end
	end
	if S.car and S.car.Model then
		n += tonumber(S.car.Model:GetAttribute("StoredCount")) or 0
	end
	return n
end

returnToBase = function(why: string)
	if S.phase ~= "Heist" then
		return
	end
	S.token += 1
	local tok = S.token
	if END_EARLY then
		-- (the board's off for the trip, as it always was on a job; whatever notice was running
		-- is over: this is the truck leaving, at seven, with nobody left, or early)
		S.leaving = false
		S.leaveBy = nil
		S.leaveSerial += 1
		gs:SetAttribute("CareerDeparts", 0)
		gs:SetAttribute("CareerEndMenu", nil)
		Base.setJobsOpen(false)
		boardReads(BOARD.action, BOARD.hold)
	end
	setPhase("Return")
	gs:SetAttribute("CareerDawnAt", 0)
	local hold = 3.2
	local title, sub = "7:00 AM", "The truck pulls out."
	if why == "early" then
		-- (END_EARLY: the hour it is, as the dawn's card gives seven)
		title, sub = clockText(gs:GetAttribute("CareerClock") or START), "The crew calls it a night."
	elseif why ~= "dawn" then
		title, sub = "THE TRUCK PULLS OUT", "Nobody's left out there."
	end
	local brawl = S.brawl
	if brawl then
		-- (The town brawl: who won it and by how much, before its part forgets the score.)
		local line = call("Brawl", "verdict", why)
		title, sub = "TOWN BRAWL", if typeof(line) == "string" then line else ""
	end
	-- (Shared.Economy's OUT_AT_SEVEN_LOSES_BAG, 2026-12-15: whoever is out as the truck leaves,
	-- down with no heart left and not revived, loses what's in their bag. Settled here, before the
	-- black: nobody who's out can stand up or pick anything up from now on. `outBag`: what each of
	-- them had; `subFor`: their own line on the black screen.)
	local outBag: { [Player]: { n: number, worth: number } } = {}
	local subFor: { [Player]: string } = {}
	local E = Config.Economy
	if E.BAG_RIDES_HOME and E.OUT_AT_SEVEN_LOSES_BAG and not brawl and has("Storage", "bagOf") then
		for _, p in participants() do
			if Game.Round.isOut(p) then
				local bag = call("Storage", "bagOf", p)
				local n, worth = 0, 0
				for _, e in if typeof(bag) == "table" then bag else {} do
					n += 1
					worth += tonumber(typeof(e) == "table" and e.value) or 0
				end
				outBag[p] = { n = n, worth = worth }
				if n > 0 then
					subFor[p] = sub .. " You're out of hearts: your bag stays out there."
				end
			end
		end
	end
	fade(hold, title, sub, "CareerTruckIdle", subFor)
	local fadeUntil = os.clock() + FADE_IN + hold
	task.wait(FADE_IN + 0.1)
	if S.token ~= tok then
		return
	end
	freezeAll(true)
	-- What came home, and what didn't.
	local lost = leftBehind()
	-- (Shared.CareerHaul's TRUNK_COMES_HOME, 2026-12-16: what's in the trunk of the crew's car comes
	-- home too. Taken here, before the car goes; into the haul below.)
	local trunk = if Haul.TRUNK_COMES_HOME and not brawl then call("Storage", "trunkHome") else nil
	dropCar()
	-- (Shared.CareerHaul's DROP_BOXES, 2026-12-16: what's still in the town's drop boxes as the
	-- truck leaves goes with it. Into what the truck holds, here, before that's taken up.)
	if Haul.DROP_BOXES and not brawl then
		call("DropBoxes", "takeAll")
	end
	local items = call("Storage", "truckItems")
	items = if typeof(items) == "table" then items else {}
	-- Dropped gear in the truck goes back to whoever it's whose; the rest of what was dropped is
	-- gone for good (Storage.settleGear). What's left is the haul.
	local haul = call("Storage", "settleGear", items)
	if typeof(haul) == "table" then
		items = haul
	end
	if brawl then
		items = {} -- (nothing comes home from a brawl, so nothing sells)
	end
	-- (Shared.Economy's BAG_RIDES_HOME, 2026-12-15: what's in the crew's bags comes home with them,
	-- into the haul with the truck's own load; it used to be emptied out there by endHeist below
	-- and counted in `lost`. Only loot is ever in a bag.)
	local fromBags = 0
	-- (Shared.CareerHaul's BAG_ON_YOU, 2026-12-16: it isn't emptied into the haul any more. It
	-- stays in their bag, home with them, to be dropped in the sell crate: Storage.bagHome.)
	local onThem, onThemWorth = 0, 0
	if Config.Economy.BAG_RIDES_HOME and not brawl and has("Storage", "takeBag") then
		for _, p in participants() do
			if outBag[p] then
				continue -- (OUT_AT_SEVEN_LOSES_BAG: theirs stays out there, emptied by endHeist below)
			end
			if Haul.BAG_ON_YOU and has("Storage", "bagHome") then
				for _, e in call("Storage", "bagHome", p) or {} do
					onThem += 1
					onThemWorth += tonumber(typeof(e) == "table" and e.value) or 0
				end
				continue
			end
			local bag = call("Storage", "takeBag", p)
			for _, e in if typeof(bag) == "table" then bag else {} do
				table.insert(items, e)
				fromBags += 1
			end
		end
		lost = math.max(0, lost - fromBags - onThem)
	end
	-- (TRUNK_COMES_HOME: the car's trunk, into the haul with the truck's own load. It used to be
	-- emptied out there by endHeist below and counted in `lost`.)
	local fromTrunk = 0
	for _, e in if typeof(trunk) == "table" then trunk else {} do
		table.insert(items, e)
		fromTrunk += 1
	end
	lost = math.max(0, lost - fromTrunk)
	call("Storage", "endHeist")
	call("Storage", "clearTruck")
	-- Clear the street. (The teacher's gone till the new town's up: his walk is the new one's.)
	clearParts(true)
	Game.Minions.clear()
	pcall(Game.Monster.despawn)
	if S.folder then
		S.folder:Destroy()
		S.folder = nil
	end
	gs:SetAttribute("CareerHeist", nil)
	if brawl then
		S.brawl = false
		S.heist = nil -- (the next job's the board's to pick: `phase heist` is the town again)
		gs:SetAttribute("CareerBrawl", nil)
	end
	-- Home: the truck in the yard, everyone in the back of it with their lives back.
	logOffAll()
	Base.setDoor(false, false)
	Base.moveTruck(B.home)
	local spawns = Base.truckSpawns()
	local base = (S.diff and S.diff.Lives) or 1
	for i, p in participants() do
		if Game.Round.revive(p, spawns[(i - 1) % #spawns + 1], mods.Upgrades.lives(p, base)) then
			p:SetAttribute("Battery", Config.BatteryMax)
			mods.Upgrades.apply(p)
			Game.Survivors.freeze(p, true)
		end
	end
	-- The next town, with nobody out there (docs/CAREER.md, phase 2d).
	fadeUntil = rebuildBehind(tok, fadeUntil, title, sub, subFor)
	if S.token ~= tok then
		return
	end
	respawnMonster()
	unload(items)
	if not brawl then -- (a brawl's no night's work)
		S.nights += 1
	end
	gs:SetAttribute("CareerNights", S.nights)
	setClock(Config.Career.EndClock)
	setPhase("Base")
	Base.setJobsOpen(true)
	task.wait(math.max(0, fadeUntil - os.clock()))
	if S.token ~= tok then
		return
	end
	freezeAll(false)
	Base.setDoor(true, true)
	sfx("CareerRollDoor", B.truck.PrimaryPart, DOOR_SFX)
	local worth = 0
	for _, it in items do
		worth += tonumber(typeof(it) == "table" and it.value) or 0
	end
	local line = if #items == 0
		then "The truck came back empty."
		else string.format(
			"The truck made it back: %d %s, about %s worth.",
			#items,
			if #items == 1 then "thing" else "things",
			Config.money(worth)
		)
	if fromBags > 0 then
		-- (BAG_RIDES_HOME: how many of them rode home in a bag, not in the truck)
		line ..= string.format(" %d of them from the crew's bags.", fromBags)
	end
	if fromTrunk > 0 then
		-- (TRUNK_COMES_HOME: how many of them came out of the car's trunk)
		line ..= string.format(" %d of them out of the car's trunk.", fromTrunk)
	end
	if onThem > 0 then
		-- (BAG_ON_YOU: what's still in the crew's bags, and where it goes)
		line ..= string.format(
			" %d %s%s home in the crew's bags, about %s worth: walk into the sell crate to drop them in.",
			onThem,
			if #items == 0 then "" else "more ",
			if onThem == 1 then "thing came" else "things came",
			Config.money(onThemWorth)
		)
	end
	if lost > 0 then
		line ..= string.format(" %d left out there.", lost)
	end
	if brawl then
		baseGoal()
		return -- (the fade said who won; there's no haul to speak of)
	end
	notify(nil, line, WARM)
	-- (and to each, what became of the gear they dropped: Storage.settleGear)
	local notes = call("Storage", "takeGearNotes")
	if typeof(notes) == "table" then
		for p, lines in notes do
			if typeof(p) == "Instance" and p.Parent and typeof(lines) == "table" then
				notify(p, table.concat(lines, " "))
			end
		end
	end
	-- (...and to whoever was out when the truck left, what stayed out there in their bag and why:
	-- OUT_AT_SEVEN_LOSES_BAG)
	for p, b in outBag do
		if p.Parent and b.n > 0 then
			notify(
				p,
				string.format(
					"You were down with no hearts left when the truck pulled out: the %d %s in your bag (about %s) stayed out there.",
					b.n,
					if b.n == 1 then "thing" else "things",
					Config.money(b.worth)
				),
				WARM
			)
		end
	end
	baseGoal()
end

-- Selling -------------------------------------------------------------------------------------------

-- `total` coins split evenly between everyone in the session; `puller` gets the odd ones. `what`:
-- the feed's name for it ("the sedan": Career/Parked's chop spot), else "<count> things".
function Session.payOut(puller: Player?, total: number, count: number, what: string?)
	local list = participants()
	if #list == 0 or total <= 0 then
		return
	end
	local share = math.floor(total / #list)
	local odd = total - share * #list
	for _, p in list do
		local n = share + (if p == puller or (puller == nil and p == list[1]) then odd else 0)
		if n > 0 then
			Game.Round.reward(p, n, "The haul")
		end
	end
	Game.Nights.feed(
		string.format(
			"Sold %s for %s%s.",
			if what then what else string.format("%d %s", count, if count == 1 then "thing" else "things"),
			Config.money(total),
			if #list > 1 then " · " .. Config.money(share) .. " each" else ""
		)
	)
end

local function sell(player: Player)
	if S.selling then
		return
	end
	if not Base.pullLever() then
		return
	end
	S.selling = true
	sfx("CareerLever", B.leverPrompt.Parent, { Volume = 0.8 })
	task.delay(0.35, function()
		S.selling = false
		local list = {}
		for _, m in Base.crateContents(B.crateCF, B.crateSize) do
			if m:GetAttribute("GearId") == nil then -- (your own gear isn't for sale: it stays in the crate)
				table.insert(list, m)
			end
		end
		local total = 0
		for _, m in list do
			total += math.max(0, tonumber(m:GetAttribute("Value")) or 0)
		end
		if #list == 0 then
			notify(player, "The crate's empty.")
			return
		end
		for _, m in list do
			m:Destroy()
		end
		sfx("CareerCash", B.crateModel:FindFirstChild("Sign") or B.leverPrompt.Parent, { Volume = 0.7 })
		Session.payOut(player, math.floor(total + 0.5), #list)
		Base.setCrateSign(0, 0)
		if S.phase == "Base" then
			baseGoal()
		end
	end)
end

-- Requests + prompts ----------------------------------------------------------------------------------

local function townBusy(): boolean
	return ctx ~= nil and typeof(ctx.townBusy) == "function" and ctx.townBusy() == true
end

-- `target`: a brawl's count, when it comes with the start (the host's only: Brawl.choose).
-- `time`: its time of day, the same way (Shared's BRAWL_DAY: Brawl.chooseTime).
-- `weather`: its weather, the same way (Shared's BRAWL_WEATHER: Career/BrawlWeather's choose).
local function pick(player: Player, id: any, target: any?, time: any?, weather: any?)
	if S.phase ~= "Base" or S.departing or townBusy() or not Game.Survivors.isAlive(player) then
		return
	end
	local info = heistInfo(id)
	if not info then
		return
	end
	if info.brawl and target ~= nil then
		call("Brawl", "choose", player, target)
	end
	if info.brawl and time ~= nil then
		call("Brawl", "chooseTime", player, time)
	end
	if info.brawl and weather ~= nil then
		call("BrawlWeather", "choose", player, weather)
	end
	S.departing = true
	S.heist = info.id
	Base.setJobsOpen(false)
	local secs = Config.Career.DepartDelay
	gs:SetAttribute("CareerDeparts", workspace:GetServerTimeNow() + secs)
	Game.Nights.feed(string.format("%s picked the %s.", player.DisplayName, info.name))
	notify(nil, string.format("The truck leaves in %d seconds.", secs), WARM)
	Game.Nights.setGoal("Get in the truck", "We're going. Get in.")
	local tok = S.token
	task.delay(secs, function()
		if S.token == tok and S.phase == "Base" and S.departing then
			startHeist(info.id)
		end
	end)
end

-- Ending the night early (END_EARLY) ---------------------------------------------------------------

-- On their feet, within END_REACH of the board (wherever the truck is).
local function atBoard(player: Player): boolean
	local board = B and B.jobPrompt and B.jobPrompt.Parent
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return Game.Survivors.isAlive(player)
		and typeof(board) == "Instance"
		and board:IsA("BasePart")
		and r ~= nil
		and r:IsA("BasePart")
		and (r.Position - board.Position).Magnitude <= END_REACH
end

-- Is the way home early there to use: the switch and a job running. At the board: not in a town
-- brawl. From the menu (END_MENU): a brawl too.
local function canEndEarly(menu: boolean?): boolean
	if not END_EARLY or S.phase ~= "Heist" then
		return false
	elseif menu then
		return END_MENU
	end
	return not S.brawl
end

-- The notice is off and the night goes on. `by`: who stopped it, at the board or from the menu
-- (the crew is told; whoever asked, if it wasn't them, waits END_AGAIN before asking again);
-- nil: nobody did (the whole crew went out during it: the truck's own wait has it from here).
local function callOff(by: Player?)
	if not S.leaving then
		return
	end
	local asker = S.leaveBy
	S.leaving = false
	S.leaveBy = nil
	S.leaveSerial += 1
	gs:SetAttribute("CareerDeparts", 0)
	if S.phase == "Heist" and not S.brawl then
		boardReads("End the night", END_HOLD)
	end
	if by then
		if asker and asker ~= by then
			askAgain[asker] = os.clock() + END_AGAIN
		end
		Game.Nights.feed(string.format("%s called it off.", by.DisplayName))
		notify(nil, if S.brawl then "The brawl goes on." else "The truck stays. The night goes on.", WARM)
	end
end

-- HEAD HOME on the question's panel (the request { career = "EndNight" }; `menu`: asked from the
-- menu, END_MENU, wherever they stand): the crew's notice, then the truck goes home as it does
-- at 7 AM. Refused: no job running, a notice already running, down or dead, asked again too soon
-- after another called theirs off; at the board, a town brawl or not at the board. Returns what
-- it did, for the debug hook, and tells whoever asked from the menu why not (the board's panel
-- shuts as they walk off: nothing to tell).
local function endEarly(player: Player, menu: boolean?): string
	local function no(why: string, line: string?): string
		if menu and line then
			notify(player, line, PALE)
		end
		return "refused: " .. why
	end
	local wait = (askAgain[player] or 0) - os.clock()
	if not canEndEarly(menu) then
		return no(
			"no job to end (phase " .. S.phase .. (if S.brawl then ", a town brawl)" else ")"),
			"There's no job to end right now."
		)
	elseif S.leaving then
		return no("already heading home", "The truck is already about to leave.")
	elseif not Game.Survivors.isAlive(player) then
		return no("not on their feet", "You're down. Somebody on their feet has to call it.")
	elseif not menu and not atBoard(player) then
		return no("not on their feet at the board")
	elseif wait > 0 then
		return no(
			string.format("called off by another %.0f s ago", END_AGAIN - wait),
			string.format("The crew called it off. Ask again in %d seconds.", math.ceil(wait))
		)
	end
	S.leaving = true
	S.leaveBy = player
	S.leaveSerial += 1
	local mine, tok = S.leaveSerial, S.token
	local secs = Config.Career.DepartDelay
	gs:SetAttribute("CareerDeparts", workspace:GetServerTimeNow() + secs)
	if not S.brawl then
		boardReads("Call it off", BOARD.hold)
	end
	Game.Nights.feed(
		string.format(if S.brawl then "%s is ending the brawl." else "%s is ending the night.", player.DisplayName)
	)
	notify(
		nil,
		string.format(
			if S.brawl
				then "The brawl ends in %d seconds. The menu calls it off."
				elseif END_MENU then "The truck heads home in %d seconds. The board or the menu calls it off."
				else "The truck heads home in %d seconds. The board calls it off.",
			secs
		),
		WARM
	)
	task.delay(secs, function()
		if S.token == tok and S.phase == "Heist" and S.leaving and S.leaveSerial == mine then
			returnToBase("early")
		end
	end)
	return string.format("heading home in %d s", secs)
end

-- E at the board on a job: the question for whoever pressed it, or, with the notice running, the
-- call-off.
local function boardOnJob(player: Player)
	if not canEndEarly() or not Game.Survivors.isAlive(player) then
		return
	end
	if S.leaving then
		callOff(player)
	else
		Net.Event:FireClient(player, "CareerEndAsk")
	end
end

-- CALL IT OFF on the menu (END_MENU; the request { career = "EndNightOff" }): anyone in the crew,
-- on their feet or not, wherever they are.
local function menuCallOff(player: Player): string
	if not canEndEarly(true) or not S.leaving then
		return "refused: no notice running"
	elseif not table.find(participants(), player) then
		return "refused: not in the crew"
	end
	callOff(player)
	return "called off"
end

-- The truck's computer takes orders at base and on a job, wherever the truck is.
local function storeOpen(): boolean
	-- (Not in a town brawl: the kit's a loan there, and an order would be put back with it.)
	return (S.phase == "Base" or S.phase == "Heist") and not S.brawl
end

-- Off the workbench's stool (Base.stool), if that's where they're sitting.
local function standUp(player: Player)
	local seat = Base and Base.stool and Base.stool()
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if seat and h and seat.Occupant == h then
		local w = seat:FindFirstChild("SeatWeld")
		if w then
			w:Destroy()
		end
		h.Sit = false
		-- (off it into the aisle: standing up where you sat would leave you on the stool)
		local c = player.Character
		if c then
			task.delay(0.2, function()
				-- (where the stool is now: the truck may have moved meanwhile)
				local to = Base.offStool and Base.offStool()
				local now = h.SeatPart
				if to and c.Parent and h.Health > 0 and (not now or now.Name == "ShopStool") and not h.Sit then
					c:PivotTo(to)
				end
			end)
		end
	end
end

-- Onto it (nobody else on it, not already seated somewhere).
local function sitDown(player: Player)
	local seat = Base and Base.stool and Base.stool()
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if seat and h and not seat.Occupant and not h.SeatPart and h.Health > 0 then
		seat:Sit(h)
	end
end

logOffAll = function()
	for _, p in game:GetService("Players"):GetPlayers() do
		if p:GetAttribute("AtComputer") then
			p:SetAttribute("AtComputer", nil)
		end
		standUp(p)
	end
end

-- "Drive" tables with `career` (client Session): Pick { id }, EndNight (END_EARLY: HEAD HOME on
-- the question's panel; `menu`: asked from the menu, END_MENU), EndNightOff (the menu's CALL IT
-- OFF), LogOff (off the shop computer). True if it was one of these.
function Session.onRequest(player: Player, value: { [string]: any }): boolean
	if value.career == "Pick" then
		pick(player, value.id, value.target, value.time, value.weather)
		return true
	elseif value.career == "EndNight" then
		endEarly(player, value.menu == true)
		return true
	elseif value.career == "EndNightOff" then
		menuCallOff(player)
		return true
	elseif value.career == "LogOff" then
		player:SetAttribute("AtComputer", nil)
		standUp(player)
		return true
	end
	return false
end

-- Contract ----------------------------------------------------------------------------------------

function Session.init(game_, context, modules: { [string]: any }, base, baseOut, parts: { string }?)
	Game, ctx, mods, Base, B = game_, context, modules, base, baseOut
	order = parts or {}
	local ok, fc = pcall(require, game:GetService("ServerScriptService").Server.Vehicles.FreeCar)
	if ok then
		FreeCar = fc
		pcall(fc.init, game_)
	else
		warn("[Career] FreeCar missing:", fc)
	end
	BOARD.action, BOARD.hold = B.jobPrompt.ActionText, B.jobPrompt.HoldDuration
	B.jobPrompt.Triggered:Connect(function(p)
		if S.phase == "Base" and not S.departing and not townBusy() and Game.Survivors.isAlive(p) then
			Net.Event:FireClient(p, "CareerJobs")
		elseif S.phase == "Heist" then
			boardOnJob(p) -- (END_EARLY: the way home early, or its call-off)
		end
	end)
	-- The shop computer: AtComputer while you're on it (client Controls: clicks don't leak), off
	-- when you log off ("LogOff"), walk away, go down, or the base isn't where you are any more.
	B.shopPrompt.Triggered:Connect(function(p)
		if storeOpen() and Game.Survivors.isAlive(p) and not p:GetAttribute("AtComputer") then
			p:SetAttribute("AtComputer", true)
			sitDown(p)
			Net.Event:FireClient(p, "CareerShop")
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local screen = Base.screen and Base.screen()
			-- (the truck's computer works at base only: on a job it's along for the ride)
			B.shopPrompt.Enabled = storeOpen() and gs:GetAttribute("Mode") == "Career"
			for _, p in game:GetService("Players"):GetPlayers() do
				if not p:GetAttribute("AtComputer") then
					continue
				end
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if
					gs:GetAttribute("Mode") ~= "Career"
					or not storeOpen()
					or not Game.Survivors.isAlive(p)
					or not r
					or (screen and (r.Position - screen.Position).Magnitude > 14)
				then
					p:SetAttribute("AtComputer", nil)
					standUp(p)
				end
			end
		end
	end)
	B.leverPrompt.Triggered:Connect(function(p)
		if Game.Survivors.isAlive(p) then
			sell(p)
		end
	end)
	B.leavePrompt.Triggered:Connect(function(p)
		if S.phase == "Base" and not S.departing and Game.Survivors.isAlive(p) then
			Game.Round.leave(p)
		end
	end)
	-- (No "empty your bag in" on the crate: bags are emptied into the truck at 7 AM, and at base
	-- loot is carried by hand, so there's never anything in one here.)
	-- What's in the crate, on its sign.
	task.spawn(function()
		while true do
			task.wait(0.5)
			if gs:GetAttribute("Mode") ~= "Career" or S.phase ~= "Base" then
				continue
			end
			local list = Base.crateContents(B.crateCF, B.crateSize)
			local total = 0
			for _, m in list do
				total += math.max(0, tonumber(m:GetAttribute("Value")) or 0)
			end
			Base.setCrateSign(#list, math.floor(total + 0.5))
		end
	end)
end

function Session.reset(difficulty)
	S.token += 1
	S.diff = difficulty
	S.departing = false
	S.heist = nil
	S.nights = 0
	S.selling = false
	S.brawl = false
	S.leaving = false
	S.leaveBy = nil
	S.leaveSerial += 1
	boardReads(BOARD.action, BOARD.hold)
	gs:SetAttribute("CareerBrawl", nil)
	gs:SetAttribute("CareerEndMenu", nil)
	dropCar()
	clearBaseLoot()
	if S.folder then
		S.folder:Destroy()
		S.folder = nil
	end
	Base.moveTruck(B.home)
	Base.setDoor(false, false)
	Base.setLamp(true)
	Base.setJobsOpen(true)
	Base.setCrateSign(0, 0)
	setPhase("Base")
	setClock(9 * 60) -- (base camp is by day: the jobs are at night, the crew sleeps it off here)
	gs:SetAttribute("CareerHeist", nil)
	gs:SetAttribute("CareerDeparts", 0)
	gs:SetAttribute("CareerDawnAt", 0)
	gs:SetAttribute("CareerNights", 0)
	local base = (difficulty and difficulty.Lives) or 1
	for _, p in participants() do
		local lives = mods.Upgrades.lives(p, base)
		p:SetAttribute("Lives", lives)
		p:SetAttribute("LivesMax", lives)
		mods.Upgrades.apply(p)
	end
end

function Session.start()
	Base.setDoor(true, true)
	sfx("CareerRollDoor", B.truck.PrimaryPart, DOOR_SFX)
	baseGoal()
end

function Session.stop()
	S.token += 1
	dropCar()
	call("Storage", "endHeist")
	call("Storage", "clearTruck")
	clearParts(false) -- (then Night.stop runs every part's stop)
	clearBaseLoot()
	if S.folder then
		S.folder:Destroy()
		S.folder = nil
	end
	Base.moveTruck(B.home)
	Base.setDoor(false, false)
	for _, p in game:GetService("Players"):GetPlayers() do
		mods.Upgrades.clear(p)
		p:SetAttribute("AtComputer", nil)
		standUp(p)
	end
	S.departing = false
	S.heist = nil
	S.brawl = false
	S.leaving = false
	S.leaveBy = nil
	S.leaveSerial += 1
	boardReads(BOARD.action, BOARD.hold)
	gs:SetAttribute("CareerBrawl", nil)
	gs:SetAttribute("CareerEndMenu", nil)
	setPhase(nil)
	gs:SetAttribute("CareerClock", nil)
	gs:SetAttribute("CareerHeist", nil)
	gs:SetAttribute("CareerDeparts", nil)
	gs:SetAttribute("CareerDawnAt", nil)
	gs:SetAttribute("CareerNights", nil)
end

-- Everyone's been caught (no lives left): the truck goes home early.
function Session.allOut()
	if S.phase ~= "Heist" or S.brawl then -- (nobody's caught in a brawl: Career/Brawl stands them up)
		return
	end
	-- (END_EARLY: a notice that was running is dropped without a word: with nobody left to call
	-- it off, when the truck leaves is the wait's below, exactly as it was.)
	callOff(nil)
	-- (Shared.Economy's REVIVE_FEE: the truck waits Economy.ReviveWait seconds for one of them to
	-- pay their way back up, Career/Revive.hold. Nobody does: it goes home, as it does below.)
	if Config.Economy.REVIVE_FEE and has("Revive", "hold") then
		local tok = S.token
		local held = call("Revive", "hold", function(): boolean
			return S.token == tok and S.phase == "Heist"
		end, function()
			returnToBase("caught")
		end)
		if held == true then
			return
		end
	end
	task.spawn(returnToBase, "caught")
end

-- A town brawl's won (Career/Brawl, by ctx.brawlOver: a fighter at the target): the truck goes home.
function Session.brawlOver()
	if S.phase == "Heist" and S.brawl then
		task.spawn(returnToBase, "brawl")
	end
end

function Session.phase(): string
	return S.phase
end

function Session.car(): any
	return S.car
end

-- (Shared.CareerHaul's CAR_COMES_BACK, 2026-12-16; Career/Layby through ctx.newCar: the crew's car
-- went up, and a new one is stood at `at`, the job's car from now on. Only on a job that has one;
-- nil otherwise, or if it couldn't be made.)
function Session.newCar(at: CFrame): any
	local old = S.car
	if S.phase ~= "Heist" or S.brawl or not old or typeof(at) ~= "CFrame" then
		return nil
	end
	spawnCar(at)
	return if S.car ~= old then S.car else nil
end

function Session.spawns(): { CFrame }
	return Base.truckSpawns()
end

-- Caught with a life to spare: back up inside the truck, wherever it is (on a job or at base).
function Session.respawns(): { CFrame }
	return Base.truckSpawns()
end

-- Round.leave (Night.onPlayerLeft): off the computer and the stool before the lobby.
function Session.playerLeft(player: Player)
	if player:GetAttribute("AtComputer") then
		player:SetAttribute("AtComputer", nil)
	end
	standUp(player)
end

function Session.onPlayerRespawned(player: Player)
	mods.Upgrades.apply(player)
end

-- `career town [seed]`: a new town now (at base, or with no round on). Yields for the build.
local function debugTown(arg: any): string
	local round = gs:GetAttribute("Phase")
	local inCareer = gs:GetAttribute("Mode") == "Career" and (round == "Intro" or round == "Playing")
	if inCareer and (S.phase ~= "Base" or S.departing) then
		return "town: at base only, with no job picked (phase " .. S.phase .. ")"
	elseif not inCareer and (round == "Intro" or round == "Playing") then
		return "town: another night's on"
	elseif not ctx.rebuildTown then
		return "town: no rebuild"
	end
	if inCareer then
		Base.setJobsOpen(false)
	end
	local ok, res, why = pcall(ctx.rebuildTown, tonumber(arg))
	if inCareer and S.phase == "Base" and not S.departing then
		pcall(Game.Monster.despawn)
		respawnMonster() -- (his walk and his waiting spot: the new town's)
		Base.setJobsOpen(true)
	end
	if not ok then
		return "town: failed: " .. tostring(res)
	elseif not res then
		return "town: " .. tostring(why)
	end
	return string.format(
		"town seed %s%s · %d parts · %d lights · %.2fs",
		tostring(res.seed),
		if res.built then "" else " (the build failed: see the output)",
		res.parts,
		res.lights,
		res.secs
	)
end

-- `career hotbar [n]`: things for the hotbar until it has `n` squares (default: all there is), to
-- try its pages (client UI/Hotbar: ten a page): each gun, the gear that's held (tools, full
-- packs), three of each troll, then a candy bar, the cutters and a fuse. Returns how many it has.
local function debugHotbar(player: Player, arg: any): string
	local want = tonumber(arg) or math.huge
	local function squares(): number
		local n = 0
		for _, item in Config.ItemOrder do
			if Game.Items.has(player, item) then
				n += 1
			end
		end
		return n
	end
	local grants: { () -> () } = {}
	for _, gun in Config.Gear do
		table.insert(grants, function()
			Game.Gun.grant(player, gun.Id)
		end)
	end
	for _, g in Shared.Gear do
		if g.hotbar and g.kind == "consumable" then
			table.insert(grants, function()
				player:SetAttribute(Shared.countAttr(g.id), g.cap or g.pack or 1)
			end)
		elseif g.hotbar and g.kind == "tool" then
			table.insert(grants, function()
				Shared.give(player, g.id)
				player:SetAttribute(Shared.kitAttr(g.id), true)
			end)
		end
	end
	for _, troll in Config.Shop do
		table.insert(grants, function()
			Game.Trolls.grant(player, troll.Id, 3)
		end)
	end
	for _, item in { "Snack", "Cutters", "Fuse" } do
		table.insert(grants, function()
			Game.Items.give(player, item, 1)
		end)
	end
	for _, grant in grants do
		if squares() >= want then
			break
		end
		grant()
	end
	return string.format("hotbar: %d squares", squares())
end

-- Studio: `night career phase Base|Heist`, `clock 6:40`, `sell`, `coins 500`, `town [seed]`,
-- `shop [upgrades|gear|weapons|pranks]` (onto the stool, the store open at that section),
-- `shopkey up|down|left|right|enter` (that key at the store), `hotbar [n]` (fill the hotbar to n
-- squares), `hotbarkey page|1..0|away|use|t|f|r|hold3|light` (the hotbar's page key, a square's
-- number key (the square you're on: it's put away), whatever's in hand put away, one click, E, the
-- button held 3 seconds, F), `hands [put|punch]` (what's in your hands and how the nearest person
-- stands, the punches on them that count; `put`: empty hands; `punch`: they take one from you
-- wherever you're facing: server/Items.debugHands), `jobs` (the board's panel, as its prompt opens
-- it: stand within 16 studs of the board, or the client shuts it), `pick <id>` (a job picked, as
-- its card's button does: the truck leaves in Config.Career.DepartDelay), `endnight [tp | e | go |
-- menu | off | again | press home|notyet|menu|end|calloff]` (END_EARLY, the way home early on a
-- job: where it stands; `tp`: you, into the truck by the board; `e`: E at the board as its prompt
-- sends it, the question or, with the notice running, the call-off; `go`: HEAD HOME as the
-- board's panel sends it; `menu`: HEAD HOME as the menu's sends it (END_MENU: from anywhere);
-- `off`: the menu's CALL IT OFF; `again`: as if another had just called your notice off; `press`:
-- on your screen as if pressed: HEAD HOME, NOT YET, the menu's key, its END THE NIGHT, its CALL
-- IT OFF).
function Session.debug(player: Player, sub: string, arg: any): any
	if sub == "town" then
		return debugTown(arg)
	elseif sub == "endnight" then
		local words = string.split(string.lower(tostring(arg or "")), " ")
		local did = ""
		if words[1] == "tp" then
			local c = player.Character
			local to = Base.truckSpawns()[1]
			if c and to and Game.Survivors.isAlive(player) then
				c:PivotTo(to)
				did = "in the truck || "
			else
				did = "tp: not on their feet || "
			end
		elseif words[1] == "e" then
			boardOnJob(player)
			did = "E at the board || "
		elseif words[1] == "go" then
			did = endEarly(player) .. " || "
		elseif words[1] == "menu" then
			did = endEarly(player, true) .. " || "
		elseif words[1] == "off" then
			did = menuCallOff(player) .. " || "
		elseif words[1] == "again" then
			askAgain[player] = os.clock() + END_AGAIN
			did = "as if called off by another || "
		elseif words[1] == "press" then
			Net.Event:FireClient(player, "CareerJobsKey", words[2] or "home")
			task.wait(0.5)
			did = "pressed " .. (words[2] or "home") .. " || "
		end
		local left = (gs:GetAttribute("CareerDeparts") or 0) - workspace:GetServerTimeNow()
		return did
			.. string.format(
				'END_EARLY %s · END_MENU %s (CareerEndMenu %s) · phase %s%s · %s · the board reads "%s" (%s, E held %.2f s) · you: %s',
				tostring(END_EARLY),
				tostring(END_MENU),
				tostring(gs:GetAttribute("CareerEndMenu")),
				S.phase,
				if S.brawl then " (a town brawl)" else "",
				if S.leaving then string.format("heading home in %.1f s", left) else "no notice running",
				B.jobPrompt.ActionText,
				if B.jobPrompt.Enabled then "on" else "off",
				B.jobPrompt.HoldDuration,
				if atBoard(player) then "at the board" else "not at the board"
			)
	elseif sub == "jobs" then
		Net.Event:FireClient(player, "CareerJobs")
		return "jobs"
	elseif sub == "pick" then
		pick(player, arg)
		return if S.departing and S.heist == arg then "picked " .. tostring(arg) else "pick: not now, or no such job"
	elseif sub == "shop" then
		local to = Base.offStool and Base.offStool()
		local c = player.Character
		if not storeOpen() or not c or not to or not Game.Survivors.isAlive(player) then
			return "shop: no store to sit at (phase " .. S.phase .. ")"
		end
		if not player:GetAttribute("AtComputer") then
			c:PivotTo(to) -- (by the stool first: the client shuts a store opened from far off)
			task.wait(0.3)
			player:SetAttribute("AtComputer", true)
			sitDown(player)
		end
		Net.Event:FireClient(player, "CareerShop", arg)
		return "shop open" .. (if arg then " at " .. tostring(arg) else "")
	elseif sub == "shopkey" then
		Net.Event:FireClient(player, "CareerShopKey", arg)
		return "shopkey " .. tostring(arg)
	elseif sub == "hotbar" then
		return debugHotbar(player, arg)
	elseif sub == "hotbarkey" then
		Net.Event:FireClient(player, "HotbarKey", arg)
		return "hotbarkey " .. tostring(arg)
	elseif sub == "hands" then
		return Game.Items.debugHands(player, arg)
	elseif sub == "phase" then
		local want = string.lower(tostring(arg or ""))
		if want == "heist" and S.phase == "Base" then
			S.departing = true
			task.spawn(startHeist, S.heist or Shared.Heists[1].id)
			return "heist starting"
		elseif want == "brawl" and S.phase == "Base" and Shared.Brawl then
			S.departing = true
			task.spawn(startHeist, Shared.Brawl.Id)
			return "brawl starting"
		elseif want == "base" and S.phase == "Heist" then
			task.spawn(returnToBase, "dawn")
			return "back to base"
		end
		return "phase " .. S.phase
	elseif sub == "clock" then
		local h, m = string.match(tostring(arg or ""), "^(%d+):(%d+)")
		if not h or S.phase ~= "Heist" then
			return "clock " .. clockText(gs:GetAttribute("CareerClock") or 0) .. " (needs a job running, and h:mm)"
		end
		local target = tonumber(h) * 60 + tonumber(m)
		local e = (target - START) % 1440
		S.t0 = os.clock() - e / rate()
		S.dawnNoted = e >= DAWN_NOTICE
		return "clock " .. clockText(target)
	elseif sub == "sell" then
		S.selling = false
		sell(player)
		return "sold"
	elseif sub == "coins" then
		local n = tonumber(arg) or 500
		Game.Data.addCoins(player, n)
		return "coins " .. Game.Data.coins(player)
	elseif sub == "car" then
		-- `car x,z,tx,tz`: the heist car at (x, z) facing (tx, tz), the player at the wheel
		local car = S.car
		local n = {}
		for v in string.gmatch(tostring(arg or ""), "%-?[%d%.]+") do
			table.insert(n, tonumber(v))
		end
		if not car or #n < 4 then
			return "car: " .. (if car then "needs x,z,tx,tz" else "no car on this job")
		end
		local from, to = Vector3.new(n[1], 3, n[2]), Vector3.new(n[3], 3, n[4])
		car.teleport(CFrame.lookAt(from, to))
		car.board(player, 1)
		return "car at " .. tostring(car.position())
	end
	return nil
end

return Session
