-- ModuleScript → Client.Reach
-- Sitting in a vehicle, the prompts outside it are out of reach on this screen: a bag on the
-- ground, a crate, a door (their reach is 0 here only, and put back the moment you get out; the
-- server refuses them too: Shared.Seated). What's in the car (the glovebox, the key, the radio)
-- stays. (Night 1's car hides its own outside prompts, the doors and the hood: client/Nights/Night1/Car.)
-- Down (dead and lying there with or without a life to spare, or shot down and bleeding:
-- Career/Wounds), nothing's in reach at all: no "E" over a door you can't open, a bag you can't
-- take (2026-12-13, the owner: "when you're downed, you shouldnt be able to see the option to
-- press e for anything"). Same trick, every prompt; back the moment you're on your feet.
-- Reach.busy(key): is there something in reach for that key to work (a prompt on screen now, or
-- one a moment ago)? (UI/Hotbar asked while E doubled as the weapon's key and then the view's;
-- nobody does since F took that over, 2026-12-13. Kept for the next key that has to share.)
-- A prompt is its key's, never the click's (2026-12-13, the owner: "when i click something, that's
-- not the same as pressing e, it should let me hold the object"). A ProximityPrompt can be clicked
-- as well as keyed unless told otherwise (ClickablePrompt), and with the mouse locked to the
-- middle of the screen the thing you aim at has its prompt right under the click: clicking loot
-- pressed "Take" and bagged it, where the click is Career/Carry's (pick it up, throw it) and the
-- weapon's. So every prompt has ClickablePrompt off on this screen, as it comes; on a touch
-- screen, where the tap is the only way to use one, it stays on.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Seated = require(ReplicatedStorage.Shared.Seated)

local Reach = {}

local player = Players.LocalPlayer
local shown: { [ProximityPrompt]: boolean } = {}
local away: { [ProximityPrompt]: number } = {} -- prompt → its own reach, while it's out of ours
-- A prompt that's only just gone (taken, used, stepped past) still counts for this long: mashing
-- E down a shelf of loot mustn't fire the gun in the gap between one prompt and the next.
local GRACE = 0.35
local gone: { [Enum.KeyCode]: number } = {} -- key → when a prompt of that key last went or was used

-- (`vehicle` nil: every prompt, what's in a car too.)
local function hide(prompt: ProximityPrompt, vehicle: Model?)
	-- (DriveUp, 2026-12-18: a prompt made to be worked from the wheel, the burger place's pick-up
	-- window. It stays in reach of a driver; down, it goes with the rest.)
	local kept = vehicle ~= nil and (prompt:IsDescendantOf(vehicle) or prompt:GetAttribute("DriveUp") == true)
	if away[prompt] == nil and not kept then
		away[prompt] = prompt.MaxActivationDistance
		prompt.MaxActivationDistance = 0
	end
end

local function down(): boolean
	return player:GetAttribute("Status") == "Dead" or player:GetAttribute("CareerDowned") == true
end

local function update()
	local isDown = down()
	local vehicle = if isDown then nil else Seated.vehicle(player.Character)
	if isDown or vehicle then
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

-- Is a tap the only way to use a prompt here (a phone, a tablet: no keys)?
local function tapOnly(): boolean
	return UserInputService.TouchEnabled
		and not UserInputService.KeyboardEnabled
		and not UserInputService.GamepadEnabled
end

local function keyOnly(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		inst.ClickablePrompt = tapOnly()
	end
end

local function bindCharacter(c: Model)
	local h = c:WaitForChild("Humanoid", 10) :: Humanoid?
	if h then
		h:GetPropertyChangedSignal("SeatPart"):Connect(update)
	end
	update()
end

function Reach.init()
	for _, d in workspace:GetDescendants() do
		keyOnly(d)
	end
	workspace.DescendantAdded:Connect(keyOnly)
	ProximityPromptService.PromptShown:Connect(function(prompt)
		keyOnly(prompt) -- (one that came from anywhere else)
		shown[prompt] = true
		if down() then
			hide(prompt, nil)
		else
			local vehicle = Seated.vehicle(player.Character)
			if vehicle then
				hide(prompt, vehicle)
			end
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
	for _, attr in { "Status", "CareerDowned" } do
		player:GetAttributeChangedSignal(attr):Connect(update)
	end
end

return Reach
