-- ModuleScript → StarterPlayerScripts.Client.NightReady
-- Night maps can be built while you're already in the server (live servers build a night the
-- first time it's played there: server/Nights "Building"), so a night's folder can appear long
-- after you joined and then fill in over a few seconds. Once the server has built one it sets
-- the folder's "Parts" attribute (its descendant count); when that much of it is here, this
-- tells the server ("NightLoaded"), which holds the round's start until everyone has the map.
--
--   NightReady.root(id)     yields (no timeout) until workspace.Map[id] exists
--   NightReady.wait(id)     yields until it has (nearly) all arrived; returns the folder
--   NightReady.init()       once, from Main: reports every night as it arrives

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local NightReady = {}

local ENOUGH = 0.9 -- (a round folder emptied on reset, or a client-side tweak, can drop a few)

local function mapFolder(): Instance
	local map = workspace:FindFirstChild("Map")
	while not map do
		workspace.ChildAdded:Wait()
		map = workspace:FindFirstChild("Map")
	end
	return map :: Instance
end

function NightReady.root(id: string): Instance
	local map = mapFolder()
	local root = map:FindFirstChild(id)
	while not root do
		map.ChildAdded:Wait()
		root = map:FindFirstChild(id)
	end
	return root :: Instance
end

local function complete(root: Instance): boolean
	local want = root:GetAttribute("Parts")
	return typeof(want) == "number" and #root:GetDescendants() >= want * ENOUGH
end

function NightReady.wait(id: string): Instance
	local root = NightReady.root(id)
	while not complete(root) do
		task.wait(0.25)
	end
	return root
end

function NightReady.init()
	task.spawn(function()
		local map = mapFolder()
		local watching: { [Instance]: boolean } = {}
		local function watch(root: Instance)
			if watching[root] or not root:IsA("Folder") or not table.find(Config.Nights, root.Name) then
				return
			end
			watching[root] = true
			task.spawn(function()
				-- ("Parts" is set once the server has finished building it)
				while root.Parent and not complete(root) do
					task.wait(0.25)
				end
				if root.Parent then
					Net.Request:FireServer("NightLoaded", root.Name)
				end
			end)
		end
		for _, c in map:GetChildren() do
			watch(c)
		end
		map.ChildAdded:Connect(watch)
	end)
end

return NightReady
