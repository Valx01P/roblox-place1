-- ModuleScript → ServerScriptService.Server.Map
-- Builds the whole world at server start (or reuses a baked copy saved in the place).

local Albedo = require(script.Albedo)
local Build = require(script.Build)
local Lobby = require(script.Lobby)
local Props = require(script.Props)
local School = require(script.School)
local Woods = require(script.Woods)

local Map = {}

function Map.build()
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	local root = Build.folder("Map", workspace)
	local t0 = os.clock()
	Map.Woods = Woods.build(root)
	Map.School = School.build(root)
	Map.Lobby = Lobby.build(root)
	Props.populate(Map)
	Map.Camps = require(script.Camps).build(Map) -- Night 1's abandoned camps in the woods (after the props)
	-- (After the props, so the extra closets fit round them.)
	local extra = School.addHides()
	print(string.format("[Map] %d extra hiding places in the school", extra))
	-- Even out near-black and near-white paint so the flashlight lights every material alike
	-- (this also covers the nights, which are built into this folder afterwards).
	Albedo.watch(root)
	print(string.format("[Map] built in %.2fs (%d parts)", os.clock() - t0, #root:GetDescendants()))
	return Map
end

Map.isInsideSchool = School.isInside
Map.resetLoose = Props.resetLoose -- kicked-about clutter back home (each round start)
Map.kickLoose = Props.kickLoose

return Map
