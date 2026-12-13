-- The round's objective chain for Night 1 (Willow Creek Elementary):
--   Woods     find the bolt cutters (the gate notice names two places), cut the chain;
--             Pike's keys are out at his burned cabin (two people lift the cellar hatch)
--   Enter     get inside the school (the monster wakes up shortly after: a cutscene)
--   FindPhone find a phone to call for help: the PRINCIPAL'S OFFICE (locked: the key is in a staff
--             desk). The line's dead, the power's out: that's how you learn about the fuses
--             (fuses found before then still count; filling the box early skips ahead)
--   Fuses     find fuses (drawers, lockers, boxes, a couple lying about) and the BOILER ROOM
--             KEY (on the key board in the yard's maintenance shed, which Pike's keys open),
--             then slot the fuses into the fuse box in the boiler room
--   Generator one survivor holds the CHOKE while another pulls the cord (solo: keep pulling,
--             it's LOUD and only sometimes catches) → power on
--   Phone     back to the phone in the PRINCIPAL'S OFFICE, now there's a dial tone
--   Survive   hold out until rescue arrives (a cutscene: headlights on the road)
--   Escape    run to the rescue van at the front gate
-- Search containers, keyed doors, notes and the kids are wired by Server.Nights.Night1, which
-- also sets the hooks below (cutscenes and events).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Objectives = {}
Objectives.powerOn = false
Objectives.stage = "None"
-- Round state Night1 reads / writes.
Objectives.flags = {
	shedOpen = false,
	boilerOpen = false,
	officeOpen = false,
	gateNoteRead = false,
	cutterPlaces = { "Campsite", "Well" },
}
-- Set by Server.Nights.Night1 (all optional):
--   onReset(), onGateOpened(player), onEnter(), wake() (yields: the reveal cutscene),
--   onAwake(), onPower(), phoneCall(player) (yields: the phone cutscene), onCall(player),
--   rescue(van) (yields: the headlights cutscene), placeName(id) -> string,
--   sideText(stage) -> string? and sideWhere(stage) -> { marker } (the car route: a second HUD
--   line, gs "SideObjective", and its markers), stageText(stage) -> string? and
--   stageWhere(stage) -> { marker }? (a night's own text / markers for a stage while it wants
--   them: Night 1's opening in the car; nil falls back to the text here)
Objectives.hooks = {} :: { [string]: any }

local Game
local gs = Net.gameState()
local mode = Config.getDifficulty(Config.DefaultNight)
local token = 0
local spawned: { Instance } = {}
local fusesInserted = 0
local pulls = 0
local rescueVan: Model? = nil
local chainHome: { [BasePart]: CFrame } = {}
local chokeHolder: Player? = nil
local chokeHome: { [BasePart]: CFrame } = {}
local chokeWarned = false

local function track(inst: Instance)
	table.insert(spawned, inst)
	return inst
end

local function hook(name: string, ...)
	local fn = Objectives.hooks[name]
	if fn then
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[Objectives] hook", name, "failed:", err)
		end
	end
end

function Objectives.token(): number
	return token
end

local function notify(player: Player?, text: string, color: Color3?)
	if player then
		Net.Event:FireClient(player, "Notify", text, color)
	else
		Net.Event:FireAllClients("Notify", text, color)
	end
end
Objectives.notify = notify

local TITLES = {
	Woods = "THE WOODS",
	Enter = "THE SCHOOL",
	FindPhone = "THE SCHOOL",
	Fuses = "THE SCHOOL",
	Generator = "THE BOILER ROOM",
	Phone = "THE PHONE",
	Survive = "SURVIVE",
	Escape = "ESCAPE",
}

local objectiveWhere: (stage: string) -> { any } -- (defined with Objectives.refresh)

-- The stage's markers plus the side objective's (the car).
local function markers(stage: string): { any }
	local list = objectiveWhere(stage)
	local fn = Objectives.hooks.sideWhere
	if fn then
		local ok, extra = pcall(fn, stage)
		if ok and typeof(extra) == "table" then
			for _, v in extra do
				table.insert(list, v)
			end
		end
	end
	return list
end

local objectiveGoal: (stage: string) -> (string?, string?) -- (defined with objectiveText)

local function setStage(stage: string, objective: string)
	Objectives.stage = stage
	gs:SetAttribute("Stage", stage)
	gs:SetAttribute("Objective", objective)
	gs:SetAttribute("StageTitle", TITLES[stage])
	Game.Nights.setGoal(objectiveGoal(stage))
	Game.Nights.setMarkers(markers(stage))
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

local function aliveCount(): number
	return #Game.Survivors.alivePlayers()
end

local function anyoneHas(item: string): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if Config.has(p, item) then
			return true
		end
	end
	return false
end

local function rewardAll(amount: number, reason: string)
	for _, p in participants() do
		if p:GetAttribute("Status") == "Alive" then
			Game.Round.reward(p, amount, reason)
		end
	end
end

local function place(id: string): string
	local fn = Objectives.hooks.placeName
	return if fn then string.upper(fn(id)) else string.upper(id)
end

-- Objective text, rebuilt from the round's state ----------------------------------------------

local function objectiveText(stage: string): string
	-- Kept to one or two HUD lines (about 100 characters).
	-- (A night can take over a stage's text for a while: Night 1's opening, in the car.)
	local own = Objectives.hooks.stageText
	if own then
		local ok, t = pcall(own, stage)
		if ok and typeof(t) == "string" then
			return t
		end
	end
	local f = Objectives.flags
	if stage == "Woods" then
		if anyoneHas("Cutters") then
			return "Cut the GATE chain (up the road from the crash)"
		elseif f.gateNoteRead then
			local keys = if f.shedOpen or anyoneHas("Key_Janitor") then "" else " · Pike's KEYS: his CABIN, far east"
			return string.format(
				"Find the BOLT CUTTERS: the %s or the %s%s",
				place(f.cutterPlaces[1]),
				place(f.cutterPlaces[2]),
				keys
			)
		end
		return "Gate's CHAINED. Read the NOTICE BOARD beside it"
	elseif stage == "Enter" then
		return "Get inside Willow Creek Elementary"
	elseif stage == "FindPhone" then
		if f.officeOpen or anyoneHas("Key_Principal") then
			return "Find a PHONE to call for help: try the PRINCIPAL'S OFFICE"
		end
		return "Find a PHONE to call for help. PRINCIPAL'S OFFICE: LOCKED, the key's in a staff desk"
	elseif stage == "Fuses" then
		local count = string.format("FUSES %d/%d", fusesInserted, mode.FusesNeeded)
		if f.boilerOpen then
			return string.format(
				"Search the school for FUSES (%d/%d). Fuse box: BOILER ROOM",
				fusesInserted,
				mode.FusesNeeded
			)
		elseif anyoneHas("Key_Boiler") then
			return count .. " · Use the BOILER KEY on the BOILER ROOM (main corridor)"
		elseif f.shedOpen then
			return count .. " · BOILER KEY: key board in the yard's MAINTENANCE shed"
		elseif anyoneHas("Key_Janitor") then
			return count .. " · Pike's KEYS open the MAINTENANCE shed (west yard): BOILER KEY inside"
		end
		return count .. " · BOILER ROOM key's in the MAINTENANCE shed. Pike's KEYS (CABIN) open it"
	elseif stage == "Generator" then
		if aliveCount() > 1 then
			return "Start the GENERATOR: one holds the CHOKE, one pulls the CORD"
		end
		return "Start the GENERATOR alone: keep pulling the CORD (LOUD)"
	elseif stage == "Phone" then
		if f.officeOpen or anyoneHas("Key_Principal") then
			return "Call for help: phone in the PRINCIPAL'S OFFICE"
		end
		return "Call for help from the PRINCIPAL'S OFFICE (LOCKED: key in a staff desk)"
	end
	return gs:GetAttribute("Objective") or ""
end

-- The HUD's short goal (top left) and the thought that comes with it, mirroring objectiveText.
-- (A night can take over a stage's for a while: hooks.stageGoal, Night 1's opening in the car.)
function objectiveGoal(stage: string): (string?, string?)
	local own = Objectives.hooks.stageGoal
	if own then
		local ok, goal, thought = pcall(own, stage)
		if ok and typeof(goal) == "string" then
			return goal, thought
		end
	end
	local f = Objectives.flags
	local function name(id: string): string
		local fn = Objectives.hooks.placeName
		return if fn then fn(id) else id
	end
	if stage == "Woods" then
		if anyoneHas("Cutters") then
			return "Cut the chain on the gate", "Bolt cutters. Now back to that gate."
		elseif f.gateNoteRead then
			-- (Where they are is on screen already: the reader's notice went to everyone.)
			local a, b = name(f.cutterPlaces[1]), name(f.cutterPlaces[2])
			return string.format("Bolt cutters: %s or %s", string.lower(a), string.lower(b)),
				"If I can find those bolt cutters, that chain's coming off."
		end
		return "Read the notice by the gate", "The gate's chained shut. There's a notice board beside it."
	elseif stage == "Enter" then
		return "Get inside the school", "The school. Maybe there's a phone in there. Or someone who can help."
	elseif stage == "FindPhone" then
		if f.officeOpen or anyoneHas("Key_Principal") then
			return "Find a phone: the principal's office", "There has to be a phone in here. The principal's office."
		end
		return "Office key: check the staff desks",
			"The principal's office is locked. The key has to be in one of the staff desks."
	elseif stage == "Fuses" then
		-- Each way into the boiler room is its own step on the checklist (ticked as it's done);
		-- the fuse count rides along in brackets and updates in place (only its digits change).
		local count = string.format("(fuses %d/%d)", fusesInserted, mode.FusesNeeded)
		if f.boilerOpen then
			return string.format("Fuses %d/%d into the boiler room box", fusesInserted, mode.FusesNeeded),
				"No power, so no phone. If I find fuses, the fuse box is in the boiler room."
		elseif anyoneHas("Key_Boiler") then
			return "Unlock the boiler room " .. count, "The boiler room key. It's off the main corridor."
		elseif f.shedOpen then
			return "Boiler key: maintenance shed " .. count,
				"The boiler room key should be on the key board in the maintenance shed."
		elseif anyoneHas("Key_Janitor") then
			return "Open the maintenance shed " .. count, "Pike's keys. One of these opens the maintenance shed."
		end
		return "Pike's keys: his cabin " .. count,
			"No power, so no phone. The fuse box is in the boiler room, its key's in the maintenance shed, and that's locked too. Pike's keys, out at his cabin?"
	elseif stage == "Generator" then
		if aliveCount() > 1 then
			return "Start the generator (choke + cord)",
				"The generator. One of us holds the choke, the other pulls the cord."
		end
		return "Start the generator (keep pulling)",
			"The generator. I'll just have to keep pulling. It's going to be loud."
	elseif stage == "Phone" then
		if f.officeOpen or anyoneHas("Key_Principal") then
			return "Call for help: the principal's office", "The lights are back. The phone should work now."
		end
		return "Call from the office (key: staff desks)", "The lights are back. Now the phone."
	elseif stage == "Survive" then
		return "Survive until the van comes", "They're coming. I just have to stay alive until they get here."
	elseif stage == "Escape" then
		return "Run to the van at the front gate", "Headlights at the gate. Run."
	end
	return nil, nil
end

-- Where the HUD markers point (Nights.setMarkers), mirroring objectiveText: the PLACE to go,
-- never the hidden item (the cutters' two named spots, not the box they're in).
function objectiveWhere(stage: string): { any }
	local own = Objectives.hooks.stageWhere
	if own then
		local ok, list = pcall(own, stage)
		if ok and typeof(list) == "table" then
			return list
		end
	end
	local f = Objectives.flags
	local woods, school = Game.Map.Woods, Game.Map.School
	local function landmark(id: string): Vector3?
		-- A few places point at the thing itself, not the middle of the clearing: the fire tower's
		-- cab (the footlocker's up there), the bus's doorway and the cabin's cellar hatch.
		local spots = woods.Spots or {}
		local at: CFrame? = if id == "Tower" then spots.TowerTop elseif id == "Bus" then spots.BusDoor else nil
		if at then
			return at.Position + Vector3.new(0, 2, 0)
		end
		local hatch = id == "Cabin" and woods.Hatch and woods.Hatch.part
		if hatch then
			return hatch.Position + Vector3.new(0, 3, 0)
		end
		local base = woods.Landmarks and woods.Landmarks[id]
		return if base then base.Position + Vector3.new(0, 3, 0) else nil
	end
	local function door(name: string): Vector3?
		local d = school.Doors and school.Doors[name]
		return d and d.Position
	end
	local shedDoor = woods.JanitorShed and woods.JanitorShed.Door
	local out: { any } = {}
	local function add(v: any)
		if v ~= nil then
			table.insert(out, v)
		end
	end
	if stage == "Woods" then
		if anyoneHas("Cutters") then
			add(woods.Gate.Lock)
		elseif f.gateNoteRead then
			for _, at in f.cutterPlaces or {} do
				if not (f.cutterCleared and f.cutterCleared[at]) then -- (searched it all: not there)
					add(landmark(at))
				end
			end
			if not (f.shedOpen or anyoneHas("Key_Janitor")) then
				add(landmark("Cabin"))
			end
		else
			add(woods.NoticeBoard)
		end
	elseif stage == "Enter" then
		add(Vector3.new(0, 4, -72)) -- the front doors
	elseif stage == "Fuses" then
		if f.boilerOpen then
			add(school.FuseBox.Position)
		elseif anyoneHas("Key_Boiler") then
			add(door("BoilerDoor"))
		elseif f.shedOpen or anyoneHas("Key_Janitor") then
			add(shedDoor)
		else
			add(landmark("Cabin"))
		end
	elseif stage == "Generator" then
		add(school.Generator.Position)
	elseif stage == "Phone" or stage == "FindPhone" then
		if f.officeOpen or anyoneHas("Key_Principal") then
			add(school.Phone.Position)
		else
			add(door("PrincipalDoor"))
		end
	elseif stage == "Escape" then
		add(rescueVan)
	end
	return out
end

function Objectives.refresh()
	local stage = Objectives.stage
	if
		stage == "Woods"
		or stage == "Enter"
		or stage == "FindPhone"
		or stage == "Fuses"
		or stage == "Generator"
		or stage == "Phone"
	then
		local text = objectiveText(stage)
		if gs:GetAttribute("Objective") ~= text then
			gs:SetAttribute("Objective", text)
		end
		Game.Nights.setGoal(objectiveGoal(stage))
	end
	local side = nil
	local fn = Objectives.hooks.sideText
	if fn and stage ~= "None" then
		local ok, t = pcall(fn, stage)
		side = if ok and typeof(t) == "string" then t else nil
	end
	if gs:GetAttribute("SideObjective") ~= side then
		gs:SetAttribute("SideObjective", side)
	end
	Game.Nights.setMarkers(markers(stage))
end

-- Pickups -------------------------------------------------------------------------------------

local function makePrompt(parent: Instance, action: string, object: string, hold: number?)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold or 0.3
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

local function spawnCutters(cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "BoltCutters"
	local function p(size, offset, color, material)
		local part = Instance.new("Part")
		part.Size = size
		part.CFrame = cf * offset
		part.Color = color
		part.Material = material
		part.Anchored = true
		part.CanCollide = false
		part.Parent = m
		return part
	end
	local main = p(
		Vector3.new(0.35, 0.25, 3.2),
		CFrame.new(-0.3, 0, 0) * CFrame.Angles(0, math.rad(6), 0),
		Color3.fromRGB(170, 20, 20),
		Enum.Material.Rubber
	)
	p(
		Vector3.new(0.35, 0.25, 3.2),
		CFrame.new(0.3, 0, 0) * CFrame.Angles(0, math.rad(-6), 0),
		Color3.fromRGB(170, 20, 20),
		Enum.Material.Rubber
	)
	p(Vector3.new(0.6, 0.3, 1.2), CFrame.new(0, 0, -2.1), Color3.fromRGB(120, 120, 124), Enum.Material.Metal)
	m.PrimaryPart = main
	m:SetAttribute("Floating", true) -- dropped where someone fell; may rest on a body
	m.Parent = workspace
	track(m)
	local myToken = token
	makePrompt(main, "Take", "Bolt Cutters").Triggered:Connect(function(player)
		if myToken ~= token or not Game.Survivors.isAlive(player) or not m.Parent then
			return
		end
		m:Destroy()
		Game.Items.give(player, "Cutters")
		Net.Event:FireAllClients("Sfx", "Pickup", cf.Position, { Volume = 0.5 })
		notify(nil, player.DisplayName .. " has the bolt cutters. Head for the gate.", Color3.fromRGB(150, 220, 255))
		Objectives.refresh()
	end)
	return m
end

local function spawnFuse(cf: CFrame)
	local fuse = Instance.new("Part")
	fuse.Name = "Fuse"
	fuse.Shape = Enum.PartType.Cylinder
	fuse.Size = Vector3.new(1.5, 0.55, 0.55)
	fuse.CFrame = cf * CFrame.Angles(0, math.random() * 6, 0)
	fuse.Color = Color3.fromRGB(255, 150, 40)
	fuse.Material = Enum.Material.Neon
	fuse.Anchored = true
	fuse.CanCollide = false
	fuse.CastShadow = false
	local cap = Instance.new("Part")
	cap.Shape = Enum.PartType.Cylinder
	cap.Size = Vector3.new(1.7, 0.4, 0.4)
	cap.CFrame = fuse.CFrame
	cap.Color = Color3.fromRGB(150, 150, 150)
	cap.Material = Enum.Material.Metal
	cap.Anchored = true
	cap.CanCollide = false
	cap.Parent = fuse
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 40)
	light.Range = 6
	light.Brightness = 0.6
	light.Shadows = false
	light.Parent = fuse
	fuse.Parent = workspace
	track(fuse)
	local myToken = token
	makePrompt(fuse, "Take", "Fuse").Triggered:Connect(function(player)
		if myToken ~= token or not Game.Survivors.isAlive(player) or not fuse.Parent then
			return
		end
		fuse:Destroy()
		Game.Items.give(player, "Fuse")
		Game.Round.reward(player, Config.Rewards.Fuse, "Fuse")
		Net.Event:FireAllClients("Sfx", "Pickup", cf.Position, { Volume = 0.5 })
		notify(player, "Got a fuse. Fuse box: BOILER ROOM.", Color3.fromRGB(255, 170, 60))
	end)
	return fuse
end
Objectives.spawnFuse = spawnFuse

-- A dropped key: a small brass glint on the floor.
local function spawnKey(item: string, cf: CFrame)
	local key = Instance.new("Part")
	key.Name = "DroppedKey"
	key.Size = Vector3.new(0.9, 0.12, 0.35)
	key.CFrame = cf * CFrame.Angles(0, math.random() * 6, 0)
	key.Color = Color3.fromRGB(190, 160, 80)
	key.Material = Enum.Material.Metal
	key.Anchored = true
	key.CanCollide = false
	key:SetAttribute("Floating", true)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 150)
	light.Range = 4
	light.Brightness = 0.5
	light.Shadows = false
	light.Parent = key
	key.Parent = workspace
	track(key)
	local info = Config.Items[item]
	local myToken = token
	makePrompt(key, "Take", if info then info.Name else "Key").Triggered:Connect(function(player)
		if myToken ~= token or not Game.Survivors.isAlive(player) or not key.Parent then
			return
		end
		key:Destroy()
		Game.Items.give(player, item)
		Net.Event:FireAllClients("Sfx", "KeyJingle", cf.Position, { Volume = 0.5 })
		notify(
			player,
			"Picked up " .. (if info then info.Icon .. " " .. info.Name else item),
			Color3.fromRGB(255, 220, 150)
		)
		Objectives.refresh()
	end)
end

local function spawnCoins(points: { Vector3 }, count: number)
	local pool = table.clone(points)
	for _ = 1, math.min(count, #pool) do
		local i = math.random(1, #pool)
		local pos = table.remove(pool, i) :: Vector3
		-- A fold of dollar bills dropped on the floor (the currency is dollars), a paper band round
		-- it. The spawn points sit 1.2 above the floor: it lies on it.
		local coin = Instance.new("Part")
		coin.Name = "Cash"
		coin.Size = Vector3.new(1.25, 0.16, 0.6)
		coin.CFrame = CFrame.new(pos - Vector3.new(0, 1.2 - 0.08, 0)) * CFrame.Angles(0, math.random() * 6, 0)
		coin.Color = Color3.fromRGB(118, 146, 98)
		coin.Material = Enum.Material.Fabric
		coin.Anchored = true
		coin.CanCollide = false
		coin.CanQuery = false
		local band = Instance.new("Part")
		band.Name = "Band"
		band.Size = Vector3.new(0.22, 0.18, 0.62)
		band.CFrame = coin.CFrame
		band.Color = Color3.fromRGB(226, 220, 196)
		band.Material = Enum.Material.SmoothPlastic
		band.Anchored = true
		band.CanCollide = false
		band.CanQuery = false
		band.CanTouch = false
		band.Parent = coin
		-- (A touch zone bigger than the fold: feet pass over it rather than into it.)
		local zone = Instance.new("Part")
		zone.Name = "Pickup"
		zone.Size = Vector3.new(3, 3, 3)
		zone.CFrame = coin.CFrame + Vector3.new(0, 1.2, 0)
		zone.Transparency = 1
		zone.Anchored = true
		zone.CanCollide = false
		zone.CanQuery = false
		zone.Parent = coin
		coin.Parent = workspace
		track(coin)
		local taken = false
		zone.Touched:Connect(function(hit)
			if taken then
				return
			end
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player and Game.Survivors.isAlive(player) then
				taken = true
				coin:Destroy()
				Net.Event:FireClient(player, "Sfx", "Pickup", zone.Position, { Volume = 0.45 })
				Game.Round.reward(player, Config.Rewards.Coin, "Cash")
			end
		end)
	end
end

-- Gate ------------------------------------------------------------------------------------------

-- The two leaves swing on each client (server/Motion); made the first time the gate opens.
local gateHinges: { any }? = nil

local function resetGate()
	local gate = Game.Map.Woods.Gate
	if gateHinges then
		for _, h in gateHinges do
			h.set(0)
		end
	else
		gate.Left:PivotTo(gate.LeftClosed)
		gate.Right:PivotTo(gate.RightClosed)
	end
	for part, cf in chainHome do
		part.Anchored = true
		part.CanCollide = true
		part.CFrame = cf
		part.Transparency = 0
	end
	gate.Prompt.Enabled = true
	for _, leaf in { gate.Left, gate.Right } do
		for _, p in leaf:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide = true
			end
		end
	end
end

local function wakeMonster(myToken: number)
	-- The reveal plays first (players frozen), then it starts to move.
	local wake = Objectives.hooks.wake
	if wake then
		local ok, err = pcall(wake)
		if not ok then
			warn("[Objectives] wake cutscene failed:", err)
		end
	end
	if myToken ~= token then
		return
	end
	Game.Monster.activate()
	Net.Event:FireAllClients("Sting", "Awake")
	notify(nil, "A door slams somewhere inside. Then footsteps...", Color3.fromRGB(255, 80, 80))
	hook("onAwake")
end

local function openGate(player: Player)
	local gate = Game.Map.Woods.Gate
	gate.Prompt.Enabled = false
	Game.Items.take(player, "Cutters")
	player:SetAttribute("HasCutters", false)
	for part in chainHome do
		part.Anchored = false
	end
	Game.Noise.emit(gate.Position, 60, "Gate", player)
	Net.Event:FireAllClients("Sfx", "Gate", gate.Position)
	if not gateHinges then
		gateHinges = { Game.Motion.hinge(gate.Left, gate.LeftClosed), Game.Motion.hinge(gate.Right, gate.RightClosed) }
	end
	local hinges = gateHinges :: { any }
	hinges[1].to(math.rad(100), 2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	hinges[2].to(math.rad(-100), 2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	notify(nil, player.DisplayName .. " cut the chain! The gate creaks open...", Color3.fromRGB(230, 230, 230))
	Game.Round.reward(player, Config.Rewards.BoltCutters, "Cut the chain")
	setStage("Enter", objectiveText("Enter"))
	hook("onGateOpened", player)
	local myToken = token
	-- the monster wakes up once someone is inside (or after a while regardless).
	task.spawn(function()
		local start = os.clock()
		while myToken == token do
			local someoneInside = false
			for _, p in Game.Survivors.alivePlayers() do
				local r = Game.Survivors.root(p)
				if r and Game.Map.isInsideSchool(r.Position) then
					someoneInside = true
				end
			end
			if someoneInside or os.clock() - start > 90 then
				break
			end
			task.wait(0.5)
		end
		if myToken ~= token then
			return
		end
		setStage("FindPhone", objectiveText("FindPhone"))
		-- The weather turns as the doors swallow you: rain builds outside (client Rain).
		gs:SetAttribute("Rain", 1)
		Net.Event:FireAllClients("Sting", "Enter")
		hook("onEnter")
		task.wait(mode.MonsterActivateDelay)
		if myToken == token then
			wakeMonster(myToken)
		end
	end)
end

-- Power -----------------------------------------------------------------------------------------

local function setLights(on: boolean)
	for _, part in Game.Map.School.Lights do
		local light = part:FindFirstChildOfClass("SurfaceLight")
		local works = not part:GetAttribute("Broken")
		if light then
			light.Enabled = on and works
		end
		part.Material = if on and works then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if on and works then Color3.fromRGB(255, 236, 200) else Color3.fromRGB(150, 150, 140)
	end
	for _, g in CollectionService:GetTagged("PoweredGlow") do
		if g:IsA("BasePart") then
			g.Material = if on then Enum.Material.Neon else Enum.Material.Glass
			g.Color = if on then Color3.fromRGB(120, 200, 255) else Color3.fromRGB(60, 80, 90)
		end
	end
end

local function setChoke(holder: Player?)
	chokeHolder = holder
	local gen = Game.Map.School.Generator
	local lever, knob = gen.Choke, gen.ChokeKnob
	if not lever then
		return
	end
	local home = chokeHome[lever]
	if not home then
		return
	end
	local pull = if holder then CFrame.Angles(math.rad(55), 0, 0) else CFrame.new()
	local pivot = home * CFrame.new(0, -0.6, 0)
	local cf = pivot * pull * pivot:ToObjectSpace(home)
	lever.CFrame = cf
	if knob and chokeHome[knob] then
		knob.CFrame = pivot * pull * pivot:ToObjectSpace(chokeHome[knob])
	end
end

local function powerOn()
	local gen = Game.Map.School.Generator
	Objectives.powerOn = true
	gs:SetAttribute("PowerOn", true)
	gen.Prompt.Enabled = false
	if gen.ChokePrompt then
		gen.ChokePrompt.Enabled = false
	end
	setChoke(nil)
	gen.Status.Color = Color3.fromRGB(40, 255, 80)
	gen.Smoke.Enabled = true
	gen.Hum.Enabled = true
	Net.Event:FireAllClients("Sting", "PowerOn")
	task.spawn(function()
		-- Lights stutter on one by one.
		local lights = table.clone(Game.Map.School.Lights)
		for i = #lights, 2, -1 do
			local j = math.random(1, i)
			lights[i], lights[j] = lights[j], lights[i]
		end
		for _, part in lights do
			local light = part:FindFirstChildOfClass("SurfaceLight")
			if light and not part:GetAttribute("Broken") then
				light.Enabled = true
				part.Material = Enum.Material.Neon
				part.Color = Color3.fromRGB(255, 236, 200)
			end
			task.wait(0.06)
		end
		setLights(true)
	end)
	rewardAll(Config.Rewards.Generator, "Power restored")
	notify(nil, "Power's back. Try the phone in the PRINCIPAL'S OFFICE.", Color3.fromRGB(255, 240, 160))
	setStage("Phone", objectiveText("Phone"))
	hook("onPower")
	local phone = Game.Map.School.Phone
	local myToken = token
	task.spawn(function()
		local on = false
		while myToken == token and Objectives.stage == "Phone" do
			on = not on
			phone.Light.Color = if on then Color3.fromRGB(40, 255, 80) else Color3.fromRGB(20, 40, 20)
			task.wait(0.6)
		end
		phone.Light.Color = Color3.fromRGB(30, 30, 30)
	end)
end

-- Rescue ----------------------------------------------------------------------------------------

local function buildVan(): Model
	local m = Instance.new("Model")
	m.Name = "RescueVan"
	local function p(name, size, cf, color, material)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = cf
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Anchored = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = m
		return part
	end
	local white = Color3.fromRGB(220, 220, 220)
	local body = p("Body", Vector3.new(8, 7, 18), CFrame.new(0, 4.5, 0), white, Enum.Material.Metal)
	p("Cab", Vector3.new(7.8, 4, 5), CFrame.new(0, 3, -10.5), white, Enum.Material.Metal)
	p(
		"Windshield",
		Vector3.new(7, 2.6, 0.2),
		CFrame.new(0, 6.3, -8.1) * CFrame.Angles(math.rad(-20), 0, 0),
		Color3.fromRGB(30, 40, 50),
		Enum.Material.Glass
	)
	p("Stripe", Vector3.new(8.1, 1, 18.1), CFrame.new(0, 3.5, 0), Color3.fromRGB(190, 20, 20))
	local sign = p("Sign", Vector3.new(8.15, 2, 8), CFrame.new(0, 6, 2), white)
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Parent = sign
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "RESCUE"
		t.TextScaled = true
		t.Font = Enum.Font.GothamBlack
		t.TextColor3 = Color3.fromRGB(190, 20, 20)
		t.Parent = gui
	end
	for _, x in { -3.6, 3.6 } do
		for _, z in { -10, 6 } do
			local w = p(
				"Wheel",
				Vector3.new(1.2, 3, 3),
				CFrame.new(x, 1.5, z),
				Color3.fromRGB(20, 20, 20),
				Enum.Material.Rubber
			)
			w.Shape = Enum.PartType.Cylinder
		end
	end
	local red = p(
		"LightRed",
		Vector3.new(2.6, 0.8, 1.2),
		CFrame.new(-1.6, 8.4, -6),
		Color3.fromRGB(255, 20, 20),
		Enum.Material.Neon
	)
	local blue = p(
		"LightBlue",
		Vector3.new(2.6, 0.8, 1.2),
		CFrame.new(1.6, 8.4, -6),
		Color3.fromRGB(30, 80, 255),
		Enum.Material.Neon
	)
	for _, l in { red, blue } do
		local pl = Instance.new("PointLight")
		pl.Color = l.Color
		pl.Range = 40
		pl.Brightness = 3
		pl.Parent = l
	end
	for _, x in { -2.8, 2.8 } do
		local hl = p(
			"Headlight",
			Vector3.new(1.4, 0.8, 0.2),
			CFrame.new(x, 3, -13.1),
			Color3.fromRGB(255, 250, 220),
			Enum.Material.Neon
		)
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Front
		s.Range = 60
		s.Angle = 60
		s.Brightness = 3
		s.Parent = hl
	end
	p("Door", Vector3.new(6, 6, 0.3), CFrame.new(0, 4.2, 9.1), Color3.fromRGB(200, 200, 200), Enum.Material.Metal)
	m.PrimaryPart = body
	return m
end

local function escape(player: Player)
	if Objectives.stage ~= "Escape" or not Game.Survivors.isAlive(player) then
		return
	end
	player:SetAttribute("Status", "Escaped")
	Game.Data.addEscape(player)
	Game.Round.reward(player, Config.Rewards.Escape, "Escaped")
	Net.Event:FireAllClients("Feed", player.DisplayName .. " escaped!")
	Net.Event:FireClient(player, "Escaped", rescueVan)
	if player.Character then
		player.Character:Destroy()
	end
	Game.Round.checkEnd()
end

local function rescueArrives()
	local woods = Game.Map.Woods
	local van = buildVan()
	-- The road walks at y≈2 (terrain); the van's wheels sit on it.
	local stop = woods.RescueStop + Vector3.new(14, 2, 0)
	local startCF = CFrame.lookAt(stop + Vector3.new(420, 0, 0), stop)
	local endCF = CFrame.lookAt(stop, stop - Vector3.new(1, 0, 0))
	van:PivotTo(startCF)
	van.Parent = workspace
	rescueVan = van
	track(van)
	local myToken = token
	local driven = Instance.new("CFrameValue")
	driven.Value = startCF
	driven.Changed:Connect(function(v)
		if van.Parent then
			van:PivotTo(v)
		end
	end)
	track(driven)
	TweenService:Create(driven, TweenInfo.new(7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = endCF })
		:Play()
	-- Siren lights.
	task.spawn(function()
		local red, blue = van:FindFirstChild("LightRed") :: BasePart, van:FindFirstChild("LightBlue") :: BasePart
		local flip = false
		while myToken == token and van.Parent do
			flip = not flip
			red.Transparency = if flip then 0 else 0.8
			blue.Transparency = if flip then 0.8 else 0
			(red:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = flip;
			(blue:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = not flip
			task.wait(0.3)
		end
	end)
	Net.Event:FireAllClients("Sting", "Rescue", van)
	Game.Monster.setEnraged(true)
	setStage("Escape", "The RESCUE VAN is at the front gate! RUN!")
	gs:SetAttribute("Timer", 0)
	-- Headlights through the trees (players frozen while it pulls up).
	local cut = Objectives.hooks.rescue
	if cut then
		local ok, err = pcall(cut, van)
		if not ok then
			warn("[Objectives] rescue cutscene failed:", err)
		end
	end
	if myToken ~= token then
		return
	end
	local door = van:FindFirstChild("Door") :: BasePart
	local prompt = makePrompt(door, "Escape!", "Rescue Van", 0.2)
	prompt.MaxActivationDistance = 14
	prompt.Triggered:Connect(escape)
	notify(nil, "Sirens! The rescue van's at the front gate. GET OUT NOW!", Color3.fromRGB(120, 200, 255))
	gs:SetAttribute("Timer", mode.EscapeTime)
	task.spawn(function()
		local remaining = mode.EscapeTime
		while remaining > 0 and myToken == token and Objectives.stage == "Escape" do
			task.wait(1)
			remaining -= 1
			gs:SetAttribute("Timer", remaining)
		end
		if myToken ~= token or Objectives.stage ~= "Escape" then
			return
		end
		-- Anyone still inside is left behind. The door shuts first: nobody "escapes" in the
		-- moment before they're torn apart (that would mark an escaped survivor Dead).
		prompt.Enabled = false
		Game.Round.lastCall() -- the van's gone: nobody left behind gets back up
		for _, p in Game.Survivors.alivePlayers() do
			notify(p, "The rescue van left without you...", Color3.fromRGB(255, 60, 60))
			Net.Event:FireClient(p, "Caught", nil)
			task.delay(1.2, function()
				if myToken == token and p:GetAttribute("Status") == "Alive" then
					Game.Survivors.ripApart(p)
					Game.Round.onPlayerDied(p)
				end
			end)
		end
		task.delay(1.5, function()
			Game.Round.checkEnd(true)
		end)
	end)
end

local function callForHelp(player: Player)
	local phone = Game.Map.School.Phone
	phone.Prompt.Enabled = false
	Game.Round.reward(player, Config.Rewards.Phone, "Called for help")
	setStage("Survive", "Help's coming! SURVIVE until the van arrives")
	Net.Event:FireAllClients("PhoneCall", player.DisplayName)
	Game.Noise.emit(phone.Position, Config.Noise.Phone, "Phone", player)
	local myToken = token
	gs:SetAttribute("Timer", mode.RescueTime)
	task.spawn(function()
		-- The call (a cutscene), then it comes for the phone.
		local cut = Objectives.hooks.phoneCall
		if cut then
			local ok, err = pcall(cut, player)
			if not ok then
				warn("[Objectives] phone cutscene failed:", err)
			end
		else
			task.wait(2.5)
		end
		if myToken ~= token then
			return
		end
		Game.Monster.hunt(phone.Position)
		Net.Event:FireAllClients("Sting", "Hunt")
		hook("onCall", player)
		local remaining = mode.RescueTime
		while remaining > 0 and myToken == token do
			task.wait(1)
			remaining -= 1
			gs:SetAttribute("Timer", remaining)
		end
		if myToken == token then
			rescueArrives()
		end
	end)
end

-- The generator: choke + cord ------------------------------------------------------------------

local function chokeHeldFor(puller: Player): boolean
	local holder = chokeHolder
	if not holder or holder == puller or not Game.Survivors.isAlive(holder) then
		return false
	end
	local gen = Game.Map.School.Generator
	local r = Game.Survivors.root(holder)
	return r ~= nil and gen.Choke ~= nil and (r.Position - gen.Choke.Position).Magnitude < 9
end

local function pullCord(player: Player)
	local gen = Game.Map.School.Generator
	Game.Noise.emit(gen.Position, Config.Noise.GeneratorPull, "Generator", player)
	Net.Event:FireAllClients("Sfx", "Generator", gen.Position)
	local held = chokeHeldFor(player)
	local catches = held
	-- The last one alive has nobody to hold the choke: the solo fallback is to keep pulling.
	local solo = aliveCount() <= 1
	if not held then
		local chance = if solo then mode.ChokeCatchSolo or 0.45 else mode.ChokeCatchGroup or 0.25
		catches = math.random() < chance
	end
	if not catches then
		gen.Smoke.Enabled = true
		task.delay(0.8, function()
			if not Objectives.powerOn then
				gen.Smoke.Enabled = false
			end
		end)
		if not chokeWarned then
			chokeWarned = true
			notify(
				nil,
				if solo
					then "It floods. Nobody on the CHOKE: it'll only catch now and then. Keep pulling."
					else "It floods. Someone must hold the CHOKE open while it's pulled.",
				Color3.fromRGB(255, 200, 80)
			)
		else
			notify(
				player,
				if solo then "It coughs... and dies. Keep pulling." else "It coughs and dies. Someone hold the CHOKE.",
				Color3.fromRGB(255, 200, 80)
			)
		end
		return
	end
	pulls += 1
	if pulls >= mode.GeneratorPulls then
		powerOn()
	else
		gen.Smoke.Enabled = true
		task.delay(1.2, function()
			if not Objectives.powerOn then
				gen.Smoke.Enabled = false
			end
		end)
		notify(
			nil,
			string.format("It catches for a second... sputters... (%d/%d)", pulls, mode.GeneratorPulls),
			Color3.fromRGB(255, 200, 80)
		)
	end
end

-- Round lifecycle ---------------------------------------------------------------------------------

function Objectives.reset(difficulty)
	token += 1
	mode = difficulty
	for _, inst in spawned do
		if inst.Parent then
			inst:Destroy()
		end
	end
	table.clear(spawned)
	rescueVan = nil
	fusesInserted = 0
	pulls = 0
	chokeWarned = false
	setChoke(nil)
	Objectives.powerOn = false
	Objectives.flags.shedOpen = false
	Objectives.flags.boilerOpen = false
	Objectives.flags.officeOpen = false
	Objectives.flags.gateNoteRead = false
	gs:SetAttribute("PowerOn", false)
	gs:SetAttribute("Rain", 0)
	gs:SetAttribute("Timer", 0)
	gs:SetAttribute("FusesInserted", 0)
	gs:SetAttribute("FusesNeeded", mode.FusesNeeded)
	resetGate()

	local school = Game.Map.School
	setLights(false)
	local gen = school.Generator
	gen.Prompt.Enabled = true
	if gen.ChokePrompt then
		gen.ChokePrompt.Enabled = true
	end
	gen.Status.Color = Color3.fromRGB(120, 0, 0)
	gen.Smoke.Enabled = false
	gen.Hum.Enabled = false
	school.Phone.Prompt.Enabled = true
	school.Phone.Light.Color = Color3.fromRGB(30, 30, 30)
	for i, slot in school.FuseBox.Slots do
		slot.Transparency = 1
		local socket = slot.Parent:FindFirstChild("Slot" .. i) :: BasePart?
		if socket then
			socket.Transparency = if i <= mode.FusesNeeded then 0 else 1
		end
	end

	-- A couple of fuses lying about in the open (the rest are in containers, see Night1),
	-- never in the locked rooms.
	local pool = {}
	for _, s in school.FuseSpawns do
		local p = s.CFrame.Position
		local locked = s.Room == "Generator" or (s.Room == "Office" and p.Z < -46)
		if not locked then
			table.insert(pool, s)
		end
	end
	local usedRooms = {}
	for _ = 1, mode.FusesInOpen or 2 do
		for _ = 1, 12 do
			if #pool == 0 then
				break
			end
			local i = math.random(1, #pool)
			local s = table.remove(pool, i)
			if s and not usedRooms[s.Room] then
				usedRooms[s.Room] = true
				spawnFuse(s.CFrame)
				break
			end
		end
	end
	spawnCoins(school.CoinSpawns, 14)

	setStage("Woods", objectiveText("Woods"))
	hook("onReset")
	local myToken = token
	task.spawn(function()
		while myToken == token do
			task.wait(1)
			if myToken == token then
				Objectives.refresh()
			end
		end
	end)
end

function Objectives.stop()
	token += 1
	Objectives.stage = "None"
	setChoke(nil)
	Game.Nights.setMarkers(nil)
	gs:SetAttribute("Stage", "None")
	gs:SetAttribute("Objective", "")
	gs:SetAttribute("SideObjective", nil)
	gs:SetAttribute("StageTitle", nil)
	Game.Nights.setGoal(nil)
end

-- A player died: drop whatever they carried where they fell. (Coming back, a life to spare
-- (Round.isRespawning): they keep it all.)
local DROP_KEYS = { "Key_Janitor", "Key_Boiler", "Key_Principal" }

function Objectives.onPlayerDied(player: Player, position: Vector3?)
	if chokeHolder == player then
		setChoke(nil)
	end
	if Game.Round.isRespawning(player) then
		return
	end
	local fuses = Config.itemCount(player, "Fuse")
	local cutters = Config.has(player, "Cutters")
	local keys = {}
	for _, k in DROP_KEYS do
		if Config.has(player, k) then
			table.insert(keys, k)
			player:SetAttribute(Config.itemAttr(k), nil)
		end
	end
	player:SetAttribute("Fuses", 0)
	player:SetAttribute("HasCutters", false)
	if chokeHolder == player then
		setChoke(nil)
	end
	if not position or token == 0 then
		return
	end
	local ground = CFrame.new(position.X, position.Y - 2.2, position.Z)
	for i = 1, fuses do
		spawnFuse(ground * CFrame.new(i * 1.5 - 1.5, 0, 0))
	end
	if cutters then
		spawnCutters(ground * CFrame.new(0, 0, 2))
		notify(nil, player.DisplayName .. " dropped the bolt cutters!", Color3.fromRGB(150, 220, 255))
	end
	for i, k in keys do
		spawnKey(k, ground * CFrame.new(-1.2 * i, 0.05, -1.2))
		local info = Config.Items[k]
		notify(
			nil,
			player.DisplayName .. " dropped " .. (if info then info.Name else k) .. "!",
			Color3.fromRGB(255, 220, 150)
		)
	end
end

function Objectives.init(game_)
	Game = game_
	local gate = Game.Map.Woods.Gate
	for _, part in { gate.Chain, gate.Lock } do
		chainHome[part] = part.CFrame
	end
	gate.Prompt:SetAttribute("Needs", "Cutters") -- (without them, E says so at once: client/Needs)
	gate.Prompt.Triggered:Connect(function(player)
		if not Game.Survivors.isAlive(player) then
			return
		end
		if Config.has(player, "Cutters") then
			openGate(player)
		else
			Net.Event:FireAllClients("Sfx", "LockRattle", gate.Position, { Volume = 0.6 })
			notify(player, "Chained shut. Find BOLT CUTTERS: read the notice board.", Color3.fromRGB(255, 200, 120))
		end
	end)

	local school = Game.Map.School
	school.FuseBox.Prompt.Triggered:Connect(function(player)
		if not Game.Survivors.isAlive(player) or not Objectives.flags.boilerOpen then
			return -- (the boiler room is locked: you can't be in there)
		end
		local carried = Config.itemCount(player, "Fuse")
		local stage = Objectives.stage
		if stage ~= "Fuses" and stage ~= "Enter" and stage ~= "FindPhone" then
			notify(player, "The fuse box is already full.")
			return
		end
		if carried <= 0 then
			notify(
				player,
				string.format("Fuses in: %d/%d. Search the school for more.", fusesInserted, mode.FusesNeeded),
				Color3.fromRGB(255, 200, 120)
			)
			return
		end
		while carried > 0 and fusesInserted < mode.FusesNeeded do
			carried -= 1
			fusesInserted += 1
			local slot = school.FuseBox.Slots[fusesInserted]
			if slot then
				slot.Transparency = 0
			end
		end
		player:SetAttribute("Fuses", carried)
		gs:SetAttribute("FusesInserted", fusesInserted)
		Game.Noise.emit(school.FuseBox.Position, Config.Noise.FuseInsert, "Fuse", player)
		Net.Event:FireAllClients("Sfx", "Fuse", school.FuseBox.Position)
		if fusesInserted >= mode.FusesNeeded then
			school.Generator.Prompt.Enabled = true
			setStage("Generator", objectiveText("Generator"))
			notify(nil, "All fuses in! Now start the GENERATOR.", Color3.fromRGB(255, 200, 80))
		else
			Objectives.refresh()
		end
	end)

	-- Choke: hold E on the lever (it stays open only while held).
	local gen = school.Generator
	if gen.Choke then
		chokeHome[gen.Choke] = gen.Choke.CFrame
		if gen.ChokeKnob then
			chokeHome[gen.ChokeKnob] = gen.ChokeKnob.CFrame
		end
		local cp = Instance.new("ProximityPrompt")
		cp.ActionText = "Hold Choke"
		cp.ObjectText = "Generator choke"
		cp.HoldDuration = 60
		cp.MaxActivationDistance = 6
		cp.RequiresLineOfSight = false
		cp.KeyboardKeyCode = Enum.KeyCode.E
		cp.Parent = gen.Choke
		gen.ChokePrompt = cp
		cp.PromptButtonHoldBegan:Connect(function(player)
			if Game.Survivors.isAlive(player) and not Objectives.powerOn and Objectives.flags.boilerOpen then
				-- A second hand on the lever doesn't take it over (letting go would then drop the
				-- choke while the first holder is still on it).
				if chokeHeldFor(player) then
					return
				end
				setChoke(player)
				Net.Event:FireAllClients("Sfx", "Click", gen.Choke.Position, { Volume = 0.6, PlaybackSpeed = 0.6 })
				if Objectives.stage == "Generator" then
					notify(
						player,
						if aliveCount() <= 1
							then "Alone, you can't hold it and pull. Just keep pulling."
							else "Holding the choke. Don't let go while someone pulls.",
						Color3.fromRGB(255, 220, 150)
					)
				end
			end
		end)
		cp.PromptButtonHoldEnded:Connect(function(player)
			if chokeHolder == player then
				setChoke(nil)
			end
		end)
	end
	gen.Prompt.MaxActivationDistance = 6.5

	gen.Prompt.Triggered:Connect(function(player)
		if not Game.Survivors.isAlive(player) or Objectives.powerOn or not Objectives.flags.boilerOpen then
			return
		end
		if Objectives.stage ~= "Generator" then
			notify(
				player,
				string.format("It won't start without fuses. Fuse box: %d/%d", fusesInserted, mode.FusesNeeded),
				Color3.fromRGB(255, 200, 120)
			)
			return
		end
		pullCord(player)
	end)

	school.Phone.Prompt.Triggered:Connect(function(player)
		if not Game.Survivors.isAlive(player) or not Objectives.flags.officeOpen then
			return
		end
		if not Objectives.powerOn then
			Net.Event:FireAllClients("Sfx", "Click", school.Phone.Position, { Volume = 0.5 }) -- (the cradle)
			if Objectives.stage == "FindPhone" then
				-- The reason for everything after: no power, no phone.
				notify(
					nil,
					player.DisplayName .. " picked up the phone. Dead: no dial tone. The POWER's out.",
					Color3.fromRGB(255, 210, 150)
				)
				setStage("Fuses", objectiveText("Fuses"))
			else
				notify(player, "No dial tone... the power is out.", Color3.fromRGB(255, 200, 120))
			end
			return
		end
		if Objectives.stage == "Phone" then
			callForHelp(player)
		else
			notify(player, "Help is already on the way. Hang on!", Color3.fromRGB(200, 220, 255))
		end
	end)
end

-- Studio playtest automation only (see Main's GigglesDebug hook; Night1 adds more).
Objectives.debug = {
	openGate = function(player: Player)
		openGate(player)
	end,
	powerOn = function()
		powerOn()
	end,
	callForHelp = function(player: Player)
		callForHelp(player)
	end,
	wake = function()
		task.spawn(wakeMonster, token)
	end,
	rescue = function()
		task.spawn(rescueArrives)
	end,
	fuses = function()
		fusesInserted = mode.FusesNeeded - 1
		Game.Items.give(Players:GetPlayers()[1], "Fuse")
		return fusesInserted
	end,
	choke = function(player: Player, on: any)
		setChoke(if on == false then nil else player)
		return chokeHolder and chokeHolder.Name
	end,
	pull = function(player: Player)
		pullCord(player)
		return pulls
	end,
}

return Objectives
