-- ModuleScript → ServerScriptService.Server.Map
-- Builds the lobby at server start, into workspace.Map: the depot's back lot at night, where a
-- party gets into the back of a box truck (Map/TruckLobby). The nights build their own maps into
-- the same folder afterwards (Server.Nights). The saved place's Workspace stays empty.
--
-- Until 2026-12-13 this also built the horror game's school and woods (Map/School, Woods, Camps,
-- Hides, Landmarks), which moved to their own repository. What is left of them here is the
-- terrain's look, below, because it is set once for the whole place and Career's ground reads it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Albedo = require(script.Albedo)
local Build = require(script.Build)
local Lobby = require(script.TruckLobby)

local Map = {}

-- The terrain's colours, grass and water, for every map in the place (the lobby's clearing and
-- each night's ground alike). These are the numbers Map/Woods set, unchanged.
local function terrain()
	local t = workspace.Terrain
	t:Clear()
	pcall(function()
		t.Decoration = true
	end)
	-- Real-world dark ground, not black paint: the night's darkness comes from the lighting.
	-- (Near-black terrain swallowed the flashlight; grass at ~2% reflectance never lit up.)
	t:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(70, 84, 54))
	t:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(74, 80, 50))
	t:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(70, 58, 46))
	t:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(80, 68, 54))
	t:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(90, 90, 92))
	t:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(78, 78, 82))
	t:SetMaterialColor(Enum.Material.Asphalt, Color3.fromRGB(58, 58, 60))
	t:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(98, 98, 94))
	t:SetMaterialColor(Enum.Material.Concrete, Color3.fromRGB(92, 92, 88))
	t.WaterWaveSize = 0
	t.WaterColor = Color3.fromRGB(14, 20, 22)
	t.WaterTransparency = 0.6
	t.WaterReflectance = 0.4
end

-- The jumpscare troll's face (client UI/Scares): a still copy of the teacher, kept in
-- ReplicatedStorage as "LobbyWatcher" (TeacherRig.statue), which a scared player's client clones
-- for itself. The campfire lobby made it until 2026-12-13, for its treeline omens too (they went
-- with the horror game). It is made here so the troll keeps its face.
local function jumpscareFigure()
	local old = ReplicatedStorage:FindFirstChild("LobbyWatcher")
	if old then
		old:Destroy()
	end
	if not Config.Teacher then
		return -- (he's out of the game: no copy of him is made; client UI/Scares does without)
	end
	local ok, err = pcall(function()
		local statue = require(script.Parent.TeacherRig).statue(CFrame.new(0, -400, 0))
		if statue then
			statue.Name = "LobbyWatcher"
			statue.Parent = ReplicatedStorage
		end
	end)
	if not ok then
		warn("[Map] no jumpscare figure:", err)
	end
end

-- Returns Map, whose one field is Map.Lobby (Map/TruckLobby.build's table: Model, Center, Spawn,
-- SpawnCFrame, Tents). Server.Tents reads Lobby.Tents: each truck's cargo box is a party pad.
function Map.build()
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	local root = Build.folder("Map", workspace)
	local t0 = os.clock()
	terrain()
	Map.Lobby = Lobby.build(root)
	jumpscareFigure()
	-- Even out near-black and near-white paint so the flashlight lights every material alike
	-- (this also covers the nights, which are built into this folder afterwards).
	Albedo.watch(root)
	print(string.format("[Map] built in %.2fs (%d parts)", os.clock() - t0, #root:GetDescendants()))
	return Map
end

return Map
