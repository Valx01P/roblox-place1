-- Footsteps sound like how you're moving. The engine's character sounds (RbxCharacterSounds) loop
-- one "Running" sound under every HumanoidRootPart at a fixed volume and rate; this sets both by
-- gait, for every character (you hear a friend creeping too): crouch-walking is slow, soft and
-- muffled (it makes no noise anything hears: server Survivors), walking normal, sprinting loud
-- and quick (and it carries: Config.Noise.Sprint). Gait from the Crouching / Sprinting
-- attributes Survivors sets.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Footsteps = {}

local GAIT = {
	Crouch = { volume = 0.14, rate = 0.72, highs = -16, mids = -6 },
	Walk = { volume = 0.5, rate = 1, highs = -2, mids = 0 },
	Sprint = { volume = 0.85, rate = 1.22, highs = 0, mids = 1 },
}

type Track = { sound: Sound, baseRate: number, eq: EqualizerSoundEffect, gait: string? }
local tracks: { [Player]: Track } = {}

local function gaitOf(p: Player): string
	if p:GetAttribute("Crouching") then
		return "Crouch"
	elseif p:GetAttribute("Sprinting") then
		return "Sprint"
	end
	return "Walk"
end

local function trackFor(p: Player): Track?
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local sound = root and root:FindFirstChild("Running")
	if not sound or not sound:IsA("Sound") then
		tracks[p] = nil
		return nil
	end
	local t = tracks[p]
	if t and t.sound == sound then
		return t
	end
	local eq = sound:FindFirstChild("GaitEQ") :: EqualizerSoundEffect?
	if not eq then
		local made = Instance.new("EqualizerSoundEffect")
		made.Name = "GaitEQ"
		made.LowGain = 0
		made.Parent = sound
		eq = made
	end
	t = { sound = sound, baseRate = sound.PlaybackSpeed, eq = eq :: EqualizerSoundEffect, gait = nil }
	tracks[p] = t
	return t
end

local function step()
	for _, p in Players:GetPlayers() do
		local t = trackFor(p)
		if t then
			local gait = gaitOf(p)
			if t.gait ~= gait then
				t.gait = gait
				local g = GAIT[gait]
				t.sound.Volume = g.volume
				t.sound.PlaybackSpeed = t.baseRate * g.rate
				t.eq.HighGain = g.highs
				t.eq.MidGain = g.mids
			end
		end
	end
end

function Footsteps.init()
	Players.PlayerRemoving:Connect(function(p)
		tracks[p] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			step()
		end
	end)
end

return Footsteps
