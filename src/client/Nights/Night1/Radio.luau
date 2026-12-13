-- ModuleScript → Client.Nights.Night1.Radio
-- The car radio, played here from the dash speaker (the server only keeps the dial:
-- Server.Nights.Night1.Radio). Everyone in or near the car hears the same thing at the same
-- moment: playback is synced to the car's RadioStart (server time).
--   Oldies   88.1 WLCR: late-night oldies through a small, tinny speaker. Once a round, the
--            song slows and sags, and something on the line counts to twenty
--   News     101.5: the eleven o'clock news, and what it says about tonight (text-to-speech,
--            with subtitles for whoever's near the car)
--   Static   between stations: hiss, and voices too far off to make out
-- Diegetic only (the no-music rule is about the score): you turn it on, you can turn it off.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Radio = {}

local SONGS = { "N1Song1", "N1Song2", "N1Song3", "N1Song4", "N1Song5" }
-- (Measured lengths, seconds: the running order is computed from these so every client agrees.)
local LENGTH = { N1Song1 = 121.1, N1Song2 = 168.0, N1Song3 = 113.1, N1Song4 = 97.9, N1Song5 = 173.7 }
local GAP = 2.5 -- dead air between songs
local HEAR = 34 -- subtitles for whoever's this close to the speaker
local MUSIC_VOLUME = 0.5
local ANNOUNCER = { Voice = "2", Pitch = 0.92, Speed = 0.94, Volume = 1.3 }
local CHILD = { Voice = "1", Pitch = 1.32, Speed = 0.64, Deep = 0.8, Grit = 0.08, Echo = 2.4, Volume = 1.1 }
-- The news, seconds after tuning in.
local NEWS = {
	{ 1.5, "...one-oh-one point five. It's eleven-fourteen, and this is the late news." },
	{ 9, "A storm warning for the county tonight. Heavy rain after midnight. Stay off the back roads." },
	{ 18, "And a sad anniversary tonight, out in Willow Creek." },
	{
		24,
		"On June the twelfth, nineteen eighty-seven, twelve children from Willow Creek Elementary vanished from their end-of-year party.",
	},
	{
		36,
		"Their teacher, Miss Eleanor Avery, was never found. Nor was the man subbing for her that week. The district never hired him.",
	},
	{
		48,
		"The school has stood empty ever since. Its groundskeeper, Harold Pike, still lives in those woods. He wouldn't talk to us.",
	},
	{ 60, "Police remind drivers: the Willow Creek road is closed after dark." },
	{ 67, "So if you're out there tonight... stay in your car." },
	{ 76, "Come out and play.", child = true },
}
local WARP_LINE = "Ready or not..."

local player = Players.LocalPlayer
local ctx: any
local car: Model? = nil
local speaker: BasePart? = nil
local music: Sound? = nil
local hiss: Sound? = nil
local chatter: Sound? = nil
local playing: string? = nil -- the song loaded in `music`
local newsSaid = 0 -- lines of the current news broadcast already spoken
local newsFor = -1 -- the RadioStart that broadcast belongs to
local warpSaid = 0 -- the RadioWarpAt we've already played

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function near(): boolean
	local cam = Workspace.CurrentCamera
	return speaker ~= nil and cam ~= nil and (cam.CFrame.Position - speaker.Position).Magnitude < HEAR
end

local function say(text: string, voice: { [string]: any }, label: string)
	if not near() then
		return
	end
	if ctx.Audio and speaker then
		ctx.Audio.speak(text, speaker, voice)
	end
	if ctx.HUD and ctx.HUD.subtitle then
		ctx.HUD.subtitle(label .. text)
	end
end

-- A small, tinny car speaker: no bass, rolled-off highs, a touch of grit.
local function speakerSound(name: string, looped: boolean, maxDistance: number): Sound
	local s = Instance.new("Sound")
	s.Name = "Radio" .. name
	s.SoundId = Sounds[name] or ""
	s.Looped = looped
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 4
	s.RollOffMaxDistance = maxDistance
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = -14
	eq.MidGain = 0
	eq.HighGain = -7
	eq.Parent = s
	local grit = Instance.new("DistortionSoundEffect")
	grit.Level = 0.12
	grit.Parent = s
	s.Parent = speaker
	return s
end

local function order(seed: number): { string }
	local list = table.clone(SONGS)
	local rng = Random.new(seed)
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

