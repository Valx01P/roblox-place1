-- ModuleScript → Server.Nights.Night4.Objectives
-- Night 4's stages, pickups, prompts, cars, cutscenes and the escape.
--
-- PART 1 — THE LAKE ROAD (free driving, Dad's station wagon)
--   Drive      Route 9 south toward Camp Sundown
--   Detour     the Route 9 bridge is out (the camp is right there across the creek): round by
--              the logging road; the fire tower's map shows the back way and which of the two
--              back roads has a tree down this round
--   BackRoad   to the camp's staff gate in the ridge
--   Gate       chained: bolt cutters (somewhere at the gas station, the motel or the RV park —
--              or the ranger's tool bag at the Forest Service wreck back down the camp road,
--              in the woods where something big lives: Bigfoot.luau)
--   CampRoad   in through the gate — and a tree comes down across the road. Sunny.
-- PART 2 — CAMP SUNDOWN (on foot; the PA keeps the rules, see Rules.luau)
--   Camp       get the camp truck going, in any order, with friends in parallel:
--                keys    office key → the director's upstairs office → the wall safe's code
--                        (each team cabin's colour-war number, in the standings' order)
--                fuel    the gas can in the boathouse (padlocked: its key, or crank the bay door
--                        up from the dock) — or, with the power on, fill one at the garage pump
--                door    the garage door: the opener (power), two people lifting, or the jack
--                power   fuses in the lodge's boiler room, then the generator (one on the choke,
--                        one on the cord; alone, wedge the choke and be quick)
--              (the director's lawn gnomes wake when the safe opens or the PA dies, the
--              cabins' pair when someone reads a banner: Gnomes.luau)
--   Tree       drive the truck to the fallen tree, winch it off the road (loud)
--   Escape     out the staff gate and west down County Road 12 with the killer running you down,
--              through the county gate (cutters or Walt's keyring), off the edge of the map
--
-- Car glue: Server.Vehicles.FreeCar (another module; required in a pcall). Without it the cars
-- are props and a "Drive on" prompt moves the party along the road instead.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night4)
local Kit = require(script.Parent.Kit)
local Sunny = require(script.Parent.Sunny)
local Rules = require(script.Parent.Rules)
local Dogs = require(script.Parent.Dogs)
local Bigfoot = require(script.Parent.Bigfoot)
local Gnomes = require(script.Parent.Gnomes)
local World = require(script.Parent.World)
local Locals = require(script.Parent.Locals)

local Objectives = {}

local Game
local data: { [string]: any } = {}
local diff: any = nil
local L = Shared.Layout
local O = L.Origin
local GROUP = "Night4"
local PALE = Color3.fromRGB(214, 206, 186)
local WARN = Color3.fromRGB(255, 196, 120)
local GOOD = Color3.fromRGB(190, 240, 170)
local gs = Net.gameState()

local token = 0
local roundFolder: Folder
local stage = "None"
local part = 0
local hinted: { [string]: boolean } = {}
local coinList: { BasePart } = {}
-- key item → { opts = its Search opts, base = locked line, extra = more after it, state }
local keyedLocks: { [string]: { [string]: any } } = {}

local FreeCar: any = nil
local wagon: any = nil -- FreeCar handle (Part 1)
local truck: any = nil -- FreeCar handle (finale)
local wagonProp: Model? = nil -- fallback props without FreeCar
local truckProp: Model? = nil

local S: { [string]: any } = {} -- round state

local ITEM_NAMES = {
	TruckKeys = "the truck keys",
	JerryCan = "a gas can",
	OfficeKey = "the office key",
	InfirmaryKey = "the cabinet key",
	BoathouseKey = "the boathouse key",
	Cutters = "bolt cutters",
	Fuse = "a fuse",
}

local TEAMS = { "Red", "Blue", "Green", "Gold" }

-- Must-find things go where you'd think to look ---------------------------------------------------------
-- The bolt cutters, each key and each fuse is in a named place this round (said when you find what
-- it opens: the chained gate, a locked door, the empty fuse box), and only in that place's obvious
-- containers. Walk into one of those places while it's still wanted and you think where in there.
-- `rooms`: out.Indoors names (a name also matches "<name>_n"); `labels`: container labels.
type Spot = { area: string, name: string, labels: { string }, rooms: { string }, thought: string }
local CUTTER_SPOTS: { [string]: Spot } = {
	Gas = {
		area = "Gas",
		name = "the gas station",
		labels = { "Toolbox", "Storeroom shelf" },
		rooms = { "Gas" },
		thought = "A gas station. If there are bolt cutters, they're in the toolbox or out back on the storeroom shelf.",
	},
	Motel = {
		area = "Motel",
		name = "the motel",
		labels = { "Front desk" },
		rooms = { "Motel" },
		thought = "The motel. Whatever tools they kept would be behind the front desk.",
	},
	RV = {
		area = "RV",
		name = "the RV park",
		labels = { "Host booth drawer", "Cabinet" },
		rooms = { "RV" },
		thought = "The RV park. The host's booth, or the cabinets in the trailers.",
	},
}
local KEY_SPOTS: { [string]: { Spot } } = {
	OfficeKey = {
		{
			area = "Lodge",
			name = "the lodge",
			labels = { "Records desk", "Staff footlocker" },
			rooms = { "Lodge", "LodgeUp" },
			thought = "The lodge. A staff key would be in the records desk, or that footlocker upstairs.",
		},
		{
			area = "Mess",
			name = "the mess hall",
			labels = { "Kitchen drawers" },
			rooms = { "Mess" },
			thought = "The mess hall. If the cook had a key, it's in the kitchen drawers.",
		},
		{
			area = "Infirmary",
			name = "the infirmary",
			labels = { "Nurse's desk" },
			rooms = { "Infirmary" },
			thought = "The infirmary. The nurse's desk, if anywhere.",
		},
		{
			area = "Cabin",
			name = "the counselors' cabins",
			labels = { "Counselor's desk" },
			rooms = { "Counselors" },
			thought = "A counselor's cabin. They'd keep a key in their desk.",
		},
	},
	InfirmaryKey = {
		{
			area = "Cabin",
			name = "the counselors' cabins",
			labels = { "Counselor's desk", "Dresser" },
			rooms = { "Counselors" },
			thought = "A counselor's cabin. The desk or the dresser: that's where a small key would be.",
		},
		{
			area = "Lodge",
			name = "the lodge",
			labels = { "Records desk", "Staff footlocker" },
			rooms = { "Lodge", "LodgeUp" },
			thought = "The lodge. The records desk, or the staff footlocker upstairs.",
		},
		{
			area = "Mess",
			name = "the mess hall",
			labels = { "Kitchen drawers" },
			rooms = { "Mess" },
			thought = "The mess hall. Somewhere in the kitchen drawers, maybe.",
		},
	},
	BoathouseKey = {
		{
			area = "Director",
			name = "the director's house",
			labels = { "Bureau", "Hall chest", "Kitchen cupboard" },
			rooms = { "Director", "DirectorUp" },
			thought = "His house. A key would be in the bureau, the hall chest or a kitchen cupboard.",
		},
		{
			area = "Lodge",
			name = "the lodge",
			labels = { "Records desk", "Lost & found" },
			rooms = { "Lodge", "LodgeUp" },
			thought = "The lodge. The records desk, or the lost and found by the door.",
		},
		{
			area = "Mess",
			name = "the mess hall",
			labels = { "Kitchen drawers" },
			rooms = { "Mess" },
			thought = "The mess hall. The kitchen drawers.",
		},
	},
}
-- Spare fuses: wherever they kept tools.
local FUSE_SPOTS: { Spot } = {
	{
		area = "Garage",
		name = "the garage",
		labels = { "Parts shelf", "Toolbox", "Workbench drawers" },
		rooms = { "Garage" },
		thought = "The garage. Fuses would be on the parts shelf, the workbench, or in a toolbox.",
	},
	{
		area = "Lodge",
		name = "the lodge workshop",
		labels = { "Workbench", "Parts shelf" },
		rooms = { "LodgeBasement" },
		thought = "The workshop under the lodge. The workbench or that parts shelf.",
	},
	{
		area = "Barn",
		name = "the barn",
		labels = { "Craft cupboard", "Paint shelf" },
		rooms = { "Barn" },
		thought = "The barn. The craft cupboard, or the paint shelf.",
	},
	{
		area = "Mess",
		name = "the mess kitchen",
		labels = { "Kitchen drawers", "Pot shelf" },
		rooms = { "Mess" },
		thought = "The mess kitchen. A fuse could be in a drawer, or up on the pot shelf.",
	},
}

-- Basics ----------------------------------------------------------------------------------------------

local function W(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

local function sfx(name: string, pos: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, pos, props)
end

local function notify(p: Player?, text: string, color: Color3?)
	Game.Nights.notify(p, text, color or PALE)
end

local function hintOnce(key: string, p: Player?, text: string, color: Color3?)
	local k = key .. (if p then tostring(p.UserId) else "")
	if hinted[k] then
		return
	end
	hinted[k] = true
	notify(p, text, color)
end

local function alive(p: Player): boolean
	return Game.Survivors.isAlive(p)
end

local function rootOf(p: Player): BasePart?
	return Game.Survivors.root(p)
end

local function has(p: Player, item: string): boolean
	return Game.Items.has(p, item)
end

local function seated(p: Player): boolean
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

local function shuffle(list: { any }): { any }
	local t = table.clone(list)
	for i = #t, 2, -1 do
		local j = math.random(1, i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

local function flatDist(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function P(name: string): any
	return data.Parts and data.Parts[name]
end

local function Sp(name: string): CFrame?
	return data.Spots and data.Spots[name]
end

local function partOf(x: any): BasePart?
	if typeof(x) ~= "Instance" then
		return nil
	end
	if x:IsA("BasePart") then
		return x
	elseif x:IsA("Model") then
		return x.PrimaryPart or x:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

-- Ground (terrain or parts) under a world point.
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
local function floorAt(pos: Vector3): Vector3?
	local ignore: { Instance } = {}
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(ignore, pl.Character)
		end
	end
	local m = Game.Monster.model()
	if m then
		table.insert(ignore, m)
	end
	table.insert(ignore, roundFolder)
	floorParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), floorParams)
	return hit and hit.Position
end

local function groundCF(x: number, z: number, face: Vector2?): CFrame
	local g = Kit.ground(x, z)
	local f = face or Vector2.new(0, -1)
	return CFrame.lookAt(g, g + Vector3.new(f.X, 0, f.Y))
end

-- Anyone alive within `r` studs (flat) of world point `p`? Returns the first one.
local function anyNear(p: Vector3, r: number, footOnly: boolean?): Player?
	for _, pl in Game.Survivors.alivePlayers() do
		local root = rootOf(pl)
		if root and flatDist(root.Position, p) < r and not (footOnly and seated(pl)) then
			return pl
		end
	end
	return nil
end

local function stopAt(name: string): Vector3
	local s = L.Stops[name]
	local v = s.pos or s.a
	return W(v.X, L.Ground, v.Y)
end

local function campAt(name: string): Vector3
	local s = L.Camp[name]
	local v = s.pos or s.a
	return W(v.X, L.Ground, v.Y)
end

local function inCampPocket(pos: Vector3): boolean
	local x, z = pos.X - O.X, pos.Z - O.Z
	return x > -1140 and x < 640 and z < -275 and z > -1020
end

-- Prompts -----------------------------------------------------------------------------------------

local function prompt(parent: Instance, action: string, object: string, hold: number?, dist: number?): ProximityPrompt
	local pr = Kit.prompt(parent, action, object, hold, dist)
	pr:SetAttribute("Night", GROUP)
	return pr
end

-- A held prompt (it never completes; holders are tracked). Returns { prompt, holders, count() }.
local function heldPrompt(parent: Instance, action: string, object: string, dist: number?)
	local pr = prompt(parent, action, object, 9999, dist or 8)
	local h = { prompt = pr, holders = {} :: { [Player]: number } }
	function h.count(): number
		local n = 0
		for p in h.holders do
			if alive(p) and p.Parent then
				local r = rootOf(p)
				if r and (r.Position - (partOf(parent) or r).Position).Magnitude < (dist or 8) + 4 then
					n += 1
				else
					h.holders[p] = nil
				end
			else
				h.holders[p] = nil
			end
		end
		return n
	end
	pr.PromptButtonHoldBegan:Connect(function(p)
		if alive(p) then
			h.holders[p] = os.clock()
		end
	end)
	pr.PromptButtonHoldEnded:Connect(function(p)
		h.holders[p] = nil
	end)
	function h.reset()
		table.clear(h.holders)
	end
	return h
end

-- Pickups ----------------------------------------------------------------------------------------------

local function itemModel(item: string, cf: CFrame): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = item
	local function piece(size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
		local p = Kit.part(m, size, cf * offset, color, mat, { CanCollide = false })
		if shape then
			p.Shape = shape
		end
		return p
	end
	local main: BasePart
	if item == "JerryCan" then
		main =
			piece(Vector3.new(1.0, 1.6, 1.6), CFrame.new(0, 0.8, 0), Color3.fromRGB(150, 36, 28), Enum.Material.Metal)
		piece(Vector3.new(0.25, 0.4, 0.25), CFrame.new(0.3, 1.75, -0.5), Kit.C.Iron, Enum.Material.Metal)
		piece(Vector3.new(0.3, 0.25, 0.9), CFrame.new(0, 1.72, 0.15), Color3.fromRGB(120, 30, 24), Enum.Material.Metal)
	elseif item == "Cutters" then
		main =
			piece(Vector3.new(0.3, 0.3, 2.6), CFrame.new(0, 0.15, 0), Color3.fromRGB(160, 40, 34), Enum.Material.Metal)
		piece(Vector3.new(0.35, 0.3, 0.7), CFrame.new(0, 0.15, -1.55), Kit.C.Steel, Enum.Material.Metal)
	elseif item == "Fuse" then
		main = piece(
			Vector3.new(0.4, 0.4, 1.0),
			CFrame.new(0, 0.2, 0) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(214, 200, 160),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
	else
		-- Keys: a ring and a tag.
		main = piece(
			Vector3.new(0.08, 0.6, 0.6),
			CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.Chrome,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		piece(Vector3.new(0.3, 0.06, 0.9), CFrame.new(0.2, 0.04, 0.5), Kit.C.Steel, Enum.Material.Metal)
		piece(
			Vector3.new(0.5, 0.05, 0.35),
			CFrame.new(-0.35, 0.03, -0.3),
			if item == "TruckKeys" then Kit.C.SunYellow else Kit.C.Paper,
			Enum.Material.SmoothPlastic
		)
	end
	m.PrimaryPart = main
	m.Parent = roundFolder
	return m, main
end

local function spawnItem(item: string, cf: CFrame, n: number?): (Model, ProximityPrompt)
	local m, main = itemModel(item, cf)
	local pr = prompt(main, "Take", (Config.Items[item] and Config.Items[item].Name) or item, 0.4, 7)
	local taken = false
	pr.Triggered:Connect(function(p)
		if taken or not alive(p) then
			return
		end
		taken = true
		m:Destroy()
		Game.Items.give(p, item, n or 1)
		local isKey = string.find(string.lower(item), "key") ~= nil
		sfx(if isKey then "KeyJingle" else "Pickup", main.Position, { Volume = 0.8 })
		notify(p, "Took " .. (ITEM_NAMES[item] or item) .. ".", GOOD)
	end)
	return m, pr
end

local function spawnCoins(points: { Vector3 }, n: number)
	for _, pos in shuffle(points) do
		if n <= 0 then
			break
		end
		n -= 1
		local floor = floorAt(pos + Vector3.new(0, 0.5, 0)) or pos
		local coin = Instance.new("Part")
		coin.Name = "Coin"
		coin.Shape = Enum.PartType.Cylinder
		coin.Size = Vector3.new(0.16, 1.1, 1.1)
		coin.CFrame = CFrame.new(floor + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, math.random() * 6, math.rad(90))
		coin.Color = Color3.fromRGB(214, 170, 60)
		coin.Material = Enum.Material.Foil
		coin.Anchored = true
		coin.CanCollide = false
		coin.Parent = roundFolder
		CollectionService:AddTag(coin, "Coin")
		table.insert(coinList, coin)
	end
end

local function collectCoins()
	for i = #coinList, 1, -1 do
		local coin = coinList[i]
		if not coin.Parent then
			table.remove(coinList, i)
			continue
		end
		for _, p in Game.Survivors.alivePlayers() do
			local r = rootOf(p)
			if r then
				local d = coin.Position - r.Position
				if Vector2.new(d.X, d.Z).Magnitude < 3.4 and math.abs(d.Y) < 4.5 then
					coin:Destroy()
					table.remove(coinList, i)
					Game.Round.reward(p, Config.Rewards.Coin, "Coin")
					break
				end
			end
		end
	end
end

-- Drop everything a player carried where they fell (somewhere reachable if that's the lake).
local function dropAll(p: Player, pos: Vector3?)
	local hiding = Game.Survivors.lockerOf(p)
	pos = if hiding then hiding.Exit.Position else pos
	local at = pos and floorAt(pos)
	if at and select(1, World.waterAt(at.X - O.X, at.Z - O.Z)) ~= nil then
		at = nil
	end
	for _, item in { "TruckKeys", "JerryCan", "OfficeKey", "InfirmaryKey", "BoathouseKey", "Cutters", "Fuse" } do
		local n = Config.itemCount(p, item)
		if n > 0 then
			Game.Items.take(p, item, n)
			local spot = at
			if not spot then
				local fallback = if part >= 2 then campAt("Parade") else stopAt("BackGate")
				spot = floorAt(fallback + Vector3.new(0, 4, 0)) or fallback
			end
			local jitter = Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1) * 1.5
			spawnItem(item, CFrame.new(spot + jitter) * CFrame.Angles(0, math.random() * 6, 0), n)
		end
	end
end

-- Held props ---------------------------------------------------------------------------------------

local function registerProps()
	local Items = Game.Items
	Items.registerProp("JerryCan", function(character, hand)
		local _, piece = Items.prop(character, "JerryCan", hand, CFrame.new(0, -0.9, 0))
		piece("Can", Vector3.new(0.6, 1.1, 1.0), CFrame.new(), Color3.fromRGB(150, 36, 28), Enum.Material.Metal)
		piece("Spout", Vector3.new(0.18, 0.3, 0.18), CFrame.new(0, 0.7, -0.35), Kit.C.Iron, Enum.Material.Metal)
	end)
	for _, key in { "TruckKeys", "OfficeKey", "InfirmaryKey", "BoathouseKey" } do
		Items.registerProp(key, function(character, hand)
			local _, piece = Items.prop(character, key, hand, CFrame.new(0, -0.45, -0.1))
			piece(
				"Ring",
				Vector3.new(0.06, 0.4, 0.4),
				CFrame.new(),
				Kit.C.Chrome,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
			piece("Key", Vector3.new(0.05, 0.6, 0.16), CFrame.new(0, -0.35, 0), Kit.C.Steel, Enum.Material.Metal)
			piece(
				"Tag",
				Vector3.new(0.04, 0.3, 0.45),
				CFrame.new(0, 0.1, 0.3),
				if key == "TruckKeys" then Kit.C.SunYellow else Kit.C.Paper,
				Enum.Material.SmoothPlastic
			)
		end)
	end
end

-- Cars -------------------------------------------------------------------------------------------------

local function carTemplate(): Model?
	local t = Kit.template("Cars/FamilyCar")
	return if t and t:IsA("Model") then t else nil
end

local function roadCheckpoints(): { CFrame }
	local list = {}
	for _, name in { "Start", "JunctionA", "ForkB", "ForkC" } do
		local s = L.Stops[name]
		local pos = s.pos
		local d, _, _, tan = World.roadNearest(pos.X, pos.Y)
		local f = tan or Vector2.new(0, -1)
		local _ = d
		table.insert(list, groundCF(pos.X, pos.Y, f) + Vector3.new(0, 0.5, 0))
	end
	for _, name in { "Check_Gas", "Check_Motel", "Check_Tower", "Check_RV" } do
		local cf = Sp(name)
		if cf then
			table.insert(list, cf)
		end
	end
	return list
end

local function call(car: any, fn: string, ...): any
	if not car or typeof(car[fn]) ~= "function" then
		return nil
	end
	local ok, res = pcall(car[fn], ...)
	if not ok then
		warn("[Night4] FreeCar." .. fn .. " failed:", res)
		return nil
	end
	return res
end

local function carModel(car: any): Model?
	if not car then
		return nil
	end
	local ok, m = pcall(function()
		return car.Model
	end)
	return if ok and typeof(m) == "Instance" then m else nil
end

local function carPos(car: any): Vector3?
	local p = call(car, "position")
	if typeof(p) == "Vector3" then
		return p
	end
	local m = carModel(car)
	return m and m:GetPivot().Position
end

local function occupants(car: any): { Player }
	local o = call(car, "occupants")
	return if typeof(o) == "table" then o else {}
end

local function setRadio(car: any, station: number)
	local m = carModel(car)
	if m then
		m:SetAttribute("N4Station", station)
		m:SetAttribute("N4RadioT0", workspace:GetServerTimeNow())
	end
end

-- A part-built-free prop copy of the wagon (no FreeCar): anchored, scripts stripped.
local function propCar(cf: CFrame, name: string): Model?
	local m = Kit.store("Cars/FamilyCar", roundFolder, cf)
	if m then
		m.Name = "N4" .. name
	end
	return m
end

local function boardAll(car: any)
	local list = Game.Nights.participants()
	for i, p in list do
		if alive(p) and not seated(p) then
			call(car, "board", p, if i == 1 then nil else nil)
		end
	end
end

local function spawnWagon()
	local s = L.Stops.Start
	local cf = groundCF(s.pos.X, s.pos.Y, s.face)
	local tpl = carTemplate()
	if FreeCar and tpl then
		local ok, car = pcall(FreeCar.spawn, tpl, cf, {
			group = GROUP,
			parent = roundFolder,
			offroadMult = 0.6,
			engineOn = true,
			respawnPoints = roadCheckpoints(),
			noiseScale = 1,
			onSink = function(_car, who)
				notify(
					nil,
					"The wagon went into the water" .. (if who and #who > 0 then " with everyone in it." else "."),
					WARN
				)
			end,
			onBoard = function(car2, p)
				if part == 1 then
					hintOnce("radio", p, "R · the radio still works.", PALE)
				end
				local _ = car2
			end,
		})
		if ok and car then
			wagon = car
			setRadio(car, 1)
			local m = carModel(car)
			if m then
				m.Name = "N4Wagon" -- (Night 1's client looks for "FamilyCar" under Map)
				m:SetAttribute("N4Car", "Wagon")
			end
			return
		end
		warn("[Night4] FreeCar.spawn failed:", car)
	end
	-- No drivable car: a prop that moves the party on when asked.
	wagonProp = propCar(cf, "Wagon")
	local main = wagonProp and partOf(wagonProp)
	if main then
		local pr = prompt(main, "Drive on", "Dad's wagon", 1.2, 14)
		pr.Triggered:Connect(function(p)
			if alive(p) then
				Objectives.driveOn()
			end
		end)
	end
end

local function spawnTruck()
	local spot = Sp("TruckSpot")
	if not spot then
		local g = campAt("Garage")
		spot = CFrame.lookAt(g, g + Vector3.new(0, 0, -1))
	end
	local tpl = carTemplate()
	if FreeCar and tpl then
		local ok, car = pcall(FreeCar.spawn, tpl, spot, {
			group = GROUP,
			parent = roundFolder,
			offroadMult = 0.75,
			fuel = 0,
			engineOn = false,
			locked = true,
			respawnPoints = { spot, groundCF(L.Camp.BackLot.pos.X, L.Camp.BackLot.pos.Y, Vector2.new(-1, 0.3).Unit) },
			noiseScale = 1.4,
			onSink = function()
				notify(nil, "The camp truck is in the water.", WARN)
			end,
		})
		if ok and car then
			truck = car
			local m = carModel(car)
			if m then
				m.Name = "N4Truck"
				m:SetAttribute("N4Car", "Truck")
				m:SetAttribute("N4Station", 0)
				-- The camp's own: faded green paint where the model allows it.
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and d.Name:lower():find("body") then
						d.Color = Color3.fromRGB(64, 84, 60)
					end
				end
			end
			Sunny.setCar(function()
				return truck
			end)
			return
		end
		warn("[Night4] FreeCar.spawn (truck) failed:", car)
	end
	truckProp = propCar(spot, "CampTruck")
end

local function truckPart(): BasePart?
	return partOf(carModel(truck) or truckProp)
end

-- Fallback driving: each "Drive on" moves the party to the next stop down the road.
local DRIVE_LEGS = { "Gas", "Motel", "WashedBridge", "TimberBridge", "Tower", "RV", "ForkC", "BackGate", "Cutoff" }
function Objectives.driveOn()
	if part ~= 1 or not wagonProp then
		return
	end
	S.leg = (S.leg or 0) + 1
	local name = DRIVE_LEGS[math.min(S.leg, #DRIVE_LEGS)]
	local s = L.Stops[name]
	local at = s.pos or s.a
	if name == "Cutoff" then
		Objectives.cutoff(false)
		return
	end
	local d, _, cp, tan = World.roadNearest(at.X, at.Y)
	local _ = d
	local c = cp or at
	local cf = groundCF(c.X, c.Y, tan)
	wagonProp:PivotTo(cf)
	for i, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r and p.Character then
			p.Character:PivotTo(cf * CFrame.new((i - 2.5) * 3, 3, 8))
		end
	end
	notify(nil, "You drive on toward " .. name .. ".", PALE)
end

-- Map pieces ---------------------------------------------------------------------------------------------

-- Two gate leaves swinging open on their hinge posts.
local gates: { [string]: any } = {}
local function setupGate(name: string)
	local model = P(name)
	if not model then
		return
	end
	local g = { leaves = {} }
	for _, side in { "L", "R" } do
		local leaf = model:FindFirstChild("Leaf" .. side)
		local hinge = Sp(name .. "Hinge" .. side)
		if leaf and hinge then
			table.insert(g.leaves, { h = Game.Motion.hinge(leaf, hinge), sign = if side == "L" then 1 else -1 })
		end
	end
	g.chain = P(name .. "Chain")
	if g.chain then
		g.chainHome = g.chain.CFrame
		g.chainParent = g.chain.Parent
	end
	gates[name] = g
end

local function gateOpen(name: string, instant: boolean?)
	local g = gates[name]
	if not g or g.open then
		return
	end
	g.open = true
	for _, l in g.leaves do
		if instant then
			l.h.set(math.rad(95) * l.sign)
		else
			l.h.to(math.rad(95) * l.sign, 2.2)
		end
	end
	if g.chain then
		g.chain.Parent = nil
	end
	local c = partOf(P(name))
	if c and not instant then
		sfx("N4Creak", c.Position, { Volume = 1, PlaybackSpeed = 0.7 })
	end
end

local function gateReset(name: string)
	local g = gates[name]
	if not g then
		return
	end
	g.open = false
	for _, l in g.leaves do
		l.h.set(0)
	end
	if g.chain then
		g.chain.Parent = g.chainParent
		g.chain.CFrame = g.chainHome
	end
end

-- The cut-off tree: a big pine standing by the camp road, felled across it at the cut-off.
local function buildCutoffTree()
	local c = L.Stops.Cutoff.pos
	local _, _, cp, tan = World.roadNearest(c.X, c.Y)
	local centre = cp or c
	local t = tan or Vector2.new(1, -0.18).Unit
	local side = Vector2.new(-t.Y, t.X) -- the north side of the road
	local baseL = centre + side * (L.Roads.CampRoad.half + 9)
	local base = Kit.ground(baseL.X, baseL.Y)
	local m = Instance.new("Model")
	m.Name = "CutoffTree"
	-- The stump and the verge boulders stay put (their own model): the fall hinges `m`, the whole
	-- model, so anything in it would swing with the trunk (the far verge's boulders under the road,
	-- the near one's up into the air).
	local rocks = Instance.new("Model")
	rocks.Name = "CutoffRocks"
	local trunkLen = 46
	local trunk = Kit.part(
		m,
		Vector3.new(trunkLen, 3.4, 3.4),
		CFrame.new(base + Vector3.new(0, trunkLen / 2 - 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.LogDark,
		Enum.Material.Wood,
		{ Name = "Trunk" }
	)
	trunk.Shape = Enum.PartType.Cylinder
	for i = 1, 5 do
		local y = 16 + i * 5
		local r = 11 - i * 1.6
		for k = 0, 1 do
			Kit.wedge(
				m,
				Vector3.new(1.2, 8, r),
				CFrame.new(base + Vector3.new(0, y, 0))
					* CFrame.Angles(0, k * math.pi + i * 0.7, 0)
					* CFrame.new(0, 0, -r / 2),
				Color3.fromRGB(30, 44, 32),
				Enum.Material.Grass,
				{ CanCollide = false, CastShadow = true, Name = "Needles" }
			)
		end
	end
	local stump = Kit.part(
		rocks,
		Vector3.new(3, 4.2, 4.2),
		CFrame.new(base + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.Log,
		Enum.Material.Wood,
		{ Name = "Stump" }
	)
	stump.Shape = Enum.PartType.Cylinder
	m.PrimaryPart = trunk
	m.Parent = roundFolder
	rocks.Parent = roundFolder
	-- It falls across the road: rotate about the horizontal axis along the road at its base.
	local axisWorld = Vector3.new(t.X, 0, t.Y)
	local hinge =
		CFrame.lookAt(base + Vector3.new(0, 1, 0), base + Vector3.new(0, 1, 0) + Vector3.new(-side.X, 0, -side.Y))
	S.tree = {
		model = m,
		trunk = trunk,
		hinge = Game.Motion.hinge(m, CFrame.new(base + Vector3.new(0, 1, 0)), axisWorld),
		base = base,
		side = side,
		tan = t,
		down = false,
		cleared = false,
	}
	local _ = hinge
	-- Boulders crowd both verges here so nothing drives round it.
	local rng = Random.new(5555)
	for _, s in { -1, 1 } do
		for along = -40, 40, 8 do
			local q = centre
				+ t * along
				+ Vector2.new(-t.Y, t.X) * s * (L.Roads.CampRoad.half + 3 + rng:NextNumber(0, 3))
			if math.abs(along) > 4 or s < 0 then
				local g = Kit.ground(q.X, q.Y)
				local sz = rng:NextNumber(4, 7)
				Kit.part(
					rocks,
					Vector3.new(sz * 1.3, sz, sz * 1.1),
					CFrame.new(g + Vector3.new(0, sz * 0.3, 0))
						* CFrame.Angles(rng:NextNumber(), rng:NextNumber() * 6, rng:NextNumber() * 0.4),
					Kit.C.StoneDark,
					Enum.Material.Slate,
					{ Name = "Boulder" }
				)
			end
		end
	end
end

local function treeFall(instant: boolean?)
	local tr = S.tree
	if not tr or tr.down then
		return
	end
	tr.down = true
	local angle = -math.rad(88)
	if instant then
		tr.hinge.set(angle)
	else
		sfx("N4TreeCrack", tr.base + Vector3.new(0, 10, 0), { Volume = 1.6, RollOffMaxDistance = 500 })
		task.delay(0.5, function()
			tr.hinge.to(angle, 1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		task.delay(2.0, function()
			sfx(
				"N4TreeFall",
				tr.base + Vector3.new(tr.side.X, 0, tr.side.Y) * -20,
				{ Volume = 2, RollOffMaxDistance = 900 }
			)
			Net.Event:FireAllClients("Night4", "TreeFall", tr.model)
			Game.Noise.emit(tr.base, 200, "Tree", nil)
		end)
	end
end

-- Winched off the road at the end.
local function treeClear()
	local tr = S.tree
	if not tr or tr.cleared then
		return
	end
	tr.cleared = true
	local m = tr.model
	local trunk = tr.trunk
	local goal = trunk.CFrame + Vector3.new(-tr.side.X, 0, -tr.side.Y) * -26
	Game.Motion.move(trunk, goal, 4)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Needles" then
			Game.Motion.move(d, d.CFrame + Vector3.new(-tr.side.X, 0, -tr.side.Y) * -26, 4)
		end
	end
end

-- Stages and HUD --------------------------------------------------------------------------------------

local function setPart(n: number)
	part = n
	gs:SetAttribute("N4Part", n)
end

-- What the party has found out (S.know): the HUD only names what someone could know by now. Set
-- by what they've walked up to (part1Tick / part2Tick) and what the world has told them (a tag on
-- the truck's dash, a dead opener, the map). Keys: bridge, logging, forkB, forkC (Part 1); truck,
-- tried, keysTag, gas, safe, power, fusebox, boat (Part 2). S.passed: the stops they've been by.
local function knows(key: string): boolean
	return S.know ~= nil and S.know[key] == true
end

local function anyoneHas(item: string): boolean
	for _, pl in Game.Survivors.alivePlayers() do
		if has(pl, item) then
			return true
		end
	end
	return false
end

local PLACE_NAMES = { Gas = "the gas station", Motel = "the motel", RV = "the RV park" }

-- "a", "a or b", "a, b or c".
local function orList(list: { string }): string
	if #list <= 1 then
		return list[1] or ""
	end
	return table.concat(list, ", ", 1, #list - 1) .. " or " .. list[#list]
end

-- Where the fuses still are: the tool places not yet turned out, and the medicine cabinet.
local function fuseWhere(): string?
	local names = {}
	for _, f in S.fuseSpots or {} do
		if not f.handle.searched and not table.find(names, f.spot.name) then
			table.insert(names, f.spot.name)
		end
	end
	local med = S.medContainer
	if med and not med.searched then
		table.insert(names, "the infirmary's medicine cabinet")
	end
	return if #names > 0 then orList(names) else nil
end

-- "the lodge or the mess hall": where this round's `key` is.
local function keyWhere(key: string): string?
	local named = S.keyPlaces and S.keyPlaces[key]
	if not named or #named == 0 then
		return nil
	end
	local names = {}
	for _, spot in named do
		table.insert(names, spot.name)
	end
	return orList(names)
end

-- The fuse box has FUSE_SLOTS; on Easy one old fuse is already in it (Objectives.reset: S.fusePre).
local FUSE_SLOTS = 3
local function fuseCount(): (number, number)
	return (S.fuses or 0) + (S.fusePre or 0), FUSE_SLOTS
end

-- Someone tried what `key` opens, it's still locked, and nobody has the key: where it is.
local function keyHint(key: string): string?
	if not knows(key .. "Need") or anyoneHas(key) then
		return nil
	end
	local l = keyedLocks[key]
	local st = l and l.state
	if st and (st.locked == false or st.unlocked == true) then
		return nil
	end
	return keyWhere(key)
end

local function missing(): { string }
	local list = {}
	if not S.keysUsed then
		local officeKey = keyHint("OfficeKey")
		if anyoneHas("TruckKeys") then
			table.insert(list, "unlock it (someone has the keys)")
		elseif knows("safe") then
			table.insert(list, "the keys (the director's wall safe)")
		elseif officeKey then
			table.insert(list, "the keys (office key: " .. officeKey .. ")")
		elseif knows("keysTag") then
			table.insert(list, "the keys (the director's office)")
		else
			table.insert(list, "the keys")
		end
	end
	if not S.fueled then
		local boatKey = keyHint("BoathouseKey")
		if anyoneHas("JerryCan") then
			table.insert(list, "pour in the gas")
		elseif boatKey then
			table.insert(list, "gas (the boathouse: its key, " .. boatKey .. ")")
		elseif knows("gas") then
			table.insert(list, "gas (the boathouse)")
		else
			table.insert(list, "gas")
		end
	end
	if not S.doorOpen then
		table.insert(list, "the garage door up")
	end
	return list
end

-- The Camp stage's line and markers, as far as they've got.
local function campObjective(): (string, { any })
	local tp = truckPart()
	local where: { any } = {}
	if tp then
		table.insert(where, tp)
	end
	if S.keysUsed and S.fueled and S.doorOpen then
		return "Truck ready. Drive it to the fallen tree on the back road.", where
	end
	if not knows("truck") then
		local door = P("GarageDoor")
		return "On foot, and a pine across the only road out. Something here could drag it clear: the maintenance garage?",
			{ door or campAt("Garage") }
	end
	if not knows("tried") then
		return "The camp truck. If it runs, it could drag the pine clear.", where
	end
	if not S.keysUsed and knows("keysTag") and not anyoneHas("TruckKeys") then
		table.insert(where, campAt("Director"))
	end
	return "Get the camp truck going. Need: " .. table.concat(missing(), ", ") .. ".", where
end

-- The HUD's second line in the camp: the power (once they know it's off), the launch (once seen).
local function sideLine(): string
	local parts = {}
	if not S.power and knows("power") then
		local n, total = fuseCount()
		if not knows("fusebox") then
			table.insert(parts, "No power: the lines run toward the lodge.")
		elseif n < total then
			local where = fuseWhere()
			local cabinet = keyHint("InfirmaryKey")
			table.insert(
				parts,
				string.format("Fuses (%d/%d) for the lodge boiler room", n, total)
					.. (if where then ": " .. where else "")
					.. (if cabinet then " (cabinet key: " .. cabinet .. ")" else "")
					.. "."
			)
		else
			table.insert(parts, "Power: the fuses are in. Start the boiler-room generator.")
		end
	end
	if knows("boat") and not S.boatGone then
		table.insert(parts, "Or the camp launch, across the lake.")
	end
	return table.concat(parts, " · ")
end

local function setSide(text: string?)
	local v = if text and text ~= "" then text else nil
	if gs:GetAttribute("SideObjective") ~= v then
		gs:SetAttribute("SideObjective", v)
	end
end

-- The HUD's short goal (top left) for a stage as it stands, and the thought that comes with it.
local function goalFor(id: string): (string?, string?)
	if id == "Drive" then
		return "Route 9 south to Camp Sundown", "Route 9, south along the lake. The camp can't be far now."
	elseif id == "Detour" then
		if knows("forkB") then
			return "Climb the fire tower to see the way",
				"Two roads. From up the fire tower I'd see which one goes through."
		elseif knows("logging") then
			return "West on the logging road to the fork", "The logging road. West, over the timber bridge."
		end
		return "Back to the logging road (Junction A)",
			"The bridge is out. The detour sign pointed back to the logging road, at Junction A."
	elseif id == "BackRoad" then
		if S.mapRead then
			local open = if S.blocked == "Tower" then "the old cutoff" else "the tower road"
			return "Fork C by " .. open, "The ranger's map. That way still goes through."
		elseif knows("forkC") then
			return "The camp road (Fork C)", "Camp Sundown, says the fingerpost. Nearly there."
		end
		return "On to the camp by the back roads", "The back roads, then."
	elseif id == "Gate" then
		if S.anyCutters then
			return "Cut the chain on the staff gate", "Bolt cutters. That chain won't hold now."
		end
		local places = {}
		for _, name in { "Gas", "Motel", "RV" } do
			if S.passed and S.passed[name] then
				table.insert(places, PLACE_NAMES[name])
			end
		end
		if S.passed and S.passed.Wreck and Bigfoot.wreckPos() then
			table.insert(places, "the ranger's wreck")
		end
		return if #places > 0 then "Bolt cutters: " .. orList(places) else "Bolt cutters, back along the road",
			"Chained shut. Somewhere back along the road there'll be bolt cutters."
	elseif id == "CampRoad" then
		return "Drive on into Camp Sundown", "We made it in."
	elseif id == "Camp" then
		if S.keysUsed and S.fueled and S.doorOpen then
			return "Drive the truck to the fallen tree", "The truck's ready."
		elseif not knows("truck") then
			return "Find a way to clear the pine (garage?)",
				"A pine across the only road out. Something here could drag it clear. The maintenance garage?"
		elseif not knows("tried") then
			return "Try the camp truck", "The camp truck. If it runs, it could drag the pine clear."
		end
		return "Get the truck going: " .. table.concat(missing(), ", "), "It won't go like this."
	elseif id == "Tree" then
		return "Winch the tree clear with the truck", "Hook it up and pull."
	elseif id == "Escape" then
		return "Out the staff gate, west on County Rd 12", "Go. Now."
	end
	return nil, nil
end

local function setStage(id: string)
	stage = id
	Game.Nights.setGoal(goalFor(id))
	local G = Game.Nights
	if id == "Drive" then
		G.setStage(id, "Follow Route 9 south to Camp Sundown.", "THE LAKE ROAD", { stopAt("WashedBridge") })
	elseif id == "Detour" then
		if knows("forkB") then
			G.setStage(
				id,
				"The fork: the fire tower road or the old cutoff. From up the tower you'd see which goes through.",
				"DETOUR",
				{ stopAt("Tower") }
			)
		elseif knows("logging") then
			G.setStage(id, "West on the logging road, over the timber bridge, to the fork.", "DETOUR", {
				stopAt("ForkB"),
			})
		else
			G.setStage(id, "The bridge is out. The detour sign said: the logging road, back at Junction A.", "DETOUR", {
				stopAt("JunctionA"),
			})
		end
	elseif id == "BackRoad" then
		local text
		if S.mapRead then
			local open = if S.blocked == "Tower" then "the old cutoff" else "the tower road, past Mirror Lake,"
			text = "The ranger's map: " .. open .. " to Fork C, then the camp road to the staff gate."
		elseif knows("forkC") then
			text = "Fork C. CAMP SUNDOWN, says the fingerpost: the camp road."
		else
			text = "On toward the camp by the back roads."
		end
		G.setStage(id, text, "THE BACK WAY", { stopAt("BackGate") })
	elseif id == "Gate" then
		if S.anyCutters then
			G.setStage(id, "Bolt cutters in hand: cut the chain on the staff gate.", "CHAINED", { stopAt("BackGate") })
		else
			-- (Only the stops they've been by; the wreck is on the camp road, so most likely that too.)
			local places, where = {}, {}
			for _, name in { "Gas", "Motel", "RV" } do
				if S.passed and S.passed[name] then
					table.insert(places, PLACE_NAMES[name])
					table.insert(where, stopAt(name))
				end
			end
			local wreck = Bigfoot.wreckPos()
			if wreck and S.passed and S.passed.Wreck then
				table.insert(places, "the wrecked ranger's car")
				table.insert(where, wreck)
			end
			local text = if #places > 0
				then "Chained shut. Bolt cutters? Try " .. orList(places) .. "."
				else "Chained shut. Bolt cutters? Somewhere back along the road."
			G.setStage(id, text, "CHAINED", where)
		end
	elseif id == "CampRoad" then
		G.setStage(id, "Drive on into Camp Sundown.", "CAMP ROAD", { stopAt("Cutoff") })
	elseif id == "Camp" then
		local text, where = campObjective()
		local box = P("FuseBox")
		if not S.power and knows("fusebox") and box then
			table.insert(where, box)
		end
		G.setStage(id, text, "CAMP SUNDOWN", where)
	elseif id == "Tree" then
		local tr = S.tree
		G.setStage(
			id,
			"Drive the truck to the fallen tree and winch it clear.",
			"THE TREE",
			{ tr and tr.base or stopAt("Cutoff") }
		)
	elseif id == "Escape" then
		G.setStage(
			id,
			"GO. Out the staff gate, west on County Road 12.",
			"ESCAPE",
			{ stopAt("CountyGate"), stopAt("Exit") }
		)
	end
	setSide(if id == "Camp" then sideLine() else nil)
end

local REFRESH = { Detour = true, BackRoad = true, Gate = true, Camp = true }
local function refresh()
	if REFRESH[stage] then
		setStage(stage)
	end
end

-- They've found something out (see `knows`): the HUD catches up.
local function know(...: string)
	S.know = S.know or {}
	local changed = false
	for _, key in { ... } do
		if not S.know[key] then
			S.know[key] = true
			changed = true
		end
	end
	if changed then
		refresh()
	end
end

-- Is anyone alive inside the built room `name` (out.Indoors)?
local function inRoom(name: string): boolean
	for _, b in data.Indoors or {} do
		if b.name == name then
			for _, pl in Game.Survivors.alivePlayers() do
				local r = rootOf(pl)
				local q = r and r.Position
				if
					q
					and q.X > b.min.X
					and q.X < b.max.X
					and q.Y > b.min.Y - 1
					and q.Y < b.max.Y + 1
					and q.Z > b.min.Z
					and q.Z < b.max.Z
				then
					return true
				end
			end
		end
	end
	return false
end

-- Anyone alive within `r` studs (3D) of a part?
local function nearPart(thing: BasePart?, r: number): boolean
	if not thing then
		return false
	end
	for _, pl in Game.Survivors.alivePlayers() do
		local root = rootOf(pl)
		if root and (root.Position - thing.Position).Magnitude < r then
			return true
		end
	end
	return false
end

-- Part 1 ---------------------------------------------------------------------------------------------

local function towerMapText(): string
	local blocked = if S.blocked == "Tower"
		then "the TOWER ROAD (past Mirror Lake)"
		else "the CUTOFF (through the woods)"
	local open = if S.blocked == "Tower" then "the CUTOFF" else "the TOWER ROAD past Mirror Lake"
	return "Ranger's map: Route 9's bridge is marked OUT. Two dirt roads loop west to Fork C and the camp's staff gate: "
		.. blocked
		.. " is crossed out: "
		.. (if S.blocked == "Tower" then "'TREE DOWN'" else "'ROCKSLIDE + TREE'")
		.. ". Take "
		.. open
		.. "."
end

local function setupRoadBlocks(roll: Random)
	S.blocked = if roll:NextNumber() < 0.5 then "Tower" else "Cutoff"
	for _, name in { "TowerBlock", "CutoffBlock" } do
		local m = P(name)
		if m then
			S["home" .. name] = S["home" .. name] or m.Parent
			m.Parent = if (name == "TowerBlock") == (S.blocked == "Tower") then S["home" .. name] else nil
		end
	end
	local map = P("TowerMap")
	if map then
		local gui = map:FindFirstChild("N4Map")
		if not gui then
			gui = Kit.label(
				map,
				"",
				{ Face = Enum.NormalId.Top, TextColor3 = Color3.fromRGB(60, 40, 30), Font = Enum.Font.Fondamento }
			)
			gui.Name = "N4Map"
		end
		local label = gui:FindFirstChildOfClass("TextLabel")
		if label then
			label.Text = "LAKE COUNTRY · RANGER DISTRICT 4\n\nRoute 9 bridge: OUT\nTower Road → Fork C"
				.. (if S.blocked == "Tower" then "  ✕ TREE DOWN" else "")
				.. "\nCutoff → Fork C"
				.. (if S.blocked == "Cutoff" then "  ✕ ROCKSLIDE" else "")
				.. "\nFork C → Camp Sundown staff gate"
		end
	end
end

local function setupTowerMap()
	local map = P("TowerMap")
	if not map then
		return
	end
	local pr = prompt(map, "Study", "Ranger's map", 0.6, 8)
	pr.Triggered:Connect(function(p)
		if not alive(p) then
			return
		end
		notify(p, towerMapText(), PALE)
		sfx("N4Paper", map.Position, { Volume = 0.6 })
		S.mapRead = true
		if stage == "Drive" or stage == "Detour" then
			setStage("BackRoad")
		else
			refresh()
		end
	end)
	local bin = P("Binoculars")
	if bin then
		local b = prompt(bin, "Look", "Binoculars", 0.3, 7)
		b.Triggered:Connect(function(p)
			if alive(p) then
				local where = if S.blocked == "Tower"
					then "west along the Tower Road: a pine down across it"
					else "south-west, over the Cutoff: rocks all across the road"
				notify(p, "Through the glasses, " .. where .. ". Past it all, the camp's lake, dark.", PALE)
			end
		end)
	end
end

local function setupGateChains()
	for _, name in { "BackGate", "CountyGate" } do
		setupGate(name)
		local chain = P(name .. "Chain")
		if chain then
			local pr =
				prompt(chain, "Cut the chain", if name == "BackGate" then "Staff gate" else "County gate", 2.2, 9)
			pr.Triggered:Connect(function(p)
				if not alive(p) then
					return
				end
				local ok = has(p, "Cutters") or (name == "CountyGate" and has(p, "TruckKeys"))
				if not ok then
					notify(
						p,
						"Chained shut. Needs bolt cutters"
							.. (if name == "CountyGate" then " (or the right key)." else "."),
						WARN
					)
					sfx("LockRattle", chain.Position, { Volume = 0.8 })
					return
				end
				sfx("N4Chain", chain.Position, { Volume = 1.2 })
				Game.Noise.emit(chain.Position, 70, "Chain", p)
				gateOpen(name)
				if name == "BackGate" then
					S.backGateOpen = true
					if stage == "Gate" or stage == "BackRoad" then
						setStage("CampRoad")
					end
				else
					S.countyOpen = true
					notify(nil, "The county gate's open!", GOOD)
				end
			end)
		end
	end
end

-- The cut-off: the tree comes down in front of the car, he steps out, the tyres go.
function Objectives.cutoff(onFoot: boolean)
	if part ~= 1 then
		return
	end
	setPart(2)
	local my = token
	local tr = S.tree
	local car = wagon
	local cp = car and carPos(car)
	local riding = car and #occupants(car) > 0
	if car then
		call(car, "setEnabled", false)
		call(car, "setEngine", false)
		call(car, "setLocked", true)
	end
	local function enterCamp()
		if my ~= token then
			return
		end
		if car then
			for _, p in occupants(car) do
				local at = cp
					and CFrame.new(
						cp
							+ Vector3.new(math.random(-3, 3), 3, math.random(-3, 3))
							+ (if tr then Vector3.new(tr.tan.X, 0, tr.tan.Y) * -6 else Vector3.zero)
					)
				call(car, "eject", p, at)
			end
			setRadio(car, 5)
		end
		-- Stragglers out on the roads regroup at the camp (somebody found their own way in).
		local arrive = Kit.ground(L.Camp.BackLot.pos.X, L.Camp.BackLot.pos.Y)
		for i, p in Game.Survivors.alivePlayers() do
			local r = rootOf(p)
			if r and not inCampPocket(r.Position) and (not cp or (r.Position - cp).Magnitude > 120) then
				if seated(p) and car then
					call(car, "eject", p, nil)
				end
				if p.Character then
					p.Character:PivotTo(CFrame.new(arrive + Vector3.new((i - 2.5) * 4, 4, 0)))
				end
			end
		end
		setStage("Camp")
		Rules.start()
		Rules.announce("Welcome, counselors. Lights out at nine. Rules are rules.")
		-- He gives you a head start.
		Sunny.park()
		task.delay(if diff.Mode == "Easy" then 45 elseif diff.Mode == "Hard" then 18 else 30, function()
			if my ~= token or part < 2 then
				return
			end
			Sunny.setPhase("Camp")
			local campNodes = data.Nodes.Camp or {}
			if #campNodes > 0 then
				local best, bestD = campNodes[1], -1
				for _ = 1, 12 do
					local n = campNodes[math.random(1, #campNodes)]
					local nearest = math.huge
					for _, p in Game.Survivors.alivePlayers() do
						local r = rootOf(p)
						if r then
							nearest = math.min(nearest, (r.Position - n).Magnitude)
						end
					end
					if nearest > bestD then
						best, bestD = n, nearest
					end
				end
				Sunny.place(CFrame.new(best - Vector3.new(0, 2, 0)), "Patrol") -- (nodes sit 2 above the floor)
			end
			Game.Monster.startPatrol()
			Sunny.whistle(3)
		end)
	end
	if onFoot or not tr or not riding or not cp then
		treeFall(true)
		notify(nil, "A tree crashes down on the camp road. Three whistle blasts.", WARN)
		Sunny.whistle(3)
		task.delay(3, enterCamp)
		return
	end
	-- The scene.
	local side = Vector3.new(tr.side.X, 0, tr.side.Y)
	local tan = Vector3.new(tr.tan.X, 0, tr.tan.Y)
	local roadMid = tr.base - side * (L.Roads.CampRoad.half + 9)
	local fromCar = (cp - roadMid)
	local toward = if fromCar.Magnitude > 1 then Vector3.new(fromCar.X, 0, fromCar.Z).Unit else -tan
	local camA = cp + toward * 14 + Vector3.new(0, 7, 0)
	local sunnyAt = roadMid - toward * 9
	local sunnyG = floorAt(sunnyAt + Vector3.new(0, 6, 0)) or sunnyAt
	local carSide = cp + Vector3.new(toward.Z, 0, -toward.X) * 5.5
	local shots = {
		{
			from = CFrame.lookAt(camA, roadMid + Vector3.new(0, 8, 0)),
			to = CFrame.lookAt(camA + Vector3.new(0, -1, 0) - toward * 3, roadMid + Vector3.new(0, 4, 0)),
			time = 2.6,
			fadeIn = 0.4,
			text = "",
		},
		{
			from = CFrame.lookAt(cp + Vector3.new(0, 4, 0) - toward * 2, sunnyG + Vector3.new(0, 7, 0)),
			to = CFrame.lookAt(cp + Vector3.new(0, 4.2, 0) - toward * 5, sunnyG + Vector3.new(0, 8, 0)),
			time = 3.4,
			fov = 50,
			text = "HE FOLLOWED YOU HERE",
		},
		{
			from = CFrame.lookAt(carSide + Vector3.new(0, 3, 0) + toward * 8, carSide + Vector3.new(0, 1.5, 0)),
			to = CFrame.lookAt(carSide + Vector3.new(0, 2.5, 0) + toward * 6, carSide + Vector3.new(0, 1.2, 0)),
			time = 2.6,
			fadeOut = 0.6,
			shake = 0.2,
		},
	}
	treeFall(false)
	task.delay(2.6, function()
		if my ~= token then
			return
		end
		Sunny.place(CFrame.lookAt(sunnyG, Vector3.new(cp.X, sunnyG.Y, cp.Z)), "Reveal")
		local m = Game.Monster.model()
		if m then
			Net.Event:FireAllClients("Night4", "Reveal", m)
		end
		task.delay(0.8, function()
			Sunny.whistle(3)
		end)
	end)
	task.delay(6.0, function()
		if my ~= token then
			return
		end
		local g = floorAt(carSide + Vector3.new(0, 5, 0)) or carSide
		Sunny.place(CFrame.lookAt(g, Vector3.new(cp.X, g.Y, cp.Z)), "Slash")
		sfx("N4TireHiss", g, { Volume = 1.4 })
		task.delay(0.9, function()
			sfx("N4TireHiss", g, { Volume = 1.2, PlaybackSpeed = 0.9 })
		end)
	end)
	Game.Nights.cutscene(shots, { monsterActive = true })
	task.delay(8.8, function()
		notify(nil, "Tires slashed. On foot from here.", WARN)
		enterCamp()
	end)
end

local function part1Tick()
	if part ~= 1 then
		return
	end
	Bigfoot.tick()
	-- What they've been by (the HUD only names what they could know).
	S.passed = S.passed or {}
	for _, name in { "Gas", "Motel", "RV" } do
		if not S.passed[name] and anyNear(stopAt(name), 140) then
			S.passed[name] = true
			refresh()
		end
	end
	local wreck = Bigfoot.wreckPos()
	if wreck and not S.passed.Wreck and anyNear(wreck, 200) then
		S.passed.Wreck = true
		refresh()
	end
	for key, spot in
		{
			bridge = { "WashedBridge", 120 },
			logging = { "TimberBridge", 90 },
			forkB = { "ForkB", 80 },
			forkC = { "ForkC", 70 },
		}
	do
		if not knows(key) and anyNear(stopAt(spot[1]), spot[2]) then
			know(key)
		end
	end
	-- Cutters found anywhere count for the HUD hint.
	if not S.anyCutters then
		for _, p in Game.Survivors.alivePlayers() do
			if has(p, "Cutters") then
				S.anyCutters = true
				if stage == "Gate" then
					setStage("Gate")
				end
				break
			end
		end
	end
	if stage == "Drive" then
		if anyNear(stopAt("WashedBridge"), 120) then
			setStage("Detour")
			notify(nil, "Bridge gone. The camp's just across the creek. Not this way.", WARN)
		elseif anyNear(stopAt("ForkB"), 80) or anyNear(stopAt("Tower"), 90) then
			setStage("Detour")
		end
	elseif stage == "Detour" then
		if anyNear(stopAt("ForkC"), 70) or anyNear(stopAt("BackGate"), 140) then
			setStage("BackRoad")
		end
	end
	if stage == "BackRoad" or stage == "Detour" or stage == "Drive" then
		if anyNear(stopAt("BackGate"), 50) then
			setStage(if S.backGateOpen then "CampRoad" else "Gate")
		end
	end
	if stage == "Gate" and S.backGateOpen then
		setStage("CampRoad")
	end
	if S.backGateOpen and anyNear(stopAt("Cutoff"), 75) then
		Objectives.cutoff(false)
		return
	end
	-- Somebody swam the creek or climbed in some other way.
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r and not seated(p) and inCampPocket(r.Position) and flatDist(r.Position, stopAt("Cutoff")) > 120 then
			Objectives.cutoff(true)
			return
		end
	end
	-- The dogs at the gas station.
	if not S.gasDogs and anyNear(stopAt("Gas"), 75, true) then
		S.gasDogs = true
		local cf = Sp("GasDogs") or CFrame.new(stopAt("Gas"))
		Dogs.spawn("CampDog", cf, if diff.Mode == "Easy" then 1 else 2, 3, "GasDogs")
	end
	-- The PA, faintly, through the radio once you're close.
	if not S.paBleed and anyNear(stopAt("ForkC"), 200) then
		S.paBleed = true
		Rules.announce("Lights out at nine, campers. Counselors report to the lodge.")
	end
end

-- Part 2: power -------------------------------------------------------------------------------------------

local function setPower(on: boolean)
	S.power = on
	gs:SetAttribute("N4Power", on)
	for _, light in data.Lights do
		light.Enabled = on
		local bulb = light.Parent
		if bulb and bulb:IsA("BasePart") then
			if on then
				bulb.Material = Enum.Material.Neon
				bulb.Color = light:GetAttribute("BulbColor") or light.Color
			else
				bulb.Material = Enum.Material.Glass
				bulb.Color = Color3.fromRGB(120, 112, 96)
			end
		end
	end
end

local function slotColor(i: number, on: boolean)
	local s = P("FuseSlot" .. i)
	if s then
		s.Color = if on then Color3.fromRGB(214, 200, 160) else Color3.fromRGB(26, 24, 22)
		s.Material = if on then Enum.Material.SmoothPlastic else Enum.Material.Metal
	end
end

local function setupPower()
	local box = P("FuseBox")
	if box then
		local pr = prompt(box, "Fit a fuse", "Fuse box", 0.8, 8)
		S.fusePrompt = pr
		pr.Triggered:Connect(function(p)
			if not alive(p) then
				return
			end
			know("power", "fusebox")
			if (S.fuses or 0) >= (S.fusesNeed or 3) then
				notify(p, "All the fuses are in. Now the generator.", PALE)
				return
			end
			if not Game.Items.take(p, "Fuse") then
				local n, total = fuseCount()
				notify(p, string.format("%d of %d fuses in. Find more.", n, total), WARN)
				return
			end
			S.fuses = (S.fuses or 0) + 1
			slotColor(S.fuses, true)
			sfx("N4Breaker", box.Position, { Volume = 0.8 })
			if S.fuses >= S.fusesNeed then
				notify(nil, "Fuse box full. Now start the boiler-room generator.", GOOD)
			else
				local n, total = fuseCount()
				notify(p, string.format("Fuse in: %d of %d.", n, total), GOOD)
			end
			refresh()
		end)
	end
	-- The generator: one on the choke, one on the cord (alone: wedge the choke, then be quick).
	local choke, cord = P("GenChoke"), P("GenCord")
	if not choke or not cord then
		return
	end
	local hold = heldPrompt(choke, "Hold the choke", "Generator", 7)
	S.chokeHold = hold
	local wedge = prompt(choke, "Wedge the choke", "Generator (alone)", 1.6, 7)
	wedge.KeyboardKeyCode = Enum.KeyCode.F
	wedge.UIOffset = Vector2.new(0, 70)
	wedge.Triggered:Connect(function(p)
		if not alive(p) or S.power then
			return
		end
		S.wedgedUntil = os.clock() + (diff.ChokeSlip or 7)
		notify(p, "Choke wedged, briefly. Pull the cord, quick!", WARN)
		sfx("N4Creak", choke.Position, { Volume = 0.6, PlaybackSpeed = 1.6 })
	end)
	local pull = prompt(cord, "Pull the cord", "Generator", 0.7, 7)
	pull.Triggered:Connect(function(p)
		if not alive(p) or S.power then
			return
		end
		if (S.fuses or 0) < (S.fusesNeed or 3) then
			know("power", "fusebox")
			notify(p, "It turns over and dies. The fuse box beside it is short of fuses.", WARN)
			sfx("N4Cord", cord.Position, { Volume = 1 })
			Game.Noise.emit(cord.Position, 45, "Generator", p)
			return
		end
		local choked = hold.count() > 0 or os.clock() < (S.wedgedUntil or 0)
		sfx("N4Cord", cord.Position, { Volume = 1.1 })
		Game.Noise.emit(cord.Position, 60, "Generator", p)
		if not choked then
			S.pulls = 0
			notify(p, "It floods. Someone must hold the choke while you pull.", WARN)
			return
		end
		S.pulls = (S.pulls or 0) + 1
		if S.pulls < (diff.CordPulls or 3) then
			notify(p, string.format("It catches... almost. (%d/%d)", S.pulls, diff.CordPulls or 3), PALE)
			return
		end
		setPower(true)
		local ex = P("GenExhaust") or cord
		sfx("N4Generator", ex.Position, { Volume = 1.2 })
		Game.Noise.emit(ex.Position, 180, "Generator", p)
		notify(nil, "The generator roars. Lights on, and he knows where you are.", GOOD)
		Sunny.drawTo(ex.Position)
		refresh()
	end)
end

-- Keys: the office, the colour-war safe ----------------------------------------------------------------

local function setupBanners(roll: Random)
	local digits = {}
	local pool = { 1, 2, 3, 4, 5, 6, 7, 8, 9 }
	for _, team in TEAMS do
		local i = roll:NextInteger(1, #pool)
		digits[team] = pool[i]
		table.remove(pool, i)
	end
	local order = shuffle(TEAMS)
	S.digits = digits
	S.order = order
	local code = ""
	for _, team in order do
		code ..= tostring(digits[team])
	end
	S.code = code
	for _, cab in L.Camp.Cabins do
		local banner = P("Banner_" .. cab.team)
		if banner then
			local gui = banner:FindFirstChild("N4Digit")
			if not gui then
				gui = Kit.label(banner, "", {
					Face = Enum.NormalId.Front,
					TextColor3 = Color3.fromRGB(236, 226, 200),
					Font = Enum.Font.Fondamento,
					TextStrokeTransparency = 0.6,
				})
				gui.Name = "N4Digit"
				local label = gui:FindFirstChildOfClass("TextLabel")
				if label then
					label.Size = UDim2.fromScale(1, 0.55)
					label.Position = UDim2.fromScale(0, 0.45)
				end
			end
			local label = gui:FindFirstChildOfClass("TextLabel")
			if label then
				label.Text = tostring(digits[cab.team])
			end
		end
	end
	local board = P("Standings")
	if board then
		local gui = board:FindFirstChild("N4Standings")
		if not gui then
			gui = Kit.label(
				board,
				"",
				{ Face = Enum.NormalId.Front, TextColor3 = Color3.fromRGB(236, 230, 210), Font = Enum.Font.Fondamento }
			)
			gui.Name = "N4Standings"
		end
		local names = {}
		for _, cab in L.Camp.Cabins do
			names[cab.team] = cab.name
		end
		local lines = { "COLOUR WAR · FINAL STANDINGS · SUMMER '68" }
		for i, team in order do
			table.insert(lines, string.format("%d. %s", i, names[team] or team))
		end
		table.insert(lines, "(winners first — W.P.)")
		local label = gui:FindFirstChildOfClass("TextLabel")
		if label then
			label.Text = table.concat(lines, "\n")
		end
	end
	if S.safeLock then
		S.safeLock.set(code)
	end
end

local function standingsText(): string
	local names = {}
	for _, cab in L.Camp.Cabins do
		names[cab.team] = cab.name
	end
	local list = {}
	for i, team in S.order or {} do
		table.insert(list, string.format("%d. %s", i, names[team] or team))
	end
	return "COLOUR WAR STANDINGS, '68 — "
		.. table.concat(list, "  ")
		.. ". Pinned below: 'Winners first. Each cabin's number is on its banner.'"
end

local function setupSafe()
	local safe = P("Safe")
	if not safe or not Game.Combo then
		return
	end
	local ok, lock = pcall(Game.Combo.lock, safe, {
		group = GROUP,
		label = "Wall safe",
		digits = 4,
		hint = "Four numbers. Scratched on the frame: COLOUR WAR · WINNERS FIRST.",
		onOpen = function(p)
			S.safeOpen = true
			local leaf, hinge = P("SafeDoor"), Sp("SafeHinge")
			if leaf and hinge then
				S.safeHinge = S.safeHinge or Game.Motion.hinge(leaf, hinge)
				S.safeHinge.to(math.rad(-100), 1.2)
			end
			sfx("N4SafeOpen", safe.Position, { Volume = 1 })
			Gnomes.wake("Lawn")
			local at = Sp("SafeInside") or safe.CFrame * CFrame.new(0, 0, -0.6)
			spawnItem("TruckKeys", at)
			notify(p, "Safe open: keys for the TRUCK, GATE, LODGE. And a photo of a boy in a life jacket.", GOOD)
		end,
	})
	if ok then
		S.safeLock = lock
	else
		warn("[Night4] Combo.lock failed:", lock)
		-- Fallback: a plain prompt that wants the code read off the board.
		local pr = prompt(safe, "Open", "Wall safe", 1.5, 7)
		pr.Triggered:Connect(function(p)
			if alive(p) and not S.safeOpen then
				S.safeOpen = true
				Gnomes.wake("Lawn")
				spawnItem("TruckKeys", Sp("SafeInside") or safe.CFrame)
			end
		end)
	end
	local board = P("Standings")
	if board then
		local pr = prompt(board, "Read", "Colour-war standings", 0.3, 9)
		pr.Triggered:Connect(function(p)
			if alive(p) then
				notify(p, standingsText(), PALE)
			end
		end)
	end
	for _, cab in L.Camp.Cabins do
		local banner = P("Banner_" .. cab.team)
		if banner then
			local pr = prompt(banner, "Look", cab.name .. " banner", 0.2, 8)
			pr.Triggered:Connect(function(p)
				if alive(p) and S.digits then
					Gnomes.wake("Cabins")
					notify(p, string.format("The %s banner. Painted big: %d.", cab.name, S.digits[cab.team]), PALE)
				end
			end)
		end
	end
end

-- The PA rack in the office: pull the plug and the rules stop. He's furious.
local function setupPA()
	local plug = P("PAPlug") or P("PAPanel")
	if not plug then
		return
	end
	local pr = prompt(plug, "Pull the plug", "Camp PA", 1.4, 7)
	S.paPrompt = pr
	pr.Triggered:Connect(function(p)
		if not alive(p) or not Rules.isOn() then
			return
		end
		Rules.announce("Who's in my office?")
		task.delay(1.6, function()
			Rules.shutOff()
			Gnomes.wake("Lawn")
			sfx("N4Feedback", plug.Position, { Volume = 1.3 })
			sfx("N4Breaker", plug.Position, { Volume = 1 })
			pr.Enabled = false
			notify(nil, "The PA dies. No more rules. Outside, a long, furious whistle.", WARN)
			Sunny.whistle(1)
			Game.Monster.setEnraged(true)
			local spot = Sp("OfficeHunt")
			Sunny.huntTo(if spot then spot.Position else plug.Position)
		end)
	end)
end

-- Fuel: the boathouse can, the bay door winch, the pump --------------------------------------------------

local function bayApply(frac: number)
	local door, open = P("BayDoor"), Sp("BayDoorOpen")
	if door and open then
		S.bayHome = S.bayHome or door.CFrame
		door.CFrame = S.bayHome:Lerp(open, frac)
	end
end

local function setupBoathouse()
	local winch = P("Winch")
	if winch and P("BayDoor") and Sp("BayDoorOpen") then
		S.winchHold = heldPrompt(winch, "Crank the winch", "Bay door", 7)
	end
	local pump = P("Pump")
	if pump then
		local pr = prompt(pump, "Fill a gas can", "Old pump", 4, 8)
		S.pumpPrompt = pr
		pr.Triggered:Connect(function(p)
			if not alive(p) then
				return
			end
			if not S.power then
				know("power")
				notify(p, "The pump's electric, and the power's off. Its cable runs off toward the lodge.", WARN)
				return
			end
			if S.pumpUsed then
				notify(p, "It gurgles and runs dry.", PALE)
				return
			end
			S.pumpUsed = true
			Game.Items.give(p, "JerryCan", 1)
			sfx("N4Pour", pump.Position, { Volume = 1 })
			Game.Noise.emit(pump.Position, 40, "Pump", p)
			notify(p, "You fill a rusty can from the pump.", GOOD)
		end)
	end
end

local function bayTick(dt: number)
	local h = S.winchHold
	if not h then
		return
	end
	local n = h.count()
	local full = diff.WinchHold or 9
	local f = S.bay or 0
	if n > 0 then
		f = math.min(1, f + dt / full * (if n >= 2 then 1.4 else 1))
		S.winchNoise = (S.winchNoise or 0) + dt
		if S.winchNoise > 1.2 then
			S.winchNoise = 0
			local w = P("Winch")
			if w then
				sfx("N4Winch", w.Position, { Volume = 0.9 })
				Game.Noise.emit(w.Position, 50, "Winch", next(h.holders))
			end
		end
	elseif not S.bayLashed then
		-- The pawl drags: it sinks back slowly.
		f = math.max(0, f - dt / (full * 4))
	end
	if math.abs(f - (S.bay or 0)) > 0.001 then
		S.bay = f
		bayApply(f)
	end
end

-- The garage door: the opener (power), two lifting, or the jack --------------------------------------------

local function garageApply(frac: number)
	local door, open = P("GarageDoor"), Sp("GarageDoorOpen")
	if door and open then
		S.garageHome = S.garageHome or door.CFrame
		door.CFrame = S.garageHome:Lerp(open, frac)
	end
end

local function openGarage(seconds: number)
	if S.doorOpen then
		return
	end
	S.doorOpen = true
	local door, open = P("GarageDoor"), Sp("GarageDoorOpen")
	if door and open then
		S.garageHome = S.garageHome or door.CFrame
		Game.Motion.move(door, open, seconds)
		sfx("N4RollDoor", door.Position, { Volume = 1.2 })
		Game.Noise.emit(door.Position, 70, "Door", nil)
	end
	S.garageFrac = 1
	refresh()
end

local function setupGarage()
	local button = P("GarageButton")
	if button then
		local pr = prompt(button, "Open the door", "Garage opener", 0.4, 7)
		pr.Triggered:Connect(function(p)
			if not alive(p) then
				return
			end
			if not S.power then
				know("power")
				notify(p, "Click. Nothing: no power. The wire runs off along the wall toward the lodge.", WARN)
				return
			end
			openGarage(4)
		end)
	end
	local door = P("GarageDoor")
	if door then
		S.liftHold = heldPrompt(door, "Lift", "Garage door", 9)
	end
	local jack = P("Jack")
	if jack then
		local pr = prompt(jack, "Jack it up", "Trolley jack", 1.6, 8)
		pr.Triggered:Connect(function(p)
			if not alive(p) or S.doorOpen then
				return
			end
			local n = diff.GarageSoloJacks or 4
			S.jacks = (S.jacks or 0) + 1
			sfx("N4Winch", jack.Position, { Volume = 1, PlaybackSpeed = 1.3 })
			Game.Noise.emit(jack.Position, 55, "Jack", p)
			if S.jacks >= n then
				openGarage(1.2)
				notify(p, "The door jumps its track and rolls up.", GOOD)
			else
				S.garageFrac = S.jacks / n * 0.8
				garageApply(S.garageFrac)
				notify(p, string.format("The door creaks up a little (%d/%d).", S.jacks, n), PALE)
			end
		end)
	end
end

local function liftTick(dt: number)
	local h = S.liftHold
	if not h or S.doorOpen then
		return
	end
	local n = h.count()
	if n >= 2 then
		S.lift = (S.lift or 0) + dt
		if S.lift >= (diff.GarageLift or 2.6) then
			openGarage(1.5)
			notify(nil, "Together you heave the garage door up.", GOOD)
		end
	else
		if n == 1 and (S.lift or 0) == 0 then
			local p = next(h.holders)
			if p then
				hintOnce("lift", p, "Too heavy alone. Get a friend, or find a jack.", WARN)
			end
		end
		S.lift = 0
	end
end

-- The truck ---------------------------------------------------------------------------------------------

local function truckReady(): boolean
	return S.keysUsed == true and S.fueled == true
end

local function setupTruckPrompts()
	local tp = truckPart()
	if not tp then
		return
	end
	local keys = prompt(tp, "Unlock it", "Camp truck", 0.6, 12)
	keys.Triggered:Connect(function(p)
		if not alive(p) or S.keysUsed then
			return
		end
		if not has(p, "TruckKeys") then
			know("truck", "tried", "keysTag", "gas")
			notify(
				p,
				"Locked, and no keys in it. A tag on the dash: SPARE KEYS · DIRECTOR'S OFFICE. The gas gauge reads empty: the boathouse keeps fuel for the launch.",
				WARN
			)
			return
		end
		know("truck", "tried")
		S.keysUsed = true
		keys.Enabled = false
		sfx("KeyJingle", tp.Position, { Volume = 0.8 })
		call(truck, "setLocked", false)
		notify(nil, "The truck's unlocked." .. (if S.fueled then "" else " The tank's dry."), GOOD)
		if truckReady() then
			call(truck, "setEngine", true)
		end
		refresh()
	end)
	local gas = prompt(tp, "Pour in the gas", "Camp truck", 2.5, 12)
	gas.UIOffset = Vector2.new(0, 70)
	gas.Triggered:Connect(function(p)
		if not alive(p) or S.fueled then
			return
		end
		know("truck", "tried", "gas")
		if not Game.Items.take(p, "JerryCan") then
			notify(p, "The tank's bone dry. Bring a gas can: there's fuel down at the boathouse.", WARN)
			return
		end
		S.fueled = true
		gas.Enabled = false
		sfx("N4Pour", tp.Position, { Volume = 1 })
		call(truck, "setFuel", 1)
		notify(nil, "Gas in the truck.", GOOD)
		if truckReady() then
			call(truck, "setEngine", true)
		end
		refresh()
	end)
	S.truckPrompts = { keys, gas }
	-- Without a drivable truck: a prompt that takes the party on once it's ready.
	if not truck and truckProp then
		local drive = prompt(tp, "Drive out", "Camp truck", 1, 12)
		drive.Triggered:Connect(function(p)
			if not alive(p) then
				return
			end
			if not truckReady() or not S.doorOpen then
				notify(p, "Not yet: " .. table.concat(missing(), ", ") .. ".", WARN)
				return
			end
			if S.tree and not S.tree.cleared then
				truckProp:PivotTo(
					CFrame.new(S.tree.base - Vector3.new(S.tree.side.X, 0, S.tree.side.Y) * 30 + Vector3.new(0, 1, 0))
				)
				for i, q in Game.Survivors.alivePlayers() do
					if q.Character then
						q.Character:PivotTo(truckProp:GetPivot() * CFrame.new((i - 2.5) * 3, 3, 8))
					end
				end
				setStage("Tree")
			end
		end)
	end
end

-- The tree winch.
local function setupTreeWinch()
	local tr = S.tree
	if not tr then
		return
	end
	local hold = heldPrompt(tr.trunk, "Run the winch", "Fallen pine", 14)
	S.treeHold = hold
	hold.prompt.Enabled = false
end

local function treeTick(dt: number)
	local tr = S.tree
	local h = S.treeHold
	if not tr or not h or tr.cleared or not tr.down then
		return
	end
	local tp = truckPart()
	local near = tp ~= nil and (tp.Position - tr.base).Magnitude < 70
	h.prompt.Enabled = near and truckReady()
	if not h.prompt.Enabled then
		local p = anyNear(tr.base, 30, true)
		if p and part >= 2 then
			hintOnce("treeinfo", nil, "Too big to move by hand. Something with a winch could drag it clear.", PALE)
		end
		return
	end
	if h.count() > 0 then
		S.winched = (S.winched or 0) + dt
		S.treeNoise = (S.treeNoise or 0) + dt
		if S.treeNoise > 1.4 then
			S.treeNoise = 0
			sfx("N4Winch", tr.base, { Volume = 1.3, PlaybackSpeed = 0.8 })
			Game.Noise.emit(tr.base, 140, "Winch", next(h.holders))
			Sunny.drawTo(tr.base)
		end
		if S.winched >= (diff.WinchHold or 9) then
			treeClear()
			h.prompt.Enabled = false
			sfx("N4TreeFall", tr.base, { Volume = 1.2, PlaybackSpeed = 0.7 })
			Objectives.startEscape()
		end
	end
end

function Objectives.startEscape()
	if stage == "Escape" then
		return
	end
	setPart(3)
	setStage("Escape")
	Sunny.setPhase("Finale")
	Sunny.startPursuit()
	Sunny.whistle(3)
	Rules.stop()
	Rules.announce("Campers are NOT to leave camp. Campers are NOT to leave camp.")
	notify(nil, "The road's clear. GO — west on County Road 12.", WARN)
end

local function escapeTick()
	if stage ~= "Escape" and stage ~= "Tree" then
		return
	end
	local exit = stopAt("Exit")
	local tp = truckPart()
	-- The truck at the exit: everyone in it is out.
	if truck and tp and flatDist(tp.Position, exit) < 60 then
		local m = carModel(truck)
		for _, p in occupants(truck) do
			if alive(p) then
				call(truck, "unboard", p)
				Game.Nights.escape(
					p,
					m,
					"You got out of Camp Sundown. Behind you, three whistle blasts.",
					"N4WhistleLong"
				)
			end
		end
	end
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r and flatDist(r.Position, exit) < 45 then
			if seated(p) and truck then
				call(truck, "unboard", p)
			end
			Game.Nights.escape(p, nil, "You made it out of Camp Sundown on foot.", "N4WhistleLong")
		end
	end
end

-- Part 2 tick: minions, the truck's state ------------------------------------------------------------------

-- Route B: the camp launch, across Sundown Lake to the ranger station ---------------------------------
-- Gas in its tank (a can: the one the truck wants too, so there's a choice), three loud pulls on the
-- starter, and the bay door up. The first one aboard starts a 20 s countdown (the door gets lashed
-- open); then it goes, with whoever made it.

local BOAT_WAIT = 20
local boat: Model? = nil
local BOAT_BAY = 0.6 -- the door has to be at least this far up to get in

local function buildBoat(cf: CFrame): Model
	local m = Kit.model("N4Boat", roundFolder)
	local paint, rust, dark = Color3.fromRGB(168, 172, 160), Color3.fromRGB(116, 74, 50), Color3.fromRGB(36, 38, 40)
	local metal = Enum.Material.Metal
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	-- Aluminium hull: floor, sides, transom, a raked bow (a wedge upside down).
	local hull = Kit.part(m, Vector3.new(5.2, 1, 12), at(0, -0.1, 0), paint, metal)
	hull.Name = "Hull"
	Kit.wedge(m, Vector3.new(5.2, 1, 3.6), at(0, -0.1, -7.8) * CFrame.Angles(0, 0, math.pi), paint, metal)
	for _, side in { -1, 1 } do
		Kit.part(m, Vector3.new(0.3, 1.1, 12), at(side * 2.45, 0.95, 0), paint, metal)
		Kit.part(m, Vector3.new(0.45, 0.2, 12.2), at(side * 2.45, 1.6, 0), rust, Enum.Material.CorrodedMetal)
		Kit.part(
			m,
			Vector3.new(0.3, 0.9, 3.4),
			at(side * 1.9, 0.85, -7.2) * CFrame.Angles(0, side * 0.5, 0),
			paint,
			metal
		)
	end
	Kit.part(m, Vector3.new(5.2, 1.3, 0.3), at(0, 1.05, 6.05), paint, metal)
	-- Thwarts and the gas tank.
	for _, z in { -3.5, 1.5 } do
		Kit.part(m, Vector3.new(4.6, 0.25, 1.1), at(0, 0.95, z), Kit.C.Plank, Enum.Material.WoodPlanks)
		Kit.part(m, Vector3.new(0.4, 0.55, 0.4), at(0, 0.65, z), Kit.C.Plank, Enum.Material.WoodPlanks)
	end
	local tank = Kit.part(m, Vector3.new(1.4, 0.9, 1.0), at(-1.3, 0.85, 4.6), Color3.fromRGB(150, 36, 28), metal)
	tank.Name = "Tank"
	Kit.part(m, Vector3.new(0.3, 0.2, 0.3), at(-1.3, 1.4, 4.4), dark, metal)
	-- The outboard on the transom.
	local motor = Kit.part(m, Vector3.new(1.2, 1.5, 1.4), at(0, 1.6, 6.9), dark, Enum.Material.SmoothPlastic)
	motor.Name = "Motor"
	Kit.part(m, Vector3.new(1.0, 0.35, 1.2), at(0, 2.5, 6.9), Color3.fromRGB(60, 64, 70), Enum.Material.SmoothPlastic)
	Kit.part(m, Vector3.new(0.4, 2.6, 0.4), at(0, -0.35, 7.1), dark, metal)
	Kit.part(m, Vector3.new(1.3, 0.12, 0.35), at(0, -1.55, 7.35), Color3.fromRGB(120, 110, 80), metal)
	Kit.part(m, Vector3.new(0.25, 0.25, 1.6), at(0.45, 1.9, 5.9), dark, metal) -- tiller
	m.PrimaryPart = hull
	return m
end

local function spawnBoat()
	local spot = Sp("BoatSpot")
	if not spot then
		boat = nil
		return
	end
	local m = buildBoat(spot)
	boat = m
	local tank, motor, hull = m:FindFirstChild("Tank"), m:FindFirstChild("Motor"), m:FindFirstChild("Hull")
	local fill = prompt(tank, "Fill the tank", "Camp launch", 2.2, 8)
	fill.Triggered:Connect(function(p)
		if not alive(p) or S.boatFuel then
			return
		end
		if not Game.Items.take(p, "JerryCan") then
			notify(p, "The launch's tank is dry. Bring a gas can.", WARN)
			return
		end
		S.boatFuel = true
		fill.Enabled = false
		sfx("N4Pour", tank.Position, { Volume = 1 })
		notify(p, "Gas in the launch. Now the starter cord.", GOOD)
	end)
	local pull = prompt(motor, "Pull the starter", "Outboard motor", 0.6, 8)
	pull.Triggered:Connect(function(p)
		if not alive(p) or S.boatRunning then
			return
		end
		sfx("N4Cord", motor.Position, { Volume = 1, PlaybackSpeed = 1.15 })
		Game.Noise.emit(motor.Position, 70, "Outboard", p)
		if not S.boatFuel then
			notify(p, "It turns over and dies. Nothing in the tank.", WARN)
			return
		end
		S.boatPulls = (S.boatPulls or 0) + 1
		if S.boatPulls < (diff.CordPulls or 3) then
			notify(p, string.format("It sputters... (%d/%d)", S.boatPulls, diff.CordPulls or 3), PALE)
			return
		end
		S.boatRunning = true
		pull.Enabled = false
		local loop = Instance.new("Sound")
		loop.Name = "N4Outboard"
		loop.SoundId = Shared.Sounds.N4Outboard or ""
		loop.Looped = true
		loop.Volume = 0.7
		loop.RollOffMaxDistance = 220
		loop.Parent = motor
		loop:Play()
		Game.Noise.emit(motor.Position, 140, "Outboard", p)
		Sunny.drawTo(motor.Position)
		notify(nil, "The launch is running in the boathouse. Bay door up, get in. He heard.", WARN)
	end)
	local board = prompt(hull, "Get in", "Camp launch", 0.8, 10)
	board.Triggered:Connect(function(p)
		if not alive(p) or S.boatGone then
			return
		end
		if not S.boatRunning then
			notify(p, "The motor isn't running" .. (if S.boatFuel then "." else ", and the tank's dry."), WARN)
			return
		end
		if not S.boatLeaving and (S.bay or 0) < BOAT_BAY then
			notify(p, "Bay door's down. Winch it up first (alone: crank, then run).", WARN)
			return
		end
		if not S.boatLeaving then
			S.boatLeaving = os.clock() + BOAT_WAIT
			S.bayLashed = true
			notify(nil, string.format("Launch leaves in %d seconds. Get to the boathouse!", BOAT_WAIT), WARN)
			Sunny.drawTo(hull.Position)
		end
		Game.Nights.escape(p, m, "Ranger station lanterns ahead. Behind you, a whistle, fading.", "N4WhistleLong")
	end)
end

local function boatTick()
	local m = boat
	if not m or not m.Parent then
		return
	end
	if not S.boatHinted then
		local hull = m.PrimaryPart
		local p = hull and anyNear(hull.Position, 16, true)
		if p then
			S.boatHinted = true
			know("boat")
			hintOnce(
				"boat",
				p,
				"The camp launch. A dry tank, a pull-start outboard, and the bay door's down. The lake's a way out.",
				PALE
			)
		end
	end
	if S.boatRunning and not S.boatGone then
		local t = os.clock()
		if t - (S.boatNoiseT or 0) > 4 then
			S.boatNoiseT = t
			local motor = m:FindFirstChild("Motor")
			if motor then
				Game.Noise.emit(motor.Position, 80, "Outboard")
			end
		end
	end
	if S.boatLeaving and not S.boatGone and os.clock() >= S.boatLeaving then
		S.boatGone = true
		for _, d in m:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				d.Enabled = false
			end
		end
		-- Out through the bay, then across to the ranger dock.
		local from = m:GetPivot()
		local out = from * CFrame.new(0, 0, -40)
		local dock = L.Camp.RangerDock
		local d = O + Vector3.new(dock.b.X + 7, from.Position.Y - O.Y, dock.b.Y + 4)
		local my = token
		Game.Motion.move(m, out, 7, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		task.delay(7, function()
			if my ~= token or not m.Parent then
				return
			end
			local face = CFrame.lookAt(out.Position, Vector3.new(d.X, out.Position.Y, d.Z))
			m:PivotTo(face)
			Game.Motion.move(m, face - face.Position + d, 45, Enum.EasingStyle.Linear)
		end)
	end
end

local function part2Tick(dt: number)
	if part < 2 then
		return
	end
	if not S.gnomes then
		S.gnomes = true
		Gnomes.spawnAll() -- (dormant lawn ornaments until something wakes them)
	end
	Bigfoot.tick()
	-- What they've walked in on (the HUD only names what they could know).
	if not knows("truck") and (S.doorOpen or inRoom("Garage")) then
		know("truck")
	end
	if not knows("safe") and inRoom("Office") then
		know("safe")
	end
	if not knows("fusebox") and (nearPart(P("FuseBox"), 14) or nearPart(P("GenCord"), 14)) then
		know("power", "fusebox")
	end
	bayTick(dt)
	boatTick()
	liftTick(dt)
	treeTick(dt)
	escapeTick()
	if stage == "Camp" and truckReady() and S.doorOpen then
		setStage("Tree")
	end
	if stage == "Tree" and S.tree and S.tree.cleared then
		Objectives.startEscape()
	end
	if not S.yardDog then
		local spot = Sp("YardDog")
		if spot and anyNear(spot.Position, 70, true) then
			S.yardDog = true
			Dogs.spawn("CampDog", spot, 1, 2, "YardDog")
		end
	end
	if not S.kennel then
		local spot = Sp("Kennel")
		if spot and anyNear(spot.Position, 60, true) then
			S.kennel = true
			Dogs.spawn("CampDog", spot, if diff.Mode == "Easy" then 1 else 2, 3, "Kennel")
		end
	end
	if not S.rats then
		local spot = Sp("RatNest")
		if spot and anyNear(spot.Position, 26, true) then
			S.rats = true
			local n = if diff.Mode == "Easy" then 3 elseif diff.Mode == "Hard" then 6 else 4
			Dogs.spawn("Rat", spot, n, 3, "Rats")
			sfx("N4Rat", spot.Position, { Volume = 1.2 })
		end
	end
end

-- The loop ---------------------------------------------------------------------------------------------

local function inWater(p: Player): boolean
	local r = rootOf(p)
	if not r or seated(p) then
		return false
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if h and h:GetState() == Enum.HumanoidStateType.Swimming then
		return true
	end
	local kind, surf = World.waterAt(r.Position.X - O.X, r.Position.Z - O.Z)
	return kind ~= nil and surf < -2 and r.Position.Y - O.Y < 1.5
end
Objectives.inWater = inWater

-- Walking into a place where something still wanted could be (the cutters while the gate's
-- chained, a key someone found a lock for, a fuse while the box is short), you think where in
-- there it would be: once each, each of you.
local function inRooms(p: Player, rooms: { string }): boolean
	local r = rootOf(p)
	local q = r and r.Position
	if not q then
		return false
	end
	for _, b in data.Indoors or {} do
		local hit = false
		for _, want in rooms do
			if b.name == want or string.sub(b.name, 1, #want + 1) == want .. "_" then
				hit = true
				break
			end
		end
		if
			hit
			and q.X > b.min.X
			and q.X < b.max.X
			and q.Y > b.min.Y - 1
			and q.Y < b.max.Y + 1
			and q.Z > b.min.Z
			and q.Z < b.max.Z
		then
			return true
		end
	end
	return false
end

local function placeThoughts()
	local wanted: { { key: string, spot: Spot } } = {}
	if stage == "Gate" and not S.anyCutters then
		for name, spot in CUTTER_SPOTS do
			table.insert(wanted, { key = "cutters" .. name, spot = spot })
		end
	end
	for key, named in S.keyPlaces or {} do
		if keyHint(key) then
			for _, spot in named do
				table.insert(wanted, { key = key .. spot.area, spot = spot })
			end
		end
	end
	if not S.power and knows("fusebox") then
		local n, total = fuseCount()
		if n < total then
			for _, f in S.fuseSpots or {} do
				if not f.handle.searched then
					table.insert(wanted, { key = "fuse" .. f.spot.name, spot = f.spot })
				end
			end
		end
	end
	if #wanted == 0 then
		return
	end
	for _, p in Game.Survivors.alivePlayers() do
		for _, w in wanted do
			local k = "place:" .. w.key .. ":" .. p.UserId
			if not hinted[k] and inRooms(p, w.spot.rooms) then
				hinted[k] = true
				Net.Event:FireClient(p, "Thought", w.spot.thought)
			end
		end
	end
end

local function loop(my: number)
	local last = os.clock()
	while my == token do
		task.wait(0.25)
		if my ~= token then
			break
		end
		local t = os.clock()
		local dt = math.min(t - last, 0.6)
		last = t
		local ok, err = pcall(function()
			collectCoins()
			placeThoughts()
			if part == 1 then
				part1Tick()
			else
				part2Tick(dt)
			end
		end)
		if not ok then
			warn("[Night4] objectives tick:", err)
		end
	end
end

-- Lifecycle -------------------------------------------------------------------------------------------

local function containerSpecs(): { [string]: { any } }
	local byArea: { [string]: { any } } = {}
	for _, c in data.SearchList or {} do
		byArea[c.area] = byArea[c.area] or {}
		table.insert(byArea[c.area], c.handle)
	end
	return byArea
end

local function among(areas: { string }): { any }
	local byArea = containerSpecs()
	local list = {}
	for _, a in areas do
		for _, h in byArea[a] or {} do
			if not h.searched and not h.contents and h ~= S.medContainer then
				table.insert(list, h)
			end
		end
	end
	return list
end

local CAMP_AREAS =
	{ "Lodge", "Director", "Mess", "Cabin", "Infirmary", "Barn", "Boathouse", "Garage", "Chapel", "Camp", "Island" }
local ROAD_AREAS = { "Gas", "Motel", "Tower", "RV", "Road" }

-- That spot's obvious containers with nothing dealt into them yet.
local function spotPool(spot: Spot): { any }
	local list = {}
	for _, c in data.SearchList or {} do
		local h = c.handle
		if
			c.area == spot.area
			and table.find(spot.labels, h.label)
			and not h.contents
			and not h.searched
			and h ~= S.medContainer
		then
			table.insert(list, h)
		end
	end
	return list
end

-- `item` into one container of the first of `spots` that has room; nil if none had.
local function dealAt(spots: { Spot }, entry: { [string]: any }, roll: Random): (Spot?, any)
	for _, spot in spots do
		local pool = spotPool(spot)
		if #pool > 0 then
			local h = pool[roll:NextInteger(1, #pool)]
			Game.Search.fillAmong({ h }, { entry }, roll)
			return spot, h
		end
	end
	return nil, nil
end

-- Each key: in one of two places (the other named alongside it, in either order).
local function dealKeys(roll: Random)
	S.keyPlaces = {}
	for _, key in { "OfficeKey", "InfirmaryKey", "BoathouseKey" } do
		local options = shuffle(KEY_SPOTS[key])
		local at = dealAt(options, { item = key, n = 1 }, roll)
		if not at then
			-- (No obvious container free: anywhere in those places.)
			local areas = {}
			for _, spot in options do
				table.insert(areas, spot.area)
			end
			Game.Search.fillAmong(among(areas), { { item = key, n = 1 } }, roll)
			continue
		end
		local other = nil
		for _, spot in options do
			if spot ~= at and #spotPool(spot) > 0 then
				other = spot
				break
			end
		end
		local named = { at }
		if other then
			table.insert(named, if roll:NextNumber() < 0.5 then 1 else 2, other)
		end
		S.keyPlaces[key] = named
	end
end

-- `need` fuses, one each in `need` of the tool places (the medicine cabinet holds the spare).
local function dealFuses(roll: Random, need: number)
	S.fuseSpots = {}
	local left = need
	for _, spot in shuffle(FUSE_SPOTS) do
		if left <= 0 then
			break
		end
		local at, h = dealAt({ spot }, { item = "Fuse", n = 1 }, roll)
		if at then
			left -= 1
			table.insert(S.fuseSpots, { spot = at, handle = h })
		end
	end
	if left > 0 then
		local fuses = {}
		for _ = 1, left do
			table.insert(fuses, { item = "Fuse", n = 1 })
		end
		Game.Search.fillAmong(among({ "Lodge", "Mess", "Barn", "Garage" }), fuses, roll)
	end
end

-- The keyed doors and the medicine cabinet (registerSearch): their Search opts, read as they're
-- tried, so a locked line can name where this round's key is (keyedLocks, up top).

local function keyTexts()
	for key, l in keyedLocks do
		local where = keyWhere(key)
		l.opts.lockedText = l.base .. (if where then ": try " .. where .. "." else ".") .. (l.extra or "")
	end
end

local function deal(roll: Random)
	Game.Search.reset(GROUP)
	local S2 = Game.Search
	-- The medicine cabinet stays shut until its key is used.
	if S.medContainer then
		S.medContainer.prompt.Enabled = false
	end
	-- Part 1: the bolt cutters (one set) at one of the stops, in its obvious place (CUTTER_SPOTS);
	-- batteries and change along the road.
	local stops = shuffle({ "Gas", "Motel", "RV" })
	local spots = {}
	for _, name in stops do
		table.insert(spots, CUTTER_SPOTS[name])
	end
	local cutAt =
		dealAt(spots, { item = "Cutters", n = 1, text = "Bolt cutters. Rusty, but they'll cut a chain." }, roll)
	S.cutterStop = cutAt and cutAt.area
	if not cutAt then
		S2.fillAmong(
			among({ "Gas", "Motel", "RV" }),
			{ { item = "Cutters", n = 1, text = "Found bolt cutters!" } },
			roll
		)
	end
	-- ...and a second pair in the ranger's tool bag at the wreck, in its woods (Bigfoot.luau).
	S2.fillAmong(among({ "Wreck" }), { { item = "Cutters", n = 1, text = Bigfoot.BAG_TEXT } }, roll)
	S2.fillAmong(among({ "WreckCab" }), { { text = Bigfoot.TRUNK_TEXT } }, roll)
	S2.fillAmong(among(ROAD_AREAS), {
		{ battery = 35 },
		{ battery = 35 },
		{ item = "Snack", text = Game.Nights.snackLine(roll) },
		{ coins = 3 },
		{ coins = 2 },
		{ text = "A road atlas. Camp Sundown is circled in red. Twice." },
		{ text = "Dozens of Starlite Motel matchbooks." },
	}, roll)
	-- Part 2: keys, fuses, batteries.
	local need = if diff.Mode == "Easy" then 2 else (diff.FusesNeeded or 3)
	S.fusesNeed = need
	if S.medContainer then
		S2.fillAmong(
			{ S.medContainer },
			{ { item = "Fuse", n = 1, text = "Behind the iodine bottles: a fuse." } },
			roll
		)
	end
	-- (Keys first: their places are few; the fuses have the tool places.)
	dealKeys(roll)
	dealFuses(roll, need) -- (one spare: the medicine cabinet's)
	-- A spare pair of cutters in the camp (the county gate at the end).
	S2.fillAmong(
		among({ "Garage", "Barn" }),
		{ { item = "Cutters", n = 1, text = "Bolt cutters, hung on a nail." } },
		roll
	)
	S2.fillAmong(among({ "Boathouse" }), { { minion = "Rat", text = "Something squirms out of it!" } }, roll)
	S2.fillAmong(among(CAMP_AREAS), {
		{ battery = 35 },
		{ battery = 35 },
		{ battery = 35 },
		{ battery = 25 },
		{ item = "Snack", text = Game.Nights.snackLine(roll) },
		{ item = "Snack", text = Game.Nights.snackLine(roll) },
		{ coins = 3 },
		{ coins = 3 },
		{ coins = 2 },
		{ text = "A camper's flashlight, batteries leaked to green crust." },
		{ text = "A friendship bracelet, half finished. ELI, in orange thread." },
		{ text = "A tin of mosquito cream, 1968." },
		{ text = "A whistle on a red lanyard. Just like his." },
	}, roll)
	-- Last, into whatever's still empty along the road or in the camp: a box or two of rounds
	-- for the guns (server/Gun, its own dice).
	if Game.Gun then
		local areas = table.clone(ROAD_AREAS)
		table.move(CAMP_AREAS, 1, #CAMP_AREAS, #areas + 1, areas)
		Game.Gun.scatter(among(areas))
	end
end

-- Handles made once in init (prompts, holds, hinges, saved poses) live in S beside the per-round
-- state; a reset keeps these and clears the rest.
local PERSIST = {
	"fusePrompt",
	"chokeHold",
	"safeHinge",
	"safeLock",
	"paPrompt",
	"bayHome",
	"winchHold",
	"pumpPrompt",
	"garageHome",
	"garageHomeSaved",
	"liftHold",
	"medContainer",
	"homeTowerBlock",
	"homeCutoffBlock",
}

function Objectives.reset(difficulty)
	token += 1
	diff = difficulty
	Bigfoot.reset(difficulty)
	Gnomes.reset(difficulty)
	roundFolder:ClearAllChildren()
	Locals.spawn(Game, roundFolder) -- (the night's harmless bystanders; their bodies load in the background)
	table.clear(coinList)
	table.clear(hinted)
	local keep = {}
	for _, k in PERSIST do
		keep[k] = S[k]
	end
	table.clear(S)
	for k, v in keep do
		S[k] = v
	end
	wagon, truck, wagonProp, truckProp = nil, nil, nil, nil
	if FreeCar then
		pcall(FreeCar.stopAll, GROUP)
	end
	setPart(1)
	gs:SetAttribute("N4Power", false)
	setPower(false)
	for i = 1, 3 do
		slotColor(i, false)
	end
	S.fuses = 0
	if S.fusePrompt then
		S.fusePrompt.Enabled = true
	end
	for name in gates do
		gateReset(name)
	end
	local roll = Random.new()
	setupRoadBlocks(roll)
	buildCutoffTree()
	setupTreeWinch()
	-- Garage door down, bay door down, safe shut.
	local gd = P("GarageDoor")
	if gd and S.garageHomeSaved then
		gd.CFrame = S.garageHomeSaved
	end
	garageApply(0)
	bayApply(0)
	if S.safeHinge then
		S.safeHinge.set(0)
	end
	-- (Doors, locks, containers.)
	deal(roll)
	keyTexts()
	-- On Easy the box wants fewer: the spare slots already hold an old fuse (the stencil says 3).
	S.fusePre = math.max(0, FUSE_SLOTS - (S.fusesNeed or FUSE_SLOTS))
	for i = FUSE_SLOTS - S.fusePre + 1, FUSE_SLOTS do
		slotColor(i, true)
	end
	S.know = {}
	S.passed = {}
	setupBanners(roll)
	if S.paPrompt then
		S.paPrompt.Enabled = true
	end
	if S.pumpPrompt then
		S.pumpPrompt.Enabled = true
	end
	for _, d in data.DoorStates or {} do
		if d.lockedMod then
			d.lockedMod.Parent = nil
		end
	end
	spawnWagon()
	spawnTruck()
	setupTruckPrompts()
	spawnBoat()
	-- The gas can in the boathouse cage.
	local can = Sp("JerryCan")
	if can then
		spawnItem("JerryCan", can)
	end
	spawnCoins(data.Coins or {}, 14)
	setStage("Drive")
end

function Objectives.start()
	local my = token
	task.spawn(loop, my)
	task.spawn(function()
		-- The opening: dusk on the lake road, the wagon ticking over.
		local s = L.Stops.Start
		local g = Kit.ground(s.pos.X, s.pos.Y)
		local f = Vector3.new(s.face.X, 0, s.face.Y)
		local ahead = g + f * 160
		local shots = {
			{
				from = CFrame.lookAt(g + f * -40 + Vector3.new(0, 38, 0), ahead + Vector3.new(0, 10, 0)),
				to = CFrame.lookAt(g + f * -10 + Vector3.new(0, 28, 0), ahead + Vector3.new(0, 6, 0)),
				time = 4,
				fadeIn = 1,
				text = "ROUTE 9 · CAMP SUNDOWN 9 MI",
			},
			{
				from = CFrame.lookAt(
					g + Vector3.new(f.Z, 0, -f.X) * 12 + f * 8 + Vector3.new(0, 4, 0),
					g + Vector3.new(0, 2.5, 0)
				),
				to = CFrame.lookAt(
					g + Vector3.new(f.Z, 0, -f.X) * 9 + f * 4 + Vector3.new(0, 3.5, 0),
					g + Vector3.new(0, 2.5, 0)
				),
				time = 3.5,
				text = "Report by sundown.",
				fadeOut = 0.5,
			},
		}
		Game.Nights.cutscene(shots, { wait = true, skippable = true })
		if my ~= token then
			return
		end
		if wagon then
			boardAll(wagon)
		else
			notify(nil, "Get in the wagon (E) and follow Route 9 south.", PALE)
		end
		Sunny.wake(if diff.Mode == "Hard" then 35 elseif diff.Mode == "Easy" then 90 else 55)
	end)
end

function Objectives.stop()
	token += 1
	Rules.stop()
	Sunny.stop()
	if FreeCar then
		pcall(FreeCar.stopAll, GROUP)
	end
	wagon, truck = nil, nil
	Game.Nights.setTimer(0)
	Locals.clear(Game)
	roundFolder:ClearAllChildren()
	stage = "None"
	setPart(0)
	gs:SetAttribute("N4Rule", "")
	gs:SetAttribute("SideObjective", nil)
end

-- The stage it's at (Night4/Attention runs by it).
function Objectives.stageName(): string
	return stage
end

-- Respawns ----------------------------------------------------------------------------------------------

function Objectives.respawns(): { CFrame }
	local list = {}
	if part == 1 then
		local cp = wagon and carPos(wagon)
		if not cp and wagonProp then
			cp = wagonProp:GetPivot().Position
		end
		-- (A wagon in the lake is no place to come back: the road checkpoints nearest it instead.)
		if cp and select(1, World.waterAt(cp.X - O.X, cp.Z - O.Z)) ~= nil then
			local near = roadCheckpoints()
			local at = cp
			table.sort(near, function(x, y)
				return (x.Position - at).Magnitude < (y.Position - at).Magnitude
			end)
			return { near[1], near[2] }
		end
		if cp then
			for _, off in { Vector3.new(6, 3, 0), Vector3.new(-6, 3, 0), Vector3.new(0, 3, 12) } do
				local at = floorAt(cp + off + Vector3.new(0, 2, 0))
				if at then
					table.insert(list, CFrame.new(at + Vector3.new(0, 3, 0)))
				end
			end
		end
		if #list == 0 then
			list = roadCheckpoints()
		end
		return list
	end
	for _, cf in data.Respawns or {} do
		table.insert(list, cf)
	end
	if stage == "Escape" then
		local tp = truckPart()
		if tp then
			table.insert(list, CFrame.new(tp.Position + Vector3.new(0, 4, 0) + tp.CFrame.RightVector * 7))
		end
	end
	if #list == 0 then
		local g = campAt("Parade")
		table.insert(list, CFrame.new(g + Vector3.new(0, 4, 0)))
	end
	return list
end

function Objectives.onPlayerRespawned(p: Player)
	if part == 1 and wagon then
		task.delay(0.5, function()
			if alive(p) and not seated(p) then
				call(wagon, "board", p)
			end
		end)
	end
end

function Objectives.onPlayerDied(p: Player, pos: Vector3?)
	if FreeCar then
		pcall(FreeCar.onPlayerDied, p)
	end
	-- (Coming back with a life to spare, they keep what they had: Round.isRespawning.)
	if not Game.Round.isRespawning(p) then
		dropAll(p, pos)
	end
end

function Objectives.onRequest(p: Player, action: string, value: any)
	if action ~= "Drive" then
		return
	end
	if value == "N4Radio" then
		local car = nil
		if FreeCar then
			local ok, c = pcall(FreeCar.carOf, p)
			car = if ok then c else nil
		end
		local m = carModel(car)
		if m then
			local st = ((m:GetAttribute("N4Station") or 0) + 1) % 6
			setRadio(car, st)
			sfx("N4RadioClick", m:GetPivot().Position, { Volume = 0.6 })
		end
		return
	end
	if FreeCar then
		local ok, err = pcall(FreeCar.onRequest, p, action, value)
		if not ok then
			warn("[Night4] FreeCar.onRequest:", err)
		end
	end
end

-- Init ---------------------------------------------------------------------------------------------------

local function registerSearch(out)
	data.SearchList = {}
	for _, spec in out.Containers do
		if not spec.part or not spec.part.Parent then
			continue
		end
		local handle = Game.Search.container(spec.part, {
			group = GROUP,
			label = spec.label,
			time = spec.time or 1.5,
			noise = spec.noise or 12,
			lid = spec.lid,
			lidOpen = spec.lidOpen,
			sound = spec.sound,
		})
		table.insert(data.SearchList, { area = spec.area or "Camp", handle = handle, tag = spec.tag })
		if spec.tag == "MedCabinet" then
			S.medContainer = handle
			data.MedContainer = handle
		end
	end
	-- The medicine cabinet: locked until the infirmary key is used.
	local med = data.MedContainer
	if med then
		local opts = {
			group = GROUP,
			key = "InfirmaryKey",
			label = "Medicine cabinet",
			lockedText = "Locked. Needs the infirmary's cabinet key.",
			onUnlock = function()
				med.prompt.Enabled = true
			end,
			onReset = function()
				med.prompt.Enabled = false
			end,
		}
		local ok, lock = pcall(Game.Search.lock, med.part, opts)
		if ok and lock then
			keyedLocks.InfirmaryKey = { opts = opts, base = "Locked. It needs the cabinet key", state = lock }
			lock.prompt.Triggered:Connect(function(p)
				if not lock.unlocked and not has(p, "InfirmaryKey") then
					know("InfirmaryKeyNeed")
				end
			end)
		end
		med.prompt.Enabled = false
	end
	for _, n in out.Notes do
		if not n.part or not n.part.Parent then
			continue
		end
		local pr = prompt(n.part, "Read", n.title, 0.3, 7)
		pr.Triggered:Connect(function(p)
			if not alive(p) then
				return
			end
			local text = if typeof(n.text) == "function" then n.text() else n.text
			notify(p, text, PALE)
			sfx("N4Paper", n.part.Position, { Volume = 0.4 })
		end)
	end
	data.DoorStates = {}
	for _, d in out.Doors do
		local model = d.model
		if not model or not model.Parent then
			continue
		end
		local opts = {
			group = GROUP,
			label = d.label,
			key = d.key,
			angle = d.angle or -100,
			consume = false,
			oneWay = d.oneWay,
			lockedText = if d.key then "Locked. It needs " .. (ITEM_NAMES[d.key] or d.key) .. "." else nil,
			onUnlock = function()
				-- He can walk through it now.
				local leaf = partOf(model)
				local entry = data.DoorStates[model]
				if leaf and entry and entry.lockedMod then
					entry.lockedMod.Parent = leaf
				end
			end,
		}
		local ok, state = pcall(Game.Search.door, model, d.hinge, opts)
		if ok and state and d.key then
			-- (Its locked line names where this round's key is: keyTexts.) Tried while locked, the
			-- goal says where too, and walking into those places you think where in there.
			local key = d.key
			keyedLocks[key] = {
				opts = opts,
				base = "Locked. It needs " .. (ITEM_NAMES[key] or key),
				extra = if key == "BoathouseKey" then " Or crank the bay door up from the dock." else nil,
				state = state,
			}
			local leaf = partOf(model)
			local pr = leaf and leaf:FindFirstChildOfClass("ProximityPrompt")
			if pr then
				pr.Triggered:Connect(function(p)
					if state.locked and not has(p, key) then
						know(key .. "Need")
					end
				end)
			end
		end
		if ok and state then
			local leaf = partOf(model)
			local entry = { state = state }
			-- A locked door isn't a way through for his pathing until it's opened.
			if d.key and leaf then
				local mod = leaf:FindFirstChildOfClass("PathfindingModifier")
				if mod then
					entry.lockedMod = mod
					mod.Parent = nil
				end
			end
			data.DoorStates[model] = entry
			if leaf then
				Sunny.registerDoor(state, leaf.Position)
			end
		end
	end
end

function Objectives.init(game_, out)
	Game = game_
	data = out
	roundFolder = Instance.new("Folder")
	roundFolder.Name = "Round"
	roundFolder.Parent = out.Root
	local Server = script.Parent.Parent.Parent
	local vehicles = Server:FindFirstChild("Vehicles")
	local mod = vehicles and vehicles:FindFirstChild("FreeCar")
	if mod then
		local ok, fc = pcall(require, mod)
		if ok and typeof(fc) == "table" then
			FreeCar = fc
			local ok2, err = pcall(fc.init, Game)
			if not ok2 then
				warn("[Night4] FreeCar.init failed:", err)
			end
		else
			warn("[Night4] FreeCar failed to load:", fc)
		end
	else
		warn("[Night4] Server.Vehicles.FreeCar not found: the cars are props (Drive on prompts)")
	end
	registerSearch(out)
	registerProps()
	setupTowerMap()
	setupGateChains()
	setupPower()
	setupSafe()
	setupPA()
	setupBoathouse()
	setupGarage()
	local gd = P("GarageDoor")
	if gd then
		S.garageHomeSaved = gd.CFrame
	end
	-- Indoors, for the client (areas) and the rules.
	local rooms = {}
	for _, b in out.Indoors do
		table.insert(rooms, {
			n = b.name,
			a = { math.floor(b.min.X), math.floor(b.min.Y), math.floor(b.min.Z) },
			b = { math.ceil(b.max.X), math.ceil(b.max.Y), math.ceil(b.max.Z) },
		})
	end
	out.Root:SetAttribute("Rooms", HttpService:JSONEncode(rooms))
	Rules.init(Game, out, inWater)
	Locals.preload(Game)
	local _ = ServerStorage
end

-- Debug (GigglesDebug) -------------------------------------------------------------------------------------

local function tp(p: Player?, pos: Vector3)
	if p and p.Character then
		if seated(p) and FreeCar then
			pcall(FreeCar.onPlayerDied, p)
		end
		p.Character:PivotTo(CFrame.new(pos + Vector3.new(0, 4, 0)))
	end
end

Objectives.debug = {
	stage = function()
		local known = {}
		for k in S.know or {} do
			table.insert(known, k)
		end
		table.sort(known)
		return string.format(
			"%s · part %d · rule %s · %s · knows %s",
			stage,
			part,
			Rules.current(),
			Sunny.describe(),
			if #known > 0 then table.concat(known, ", ") else "nothing yet"
		)
	end,
	-- "night loot": where this round's cutters, keys and fuses went (KEY_SPOTS etc.), and whether
	-- anyone has tried what each key opens yet ("need": the goal and locked lines name them).
	loot = function()
		local out = {}
		for _, c in data.SearchList or {} do
			local h = c.handle
			local item = h.contents and h.contents.item
			if item == "Cutters" or item == "Fuse" or (item and string.find(item, "Key")) then
				table.insert(
					out,
					string.format("%s: %s (%s)%s", item, h.label, c.area, if h.searched then " [taken]" else "")
				)
			end
		end
		table.sort(out)
		local named = {}
		for key in S.keyPlaces or {} do
			table.insert(
				named,
				key .. " → " .. (keyWhere(key) or "?") .. (if knows(key .. "Need") then " (need)" else "")
			)
		end
		table.sort(named)
		return { items = out, keyPlaces = named, fuses = fuseWhere(), cutterStop = S.cutterStop }
	end,
	camp = function()
		Objectives.cutoff(true)
		return "Part 2"
	end,
	cutoff = function()
		Objectives.cutoff(false)
		return "cut-off"
	end,
	gate = function()
		gateOpen("BackGate", true)
		S.backGateOpen = true
		return "back gate open"
	end,
	power = function()
		S.fuses = S.fusesNeed or 3
		setPower(true)
		refresh()
		return "power on"
	end,
	truck = function()
		S.keysUsed, S.fueled = true, true
		call(truck, "setLocked", false)
		call(truck, "setFuel", 1)
		call(truck, "setEngine", true)
		openGarage(1)
		refresh()
		return "truck ready, door open"
	end,
	tree = function()
		treeFall(true)
		treeClear()
		return "tree cleared"
	end,
	escape = function()
		treeFall(true)
		treeClear()
		Objectives.startEscape()
		return "escape"
	end,
	boat = function(p)
		S.boatFuel, S.boatRunning = true, true
		S.bay = 1
		bayApply(1)
		if p and boat and boat.PrimaryPart then
			tp(p, boat.PrimaryPart.Position + Vector3.new(0, 3, 0))
		end
		return "launch fuelled and running, bay door up"
	end,
	code = function()
		return "safe code " .. tostring(S.code) .. " · blocked " .. tostring(S.blocked)
	end,
	rule = function(_p, a)
		Rules.force(tostring(a or ""))
		return "rule " .. tostring(a)
	end,
	pa = function()
		Rules.shutOff()
		return "PA off"
	end,
	calm = function(_p, a)
		Sunny.setCalm(a ~= "off")
		return "calm " .. tostring(a ~= "off")
	end,
	sunny = function()
		return Sunny.describe()
	end,
	tp = function(p, a)
		local where = tostring(a or "")
		if L.Stops[where] then
			tp(p, Kit.ground((L.Stops[where].pos or L.Stops[where].a).X, (L.Stops[where].pos or L.Stops[where].a).Y))
		elseif L.Camp[where] and (L.Camp[where].pos or L.Camp[where].a) then
			local v = L.Camp[where].pos or L.Camp[where].a
			tp(p, Kit.ground(v.X, v.Y))
		else
			return "unknown place"
		end
		return "tp " .. where
	end,
	give = function(p, a)
		if p then
			Game.Items.give(p, tostring(a), 1)
		end
		return "gave " .. tostring(a)
	end,
	car = function()
		-- (FreeCar's own state for every car, compact: execute_luau can't reach the live module)
		if not FreeCar then
			return "no FreeCar"
		end
		local lines = {}
		for _, c in FreeCar.debug() do
			local seats = {}
			for _, n in c.seats do
				table.insert(seats, if n then n else "-")
			end
			table.insert(
				lines,
				string.format(
					"%s pos=(%.0f,%.0f,%.0f) v=%.1f awake=%s engine=%s fuel=%.2f surface=%s air=%s slope=%.0f water=%s sink=%s seats=%s still=%s idle=%s hits=%s",
					tostring(c.id),
					c.pos.X,
					c.pos.Y,
					c.pos.Z,
					c.speed or 0,
					tostring(c.awake),
					tostring(c.engine),
					c.fuel or -1,
					tostring(c.surface),
					tostring(c.air),
					c.slope or 0,
					tostring(c.water),
					tostring(c.sinking),
					table.concat(seats, ","),
					tostring(c.still),
					tostring(c.idle),
					tostring(c.hits)
				)
			)
		end
		return table.concat(lines, "\n")
	end,
}

return Objectives
