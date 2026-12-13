-- A prompt that needs a part you haven't got goes off at once: press E and you're told what you're
-- missing (the server's line: "You need a JACK."), instead of holding it down for nothing.
-- The server marks such a prompt with the attribute Needs = an item id (Config.Items): a car fix,
-- a locked door or padlock, the chained gate. On this screen only, while you're short of that item,
-- its hold is taken away (put back the moment you have it); the server checks again either way.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Needs = {}

local player = Players.LocalPlayer
local held: { [ProximityPrompt]: number } = {} -- prompt → its own hold, while it's been taken away
local shown: { [ProximityPrompt]: boolean } = {}

local function update(prompt: ProximityPrompt)
	local need = prompt:GetAttribute("Needs")
	local short = typeof(need) == "string" and not Config.has(player, need)
	if short and held[prompt] == nil then
		held[prompt] = prompt.HoldDuration
		prompt.HoldDuration = 0
	elseif not short and held[prompt] ~= nil then
		prompt.HoldDuration = held[prompt] :: number
		held[prompt] = nil
	end
end

function Needs.init()
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt:GetAttribute("Needs") ~= nil then
			shown[prompt] = true
			update(prompt)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		shown[prompt] = nil
	end)
	-- What you carry changes (picked up, used, dropped): the prompts in view follow.
	player.AttributeChanged:Connect(function()
		for prompt in shown do
			if prompt.Parent then
				update(prompt)
			else
				shown[prompt] = nil
				held[prompt] = nil
			end
		end
	end)
end

return Needs
