-- ModuleScript → StarterPlayerScripts.Client.Clutter
-- Kickable floor clutter (server/Map/Props "LooseProp": basketballs, backpacks, teddies, bins,
-- books, school chairs, music stands, wet-floor signs, camp chairs...). Walking into one already
-- shoves it (it's a real physics part); this adds a proper
-- punt in the direction you're moving, harder when you run, and just a nudge when crouched.
-- Kicks are noise the monster can hear (server side); a crouched nudge is silent.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)

local TAG = "LooseProp"
local REACH = 2.4 -- studs (flat) from the root part's centre to the prop's
local COOLDOWN = 0.35

local Clutter = {}

function Clutter.init()
	local player = Players.LocalPlayer
	local nextKick: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 / 30 then
			return
		end
		acc = 0
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 or player:GetAttribute("Hidden") then
			return
		end
		local v = hrp.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		local speed = flat.Magnitude
		if speed < 3 then
			return
		end
		local now = os.clock()
		local crouched = player:GetAttribute("Crouching") == true
		for _, m in CollectionService:GetTagged(TAG) do
			local root = if m:IsA("Model") then m.PrimaryPart else nil
			if not root or root.Anchored then
				continue
			end
			local d = root.Position - hrp.Position
			local fd = Vector3.new(d.X, 0, d.Z)
			local dist = fd.Magnitude
			if
				dist > REACH + root.Size.Magnitude * 0.3
				or math.abs(d.Y) > 3.6
				or (nextKick[m] or 0) > now
				or dist < 0.05
				or flat:Dot(fd) <= 0
			then
				continue
			end
			nextKick[m] = now + COOLDOWN
			local k = math.clamp(speed / 16, 0.2, 1.4) * (if crouched then 0.35 else 1)
			local dir = (fd.Unit * 0.55 + flat.Unit * 0.45).Unit
			local mass = root.AssemblyMass
			local dv = dir * (5 + 11 * k) + Vector3.new(0, 1.5 + 4 * k, 0)
			-- Applied here when we own its physics (the usual case once we're near it); the
			-- server applies it when it still owns the prop, and makes the noise either way.
			root:ApplyImpulse(dv * mass)
			root:ApplyAngularImpulse(Vector3.new(dir.Z, 0, -dir.X) * mass * 2 * k)
			Net.Request:FireServer("Kick", m, dv)
			-- A chair or a stand going over clatters lower and louder than a book (server/Map/Props
			-- CLATTER sets these; the server plays the same to everyone else).
			local pitch, loud = m:GetAttribute("KickPitch"), m:GetAttribute("KickVolume")
			Audio.playAt("PropBump", root.Position, {
				Volume = if typeof(loud) == "number"
					then loud * (0.5 + 0.5 * math.min(k, 1))
					else 0.18 + 0.3 * math.min(k, 1),
				PlaybackSpeed = if typeof(pitch) == "number"
					then pitch * (0.94 + math.random() * 0.12)
					else 1.35 + math.random() * 0.35,
				RollOffMaxDistance = 60,
			})
		end
	end)
end

return Clutter
