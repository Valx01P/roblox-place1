-- Almost no music. At rest the game has none, only the world's own sounds (crickets, wind in
-- the trees, the school's creaks and drips; see World.luau), and being spotted or chased by the
-- teacher plays none either (the user found the chase cue cheapened it): his footsteps, voice
-- and the heartbeat (MonsterFX) carry that. The one cue left is the final run (Stage "Escape"),
-- when everyone has to make for the exit: the chase track fades in already driving, then rings
-- out slowly back into silence.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)

local Music = {}

local player = Players.LocalPlayer
local gs = Net.gameState()

type Deps = {
	chasingMe: () -> boolean, -- (kept for the caller; being chased no longer plays music)
}

local CHASE_VOL = 0.9
local CHASE_START = 24 -- seconds into "Horror Chase" where it is already driving (measured)
local RELEASE = 0.45 -- slow fade so the chase rings out instead of snapping off

function Music.init(_deps: Deps)
	local chase = Audio.loop("ChaseMusic", { Volume = 0 })
	local panicHeld = 0 -- keeps the cue up for a beat after the run ends
	local panicking = false

	RunService.RenderStepped:Connect(function(dt)
		local alive = player:GetAttribute("Status") == "Alive"
		local playing = gs:GetAttribute("Phase") == "Playing"
		local panicNow = alive and playing and gs:GetAttribute("Stage") == "Escape"
		panicHeld = if panicNow then 3 else math.max(0, panicHeld - dt)
		local panic = panicHeld > 0

		if panic and not panicking then
			if chase then
				if chase.Volume < 0.05 then
					chase.TimePosition = CHASE_START
				end
				chase.Volume = CHASE_VOL
			end
		elseif not panic and chase then
			chase.Volume += (0 - chase.Volume) * math.min(1, dt * RELEASE)
		end
		panicking = panic
	end)
end

return Music
