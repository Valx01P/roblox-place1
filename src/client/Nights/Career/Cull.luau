-- ModuleScript → Client.Nights.Career.Cull
-- What this client need not draw. The owner, 2026-12-15: "also sometimes, the game is just a bit
-- laggy when we're inside buildings so if there's any clever optimizations we can make, that'd
-- be great, max players in a single game would be 4 of course".
--
-- The whole town is built at the start and every client holds all of it: every house's rooms and
-- everyone in them. Measured (tools/perf, seed 424242, the whole town lit at night, standing
-- still): in a room the shadow maps are most of what is drawn, 1,200 draw calls and 1.4 million
-- triangles a frame against 300 draw calls for the picture itself. A quarter of that is the
-- moon's shadow map, which is drawn again every frame and covers the neighbourhood around you,
-- walls or no walls: everyone standing in the other houses is drawn into it, 16 meshes each,
-- each its own draw call. (The rest is lamps: a lamp with anything moving within its reach, a
-- resident breathing two rooms away, draws its whole shadow map again every frame. Nothing here
-- changes that.)
--
-- This module leaves that out, on this client only, where its result cannot be seen from where
-- the camera is, and puts it back before it could. Nothing here is sent to the server or to
-- another player: the server's town, what residents, guards and cameras see by, and every other
-- player's picture are untouched, and a second player's client decides for itself from where its
-- own camera is. Nobody is hidden: the person is drawn as ever, lit as ever; only their own
-- shadow is left out while they are indoors in a building a long way off.
--
-- Each thing it does is one switch below. `false` is the game exactly as it was: nothing here
-- runs at all.
--
-- How it works: a building is a model under the town's Neighborhood.Houses or Landmarks folder
-- with a HouseId (server: Neighborhood/Houses, LandmarkKit), and its rooms are its "Inside" boxes
-- (one a storey or a flat; the same boxes client Career/World reads for "indoors"). A few times
-- a second each building's distance from the camera to its nearest box is taken. A building is
-- "far" past FAR and "near" again inside NEAR (two numbers, so standing on the line does not flip
-- it). The only property ever written is CastShadow, only from true to false, and only on the
-- parts of a person who is inside a far building's rooms; it is put back to true the moment the
-- building is near or the person walks out of the rooms.
--
-- To compare by eye or by counter in a running game, set this script's attribute "Off" to true
-- on a client: everything is put back and held off until the attribute is cleared. Its
-- attributes Buildings, FarBuildings, People (how many are held shadowless now), Parts and Ms
-- (this module's own cost, ms a frame) say what it is doing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local NightReady = require(script.Parent.Parent.Parent.NightReady)

local Cull = {}

-- THE SWITCH --------------------------------------------------------------------------------------

-- People (residents, guards, the police in their station) standing in a room of a building you
-- are not in or near cast no shadow on this client. They are under a roof, so the moon's shadow
-- of them falls nowhere, and their shadow from the room's own lamp falls on that room's floor.
-- Measured standing still, this off → on, shadow-map draw calls and triangles a frame:
--   in a room of the rich house   1,220 → 1,120    1.41 → 1.21 million
--   on the street                   445 →   255    0.82 → 0.46 million
-- and walking the street and back (242 studs each way)   1,044 → 879   1.91 → 1.60 million.
local FAR_PEOPLE_CAST_NO_SHADOW = true

-- Distances, camera to a building's nearest room (studs).
local FAR, NEAR = 110, 80

local CHECK_EVERY = 0.25 -- seconds between looks at the buildings' distances
local SCAN_EVERY = 2 -- seconds between looks for new buildings and new people
local PEOPLE_A_FRAME = 6 -- people looked at a frame (everyone, about four times a second)
local SLACK = 0.6 -- someone against a wall is still in the room

-- Where the server keeps people (Bystanders' groups of Career/Residents and Guards; Career/Cops).
local PEOPLE_FOLDERS = { "CareerResidents", "CareerPolice" }

-- Buildings ---------------------------------------------------------------------------------------

type Building = {
	model: Model,
	boxes: { BasePart },
	lo: Vector3, -- the boxes' bounds, for a quick "not in here"
	hi: Vector3,
	far: boolean,
}
type Person = { model: Model, folder: Instance, root: BasePart?, b: Building?, parts: { BasePart } }

local gs = Net.gameState()
local buildings: { [Model]: Building } = {}
local people: { Person } = {}
local known: { [Model]: Person } = {}
local live = FAR_PEOPLE_CAST_NO_SHADOW -- (false while the script's "Off" attribute is set)
local stats = { buildings = 0, far = 0, people = 0, parts = 0 }

local function distToBox(box: BasePart, at: Vector3): number
	local lp = box.CFrame:PointToObjectSpace(at)
	local h = box.Size / 2
	local dx = math.max(math.abs(lp.X) - h.X, 0)
	local dy = math.max(math.abs(lp.Y) - h.Y, 0)
	local dz = math.max(math.abs(lp.Z) - h.Z, 0)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- In one of the building's rooms.
local function inRooms(b: Building, at: Vector3): boolean
	local lo, hi = b.lo, b.hi
	if at.X < lo.X or at.X > hi.X or at.Z < lo.Z or at.Z > hi.Z or at.Y < lo.Y or at.Y > hi.Y then
		return false
	end
	for _, box in b.boxes do
		if distToBox(box, at) < SLACK then
			return true
		end
	end
	return false
end

local function readBoxes(b: Building)
	local boxes = {}
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	local inside = b.model:FindFirstChild("Inside")
	if inside then
		for _, x in inside:GetChildren() do
			if x:IsA("BasePart") then
				table.insert(boxes, x)
				local cf, h = x.CFrame, x.Size / 2
				local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
				local e = Vector3.new(
					math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
					math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
					math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
				)
				lo = lo:Min(cf.Position - e)
				hi = hi:Max(cf.Position + e)
			end
		end
	end
	b.boxes = boxes
	b.lo = lo - Vector3.one * SLACK
	b.hi = hi + Vector3.one * SLACK
end

local function isBuilding(m: Instance): boolean
	return m:IsA("Model")
		and m:GetAttribute("HouseId") ~= nil
		and (string.sub(m.Name, 1, 6) == "House_" or string.sub(m.Name, 1, 9) == "Landmark_")
end

-- People ------------------------------------------------------------------------------------------

-- Puts a person's shadow back.
local function release(p: Person)
	for _, d in p.parts do
		if not d.CastShadow then
			d.CastShadow = true
		end
	end
	if p.b then
		stats.people -= 1
		stats.parts -= #p.parts
	end
	table.clear(p.parts)
	p.b = nil
end

local function hold(p: Person, b: Building)
	p.b = b
	for _, d in p.model:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			d.CastShadow = false
			table.insert(p.parts, d)
		end
	end
	stats.people += 1
	stats.parts += #p.parts
end

-- The far building whose rooms `at` is in, if any (`hint`: where it was last time).
local function farRoomsAt(at: Vector3, hint: Building?): Building?
	if hint and hint.far and hint.model.Parent and inRooms(hint, at) then
		return hint
	end
	for _, b in buildings do
		if b.far and b ~= hint and inRooms(b, at) then
			return b
		end
	end
	return nil
end

local function forget(i: number)
	local p = people[i]
	release(p)
	known[p.model] = nil
	people[i] = people[#people]
	people[#people] = nil
end

local turn = 0
local function lookAtPeople()
	for _ = 1, math.min(PEOPLE_A_FRAME, #people) do
		turn = turn % #people + 1
		local p = people[turn]
		if p.model.Parent ~= p.folder then
			forget(turn) -- (gone, or moved somewhere else: as it was, and no longer ours)
			if #people == 0 then
				return
			end
			continue
		end
		local root = p.root
		if not root or root.Parent ~= p.model then
			root = p.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			p.root = root
		end
		local want = if root and live then farRoomsAt(root.Position, p.b) else nil
		if want ~= p.b then
			if p.b then
				release(p)
			end
			if want then
				hold(p, want)
			end
		end
	end
end

local function scanPeople()
	for _, name in PEOPLE_FOLDERS do
		local folder = workspace:FindFirstChild(name)
		if folder then
			for _, m in folder:GetChildren() do
				if m:IsA("Model") and not known[m] and m:FindFirstChildOfClass("Humanoid") then
					local p: Person = { model = m, folder = folder, parts = {} }
					known[m] = p
					table.insert(people, p)
				end
			end
		end
	end
end

-- Everyone held in `b` (nil: everyone held anywhere) casts a shadow again, now.
local function releasePeople(b: Building?)
	for _, p in people do
		if p.b and (b == nil or p.b == b) then
			release(p)
		end
	end
end

-- Far and near ------------------------------------------------------------------------------------

local function goFar(b: Building)
	readBoxes(b) -- (again: an upstairs box may have arrived after the first)
	b.far = true
	stats.far += 1
end

-- Everyone in the building as they were, now: someone is on their way there.
local function comeNear(b: Building)
	b.far = false
	stats.far -= 1
	releasePeople(b)
end

local function check()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local from = cam.CFrame.Position
	local n = 0
	for model, b in buildings do
		if not model.Parent then
			-- (The town was taken down. Whoever stood in it is put back by the next look at them.)
			if b.far then
				stats.far -= 1
				b.far = false
			end
			buildings[model] = nil
			continue
		end
		n += 1
		if #b.boxes == 0 then
			readBoxes(b) -- (they arrive after the model does)
			if #b.boxes == 0 then
				continue
			end
		end
		local best = math.huge
		for _, box in b.boxes do
			best = math.min(best, distToBox(box, from))
		end
		if b.far then
			if best < NEAR then
				comeNear(b)
			end
		elseif best > FAR then
			goFar(b)
		end
	end
	stats.buildings = n
end

local function addBuildings(folder: Instance?)
	if not folder then
		return
	end
	for _, m in folder:GetChildren() do
		if isBuilding(m) and not buildings[m :: Model] then
			buildings[m :: Model] = {
				model = m :: Model,
				boxes = {},
				lo = Vector3.zero,
				hi = Vector3.zero,
				far = false,
			}
		end
	end
end

local function scanBuildings(night: Instance)
	local hood = night:FindFirstChild("Neighborhood")
	addBuildings(hood and hood:FindFirstChild("Houses"))
	addBuildings(night:FindFirstChild("Landmarks"))
end

-- Init --------------------------------------------------------------------------------------------

-- Everything back as it was (a new town is on its way).
local function releaseAll()
	for _, b in buildings do
		if b.far then
			comeNear(b)
		end
	end
	releasePeople(nil)
end

-- The script's "Off" attribute (see the top): held off for a comparison.
local function readOff()
	local was = live
	live = FAR_PEOPLE_CAST_NO_SHADOW and not script:GetAttribute("Off")
	if was and not live then
		releasePeople(nil)
	end
end

function Cull.init(_ctx)
	if not FAR_PEOPLE_CAST_NO_SHADOW then
		return -- (the switch is off: nothing is watched, nothing runs)
	end
	task.spawn(function()
		local night = NightReady.root("Career")
		script:GetAttributeChangedSignal("Off"):Connect(readOff)
		readOff()
		-- A new town every heist (server Career/init's rebuild, gs CareerTownBuilding while it
		-- runs): put everything back first, and look at nothing until it is built.
		gs:GetAttributeChangedSignal("CareerTownBuilding"):Connect(function()
			if gs:GetAttribute("CareerTownBuilding") then
				releaseAll()
			end
		end)
		local sinceCheck, sinceScan, spent, frames = 0, SCAN_EVERY, 0, 0
		RunService.Heartbeat:Connect(function(dt)
			local t0 = os.clock()
			sinceCheck += dt
			sinceScan += dt
			if not gs:GetAttribute("CareerTownBuilding") then
				if sinceScan >= SCAN_EVERY then
					sinceScan = 0
					scanBuildings(night)
					scanPeople()
					script:SetAttribute("Buildings", stats.buildings)
					script:SetAttribute("FarBuildings", stats.far)
					script:SetAttribute("People", stats.people)
					script:SetAttribute("Parts", stats.parts)
					script:SetAttribute("Ms", if frames > 0 then math.round(spent / frames * 1e6) / 1e3 else 0)
					spent, frames = 0, 0
				end
				if sinceCheck >= CHECK_EVERY then
					sinceCheck = 0
					check()
				end
				lookAtPeople()
			end
			spent += os.clock() - t0
			frames += 1
		end)
	end)
end

return Cull
