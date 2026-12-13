-- ModuleScript → ServerScriptService.Server.PlayerBody
-- Everyone plays as the same guy: the body in CreatorStore.Characters.<Config.PlayerBody> (a skinned
-- R15 made like the teacher, see server/TeacherRig, rigged by Roblox's avatar auto-setup)
-- becomes StarterPlayer.StarterCharacter at boot, so every spawn, in the lobby and on every night,
-- uses it instead of the player's own avatar. Roblox still gives it the default Animate and Health
-- scripts, and client/Avatar layers the first-person body, crouch and flashlight over it as it does
-- any R15 rig. No template (or Config.PlayerBody = nil): players keep their own avatars.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Config = require(ReplicatedStorage.Shared.Config)

local PlayerBody = {}

local function template(name: string): Model?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local folder = store and store:FindFirstChild("Characters")
	local t = folder and folder:FindFirstChild(name)
	return if t and t:IsA("Model") then t else nil
end

-- Installs the body; true if every spawn from now on uses it.
function PlayerBody.install(): boolean
	local name = Config.PlayerBody
	if typeof(name) ~= "string" then
		return false
	end
	local tpl = template(name)
	if not tpl then
		warn("[PlayerBody] no CreatorStore.Characters." .. name .. ": players keep their own avatars")
		return false
	end
	local m = tpl:Clone()
	-- (Never anything runnable from an imported model: Roblox adds the real Animate/Health.)
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("BindableEvent") or d:IsA("BindableFunction") then
			d:Destroy()
		end
	end
	local humanoid = m:FindFirstChildOfClass("Humanoid")
	local root = m:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		warn("[PlayerBody] " .. name .. " isn't a rig (needs a Humanoid and a HumanoidRootPart)")
		m:Destroy()
		return false
	end
	root.Transparency = 1
	m.PrimaryPart = root
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
		end
	end
	local old = StarterPlayer:FindFirstChild("StarterCharacter")
	if old then
		old:Destroy()
	end
	m.Name = "StarterCharacter"
	m.Parent = StarterPlayer
	print("[PlayerBody] everyone plays as " .. name)
	return true
end

return PlayerBody
