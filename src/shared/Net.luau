-- ModuleScript → ReplicatedStorage.Shared.Net
-- Two RemoteEvents carry everything:
--   Request (client → server): Request:FireServer(action, ...)
--   Event   (server → client): Event:FireClient(player, kind, ...)
-- Shared round state lives as attributes on ReplicatedStorage.GameState so late joiners
-- and UI can just read/observe attributes instead of tracking a stream of messages.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

local IS_SERVER = RunService:IsServer()

local function folder(): Folder
	if IS_SERVER then
		local f = ReplicatedStorage:FindFirstChild("Remotes")
		if not f then
			f = Instance.new("Folder")
			f.Name = "Remotes"
			f.Parent = ReplicatedStorage
		end
		return f :: Folder
	end
	return ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

local function remote(name: string): RemoteEvent
	local f = folder()
	if IS_SERVER then
		local r = f:FindFirstChild(name)
		if not r then
			r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = f
		end
		return r :: RemoteEvent
	end
	return f:WaitForChild(name) :: RemoteEvent
end

Net.Request = remote("Request")
Net.Event = remote("Event")

function Net.gameState(): Folder
	if IS_SERVER then
		local s = ReplicatedStorage:FindFirstChild("GameState")
		if not s then
			s = Instance.new("Folder")
			s.Name = "GameState"
			s.Parent = ReplicatedStorage
		end
		return s :: Folder
	end
	return ReplicatedStorage:WaitForChild("GameState") :: Folder
end

return Net
