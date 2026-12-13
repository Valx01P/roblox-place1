-- ModuleScript → Client.Nights.Night4.Radio
-- The car radio (the one place Night 4 has music, and it's diegetic: you turn it on). The server
-- keeps the dial on the car model: N4Station (0 off · 1-4 a station's song · 5 static) and
-- N4RadioT0 (server time the station started), so everyone in the car hears the same bar at the
-- same moment. Played here only while YOU sit in that car, from its dash (a part named "Radio",
-- else the model's PrimaryPart), through a thin, mid-heavy car speaker. R (or d-pad up, or the
-- on-screen hint) turns the dial: Net.Request "Drive", "N4Radio".
-- Near the camp the PA bleeds through it (Radio.bleed, from init's PA handler).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Radio = {}

local MUSIC_VOLUME = 0.42
local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any

local car: Model? = nil
local speaker: BasePart? = nil
local music: Sound? = nil
local hiss: Sound? = nil
local playing: string? = nil
local lastStation = -1
local lastT0 = -1
local bleedUntil = 0
local hint: TextButton? = nil
local lastPress = 0

local function now(): number
	return workspace:GetServerTimeNow()
end

-- The N4 car the local player is sitting in (any seat), if any.
local function seatedCar(): Model?
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	local a: Instance? = seat and seat.Parent
	while a and a ~= workspace do
		if a:IsA("Model") and a:GetAttribute("N4Station") ~= nil then
			return a
		end
		a = a.Parent
	end
	return nil
end

local function dash(m: Model): BasePart?
	local r = m:FindFirstChild("Radio", true)
	if r and r:IsA("BasePart") then
		return r
	end
	if m.PrimaryPart then
		return m.PrimaryPart
	end
	return m:FindFirstChildWhichIsA("BasePart", true)
end

-- A small car speaker: no bass, rolled-off highs, a touch of grit.
local function speakerSound(name: string, looped: boolean): Sound?
	if not speaker then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "N4Radio" .. name
	s.SoundId = Sounds[name] or ""
	s.Looped = looped
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 4
	s.RollOffMaxDistance = 30
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = -16
	eq.MidGain = 2
	eq.HighGain = -8
	eq.Parent = s
	local grit = Instance.new("DistortionSoundEffect")
	grit.Level = 0.14
	grit.Parent = s
	s.Parent = speaker
	return s
end

local function stopAll()
	if music then
		music:Destroy()
	end
	if hiss then
		hiss:Destroy()
	end
	music, hiss, playing = nil, nil, nil
	lastStation, lastT0 = -1, -1
end

local function oneShot(name: string, volume: number, stopAfter: number?)
	if not speaker or not ctx or not ctx.Audio then
		return
	end
	local s = ctx.Audio.playAt(name, speaker, { Volume = volume, RollOffMaxDistance = 24 })
	if s and stopAfter then
		task.delay(stopAfter, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end
end

local function update()
	local m = seatedCar()
	local here = gs:GetAttribute("Mode") == "Night4"
	if not here then
		m = nil
	end
	if m ~= car then
		stopAll()
		car = m
		speaker = if m then dash(m) else nil
	end
	if hint then
		hint.Visible = car ~= nil
	end
	if not car or not speaker or not speaker.Parent then
		return
	end
	music = music or speakerSound("N4Song1", true)
	hiss = hiss or speakerSound("N4Static", true)
	local station = tonumber(car:GetAttribute("N4Station")) or 0
	local t0 = tonumber(car:GetAttribute("N4RadioT0")) or now()
	if station ~= lastStation or t0 ~= lastT0 then
		local first = lastStation == -1
		if not first then
			oneShot("N4RadioClick", 0.5)
			if station ~= 0 then
				oneShot("N4RadioTune", 0.35, 0.8)
			end
		end
		lastStation, lastT0 = station, t0
	end
	local hissVolume = 0
	if station >= 1 and station <= 4 then
		local name = "N4Song" .. station
		local mus = music :: Sound
		if playing ~= name then
			mus:Stop()
			mus.SoundId = Sounds[name] or ""
			playing = name
			mus:Play()
		end
		local len = mus.TimeLength
		if len > 1 then
			local want = (now() - t0) % len
			if math.abs(mus.TimePosition - want) > 1.5 then
				mus.TimePosition = want -- (drifted, or just loaded: back in step with the car)
			end
		end
		mus.Volume = MUSIC_VOLUME
		hissVolume = 0.035
	else
		if music and music.IsPlaying then
			music:Stop()
		end
		playing = nil
		if station == 5 then
			hissVolume = 0.32
		end
	end
	if os.clock() < bleedUntil then
		hissVolume = math.max(hissVolume, 0.22)
		if music then
			music.Volume = MUSIC_VOLUME * 0.35
		end
	end
	local h = hiss :: Sound
	h.Volume = hissVolume
	if hissVolume > 0 and not h.IsPlaying then
		h:Play()
	elseif hissVolume == 0 and h.IsPlaying then
		h:Stop()
	end
end

local function press()
	if not car or os.clock() - lastPress < 0.35 then
		return
	end
	lastPress = os.clock()
	Net.Request:FireServer("Drive", "N4Radio")
end

function Radio.car(): Model?
	return car
end

-- True while you're in a car whose radio is on.
function Radio.on(): boolean
	return car ~= nil and (tonumber(car:GetAttribute("N4Station")) or 0) ~= 0
end

-- The camp PA bleeding through the car radio: thinner, quieter, buried in static.
function Radio.bleed(text: string, voice: { [string]: any })
	local sp = speaker
	if not sp then
		return
	end
	bleedUntil = os.clock() + math.clamp(#text * 0.075 + 2, 3, 9)
	task.spawn(function()
		pcall(function()
			local holder = Instance.new("Folder")
			holder.Name = "N4RadioBleed"
			holder.Parent = sp
			local tts = Instance.new("AudioTextToSpeech")
			tts.Text = text
			tts.VoiceId = voice.Voice or "2"
			tts.Pitch = voice.Pitch or 1
			tts.Speed = voice.Speed or 0.95
			tts.Volume = 0.9
			local eq = Instance.new("AudioEqualizer")
			eq.LowGain = -40
			eq.MidGain = 3
			eq.HighGain = -24
			pcall(function()
				eq.MidRange = NumberRange.new(700, 2600)
			end)
			local dist = Instance.new("AudioDistortion")
			dist.Level = 0.55
			local emitter = Instance.new("AudioEmitter")
			emitter.Parent = sp
			local chain: { Instance } = { tts, eq, dist, emitter }
			for i = 1, #chain - 1 do
				local w = Instance.new("Wire")
				w.SourceInstance = chain[i]
				w.TargetInstance = chain[i + 1]
				w.Parent = holder
			end
			for i = 1, #chain - 1 do
				chain[i].Parent = holder
			end
			task.wait(0.6)
			tts:LoadAsync()
			tts:Play()
			task.delay(math.max(tts.TimeLength, 1) + 1, function()
				holder:Destroy()
				emitter:Destroy()
			end)
		end)
	end)
end

local function makeHint()
	local gui = Instance.new("ScreenGui")
	gui.Name = "N4RadioHint"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(1, 1)
	-- Above the car's speedo (bottom right on desktop; the speedo moves to the top right on touch).
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	b.Position = if touch then UDim2.new(1, -22, 1, -26) else UDim2.new(1, -24, 1, -136)
	b.Size = UDim2.fromOffset(128, 26)
	b.BackgroundColor3 = Color3.fromRGB(14, 12, 10)
	b.BackgroundTransparency = 0.45
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Font = Enum.Font.Fondamento
	b.TextSize = 18
	b.TextColor3 = Color3.fromRGB(236, 196, 120)
	b.Text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then "📻 radio"
		else "R · radio"
	b.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = b
	b.Activated:Connect(press)
	b.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	hint = b
end

function Radio.init(c)
	ctx = c
	task.spawn(makeHint)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.DPadUp then
			press()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local ok, err = pcall(update)
			if not ok then
				warn("[Night4 Radio]", err)
				task.wait(2)
			end
		end
	end)
	local function watchSeat(character: Model)
		local h = character:WaitForChild("Humanoid", 10)
		if h and h:IsA("Humanoid") then
			-- Leaving the seat stops it at once (not on the next poll).
			h.Seated:Connect(function()
				task.defer(function()
					pcall(update)
				end)
			end)
		end
	end
	player.CharacterAdded:Connect(function(character)
		stopAll()
		car, speaker = nil, nil
		task.spawn(watchSeat, character)
	end)
	if player.Character then
		task.spawn(watchSeat, player.Character)
	end
end

return Radio
