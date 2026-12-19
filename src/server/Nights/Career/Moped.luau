-- ModuleScript → Server.Nights.Career.Moped
-- Mopeds (docs/CAREER.md; 2026-12-15, the owner: "and also we should have like mopeds in the game
-- around houses sometimes, that you can steal, if you crash into a house with it, it will do very
-- minimal damage to the house, alternatively it is a heavy object, so you can take it and sell it,
-- or you can just drive it if you have the perk to unlock it, and then you can ride it around sort
-- of like a car and you can shoot from it, like do drive bys while riding it, once you've stolen
-- the first one, you unlock it as a vehicle, like the helicopter, and it will now be parket near
-- your car on subsequent robberies"). All of it is behind Shared's MOPEDS switch (Shared.Moped is
-- nil with it off, and Career doesn't list this part). Numbers: Shared.Moped.
--   • Where: a job's start stands Moped.Houses of them by houses that have a driveway (never the
--     party house), which houses and which paint by the town's own seed (out.Seed), so a seed's
--     town has the same ones. At a house the first of SPOTS with room: beside the drive up by
--     the house, on the drive's edge there, beside it halfway down, down the drive, beside the
--     porch's steps (a house where none has room gets none, and another house is asked).
--     Room is level ground that's no road, clear of every car's whole body (CAR_SIDE, CAR_END),
--     with nothing solid and nothing to be seen in a box round it (a wall, a fence, a bin, a
--     hedge), and clear of every door of the house, the front door's step and the walk down
--     from it. And a spot's only taken beside something, a parked car or the house itself
--     (`beside`): none stands out on a lawn by itself.
--   • What one is: a FreeCar (server/Vehicles/FreeCar) of its own group, "CareerMoped", built by
--     Career/MopedLook, with its own handling (opts.tune: Shared.Moped.Tune over Shared.Vehicles'
--     Car) and top speed. So it's driven with a car's keys, seen through a car's camera, has a
--     car's speedo, lights (L) and horn (H), is got off with E or Space, and the police and the
--     creatures take whoever's on it for someone in a car. It has no hp: nothing wears it, nothing
--     blows it up (a car's blast and its "the engine's dead" lines are a car's). Two seats: the
--     rider's and one behind.
--   • Its prompts (on the moped; this part says nothing on screen, ever): "Ride" (E) for whoever
--     may ride it, "Get on" (E) behind a rider for anyone, "Carry" for one stood by a house. The
--     client shows each player their own (client Career/Moped: "Carry" is on G where "Ride" is on
--     E, and reads "Too heavy" for someone who can't lift it); the server here decides.
--   • Riding: a town's moped takes the perk (Shared.Moped.Perk, the upgrade "Two wheels"); the
--     crew's own takes nothing. The engine's on while someone's at the bars and off when they get
--     off (the client folds the stand by it), and its lamp goes out with it. Whoever gets off
--     is stood beside it (FreeCar's exit spot, told to their own machine too: stepOff).
--   • A crash (FreeCar's onCrash: into something solid at its CrashSpeed or more). A building's
--     wall never gives to it (opts.gives: only what the night calls soft does, a fence, a hedge, a
--     bin, a mailbox, and never a lamp post). At Moped.Dent or more into a building it leaves a
--     dent (a dark scuff on the wall, chips of it thrown) and any pane within reach of the bars
--     breaks; nothing of the building comes loose (Career/Demolish isn't asked). At Moped.Throw or
--     more everyone on it comes off: stood beside it, hurt by how fast (Moped.Hurt, never their
--     last health) and down for a moment (Items.ragdoll, as someone who bails from a car).
--   • Heavy loot: "Carry" on one stood by a house takes it up as the loot kind "Moped" (size L:
--     both hands, never in the bag; on a job the Heavy lifting upgrade or the nitrogen, as any
--     heavy thing: Handling.canLift), worth Moped.Value in the car's boot or the truck. Set down
--     or thrown on a job, it's a moped again where it comes to rest, on its stand. The crew's own
--     is never loot.
--   • Stolen: the first time someone with the perk has ridden a town's moped Moped.Steal studs
--     from where it stood, at the bars (the helicopter's rule: the pilot, in the air), the player
--     attribute Moped.Attr is theirs, saved at once (server/Data's Career record: Moped). Whoever
--     sits behind gets nothing, and carrying one off unlocks nothing. From the next job on, a
--     crew with anyone who has it finds one by their car (the first of BESIDE with room), in the
--     owner's own colour, for anyone in the crew to ride.
-- Debug: `career moped here [paint] | crew | sit | sit2 (put on it, no questions) | ride | ride2
--   (as the prompts do it, every check made) | off | push <studs/s> | state | goto <n> |
--   tp <x> <y> <z> | at <x> <z> <toward x> <toward z> [paint] | unlock | lock | perk <0|1> |
--   carry | houses | all` (all: one at every house that has room, to look the spots over).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local MopedLook = require(script.Parent.MopedLook)

local Moped = {}

local M: any = Shared.Moped -- (nil: the switch is off, and nothing here runs)
local GROUP = "CareerMoped"
local TICK = 0.25
-- Where one stands at a house, tried in this order (the order of the first two by the town's
-- dice): { from, x, z, turn }. "drive": in the driveway's frame (x across it, +z up it to the
-- house); "porch": in the front door's (x along the house, +z out from it). `turn`: degrees round
-- from nose-to-the-street (drive) or from along the wall (porch). (The front door's frame is where
-- a visitor stands, 5 studs out from the porch: the porch spots are beside its steps, in front of
-- its rail. A spot's taken only beside something, a parked car or the house itself (`beside`), and
-- a house with none of these has no moped: nothing's stood out on a lawn by itself.)
local SPOTS = {
	{ "drive", 6.6, 6, 6 },
	{ "drive", -6.6, 6, -6 },
	{ "drive", 4.0, 7, 8 },
	{ "drive", -4.0, 7, -8 },
	{ "drive", 6.6, 0, 12 },
	{ "drive", -6.6, 0, -12 },
	{ "drive", 3.9, -5, 6 },
	{ "drive", -3.9, -5, -6 },
	{ "porch", 7.5, -2.5, 90 },
	{ "porch", -7.5, -2.5, -90 },
}
-- The crew's own by their car: { to the car's left, ahead of it } studs, the first with room.
-- (The helicopter's are 24 and more to its left: Career/Chopper's BESIDE.)
local BESIDE = { { -7, 1 }, { -7, -7 }, { 7.5, 1 }, { 7.5, -7 }, { -11, -3 }, { 0, -15 }, { 0, 15 } }
local ROOM = Vector3.new(3.2, 3, 6.6) -- the box that must be empty round one, from 0.45 over the ground
local CAR_SIDE = 2.4 -- studs it keeps off a car's sides (a parked one's doors, and its body's wider than what's solid)
local CAR_END = 3.4 -- and off its nose and its tail
local DOOR_CLEAR = 6 -- studs from the front door's step, and from any door of the house
local WALK_CLEAR = 3.2 -- studs from the walk down from it
local BY_CAR = 5.5 -- a spot's one beside a car's body within this many studs,
local BY_HOUSE = 5 -- or within this many of something of the house that stands

type Entry = {
	car: any,
	model: Model,
	kind: string, -- "Town" | "Crew"
	paint: number,
	home: Vector3,
	seats: { Seat },
	grip: BasePart,
}

local Game: any = nil
local ctx: any = nil
local FreeCar: any = nil
local entries: { [Model]: Entry } = {}
local order: { Entry } = {}
local folder: Folder? = nil
local conn: RBXScriptConnection? = nil
local settling: { [Model]: number } = {}
local tune: any = nil
local town: any = nil -- the job's `out` (its houses, its seed), as Moped.start was handed it

local gs = Net.gameState()

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function freeCar(): any
	if FreeCar == nil then
		local mod = ServerScriptService.Server:FindFirstChild("Vehicles")
		mod = mod and mod:FindFirstChild("FreeCar")
		local ok, m = pcall(require, mod)
		FreeCar = if ok and typeof(m) == "table" then m else false
	end
	return FreeCar or nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function bodyOf(player: Player): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return c, h, r
end

local function canAct(player: Player): boolean
	local _, h = bodyOf(player)
	return h ~= nil
		and h.Health > 0
		and player:GetAttribute("Status") == "Alive"
		and not player:GetAttribute("CareerDowned")
		and not player:GetAttribute("Ragdoll")
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("InCutscene")
end

local function sfx(name: string, at: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function bodies(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- Its handling: Shared.Moped.Tune over Shared.Vehicles.Car (and Bob over the car's Bob).
local function tuning(): any
	if not tune then
		local t = table.clone(Vehicles.Car)
		for k, v in M.Tune do
			t[k] = v
		end
		t.SteerFade = M.Tune.SteerFade -- (a car's is its own, Shared.Vehicles' SHARPER_TURNS: not a moped's)
		local bob = table.clone(Vehicles.Car.Bob)
		for k, v in M.Bob do
			bob[k] = v
		end
		t.Bob = bob
		tune = t
	end
	return tune
end

-- Room ---------------------------------------------------------------------------------------------

local function groundRay(p: Vector3, skip: { Instance }): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	return workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), params)
end

-- Is `p` clear of every car (FreeCar's own tag; a moped's one too)? By the whole of each one's
-- body, not only what's solid of it.
local function carsClear(p: Vector3): boolean
	for _, car in CollectionService:GetTagged("FreeCar") do
		if car:IsA("Model") and car.Parent then
			local box, size = car:GetBoundingBox()
			local rel = box:PointToObjectSpace(p)
			if
				math.abs(rel.X) < size.X / 2 + CAR_SIDE
				and math.abs(rel.Z) < size.Z / 2 + CAR_END
				and math.abs(rel.Y) < size.Y / 2 + 6
			then
				return false
			end
		end
	end
	return true
end

-- `at` set down on the ground under it, if a moped has room there: level ground that's no road,
-- clear of every car, and nothing solid and nothing to be seen (a hedge, a bush) in a box round
-- it. nil: no room.
local function roomAt(at: CFrame, skip: { Instance }): CFrame?
	local g = groundRay(at.Position, skip)
	if not g then
		return nil
	end
	local roads = g.Instance:FindFirstAncestor("Roads")
	if roads and roads:IsA("Folder") then
		return nil
	end
	local look = flat(at.LookVector)
	if look.Magnitude < 0.1 or not carsClear(g.Position) then
		return nil
	end
	local cf = CFrame.lookAt(g.Position, g.Position + look.Unit)
	for _, o in
		{ Vector3.new(0.5, 0, 2.3), Vector3.new(-0.5, 0, 2.3), Vector3.new(0.5, 0, -2.3), Vector3.new(-0.5, 0, -2.3) }
	do
		local r = groundRay(cf:PointToWorldSpace(o), skip)
		if not r or math.abs(r.Position.Y - g.Position.Y) > 0.35 then
			return nil
		end
	end
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = skip
	for _, part in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 0.45 + ROOM.Y / 2, 0.1), ROOM, over) do
		if part ~= workspace.Terrain and (part.CanCollide or part.Transparency < 0.95) then
			return nil
		end
	end
	return cf
end

-- Is `p` clear of every door of house `h` (the garage's, a side door, the back one: nobody
-- comes out of a door into a moped)?
local function doorsClear(h: any, p: Vector3): boolean
	for _, door in (if typeof(h.doors) == "table" then h.doors else {}) do
		if typeof(door) == "Instance" and door:IsA("PVInstance") then
			local at = door:GetPivot().Position
			if flat(at - p).Magnitude < DOOR_CLEAR and math.abs(at.Y - p.Y) < 8 then
				return false
			end
		end
	end
	return true
end

-- Is `p` beside something a moped's parked by: a car (within BY_CAR studs of its body), or the
-- house itself (something of it that stands, a wall, a rail, a post, within BY_HOUSE)? One out on
-- the grass by itself, a drive's width from a house with no car on its drive, looked left behind
-- (Studio, 2026-12-15).
local function beside(h: any, p: Vector3): boolean
	for _, car in CollectionService:GetTagged("FreeCar") do
		if car:IsA("Model") and car.Parent and not entries[car] then
			local box, size = car:GetBoundingBox()
			local rel = box:PointToObjectSpace(p)
			if
				math.abs(rel.X) < size.X / 2 + BY_CAR
				and math.abs(rel.Z) < size.Z / 2 + BY_CAR
				and math.abs(rel.Y) < size.Y / 2 + 6
			then
				return true
			end
		end
	end
	if typeof(h.model) ~= "Instance" then
		return false
	end
	local only = OverlapParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = { h.model }
	for _, part in workspace:GetPartBoundsInRadius(p + Vector3.new(0, 2, 0), BY_HOUSE, only) do
		if (part.CanCollide or part.Transparency < 0.95) and part.Position.Y + part.Size.Y / 2 > p.Y + 2 then
			return true
		end
	end
	return false
end

-- Where one goes at house `h`, by the town's dice: nil if nowhere there has room.
local function houseSpot(h: any, rng: Random, skip: { Instance }): CFrame?
	local drive: CFrame = h.drive
	local front: CFrame? = if typeof(h.front) == "CFrame" then h.front else nil
	local flip = rng:NextNumber() < 0.5
	local yaw = rng:NextNumber(-10, 10)
	for i = 1, #SPOTS do
		-- (each pair's two sides in the dice's order)
		local j = if flip then (if i % 2 == 1 then i + 1 else i - 1) else i
		local s = SPOTS[j]
		local at: CFrame
		if s[1] == "drive" then
			at = drive * CFrame.new(s[2], 0, s[3]) * CFrame.Angles(0, math.rad(s[4] + yaw), 0)
		elseif front then
			-- (the porch spot looks at the house: turned to stand along the wall)
			at = front * CFrame.new(s[2], 0, s[3]) * CFrame.Angles(0, math.rad(s[4] + yaw), 0)
		else
			continue
		end
		if front then
			-- (clear of the door's step, and of the walk that runs straight out from it)
			local rel = front:PointToObjectSpace(at.Position)
			if
				flat(at.Position - front.Position).Magnitude < DOOR_CLEAR
				or (math.abs(rel.X) < WALK_CLEAR and rel.Z > -2 and rel.Z < 40)
			then
				continue
			end
		end
		if math.abs(at.Position.Y - drive.Position.Y) > 3 or not doorsClear(h, at.Position) then
			continue
		end
		local cf = roomAt(at, skip)
		if cf and math.abs(cf.Position.Y - drive.Position.Y) < 1.6 and beside(h, cf.Position) then
			return cf
		end
	end
	return nil
end

-- One of them ----------------------------------------------------------------------------------------

local function occupied(e: Entry): boolean
	for _, s in e.seats do
		if s.Occupant then
			return true
		end
	end
	return false
end

local function mayRide(e: Entry, player: Player): boolean
	if e.kind == "Crew" then
		return true
	end
	return Game ~= nil and Game.Data.careerLevel(player, M.Perk) > 0
end

local function prompt(
	parent: BasePart,
	name: string,
	action: string,
	key: Enum.KeyCode,
	pad: Enum.KeyCode
): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = "Moped"
	p.KeyboardKeyCode = key
	p.GamepadKeyCode = pad
	p.HoldDuration = 0
	p.MaxActivationDistance = 6.5
	p.RequiresLineOfSight = false
	p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	p.Enabled = false -- (each player's client switches on what's theirs: client Career/Moped)
	p.Parent = parent
	return p
end

-- FreeCar's rig welds every part to its root. What moves is taken off that and hung on a joint of
-- its own (MopedLook.Joints), each client moving it (client Career/Moped): the whole of it leans
-- on the root, the fork turns on the frame, the wheels roll, the stand folds. The seats lean with
-- the frame, and the lamp's beams turn with the fork.
local function joints(model: Model, root: BasePart)
	local J = MopedLook.Joints
	local mains: { [string]: BasePart } = {}
	for group, name in { Body = "Frame", Fork = "Fork", WheelF = "RollF", WheelR = "RollR", Stand = "Stand" } do
		local p = model:FindFirstChild(name)
		if not p or not p:IsA("BasePart") then
			return
		end
		mains[group] = p
	end
	local function unweld(p: BasePart)
		for _, w in p:GetChildren() do
			if w:IsA("WeldConstraint") and (w.Part0 == root or w.Part1 == root) then
				w:Destroy()
			end
		end
	end
	local function weld(a: BasePart, b: BasePart)
		local w = Instance.new("WeldConstraint")
		w.Part0 = a
		w.Part1 = b
		w.Parent = b
	end
	local isMain: { [BasePart]: boolean } = {}
	for _, p in mains do
		isMain[p] = true
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root and not isMain[d] then
			local g = d:GetAttribute("Group")
			if d:IsA("Seat") then
				g = "Body"
			elseif d.Name == "HeadBeam" or d.Name == "DashGlow" then
				g = "Fork"
			end
			local main = if typeof(g) == "string" then mains[g] else nil
			if main then
				unweld(d)
				weld(main, d)
			end
		end
	end
	local function motor(name: string, a: BasePart, b: BasePart, pivot: CFrame)
		local world = root.CFrame * pivot
		unweld(b)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = a
		m.Part1 = b
		m.C0 = a.CFrame:ToObjectSpace(world)
		m.C1 = b.CFrame:ToObjectSpace(world)
		m.Parent = b
	end
	motor("MopedLean", root, mains.Body, J.Lean)
	motor("MopedSteer", mains.Body, mains.Fork, J.Steer)
	motor("MopedWheelF", mains.Fork, mains.WheelF, J.WheelF)
	motor("MopedWheelR", mains.Body, mains.WheelR, J.WheelR)
	motor("MopedStand", mains.Body, mains.Stand, J.Stand)
end

local function remove(e: Entry)
	entries[e.model] = nil
	local i = table.find(order, e)
	if i then
		table.remove(order, i)
	end
	pcall(e.car.destroy)
end

local throwOff: (e: Entry, player: Player, speed: number) -> ()
local dent: (e: Entry, speed: number) -> ()
local carry: (e: Entry, player: Player) -> ()

local function board(e: Entry, player: Player, seat: number)
	if not heist() or not canAct(player) or player:GetAttribute("Riding") or player:GetAttribute("CarryingHeavy") then
		return
	end
	local s = e.seats[seat]
	local _, _, root = bodyOf(player)
	if not s or s.Occupant or e.car.speed() > Vehicles.Car.BoardSpeed then
		return
	elseif not root or (root.Position - e.car.position()).Magnitude > 12 then
		return -- (the prompt's own reach is 6.5: nobody gets on from across the street)
	end
	if seat == 1 and not mayRide(e, player) then
		return
	elseif seat == 2 and not e.seats[1].Occupant then
		return -- (behind a rider only: nobody sits on one that's parked)
	end
	e.car.board(player, seat)
end

-- Off it, on purpose. FreeCar stands whoever gets out beside the car (Sim.exitSpot) and hands their
-- body back to them in the same breath, and their own machine, which hasn't heard of the step yet,
-- keeps them where they sat. In a car that's inside its body, which pushes them out by the door; on
-- a moped it left them stood on the saddle (Studio, 2026-12-15: the server had them 2.8 studs to
-- the side and a quarter of a second later back over the seat, 5 studs up). So the spot goes to
-- them too (the attribute MopedOff: client Career/Moped steps there itself), and it's looked at
-- once more from here. Someone thrown off (throwOff) leaves from the saddle as they are.
local thrown: Player? = nil
local function stepOff(c: any, player: Player)
	local char, h, root = bodyOf(player)
	if thrown == player or not char or not h or not root or h.Health <= 0 then
		return
	end
	local spot = root.CFrame
	if flat(spot.Position - c.position()).Magnitude < 2 then
		return -- (not stood beside it: on into another seat, or boxed in and left on top of it)
	end
	player:SetAttribute("MopedOff", spot.Position)
	task.delay(0.6, function()
		local now, h2, r2 = bodyOf(player)
		if now ~= char or not h2 or not r2 or h2.Health <= 0 or h2.SeatPart or player:GetAttribute("Ragdoll") then
			return
		end
		local over = r2.Position - c.position()
		if flat(over).Magnitude < 1.6 and r2.Position.Y > spot.Position.Y + 0.8 then
			char:PivotTo(spot) -- (still stood on it)
		end
	end)
end

-- A moped at `at` (on the ground, nose its LookVector), `kind` "Town" (by a house) or "Crew".
-- (`extra`: FreeCar options laid over its own, Moped.stand's: a town brawl's has health.)
local function standOne(at: CFrame, paint: number, kind: string, extra: { [string]: any }?): Entry?
	local fc = freeCar()
	local parent = folder
	if not fc or not parent then
		return nil
	end
	local tpl = MopedLook.build(paint)
	local e: Entry
	local lamp = false -- was its lamp on when the rider last got off? (it stands dark)
	local opts: { [string]: any } = {
		group = GROUP,
		parent = parent,
		maxSpeed = M.Speed,
		tune = tuning(),
		offroadMult = 0.65,
		engineOn = false,
		noiseScale = M.Noise,
		respawnPoints = { at },
		-- (Only what the night calls soft gives to it, and of that never a lamp post.)
		gives = function(inst: BasePart, soft: boolean): boolean
			if not soft then
				return false
			end
			local prop = inst:FindFirstAncestorWhichIsA("Model")
			while prop and not CollectionService:HasTag(prop, "CareerBreakProp") do
				prop = prop:FindFirstAncestorWhichIsA("Model")
			end
			return not (prop and prop:GetAttribute("Prop") == "Lamp")
		end,
		onCrash = function(_car: any, speed: number)
			if e then
				if speed >= M.Dent then
					local dok, err = pcall(dent, e, speed)
					if not dok then
						warn("[Career/Moped] dent:", err)
					end
				end
				if speed >= M.Throw then
					for _, p in e.car.occupants() do
						throwOff(e, p, speed)
					end
				end
			end
		end,
		onBoard = function(c: any, player: Player, seat: number)
			player:SetAttribute("MopedOff", nil)
			if seat == 1 then
				c.setEngine(true)
				if lamp then
					c.setLights(true)
				end
			end
		end,
		onLeave = function(c: any, player: Player)
			if not c.driver() then
				lamp = c.lightsOn()
				c.setEngine(false)
				c.setLights(false) -- (stood dark: a lamp left on is a car's)
			end
			stepOff(c, player)
		end,
	}
	for k, v in extra or {} do
		opts[k] = v
	end
	local ok, car = pcall(fc.spawn, tpl, at, opts)
	tpl:Destroy()
	if not ok or not car then
		warn("[Career/Moped] FreeCar.spawn failed:", car)
		return nil
	end
	local model: Model = car.Model
	local root = model.PrimaryPart :: BasePart
	model.Name = "Moped"
	joints(model, root)
	local seats: { Seat } = {}
	for _, name in { "DriveSeat", "Pillion" } do
		local s = model:FindFirstChild(name)
		if s and s:IsA("Seat") then
			s:SetAttribute("GunSeat", true) -- (a gun's fired from it: server/Gun, client Gun and Avatar)
			table.insert(seats, s)
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "FreeCarDoor" then
			d:Destroy() -- (a car's doors: this has its own prompts, below)
		elseif d:IsA("SpotLight") and d.Parent and d.Parent.Name == "HeadBeam" then
			-- (One small lamp: the rig's second, made-up one down by the wheel is dark, and the
			-- lens's own is a moped's, not a car's pair.)
			local low = root.CFrame:PointToObjectSpace((d.Parent :: BasePart).Position).Y < 2
			d.Brightness = if low then 0 else d.Brightness * 0.6
			d.Range *= 0.75
		end
	end
	local grip = Instance.new("Part")
	grip.Name = "MopedGrip"
	grip.Size = Vector3.new(0.4, 0.4, 0.4)
	grip.CFrame = root.CFrame * CFrame.new(0, 2.3, 0.3)
	grip.Transparency = 1
	grip.CanCollide = false
	grip.CanQuery = false
	grip.CanTouch = false
	grip.Massless = true
	grip.Parent = model
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = grip
	w.Parent = grip
	e = { car = car, model = model, kind = kind, paint = paint, home = at.Position, seats = seats, grip = grip }
	prompt(grip, "Ride", "Ride", Enum.KeyCode.E, Enum.KeyCode.ButtonX).Triggered:Connect(function(player)
		board(e, player, 1)
	end)
	prompt(grip, "GetOn", "Get on", Enum.KeyCode.E, Enum.KeyCode.ButtonX).Triggered:Connect(function(player)
		board(e, player, 2)
	end)
	if kind == "Town" then
		prompt(grip, "Carry", "Carry", Enum.KeyCode.G, Enum.KeyCode.ButtonY).Triggered:Connect(function(player)
			carry(e, player)
		end)
	end
	model:SetAttribute("Moped", kind)
	model:SetAttribute("Paint", paint)
	model:SetAttribute("SoundVol", M.SoundVol)
	model:SetAttribute("EnginePitch", M.EnginePitch)
	entries[model] = e
	table.insert(order, e)
	CollectionService:AddTag(model, M.Tag)
	return e
end

-- A crash ----------------------------------------------------------------------------------------------

-- Off it, at `speed` into something: stood beside it, hurt, and down for a moment.
function throwOff(e: Entry, player: Player, speed: number)
	local way = flat(e.model:GetPivot().LookVector)
	way = if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis
	thrown = player
	pcall(e.car.eject, player)
	thrown = nil
	local over = math.max(0, speed - M.Throw)
	-- (A beat later, as FreeCar's own: nobody's knocked flat while the seat still has them.)
	task.delay(0.05, function()
		local _, h = bodyOf(player)
		if not player.Parent or not h or h.Health <= 0 then
			return
		end
		local share = math.min(M.Hurt[3], M.Hurt[1] + over * M.Hurt[2])
		local amount = math.min(share * h.MaxHealth, h.Health - 1)
		if amount >= 1 then
			h:TakeDamage(amount)
		end
		if Game and Game.Items then
			local secs = math.min(M.Tumble[3], M.Tumble[1] + over * M.Tumble[2])
			local push = way * math.clamp(speed * 0.45, 8, 24) + Vector3.new(0, 14, 0)
			pcall(Game.Items.ragdoll, player, push, secs, "the road", "Bail")
		end
	end)
end

-- Is `inst` one of the town's buildings (what Career/Demolish calls one)?
local function building(inst: Instance): boolean
	local x = inst.Parent
	while x and x ~= workspace do
		if x.Name == "Houses" or x.Name == "Landmarks" then
			return true
		end
		x = x.Parent
	end
	return false
end

-- What it ran into, if that's a building: a dent where the nose met it (a dark scuff or three on
-- the face, chips of it thrown back), and any pane the bars reach broken. Nothing comes loose.
function dent(e: Entry, speed: number)
	local parent = folder
	if not parent or not heist() then
		return
	end
	local pose = e.model:GetPivot()
	local from = pose:PointToWorldSpace(Vector3.new(0, 1.9, 0)) -- (its nose's height: over a house's footing)
	local skip = bodies()
	table.insert(skip, parent)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit: RaycastResult? = nil
	for _, a in { 0, 22, -22, 45, -45 } do
		local dir = (pose * CFrame.Angles(0, math.rad(a), 0)).LookVector
		local r = workspace:Raycast(from, flat(dir).Unit * 5.5, params)
		if r and (not hit or r.Distance < hit.Distance) then
			hit = r
		end
	end
	if not hit or hit.Instance == workspace.Terrain or not building(hit.Instance) then
		return
	end
	local n = hit.Normal
	if math.abs(n.Y) > 0.7 then
		return -- (a floor or a step: nothing to dent)
	end
	local wall = hit.Instance
	local Handling = sibling("Handling")
	local by = e.car.driver()
	if Handling and typeof(Handling.panesNear) == "function" then
		for _, pane in Handling.panesNear(hit.Position + Vector3.new(0, 1.2, 0), 1.6) do
			pcall(Handling.breakWindow, pane, by, -n * 12)
		end
	end
	if wall.Transparency > 0.3 or wall.Material == Enum.Material.Glass then
		return -- (glass has its own way of showing it)
	end
	local rng = Random.new()
	local k = math.clamp((speed - M.Dent) / (M.Speed - M.Dent), 0, 1)
	local face = CFrame.lookAt(hit.Position + n * 0.03, hit.Position + n)
	local dark = wall.Color:Lerp(Color3.new(0, 0, 0), 0.5)
	for i, o in { { 0, 0, 0.9 + 0.5 * k }, { 0.45, 0.2, 0.5 }, { -0.4, -0.25, 0.42 }, { 0.1, 0.5, 0.3 } } do
		local d = Instance.new("Part")
		d.Name = "MopedDent"
		d.Shape = Enum.PartType.Cylinder
		d.Size = Vector3.new(0.04, o[3], o[3] * rng:NextNumber(0.8, 1))
		d.CFrame = face * CFrame.new(o[1], o[2], -0.005 * i) * CFrame.Angles(0, math.rad(90), 0)
		d.Color = if i == 1 then dark else dark:Lerp(wall.Color, 0.35)
		d.Material = wall.Material
		d.Anchored = true
		d.CanCollide = false
		d.CanQuery = false
		d.CanTouch = false
		d.CastShadow = false
		d.Parent = parent
	end
	for _ = 1, 5 + math.floor(4 * k) do
		local c = Instance.new("Part")
		c.Name = "MopedChip"
		local s = rng:NextNumber(0.12, 0.34)
		c.Size = Vector3.new(s, s * rng:NextNumber(0.5, 1), s * rng:NextNumber(0.6, 1.2))
		c.CFrame = face * CFrame.new(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.4, 0.5), -0.3)
		c.Color = wall.Color:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.25))
		c.Material = wall.Material
		c.CanTouch = false
		c.CanQuery = false
		c.CollisionGroup = "Default"
		c.Parent = parent
		c.AssemblyLinearVelocity = n * rng:NextNumber(6, 14)
			+ Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(4, 12), rng:NextNumber(-5, 5))
		c.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9))
		Debris:AddItem(c, rng:NextNumber(5, 8))
	end
	sfx("CareerRockHit", hit.Position, { Volume = 0.5 + 0.4 * k, PlaybackSpeed = rng:NextNumber(0.8, 0.95) })
end

-- Heavy loot ---------------------------------------------------------------------------------------------

-- A moped that's loot, let go on a job: once it's come to rest it's a moped again, stood there.
local function settle(loot: Model, paint: number)
	local token = (settling[loot] or 0) + 1
	settling[loot] = token
	task.spawn(function()
		local t0, still = os.clock(), 0
		while loot.Parent and settling[loot] == token and loot:GetAttribute("HeldBy") == nil do
			task.wait(0.2)
			local handle = loot.PrimaryPart
			if not handle or not handle.Parent then
				return
			end
			still = if handle.Anchored or handle.AssemblyLinearVelocity.Magnitude < 0.6 then still + 0.2 else 0
			if still >= 0.6 or os.clock() - t0 > 8 then
				break
			end
		end
		local handle = loot.PrimaryPart
		if
			not loot.Parent
			or not handle
			or settling[loot] ~= token
			or loot:GetAttribute("HeldBy") ~= nil
			or not heist()
		then
			return
		end
		-- (2026-12-15, Shared.CareerTruck's PHYSICAL: let go in the truck's box it's loaded, and stays
		-- the loot it is, lying there. Till then the truck counted it in and it was gone by now.)
		local Storage = sibling("Storage")
		if Storage and Storage.loaded and Storage.loaded(loot) then
			return
		end
		local skip = bodies()
		table.insert(skip, loot)
		local g = groundRay(handle.Position, skip)
		if not g then
			return
		end
		local pose = loot:GetPivot()
		local look = flat(pose.LookVector)
		if look.Magnitude < 0.3 then
			look = flat(pose.UpVector) -- (lain on its nose or its tail)
		end
		if look.Magnitude < 0.1 then
			look = Vector3.zAxis
		end
		settling[loot] = nil
		loot:Destroy()
		standOne(CFrame.lookAt(g.Position, g.Position + look.Unit), paint, "Town")
	end)
end

-- "Carry" on one stood by a house: it's loot from here (Career/Loot's kind "Moped"), in their
-- hands. Someone who can't lift it heaves at it and it stays.
function carry(e: Entry, player: Player)
	local Handling = sibling("Handling")
	local Loot = sibling("Loot")
	if
		not Handling
		or not Loot
		or e.kind ~= "Town"
		or not entries[e.model]
		or not heist()
		or occupied(e)
		or not canAct(player)
		or player:GetAttribute("Riding")
		or Handling.handsFull(player)
		or Handling.heldBy(player) ~= nil
	then
		return
	end
	local _, _, root = bodyOf(player)
	local at = e.model:GetPivot()
	if not root or (root.Position - at.Position).Magnitude > 12 then
		return
	end
	if not Handling.canLift(player) then
		sfx("CareerThud", at.Position, { Volume = 0.3, PlaybackSpeed = 0.75 })
		return
	end
	local paint = e.paint
	remove(e)
	MopedLook.nextPaint = paint
	local ok, loot = pcall(Loot.spawnAt, { id = "Moped", name = "Moped", value = M.Value }, at, { heist = true })
	MopedLook.nextPaint = nil
	if not ok or typeof(loot) ~= "Instance" then
		warn("[Career/Moped] carry:", loot)
		return
	end
	loot:SetAttribute("Paint", paint)
	loot:GetAttributeChangedSignal("HeldBy"):Connect(function()
		if loot:GetAttribute("HeldBy") == nil then
			settle(loot, paint)
		else
			settling[loot] = nil
		end
	end)
	loot.Destroying:Connect(function()
		settling[loot] = nil
	end)
	if not Handling.grab(player, loot, true) then
		settle(loot, paint) -- (not in their hands after all: it stands where it was)
	end
end

-- Stolen ---------------------------------------------------------------------------------------------------

local function owns(player: Player): boolean
	return player:GetAttribute(M.Attr) == true
end

local function grant(player: Player, yes: boolean)
	player:SetAttribute(M.Attr, if yes then true else nil)
	if Game and Game.Data and typeof(Game.Data.save) == "function" then
		task.spawn(pcall, Game.Data.save, player) -- (on the record now, not at the next autosave)
	end
end

local function step()
	for _, e in order do
		if e.kind == "Town" then
			local p = e.car.driver()
			if p and not owns(p) and flat(e.car.position() - e.home).Magnitude >= M.Steal then
				grant(p, true)
				-- (No line on screen: two chirps from it, and one by the car from the next job on.)
				local at = e.car.position()
				sfx("CareerKeyBeep", at, { Volume = 0.5, PlaybackSpeed = 1.1 })
				task.delay(0.16, sfx, "CareerKeyBeep", at, { Volume = 0.5, PlaybackSpeed = 1.4 })
			end
		end
	end
end

-- Beside the crew's car: the first of BESIDE with room, nose the car's way.
local function besideCar(): CFrame?
	local car = ctx and ctx.car and ctx.car()
	local m = car and car.Model
	if not m or not m:IsA("Model") or not m.Parent then
		return nil
	end
	local cf = m:GetPivot()
	local look = flat(cf.LookVector)
	if look.Magnitude < 0.1 then
		return nil
	end
	look = look.Unit
	local left = Vector3.new(look.Z, 0, -look.X)
	local skip = bodies()
	for _, o in BESIDE do
		local p = cf.Position + left * o[1] + look * o[2]
		local at = roomAt(CFrame.lookAt(p, p + look), skip)
		if at and math.abs(at.Position.Y - cf.Position.Y) < 6 then
			return at
		end
	end
	return nil
end

-- The part ---------------------------------------------------------------------------------------------

local function wipe()
	for _, e in table.clone(order) do
		remove(e)
	end
	table.clear(entries)
	table.clear(order)
	table.clear(settling)
	local fc = freeCar()
	if fc and typeof(fc.stopAll) == "function" then
		pcall(fc.stopAll, GROUP)
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function standByHouses(out: any)
	local houses = if out and typeof(out.Houses) == "table" then out.Houses else {}
	local rng = Random.new((tonumber(out and out.Seed) or 0) + 7919)
	local list = {}
	for _, h in houses do
		if typeof(h.drive) == "CFrame" and h.kind ~= "Party" then
			table.insert(list, h)
		end
	end
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	local want = rng:NextInteger(M.Houses[1], M.Houses[2])
	local skip = bodies()
	local n = 0
	for _, h in list do
		if n >= want then
			break
		end
		-- (its own dice a house, so one that has no room doesn't shift the rest)
		local dice = Random.new(rng:NextInteger(1, 2 ^ 30))
		local paint = MopedLook.paint(dice)
		local cf = houseSpot(h, dice, skip)
		if cf then
			local e = standOne(cf, paint, "Town")
			if e then
				e.model:SetAttribute("House", h.id)
				n += 1
			end
		end
	end
end

function Moped.init(game_: any, _out: any?, ctx_: any?)
	Game = game_
	ctx = ctx_
end

function Moped.start(out: any?)
	if not M then
		return
	end
	wipe()
	local f = Instance.new("Folder")
	f.Name = "Mopeds"
	f.Parent = (ctx and ctx.root) or workspace
	folder = f
	town = out or (ctx and ctx.out)
	local ok, err = pcall(standByHouses, town)
	if not ok then
		warn("[Career/Moped] by the houses:", err)
	end
	-- (The crew's own, once anyone in it has ridden one off: by their car, in that one's colour.)
	local owner: Player? = nil
	for _, p in (if Game and Game.Nights then Game.Nights.participants() else Players:GetPlayers()) do
		if owns(p) and (not owner or p.UserId < owner.UserId) then
			owner = p
		end
	end
	if owner then
		local at = besideCar()
		if at then
			standOne(at, (math.abs(owner.UserId) % #MopedLook.PAINTS) + 1, "Crew")
		end
	end
	if not conn then
		local acc = 0
		conn = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc >= TICK then
				acc = 0
				local sok, serr = pcall(step)
				if not sok then
					warn("[Career/Moped] step:", serr)
				end
			end
		end)
	end
end

function Moped.clear()
	wipe()
	if conn then
		conn:Disconnect()
		conn = nil
	end
end

function Moped.stop()
	Moped.clear()
end

-- (Others: is this model one of them?)
function Moped.is(model: Instance): boolean
	return entries[model :: Model] ~= nil
end

-- (Career/BrawlGarage, 2026-12-16: a town brawl's own. One of the crew's kind at `at`, anyone's
-- to ride, never anyone's to keep: nothing is granted for it and nothing is saved. `extra`:
-- FreeCar options over its own. Its car, or nil. Moped.unstand takes that one away.)
function Moped.stand(at: CFrame, paint: number, extra: { [string]: any }?): any
	local e = if M then standOne(at, paint, "Crew", extra) else nil
	return if e then e.car else nil
end

function Moped.unstand(model: Instance)
	local e = entries[model :: Model]
	if e then
		remove(e)
	end
end

function Moped.debug(d: { [string]: any })
	d.moped = function(player: Player, arg: any): string
		if not M then
			return "mopeds are off (Shared's MOPEDS)"
		end
		local words = string.split(string.lower(tostring(arg or "state")), " ")
		local what = words[1]
		local _, _, r = bodyOf(player)
		local function nearest(): Entry?
			local best, bd = nil, math.huge
			for _, e in order do
				local dist = if r then (e.car.position() - r.Position).Magnitude else 0
				if e.car.seatOf(player) then
					return e
				elseif dist < bd then
					best, bd = e, dist
				end
			end
			return best
		end
		if what == "here" or what == "crew" then
			if not r or not folder then
				return "no character / not in a heist"
			end
			local look = flat(r.CFrame.LookVector).Unit
			local g = groundRay(r.Position + look * 7, bodies())
			if not g then
				return "no ground there"
			end
			local side = Vector3.new(look.Z, 0, -look.X)
			local paint = tonumber(words[2]) or Random.new():NextInteger(1, #MopedLook.PAINTS)
			local e =
				standOne(CFrame.lookAt(g.Position, g.Position + side), paint, if what == "crew" then "Crew" else "Town")
			return if e
				then string.format("a %s moped (paint %d) in front of you", e.kind, e.paint)
				else "couldn't spawn"
		elseif what == "at" then
			-- (one stood exactly: at x z, its nose toward tx tz)
			local x, z, tx, tz = tonumber(words[2]), tonumber(words[3]), tonumber(words[4]), tonumber(words[5])
			if not (x and z and tx and tz and r and folder) then
				return "at <x> <z> <toward x> <toward z> [paint]"
			end
			local g = groundRay(Vector3.new(x, r.Position.Y, z), bodies())
			if not g then
				return "no ground there"
			end
			local e = standOne(
				CFrame.lookAt(g.Position, Vector3.new(tx, g.Position.Y, tz)),
				tonumber(words[6]) or Random.new():NextInteger(1, #MopedLook.PAINTS),
				"Town"
			)
			return if e then string.format("a moped at %.0f, %.1f, %.0f", x, g.Position.Y, z) else "couldn't spawn"
		elseif what == "sit" or what == "sit2" then
			local e = nearest()
			if not e then
				return "no moped"
			end
			return if e.car.board(player, if what == "sit" then 1 else 2) then "on it" else "couldn't get on"
		elseif what == "ride" or what == "ride2" then
			-- (as the "Ride" / "Get on" prompt does it: every check the server makes)
			local e = nearest()
			if not e then
				return "no moped"
			end
			local seat = if what == "ride" then 1 else 2
			board(e, player, seat)
			return if e.car.seatOf(player) == seat then "on it" else "refused"
		elseif what == "off" then
			local e = nearest()
			if e then
				e.car.eject(player)
			end
			return "off"
		elseif what == "push" then
			local e = nearest()
			if not e then
				return "no moped"
			end
			e.car.push(tonumber(words[2]) or M.Speed)
			return string.format("pushed at %d studs/s", tonumber(words[2]) or M.Speed)
		elseif what == "goto" then
			local e = order[tonumber(words[2]) or 1]
			local c = player.Character
			if not e or not c then
				return "no such moped"
			end
			local at = e.model:GetPivot()
			local p = at.Position + at.RightVector * 7 + Vector3.new(0, 3.5, 0)
			c:PivotTo(CFrame.lookAt(p, Vector3.new(at.Position.X, p.Y, at.Position.Z)))
			return string.format("by moped %d (%s)", tonumber(words[2]) or 1, e.kind)
		elseif what == "tp" then
			local c = player.Character
			local x, y, z = tonumber(words[2]), tonumber(words[3]), tonumber(words[4])
			if not c or not x or not y or not z then
				return "tp <x> <y> <z>"
			end
			c:PivotTo(CFrame.new(x, y, z))
			return string.format("at %.0f, %.0f, %.0f", x, y, z)
		elseif what == "unlock" or what == "lock" then
			grant(player, what == "unlock")
			return M.Attr .. " = " .. tostring(player:GetAttribute(M.Attr))
		elseif what == "perk" then
			local lv = if words[2] == "0" then 0 else 1
			Game.Data.setCareerLevel(player, M.Perk, lv)
			return M.Perk .. " = " .. tostring(Game.Data.careerLevel(player, M.Perk))
		elseif what == "carry" then
			local e = nearest()
			if not e then
				return "no moped"
			end
			carry(e, player)
			return if entries[e.model] then "it stayed" else "in your hands"
		elseif what == "all" then
			-- (Every house's spot at once, by the town's own dice: the ones a job stands are of these.)
			for _, e in table.clone(order) do
				if e.kind == "Town" and not occupied(e) then
					remove(e)
				end
			end
			local outNow = town
			local skip = bodies()
			local stood, none = 0, {}
			for _, h in (if outNow and typeof(outNow.Houses) == "table" then outNow.Houses else {}) do
				if typeof(h.drive) == "CFrame" and h.kind ~= "Party" then
					local dice = Random.new((tonumber(outNow.Seed) or 0) + stood * 31 + #none)
					local cf = houseSpot(h, dice, skip)
					local e = cf and standOne(cf, MopedLook.paint(dice), "Town")
					if e then
						e.model:SetAttribute("House", h.id)
						stood += 1
					else
						table.insert(none, tostring(h.id))
					end
				end
			end
			return string.format("%d stood; no room at: %s", stood, table.concat(none, " "))
		elseif what == "houses" then
			local out = {}
			for i, e in order do
				local at = e.car.position()
				table.insert(
					out,
					string.format(
						"%d %s paint %d house %s at %.0f, %.1f, %.0f",
						i,
						e.kind,
						e.paint,
						tostring(e.model:GetAttribute("House")),
						at.X,
						at.Y,
						at.Z
					)
				)
			end
			return if #out > 0 then table.concat(out, " | ") else "none"
		end
		local out = {
			string.format(
				"%d mopeds · you: %s %s, perk %d, lift %s",
				#order,
				M.Attr,
				tostring(player:GetAttribute(M.Attr)),
				Game.Data.careerLevel(player, M.Perk),
				tostring(Shared.heavyLevel(player))
			),
		}
		for i, e in order do
			local riders = {}
			for _, p in e.car.occupants() do
				table.insert(riders, p.Name)
			end
			table.insert(
				out,
				string.format(
					"%d %s: %.1f studs/s, engine %s, lights %s, %.0f from home, on it: %s",
					i,
					e.kind,
					e.car.speed(),
					tostring(e.car.engineOn()),
					tostring(e.car.lightsOn()),
					flat(e.car.position() - e.home).Magnitude,
					if #riders > 0 then table.concat(riders, ", ") else "nobody"
				)
			)
		end
		return table.concat(out, " | ")
	end
end

return Moped