-- Which song (and how far into it) 88.1 is playing right now; nil in the gap between songs.
local function nowPlaying(m: Model): (string?, number)
	local list = order(m:GetAttribute("RadioSeed") or 1)
	local cycle = 0
	for _, name in list do
		cycle += LENGTH[name] + GAP
	end
	local t = (now() - (m:GetAttribute("RadioStart") or now())) % cycle
	for _, name in list do
		if t < LENGTH[name] then
			return name, t
		end
		t -= LENGTH[name]
		if t < GAP then
			return nil, 0
		end
		t -= GAP
	end
	return nil, 0
end

local function stopMusic()
	if music then
		music:Stop()
		music.Volume = 0
	end
	playing = nil
end

local function update()
	local m = car
	if not m or not speaker or not speaker.Parent then
		return
	end
	music = music or speakerSound("N1Song1", false, 50)
	hiss = hiss or speakerSound("N1RadioStatic", true, 30)
	chatter = chatter or speakerSound("N1RadioChatter", true, 26)
	local station = m:GetAttribute("RadioStation") or "Off"
	local start = m:GetAttribute("RadioStart") or 0
	local t = now()
	local hissVolume, chatterVolume = 0, 0

	if station == "Oldies" then
		local warpAt = m:GetAttribute("RadioWarpAt") or 0
		local w = t - warpAt
		local warping = warpAt > 0 and w >= 0 and w < 9
		local name, offset = nowPlaying(m)
		if name then
			local mus = music :: Sound
			if playing ~= name then
				mus.SoundId = Sounds[name] or ""
				mus.TimePosition = offset
				mus:Play()
				playing = name
			elseif not warping and math.abs(mus.TimePosition - offset) > 1.5 then
				mus.TimePosition = offset -- (drifted: back in step with everyone else)
			end
			if warping then
				-- The tape sags: slower, lower, the hiss coming up through it...
				local k = math.clamp(w / 2.5, 0, 1)
				local back = math.clamp((w - 7) / 2, 0, 1)
				local sag = k * (1 - back)
				mus.PlaybackSpeed = 1 - 0.5 * sag
				mus.Volume = MUSIC_VOLUME * (1 - 0.75 * sag)
				hissVolume = 0.05 + 0.4 * sag
				if w > 2.6 and warpSaid ~= warpAt then
					warpSaid = warpAt
					say(WARP_LINE, CHILD, "(through the radio, a child's voice) ")
				end
			else
				mus.PlaybackSpeed = 1
				mus.Volume = MUSIC_VOLUME
				hissVolume = 0.03
			end
		else
			stopMusic()
			hissVolume = 0.05
		end
	else
		stopMusic()
	end

	if station == "News" then
		hissVolume = 0.07
		if newsFor ~= start then
			newsFor, newsSaid = start, 0
		end
		local line = NEWS[newsSaid + 1]
		while line and t - start >= line[1] do
			newsSaid += 1
			if t - start < line[1] + 4 then -- (don't read out a backlog after a hitch)
				if line.child then
					hissVolume = 0.4
					say(line[2], CHILD, "(through the static, a child's voice) ")
				else
					say(line[2], ANNOUNCER, "📻 ")
				end
			end
			line = NEWS[newsSaid + 1]
		end
		if not line then
			hissVolume = 0.3 -- (off the air)
		end
	elseif station == "Static" then
		hissVolume, chatterVolume = 0.32, 0.16
	end

	local h, c = hiss :: Sound, chatter :: Sound
	h.Volume = hissVolume
	c.Volume = chatterVolume
	c.PlaybackSpeed = 0.82
	if hissVolume > 0 and not h.IsPlaying then
		h:Play()
	elseif hissVolume == 0 and h.IsPlaying then
		h:Stop()
	end
	if chatterVolume > 0 and not c.IsPlaying then
		c:Play()
	elseif chatterVolume == 0 and c.IsPlaying then
		c:Stop()
	end
end

local function bind(m: Model)
	car = m
	speaker = m:WaitForChild("RadioSpeaker", 10) :: BasePart?
	music, hiss, chatter, playing = nil, nil, nil, nil
end

function Radio.init(c)
	ctx = c
	task.spawn(function()
		while true do
			task.wait(0.25)
			local m = car
			if not m or not m.Parent then
				local map = Workspace:FindFirstChild("Map")
				local found = map and map:FindFirstChild("FamilyCar", true)
				if found and found:IsA("Model") then
					bind(found)
				else
					car = nil
					continue
				end
			end
			local ok, err = pcall(update)
			if not ok then
				warn("[Radio]", err)
				task.wait(2)
			end
		end
	end)
	player.CharacterAdded:Connect(function()
		newsFor = -1
	end)
end

return Radio
