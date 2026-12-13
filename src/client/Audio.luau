-- Client audio: one-shot sounds (2D or positional) plus text-to-speech for the monster's voice.

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Audio = {}

local output: AudioDeviceOutput? = nil
local ttsWorks = true

local function id(name: string): string?
	local v = Sounds[name]
	if v == nil or v == "" then
		return nil
	end
	return v
end

local function makeSound(name: string, props: { [string]: any }?): Sound?
	local sid = id(name)
	if not sid then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = sid
	s.Volume = 0.7
	if props then
		for k, v in props do
			if k ~= "FadeAfter" then -- (not a Sound property: fadeAfter below)
				(s :: any)[k] = v
			end
		end
	end
	return s
end

-- props.FadeAfter (seconds): a one-shot cut short, fading out over its last 0.3 s, then gone (the
-- first seconds of a long recording, without a click at the cut).
local FADE = 0.3
local function fadeAfter(s: Sound, props: { [string]: any }?)
	local secs = props and props.FadeAfter
	if typeof(secs) ~= "number" then
		return
	end
	task.delay(math.max(0, secs - FADE), function()
		if s.Parent and s.IsPlaying then
			TweenService:Create(s, TweenInfo.new(FADE), { Volume = 0 }):Play()
			task.delay(FADE + 0.02, function()
				if s.Parent then
					s:Stop()
					s:Destroy()
				end
			end)
		end
	end)
end

function Audio.play(name: string, props: { [string]: any }?): Sound?
	local s = makeSound(name, props)
	if not s then
		return nil
	end
	s.Parent = SoundService
	s:Play()
	fadeAfter(s, props)
	s.Ended:Once(function()
		s:Destroy()
	end)
	return s
end

-- Positional one-shot at a world position or part.
function Audio.playAt(name: string, where: Vector3 | BasePart, props: { [string]: any }?): Sound?
	local s = makeSound(name, props)
	if not s then
		return nil
	end
	local holder: Instance
	if typeof(where) == "Vector3" then
		local att = Instance.new("Attachment")
		att.WorldPosition = where
		att.Parent = workspace.Terrain
		holder = att
		s.Ended:Once(function()
			att:Destroy()
		end)
	else
		holder = where
	end
	s.RollOffMaxDistance = s.RollOffMaxDistance > 0 and s.RollOffMaxDistance or 150
	s.Parent = holder
	s:Play()
	fadeAfter(s, props)
	s.Ended:Once(function()
		s:Destroy()
	end)
	return s
end

function Audio.loop(name: string, props: { [string]: any }?): Sound?
	local s = makeSound(name, props)
	if not s then
		return nil
	end
	s.Looped = true
	s.Parent = SoundService
	s:Play()
	return s
end

-- Positional loop parented to a part (e.g. the generator's engine block).
function Audio.loopAt(name: string, part: BasePart, props: { [string]: any }?): Sound?
	local s = makeSound(name, props)
	if not s then
		return nil
	end
	s.Looped = true
	s.RollOffMaxDistance = s.RollOffMaxDistance > 0 and s.RollOffMaxDistance or 120
	s.Parent = part
	s:Play()
	return s
end

local function deviceOutput(): AudioDeviceOutput
	if output and output.Parent then
		return output
	end
	local o = Instance.new("AudioDeviceOutput")
	o.Name = "GigglesTTSOutput"
	o.Parent = SoundService
	output = o
	return o
end

-- The voices the nights share. Monsters speak low (Deep/Grit); the dead children of Night 1
-- speak like a child's voice slowed and dragged down, hanging in the air.
Audio.GHOST_CHILD = { Voice = "1", Pitch = 1.32, Speed = 0.64, Deep = 0.8, Grit = 0.08, Echo = 2.4 }

-- Speaks text with TTS. If `part` is given the voice comes from that part in 3D.
function Audio.speak(text: string, part: BasePart?, opts: { [string]: any }?)
	if not ttsWorks then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			local tts = Instance.new("AudioTextToSpeech")
			tts.Text = text
			tts.VoiceId = (opts and opts.Voice) or "1"
			tts.Pitch = (opts and opts.Pitch) or 1
			tts.Speed = (opts and opts.Speed) or 1
			tts.Volume = (opts and opts.Volume) or 1.5
			local target: Instance
			if part then
				local emitter = part:FindFirstChild("VoiceEmitter") :: AudioEmitter?
				if not emitter then
					emitter = Instance.new("AudioEmitter")
					emitter.Name = "VoiceEmitter"
					emitter.Parent = part
				end
				target = emitter :: AudioEmitter
			else
				target = deviceOutput()
			end
			-- A monster's voice can be pushed deeper and rougher, and a ghost's left hanging in
			-- the air: voice → pitch shifter → distortion → reverb (`Echo` = its tail, seconds)
			-- → out. (Built apart from the voice itself: if the effects fail, the plain voice
			-- still plays.)
			local source: Instance = tts
			local deep = opts and tonumber(opts.Deep)
			local grit = opts and tonumber(opts.Grit)
			local echo = opts and tonumber(opts.Echo)
			if deep or grit or echo then
				pcall(function()
					local chain: { Instance } = {}
					if deep then
						local shift = Instance.new("AudioPitchShifter")
						shift.Pitch = math.clamp(deep, 0.5, 2)
						table.insert(chain, shift)
					end
					if grit then
						local dist = Instance.new("AudioDistortion")
						dist.Level = math.clamp(grit, 0, 1)
						table.insert(chain, dist)
					end
					if echo then
						local verb = Instance.new("AudioReverb")
						verb.DecayTime = math.clamp(echo, 0.2, 6)
						verb.WetLevel = -4
						table.insert(chain, verb)
					end
					local from: Instance = tts
					for _, fx in chain do
						fx.Parent = tts
						local w = Instance.new("Wire")
						w.SourceInstance = from
						w.TargetInstance = fx
						w.Parent = fx
						from = fx
					end
					source = from
				end)
			end
			local wire = Instance.new("Wire")
			wire.SourceInstance = source
			wire.TargetInstance = target
			wire.Parent = tts
			tts.Parent = if part then part else SoundService
			tts:LoadAsync()
			tts:Play()
			task.delay(math.max(tts.TimeLength, 1) + 0.5, function()
				tts:Destroy()
			end)
		end)
		if not ok then
			warn("[Audio] text-to-speech unavailable:", err)
			ttsWorks = false
		end
	end)
end

function Audio.init()
	-- Warm the cache so the first slap/locker/sting isn't silent while it downloads.
	task.spawn(function()
		local list = {}
		for name in Sounds do
			local s = makeSound(name)
			if s then
				table.insert(list, s)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
		for _, s in list do
			s:Destroy()
		end
	end)
	-- Make sure positional audio emitters have someone listening.
	local camera = workspace.CurrentCamera
	local hasListener = false
	pcall(function()
		hasListener = SoundService.DefaultListenerLocation ~= Enum.ListenerLocation.None
	end)
	if not hasListener and camera and not camera:FindFirstChildOfClass("AudioListener") then
		local listener = Instance.new("AudioListener")
		listener.Parent = camera
		local wire = Instance.new("Wire")
		wire.SourceInstance = listener
		wire.TargetInstance = deviceOutput()
		wire.Parent = listener
	end
end

return Audio
