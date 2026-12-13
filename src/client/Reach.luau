-- ModuleScript → Client.Reach
-- Sitting in a vehicle, the prompts outside it are out of reach on this screen: a bag on the
-- ground, a crate, a door (their reach is 0 here only, and put back the moment you get out; the
-- server refuses them too: Shared.Seated). What's in the car (the glovebox, the key, the radio)
-- stays. (Night 1's car hides its own outside prompts, the doors and the hood: client/Nights/Night1/Car.)
-- Reach.busy(key): is there something in reach for that key to work (a prompt on screen now, or
-- one a moment ago)? UI/Hotbar asks before E uses the weapon in your hand: E takes, opens and
-- unlocks first, and only shoots or swings when there's nothing to.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Seated = require(ReplicatedStorage.Shared.Seated)

local Reach = {}

local player = Players.LocalPlayer
local shown: { [ProximityPrompt]: boolean } = {}
local away: { [ProximityPrompt]: number } = {} -- prompt → its own reach, while it's out of ours
-- A prompt that's only just gone (taken, used, stepped past) still counts for this long: mashing
-- E down a shelf of loot mustn't fire the gun in the gap between one prompt and the next.
local GRACE = 0.35
local gone: { [Enum.KeyCode]: number } = {} -- key → when a prompt of that key last went or was used

local function hide(prompt: ProximityPrompt, vehicle: Model)
	if away[prompt] == nil and not prompt:IsDescendantOf(vehicle) then
		away[prompt] = prompt.MaxActivationDistance
		prompt.MaxActivationDistance = 0
	end
end

local function update()
	local vehicle = Seated.vehicle(player.Character)
	if vehicle then
		for prompt in shown do
			hide(prompt, vehicle)
		end
		return
	end
	for prompt, reach in away do
		if prompt.Parent then
			prompt.MaxActivationDistance = reach
		end
	end
	table.clear(away)
end

-- Is there something in reach for `key` (a prompt's keyboard key) to work: a prompt of that key
-- on screen, or one that was GRACE ago?
function Reach.busy(key: Enum.KeyCode): boolean
	for prompt in shown do
		if not prompt.Parent then
			shown[prompt] = nil -- (gone with whatever it was on)
		elseif prompt.Enabled and prompt.KeyboardKeyCode == key and prompt.MaxActivationDistance > 0 then
			return true
		end
	end
	return os.clock() - (gone[key] or -10) < GRACE
end

local function bindCharacter(c: Model)
	local h = c:WaitForChild("Humanoid", 10) :: Humanoid?
	if h then
		h:GetPropertyChangedSignal("SeatPart"):Connect(update)
	end
	update()
end

function Reach.init()
	ProximityPromptService.PromptShown:Connect(function(prompt)
		shown[prompt] = true
		local vehicle = Seated.vehicle(player.Character)
		if vehicle then
			hide(prompt, vehicle)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		shown[prompt] = nil
		gone[prompt.KeyboardKeyCode] = os.clock()
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		gone[prompt.KeyboardKeyCode] = os.clock()
	end)
	player.CharacterAdded:Connect(bindCharacter)
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end
end

return Reach
