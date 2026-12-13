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

-- Where a voice comes out of `part`. With `range` (a townsperson's): all of it up close, most of
-- it across a room or a yard, gone at `range`. (The default falls off as the square of the
-- distance: a cry from a doorway was a murmur at the kerb.)
local function voiceEmitter(part: BasePart, range: number?): AudioEmitter
	local emitter = part:FindFirstChild("VoiceEmitter") :: AudioEmitter?
	if not emitter then
		local e = Instance.new("AudioEmitter")
		e.Name = "VoiceEmitter"
		if range then
			pcall(function()
				e:SetDistanceAttenuation({
					[0] = 1,
					[range * 0.12] = 1,
					[range * 0.4] = 0.55,
					[range * 0.75] = 0.2,
					[range] = 0,
				})
			end)
		end
		e.Parent = part
		emitter = e
	end
	return emitter :: AudioEmitter
end

-- Lines said again and again. Every speak() asks for new speech, and a client only gets so much
-- of it: in a town of people crying "Help!" the console filled with "Failed to load sound: Rate
-- limited by the client" and most of them said nothing (lead, 2026-12-13: "i dont hear enough
-- npcs saying help"). A line marked Keep is made once, at a plain pitch, and kept: each time it's
-- said the same speech plays again from the start, through a pitch shifter set to the speaker's
-- own pitch (so they still don't all sound alike), out of the speaker's emitter. KEEP_AT_ONCE of
-- one line can be in the air together (each its own copy, made the first time it's needed); past
-- that it isn't said.
local KEEP_AT_ONCE = 4
type Kept = { tts: AudioTextToSpeech, shift: AudioPitchShifter, busy: boolean }
local kept: { [string]: { Kept } } = {}

local function keptVoice(text: string, opts: { [string]: any }): Kept?
	local key = text .. "|" .. tostring(opts.Voice or "1") .. "|" .. tostring(opts.Speed or 1)
	local pool = kept[key]
	if not pool then
		pool = {}
		kept[key] = pool
	end
	for _, k in pool do
		if not k.busy then
			k.busy = true
			return k
		end
	end
	if #pool >= KEEP_AT_ONCE then
		return nil
	end
	local tts = Instance.new("AudioTextToSpeech")
	tts.Text = text
	tts.VoiceId = opts.Voice or "1"
	tts.Speed = opts.Speed or 1
	local shift = Instance.new("AudioPitchShifter")
	shift.Parent = tts
	local wire = Instance.new("Wire")
	wire.SourceInstance = tts
	wire.TargetInstance = shift
	wire.Parent = shift
	local k: Kept = { tts = tts, shift = shift, busy = true } -- (busy: being made)
	table.insert(pool, k)
	tts.Parent = SoundService
	if tts:LoadAsync() ~= Enum.AssetFetchStatus.Success then
		-- (Not made: rate limited, most likely. Out of the pool, and the next cry asks again.)
		local i = table.find(pool, k)
		if i then
			table.remove(pool, i)
		end
		tts:Destroy()
		return nil
	end
	return k
end

local function speakKept(text: string, part: BasePart, opts: { [string]: any })
	local k = keptVoice(text, opts)
	if not k then
		return
	end
	if not part.Parent then
		k.busy = false -- (gone while it was being made)
		return
	end
	k.shift.Pitch = math.clamp(tonumber(opts.Pitch) or 1, 0.5, 2)
	k.tts.Volume = tonumber(opts.Volume) or 1.5
	local out = Instance.new("Wire")
	out.SourceInstance = k.shift
	out.TargetInstance = voiceEmitter(part, tonumber(opts.Range))
	out.Parent = k.shift
	k.tts.TimePosition = 0
	k.tts:Play()
	task.delay(math.max(k.tts.TimeLength, 0.6) + 0.4, function()
		out:Destroy()
		k.busy = false
	end)
end

-- The voices the nights share. Monsters speak low (Deep/Grit); the dead children of Night 1
-- speak like a child's voice slowed and dragged down, hanging in the air.
Audio.GHOST_CHILD = { Voice = "1", Pitch = 1.32, Speed = 0.64, Deep = 0.8, Grit = 0.08, Echo = 2.4 }

-- Speaks text with TTS. If `part` is given the voice comes from that part in 3D. opts.Keep (with a
-- part): a line said over and over, made once and played again (speakKept above; Voice, Speed,
-- Pitch, Volume and Range only).
function Audio.speak(text: string, part: BasePart?, opts: { [string]: any }?)
	if not ttsWorks then
		return
	end
	if part and opts and opts.Keep then
		task.spawn(function()
			local ok, err = pcall(speakKept, text, part, opts)
			if not ok then
				warn("[Audio] a kept line wasn't said:", err)
			end
		end)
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
				target = voiceEmitter(part, opts and tonumber(opts.Range))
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
