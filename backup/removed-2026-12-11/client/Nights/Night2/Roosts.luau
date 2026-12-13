-- ModuleScript → Client.Nights.Night2.Roosts
-- The bat roosts (Server.Nights.Night2.Bats): a quiet chittering up in the roof while a colony
-- is asleep there, so you hear one before you see it. Silent while they're out (Awake) and once
-- they're all dead (Sleepers 0). The roost anchors are tagged "N2Roost" by the server.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)

local Roosts = {}

local VOLUME = 0.32
local RANGE = 60

type Entry = { part: BasePart, sound: Sound?, vol: number }
local entries: { [BasePart]: Entry } = {}
local Audio: any

local function add(inst: Instance)
	if not inst:IsA("BasePart") or entries[inst] then
		return
	end
	local s = Audio.loopAt("N2BatRoost", inst, {
		Volume = 0,
		RollOffMaxDistance = RANGE,
		RollOffMinDistance = 6,
		PlaybackSpeed = 0.9 + math.random() * 0.2,
	})
	entries[inst] = { part = inst, sound = s, vol = 0 }
end

local function remove(inst: Instance)
	local e = entries[inst :: BasePart]
	if e then
		if e.sound then
			e.sound:Destroy()
		end
		entries[inst :: BasePart] = nil
	end
end

function Roosts.init(audio: any)
	Audio = audio
	local gs = Net.gameState()
	for _, inst in CollectionService:GetTagged("N2Roost") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("N2Roost"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("N2Roost"):Connect(remove)
	RunService.Heartbeat:Connect(function(dt)
		if next(entries) == nil then
			return
		end
		local on = gs:GetAttribute("Mode") == "Night2"
		for _, e in entries do
			local want = if on
					and (e.part:GetAttribute("Sleepers") or 0) > 0
					and e.part:GetAttribute("Awake") ~= true
				then VOLUME
				else 0
			-- (A soft fade: they settle back in after a waking.)
			e.vol += (want - e.vol) * math.min(1, dt * 1.5)
			if e.sound then
				e.sound.Volume = e.vol
			end
		end
	end)
end

return Roosts
