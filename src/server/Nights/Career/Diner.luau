-- ModuleScript → Server.Nights.Career.Diner
-- The burger place's trade (Neighborhood/BurgerPlace builds it). 2026-12-18, the owner: "another
-- building which is like a fast food place that sells burgers, open at night, and you can go in
-- the drive thru ... so you can go in, since its open at night, or go to drive thru".
--   Buying       A prompt on each part the building tags (BurgerPlace.ORDER_TAG): the pad on
--                the counter, and the shelf at the pick-up window, which a driver reaches from
--                the wheel (attr DriveUp: client Reach lets that one through to someone sat in
--                a car). "Buy a burger": PRICE off your cash, eaten on the spot: the candy
--                bar's health back (Config.SnackHeal) and your wind, with its sounds.
--   Who sells    Whoever of the staff is still at work: awake, calm, not tied. With nobody at
--                work, or once you've made trouble there (Residents' `troubleAt`), nobody
--                serves you.
-- BurgerPlace.ON = false: no burger place, and this does nothing.
--
-- Studio: `night career diner [stand|go <where>|buy|count|clear]` (Diner.debug).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local BurgerPlace = require(script.Parent.Neighborhood.BurgerPlace)

local Diner = {}

-- Tunables ---------------------------------------------------------------------------------------------

Diner.PRICE = 10 -- a burger
local REACH = 11 -- how far from the counter's pad a buyer may stand
local REACH_DRIVE = 16 -- ...and from the pick-up shelf, sat in a car in the lane
local AGAIN = 1.5 -- seconds between one player's burgers
local PALE = Color3.fromRGB(190, 184, 172)
local WARM = Color3.fromRGB(255, 205, 60)
local SOLD = { "Here you go.", "Enjoy your meal.", "One burger. Have a good night.", "Order up." }

local Game: any = nil
local ctx: any = nil
local Residents: any = nil
local Loot: any = nil
local Demolish: any = nil
local bound = false
local lastBuy: { [Player]: number } = {}
local stood: any = nil -- the one the debug word stood up (its house record)
local stoodIn = 0 -- how long it took to build, seconds

