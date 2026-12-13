-- ModuleScript → Server.Nights.Night4.Caches
-- Boxes of rounds lying out in the open (Gun.ammoBox: E "Take", Config.AmmoBox rounds), as
-- Night 1's camps have them; the ones in drawers and lockers are Gun.scatter's (Objectives' deal).
-- Each round Config.CampRounds of the rests below get one, picked at random (its own dice): at
-- least one along the roads and one in the camp. Each is somebody's, left where they left it:
--   Road  a picnic table at the RV campground (a camper who went to look and didn't come back),
--         the hunter's blind (on the floor by his footlocker), the fire tower lookout's map table
--         (the ranger's), the trail of dropped tools from the Forest Service wreck into
--         Bigfoot's woods (spilled from the ranger's bag: the risky one)
--   Camp  the archery range's bench (riflery and archery, a box left after the last session),
--         the maintenance garage's workbench, the director's workbench and desk
-- A rest is a named part's top face (a free spot found by raycasting down onto it) or the forest
-- floor beside a dropped tool. Gone at the next deal or when the round ends.
-- Debug: GigglesDebug "night" "rounds" [deal] (docs/NIGHTS.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(ReplicatedStorage.Shared.Nights.Night4)

local Caches = {}

local O = Data.Layout.Origin

type Site = {
	label: string,
	where: string, -- "Road" | "Camp"
	folder: string?, -- under the night's map root (nil: the root itself)
	model: string,
	part: string?, -- a top face to rest on...
	near: { string }?, -- ...or the ground beside one of these
}

local SITES: { Site } = {
	{
		label = "RV campground picnic table",
		where = "Road",
		folder = "Roadside",
		model = "RVCampground",
		part = "PicnicTable",
	},
	{ label = "hunter's blind", where = "Road", folder = "Roadside", model = "HuntersBlind", part = "BlindFloor" },
	{ label = "fire tower lookout", where = "Road", folder = "Roadside", model = "FireTower", part = "Table" },
	{
		label = "ranger's trail (Bigfoot's woods)",
		where = "Road",
		model = "RangerWreck",
		near = { "DeadTorch", "RangerHat", "TapeMeasure" },
	},
	{ label = "archery range bench", where = "Camp", folder = "Camp", model = "Archery", part = "Bench" },
	{ label = "garage workbench", where = "Camp", folder = "Camp", model = "Garage", part = "Table" },
	{ label = "director's desk", where = "Camp", folder = "Camp", model = "Director", part = "Desk" },
}

type Box = { model: Model, label: string, at: Vector3 }

local Game: any = nil
local root: Instance? = nil
local holder: Folder? = nil
local boxes: { Box } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.IgnoreWater = false

local function refreshRays()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(list, minions)
	end
	if holder then
		table.insert(list, holder)
	end
	rayParams.FilterDescendantsInstances = list
end

-- Standing on `at`, +Y along `up` (a table top, a slope), turned `yaw` about it.
local function upright(at: Vector3, up: Vector3, yaw: number): CFrame
	local look = CFrame.Angles(0, yaw, 0).LookVector
	local right = look:Cross(up)
	if right.Magnitude < 0.05 then
		right = Vector3.xAxis
	end
	return CFrame.fromMatrix(at, right.Unit, up.Unit)
end

local function modelOf(site: Site): Instance?
	local base = root
	if not base then
		return nil
	end
	if site.folder then
		base = base:FindFirstChild(site.folder)
	end
	if not base then
		return nil
	end
	return base:FindFirstChild(site.model) or base:FindFirstChild(site.model, true)
end

-- A free spot on top of one of the site's `part`s (nothing standing there).
local function onTop(m: Instance, name: string, roll: Random): CFrame?
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == name and d.CFrame.UpVector.Y > 0.9 then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		return nil
	end
	refreshRays()
	for _ = 1, 16 do
		local p = parts[roll:NextInteger(1, #parts)] :: BasePart
		local sx, sz = math.max(0, p.Size.X / 2 - 0.6), math.max(0, p.Size.Z / 2 - 0.5)
		local q = p.CFrame * Vector3.new(roll:NextNumber(-1, 1) * sx, p.Size.Y / 2, roll:NextNumber(-1, 1) * sz)
		local hit = workspace:Raycast(q + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0), rayParams)
		if hit and hit.Instance == p and hit.Normal.Y > 0.8 then
			return upright(hit.Position, hit.Normal, roll:NextNumber() * math.pi * 2)
		end
	end
	return nil
end

-- The forest floor a step or two from one of the site's dropped things.
local function beside(m: Instance, names: { string }, roll: Random): CFrame?
	local things = {}
	for _, n in names do
		local t = m:FindFirstChild(n, true)
		if t and t:IsA("BasePart") then
			table.insert(things, t)
		end
	end
	if #things == 0 then
		return nil
	end
	terrainParams.FilterDescendantsInstances = { workspace.Terrain }
	for _ = 1, 12 do
		local t = things[roll:NextInteger(1, #things)] :: BasePart
		local a = roll:NextNumber() * math.pi * 2
		local q = t.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * roll:NextNumber(1.6, 3)
		local hit = workspace:Raycast(q + Vector3.new(0, 8, 0), Vector3.new(0, -20, 0), terrainParams)
		if hit and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.75 then
			return upright(hit.Position, hit.Normal, roll:NextNumber() * math.pi * 2)
		end
	end
	return nil
end

local function restAt(site: Site, roll: Random): CFrame?
	local m = modelOf(site)
	if not m then
		return nil
	end
	if site.part then
		return onTop(m, site.part, roll)
	elseif site.near then
		return beside(m, site.near, roll)
	end
	return nil
end

function Caches.clear()
	for _, b in boxes do
		b.model:Destroy()
	end
	table.clear(boxes)
end

-- This round's boxes (from Night.reset, after Objectives has dealt the containers).
function Caches.deal(): number
	Caches.clear()
	if not Game or not Game.Gun or not holder then
		return 0
	end
	local roll = Random.new()
	local cfg = Config.CampRounds or { Min = 2, Max = 3 }
	local want = roll:NextInteger(cfg.Min, cfg.Max)
	-- Shuffled: road ones and camp ones, then whatever's left.
	local road, camp = {}, {}
	for _, site in SITES do
		local list = if site.where == "Road" then road else camp
		table.insert(list, roll:NextInteger(1, #list + 1), site)
	end
	local order: { Site } = {}
	for _, first in { table.remove(road, 1), table.remove(camp, 1) } do
		table.insert(order, first)
	end
	local rest = {}
	for _, s in road do
		table.insert(rest, roll:NextInteger(1, #rest + 1), s)
	end
	for _, s in camp do
		table.insert(rest, roll:NextInteger(1, #rest + 1), s)
	end
	for _, s in rest do
		table.insert(order, s)
	end
	for _, site in order do
		if #boxes >= want then
			break
		end
		local cf = restAt(site, roll)
		if cf then
			local model = Game.Gun.ammoBox(cf, Config.AmmoBox, holder)
			table.insert(boxes, { model = model, label = site.label, at = cf.Position })
		end
	end
	if RunService:IsStudio() then
		local where = {}
		for _, b in boxes do
			table.insert(where, string.format("%s at (%.0f, %.0f)", b.label, b.at.X - O.X, b.at.Z - O.Z))
		end
		print(string.format("[Night4] rounds lying out: %d (%s)", #boxes, table.concat(where, "; ")))
	end
	return #boxes
end

-- GigglesDebug "night" "rounds": where they are and which are taken ("deal": deal again now).
function Caches.describe(): string
	local lines = {}
	for _, b in boxes do
		table.insert(
			lines,
			string.format(
				"%s at (%.0f, %.0f)%s",
				b.label,
				b.at.X - O.X,
				b.at.Z - O.Z,
				if b.model.Parent then "" else " · taken"
			)
		)
	end
	if #lines == 0 then
		return "no rounds lying out"
	end
	return table.concat(lines, "\n")
end

-- Once, from Night.build (after every builder, so the rests exist).
-- This round's boxes, as Gun.where lists its own.
function Caches.where(): { any }
	local list = {}
	for _, b in boxes do
		table.insert(list, { label = "Lying out: " .. b.label, position = b.at, taken = b.model.Parent == nil })
	end
	return list
end

function Caches.build(game_, mapRoot: Instance)
	Game = game_
	root = mapRoot
	if Game.Gun and Game.Gun.addWhere then
		Game.Gun.addWhere("Night4", Caches.where)
	end
	local f = Instance.new("Folder")
	f.Name = "RoundsLyingOut"
	f.Parent = mapRoot
	holder = f
end

return Caches