local function part(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

local function tell(player: Player, text: string, color: Color3?)
	if Game and Game.Nights and Game.Nights.notify then
		Game.Nights.notify(player, text, color or PALE)
	else
		Net.Event:FireClient(player, "Notify", text, color or PALE)
	end
end

local function houseOf(id: any): any?
	local out = ctx and ctx.out
	for _, h in (out and out.Houses) or {} do
		if h.id == id then
			return h
		end
	end
	return nil
end

-- Whoever of that place's staff is at work, nearest `at`.
local function server(house: any, at: Vector3): any?
	if not Residents then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, r in Residents.peopleOf(house) do
		if (r.state == "Calm" or r.state == "Return") and r.root and r.root.Parent then
			local d = (r.root.Position - at).Magnitude
			if d < bestD then
				best, bestD = r, d
			end
		end
	end
	return best
end

-- One burger for `player` at `point` (a tagged part). Returns what happened, in words.
local function buy(player: Player, point: BasePart): string
	local now = os.clock()
	if now - (lastBuy[player] or -math.huge) < AGAIN then
		return "too soon"
	end
	local root = Game and Game.Survivors and Game.Survivors.root(player)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not root or not h or h.Health <= 0 then
		return "no body"
	end
	local drive = point:GetAttribute("DriveUp") == true
	if (root.Position - point.Position).Magnitude > (if drive then REACH_DRIVE else REACH) then
		return "too far"
	end
	local house = houseOf(point:GetAttribute("HouseId"))
	if not house or not Residents then
		return "no such place"
	end
	if Residents.kit.troubleAt(house, player) then
		tell(player, "They won't serve you now.")
		return "trouble here: not served"
	end
	local who = server(house, point.Position)
	if not who then
		tell(player, "Nobody's serving.")
		return "nobody at work"
	end
	if not (Game.Data and Game.Data.spend and Game.Data.spend(player, Diner.PRICE)) then
		tell(player, "Not enough cash.")
		return "not enough cash"
	end
	lastBuy[player] = now
	local before = h.Health
	h.Health = math.min(h.MaxHealth, h.Health + Config.SnackHeal)
	Net.Event:FireClient(player, "Stamina")
	Net.Event:FireAllClients("Sfx", "SnackWrapper", root, { Volume = 0.45 })
	task.delay(0.45, function()
		if root.Parent then
			Net.Event:FireAllClients("Sfx", "SnackEat", root, { Volume = 0.6 })
		end
	end)
	Residents.kit.say(who.head or who.root, SOLD[math.random(#SOLD)], who.voice)
	tell(player, string.format("A burger: -%s", Config.money(Diner.PRICE)), WARM)
	return string.format(
		"sold by %s for %s: health %.0f → %.0f of %.0f",
		who.model.Name,
		Config.money(Diner.PRICE),
		before,
		h.Health,
		h.MaxHealth
	)
end

local function hang(point: Instance)
	if not point:IsA("BasePart") or point:FindFirstChild("BurgerPrompt") then
		return
	end
	local drive = point:GetAttribute("DriveUp") == true
	local p = Instance.new("ProximityPrompt")
	p.Name = "BurgerPrompt"
	p.ObjectText = if drive then "Pick-up window" else "Counter"
	p.ActionText = string.format("Buy a burger (%s)", Config.money(Diner.PRICE))
	p.HoldDuration = 0.4
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.MaxActivationDistance = if drive then REACH_DRIVE - 2 else REACH - 3
	p.RequiresLineOfSight = false
	if drive then
		p:SetAttribute("DriveUp", true)
	end
	p.Triggered:Connect(function(player)
		local ok, err = pcall(buy, player, point)
		if not ok then
			warn("[Career/Diner] buy:", err)
		end
	end)
	p.Parent = point
end

function Diner.init(game_: any, _out: any?, ctx_: any?)
	Game = game_
	ctx = ctx_
	Residents = part("Residents")
	Loot = part("Loot")
	Demolish = part("Demolish")
	if bound or not BurgerPlace.ON then
		return
	end
	bound = true
	CollectionService:GetInstanceAddedSignal(BurgerPlace.ORDER_TAG):Connect(hang)
	for _, point in CollectionService:GetTagged(BurgerPlace.ORDER_TAG) do
		hang(point)
	end
end

-- (A new town: the one stood up for a test went with the old one.)
function Diner.rebuild()
	stood = nil
end

-- Studio --------------------------------------------------------------------------------------------

local function countParts(m: Instance): (number, number)
	local n, lights = 0, 0
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then
			n += 1
		elseif x:IsA("Light") then
			lights += 1
		end
	end
	return n, lights
end

local function theOne(): any?
	if stood and stood.model and stood.model.Parent then
		return stood
	end
	stood = nil
	local out = ctx and ctx.out
	for _, h in (out and out.Houses) or {} do
		if h.kind == BurgerPlace.KIND and h.model and h.model.Parent then
			return h
		end
	end
	return nil
end

-- Is the box `size` (across, deep) about `cf` bare ground at `g`? (a grid of rays down)
local function bare(cf: CFrame, size: Vector2, g: number, skip: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	-- (nothing standing on it: a tree's trunk slips between the rays)
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = skip
	over.MaxParts = 60
	local box = Vector3.new(size.X + 8, 30, size.Y + 8)
	for _, x in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 17.5, 0), box, over) do
		if x.CanCollide and x.Transparency < 1 and not x:IsA("Terrain") then
			return false
		end
	end
	for ix = -4, 4 do
		for iz = -3, 3 do
			local p = cf * Vector3.new(ix / 4 * (size.X / 2 + 4), 80, iz / 3 * (size.Y / 2 + 4))
			local hit = workspace:Raycast(p, Vector3.new(0, -160, 0), params)
			if not hit or hit.Material == Enum.Material.Water or math.abs(hit.Position.Y - g) > 1.6 then
				return false
			end
		end
	end
	return true
end

local function standUp(player: Player, force: boolean): string
	local root = Game.Survivors.root(player)
	local out = ctx and ctx.out
	local world = ctx and ctx.root
	if not root or not out or not world then
		return "no body, or no town"
	end
	local marks = world:FindFirstChild("Landmarks")
	if not marks then
		return "no Landmarks folder in this town"
	end
	local g = if typeof(out.Ground) == "number" then out.Ground else root.Position.Y - 3
	local here = Vector3.new(root.Position.X, g, root.Position.Z)
	local size = BurgerPlace.SIZE
	local skip: { Instance } = { player.Character :: Model }
	local found: CFrame? = nil
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local a0 = math.atan2(look.Z, look.X)
	for _, far in if force then { 60 } else { 70, 100, 140, 190, 250, 320, 400 } do
		for i = 0, if force then 0 else 11 do
			local a = a0 + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * math.pi / 6
			local c = here + Vector3.new(math.cos(a), 0, math.sin(a)) * far
			local cf = CFrame.lookAt(c, here) -- (its front, the street side, at the tester)
			if force or bare(cf, size, g, skip) then
				found = cf
				break
			end
		end
		if found then
			break
		end
	end
	if not found then
		return "no bare ground for an 80 × 60 plot within 400 studs: `diner stand here` builds it 60 studs in front of you whatever's there"
	end
	local t0 = os.clock()
	local house = BurgerPlace.build(marks, { cf = found, size = size })
	if not house then
		return "BurgerPlace.build gave nothing"
	end
	stoodIn = os.clock() - t0
	stood = house
	table.insert(out.Houses, house)
	local items, staff = 0, "no staff (not on a job)"
	if ctx.phase and ctx.phase() == "Heist" then
		if Loot and Loot.fillHouse then
			items = Loot.fillHouse(house)
		end
		if Residents and Residents.addHouse then
			Residents.addHouse(house)
			staff = "staff sent for"
		end
	end
	if Demolish and Demolish.start then
		Demolish.start(out) -- (its list of what a blast can break, made again with this in it)
	end
	local n, lights = countParts(house.model)
	return string.format(
		"stood %.0f studs off at (%.0f, %.0f) in %.0f ms: %d parts, %d lights · %d things of loot · %s",
		(found.Position - here).Magnitude,
		found.Position.X,
		found.Position.Z,
		stoodIn * 1000,
		n,
		lights,
		items,
		staff
	)
end

function Diner.debug(d: { [string]: any })
	-- `night career diner stand [here]`: one built on bare ground near you, its front at you
	--   (`here`: 60 studs in front of you whatever's there). On a job it gets its loot and staff.
	-- `night career diner go <front|door|inside|counter|kitchen|lane|board|window|sign|side>`
	-- `night career diner count`: its parts and lights, and the gas station's beside them.
	-- `night career diner buy [drive]`: a burger, as the counter's (or the window's) prompt.
	-- `night career diner sweep [turn]`: a box the crew's car's size walked down the lane, and
	--   what of the building it would touch (turn: the corner's radius, 14: the car's tightest).
	-- `night career diner car [1-4]`: the crew's car stood in the lane (its way in, the board,
	--   the window, its way out), and how wide the car is against the lane.
	-- `night career diner clear`: the one `stand` built, gone again.
	-- `night career diner`: what's there: its staff and what they're doing, the registers.
	d.diner = function(player: Player, arg: any): string
		if not BurgerPlace.ON then
			return "BurgerPlace.ON is off"
		end
		local what, more = string.match(string.lower(tostring(arg or "")), "^(%S*)%s*(%S*)")
		if what == "stand" then
			local have = theOne()
			if have then
				return "there's one already (`diner go front`, `diner clear`)"
			end
			return standUp(player, more == "here")
		end
		local house = theOne()
		if not house then
			return "no burger place in this town (`diner stand`)"
		end
		if what == "clear" then
			if house ~= stood then
				return "that one's the town's own, not `stand`'s"
			end
			if Residents and Residents.dropHouse then
				Residents.dropHouse(house)
			end
			for _, m in CollectionService:GetTagged("CareerLoot") do
				if m:GetAttribute("House") == house.id and not m:GetAttribute("HeldBy") then
					m:Destroy()
				end
			end
			local out = ctx.out
			local i = table.find(out.Houses, house)
			if i then
				table.remove(out.Houses, i)
			end
			house.model:Destroy()
			stood = nil
			if Demolish and Demolish.start then
				Demolish.start(out)
			end
			return "cleared"
		elseif what == "go" then
			local cf = house.views and house.views[more]
			local root = Game.Survivors.root(player)
			if not cf or not root then
				local names = {}
				for k in house.views or {} do
					table.insert(names, k)
				end
				table.sort(names)
				return "go where? " .. table.concat(names, " | ")
			end
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = cf
			return "at " .. more
		elseif what == "count" then
			local n, lights = countParts(house.model)
			local line =
				string.format("the burger place: %d parts, %d lights (built in %.0f ms)", n, lights, stoodIn * 1000)
			local gas = house.model.Parent and house.model.Parent:FindFirstChild("Landmark_GasStation")
			if gas then
				local gn, gl = countParts(gas)
				line ..= string.format(" · the gas station: %d parts, %d lights", gn, gl)
			end
			return line
		elseif what == "buy" then
			for _, point in CollectionService:GetTagged(BurgerPlace.ORDER_TAG) do
				if
					point:IsA("BasePart")
					and point:IsDescendantOf(house.model)
					and (point:GetAttribute("DriveUp") == true) == (more == "drive")
				then
					local cash = Game.Data.coins(player)
					return string.format(
						"%s · cash %s → %s",
						buy(player, point),
						tostring(cash),
						tostring(Game.Data.coins(player))
					)
				end
			end
			return "no such order point"
		elseif what == "sweep" then
			-- (The lane walked by a box the size of the crew's car, no physics: along the back,
			-- round the corner at the car's tightest turn, down the side. What of the building
			-- it would touch.)
			local car = ctx and typeof(ctx.car) == "function" and ctx.car() or nil
			local size = Vector3.new(8.9, 6.1, 21.4)
			if car and car.Model and car.Model.Parent then
				local _, sz = car.Model:GetBoundingBox()
				size = sz
			end
			local lane = house.driveThru
			local a, b, c = lane[1].Position, lane[2].Position, lane[4].Position
			local along = (b - a).Unit -- (the back lane's way)
			local down = lane[4].LookVector -- (the side lane's)
			local turn = tonumber(more) or 14
			-- (the corner: where the two centre lines meet, the arc `turn` short of it each way)
			local corner = a + along * (c - a):Dot(along)
			local centre = corner - along * turn + down * turn
			local poses: { CFrame } = {}
			local from = a
			local n1 = math.floor(((corner - along * turn) - from).Magnitude / 2)
			for i = 0, n1 do
				local p = from + along * (i * 2)
				table.insert(poses, CFrame.lookAt(p, p + along))
			end
			for i = 1, 11 do
				local th = i / 12 * math.pi / 2
				local p = centre + along * (math.sin(th) * turn) - down * (math.cos(th) * turn)
				local dir = along * math.cos(th) + down * math.sin(th)
				table.insert(poses, CFrame.lookAt(p, p + dir))
			end
			local start = corner + down * turn
			for i = 0, math.floor((c - start).Magnitude / 2) do
				local p = start + down * (i * 2)
				table.insert(poses, CFrame.lookAt(p, p + down))
			end
			local over = OverlapParams.new()
			over.FilterType = Enum.RaycastFilterType.Include
			over.FilterDescendantsInstances = { house.model }
			local hits: { [string]: number } = {}
			local count = 0
			local box = Vector3.new(size.X, size.Y - 1, size.Z)
			for _, cf in poses do
				-- (from 1 stud up: the paving and a walk's kerb are driven over)
				for _, x in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 1 + box.Y / 2, 0), box, over) do
					if x.CanCollide then
						local m = x:FindFirstAncestorWhichIsA("Model")
						local name = (if m and m ~= house.model then m.Name .. "." else "") .. x.Name
						if not hits[name] then
							count += 1
						end
						hits[name] = (hits[name] or 0) + 1
					end
				end
			end
			local names = {}
			for k, v in hits do
				table.insert(names, string.format("%s (%d)", k, v))
			end
			table.sort(names)
			return string.format(
				"a box %.1f wide, %.1f long, %d places along the lane, a %g-stud turn at the corner: %s",
				size.X,
				size.Z,
				#poses,
				turn,
				if count == 0 then "touches nothing of the building" else "touches " .. table.concat(names, ", ")
			)
		elseif what == "car" then
			local car = ctx and typeof(ctx.car) == "function" and ctx.car() or nil
			if not car or not car.Model or not car.Model.Parent then
				return "no crew car (on a job only)"
			end
			local i = math.clamp(tonumber(more) or 2, 1, #house.driveThru)
			car.teleport(house.driveThru[i] + Vector3.new(0, 2.5, 0))
			local _, size = car.Model:GetBoundingBox()
			return string.format(
				"%s at spot %d of the lane · the car is %.1f wide, %.1f long, %.1f high · the lane is %.1f wide",
				car.Model.Name,
				i,
				size.X,
				size.Z,
				size.Y,
				house.laneWidth or 0
			)
		end
		local rows = {}
		if Residents then
			for _, r in Residents.peopleOf(house) do
				table.insert(rows, string.format("%s %s", r.model.Name, r.state))
			end
		end
		local tills = {}
		for _, m in CollectionService:GetTagged("CareerLoot") do
			if m:GetAttribute("House") == house.id and m:GetAttribute("LootId") == "Till" then
				table.insert(tills, "$" .. tostring(m:GetAttribute("Value")))
			end
		end
		return string.format(
			"the burger place at (%.0f, %.0f) · staff: %s · registers: %s · a burger %s, +%d health",
			house.model:GetPivot().Position.X,
			house.model:GetPivot().Position.Z,
			if #rows > 0 then table.concat(rows, ", ") else "none",
			if #tills > 0 then table.concat(tills, ", ") else "none",
			Config.money(Diner.PRICE),
			Config.SnackHeal
		)
	end
end

return Diner
