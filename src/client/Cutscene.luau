-- ModuleScript → StarterPlayerScripts.Client.Cutscene
-- Short in-engine cutscenes for story beats: letterbox bars, a scripted camera moving through
-- shots, and subtitle lines. The server starts one for everyone in the round with
-- Nights.cutscene(shots) (players are frozen meanwhile); this side just plays it.
--
-- A shot: { from = CFrame, to = CFrame?, time = 3, fov = 60?, toFov = 50?, text = "..."?,
--           sound = "Sounds name"?, volume = 1?, shake = 0.02?, fadeIn = true?, fadeOut = true?,
--           focus = BasePart? (keep looking at it) }
-- A night's opening comes with { skip = id }: a quiet SKIP in the corner. Clicking it asks the
-- server (Nights.skipCutscene), which ends it for everyone once all of them have ("CutsceneSkip").

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent.Audio)
local Net = require(ReplicatedStorage.Shared.Net)

local Cutscene = {}

local player = Players.LocalPlayer
local active = false
local token = 0
local gui: ScreenGui? = nil
local topBar: Frame
local bottomBar: Frame
local fade: Frame
local subtitle: TextLabel
local skipButton: TextButton
local skipId: number? = nil -- (this scene's, when it can be skipped)
local skipped = false -- (the server said: skip it)
local sounds: { Sound } = {} -- what this scene is playing (a skip cuts it off)
local hiddenGuis: { ScreenGui } = {}
local endedEvent = Instance.new("BindableEvent")
-- Fires once a cutscene has handed the camera back (Spectate re-picks who to watch).
Cutscene.ended = endedEvent.Event
local returnedEvent = Instance.new("BindableEvent")
-- Fires the moment a living player's own camera is back (also on an abort), as the fade lifts.
Cutscene.returned = returnedEvent.Event

local function build()
	local g = Instance.new("ScreenGui")
	g.Name = "Cutscene"
	g.DisplayOrder = 50
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.Enabled = false
	local function bar(anchorY: number): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0, anchorY)
		f.Position = UDim2.fromScale(0, anchorY)
		f.Size = UDim2.fromScale(1, 0)
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.Parent = g
		return f
	end
	topBar = bar(0)
	bottomBar = bar(1)
	fade = Instance.new("Frame")
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundColor3 = Color3.new(0, 0, 0)
	fade.BackgroundTransparency = 1
	fade.BorderSizePixel = 0
	fade.ZIndex = 5
	fade.Parent = g
	subtitle = Instance.new("TextLabel")
	subtitle.AnchorPoint = Vector2.new(0.5, 1)
	subtitle.Position = UDim2.new(0.5, 0, 1, -24)
	subtitle.Size = UDim2.new(0.8, 0, 0, 60)
	subtitle.BackgroundTransparency = 1
	subtitle.Font = Enum.Font.SpecialElite
	subtitle.TextSize = 26
	subtitle.TextColor3 = Color3.fromRGB(225, 215, 200)
	subtitle.TextStrokeTransparency = 0.5
	subtitle.TextWrapped = true
	subtitle.Text = ""
	subtitle.TextTransparency = 1
	subtitle.ZIndex = 6
	subtitle.Parent = g
	-- Quiet, in the corner of the bottom bar: off-white Oswald, no box (Modal frees the mouse).
	skipButton = Instance.new("TextButton")
	skipButton.Name = "Skip"
	skipButton.AnchorPoint = Vector2.new(1, 1)
	skipButton.Position = UDim2.new(1, -30, 1, -22)
	skipButton.Size = UDim2.fromOffset(150, 34)
	skipButton.BackgroundTransparency = 1
	skipButton.AutoButtonColor = false
	skipButton.Font = Enum.Font.Oswald
	skipButton.TextSize = 20
	skipButton.TextColor3 = Color3.fromRGB(214, 206, 192)
	skipButton.TextTransparency = 0.45
	skipButton.TextXAlignment = Enum.TextXAlignment.Right
	skipButton.Text = "SKIP  ›"
	skipButton.Modal = true
	skipButton.Visible = false
	skipButton.ZIndex = 7
	skipButton.Parent = g
	skipButton.MouseEnter:Connect(function()
		skipButton.TextTransparency = 0.05
	end)
	skipButton.MouseLeave:Connect(function()
		skipButton.TextTransparency = 0.45
	end)
	skipButton.Activated:Connect(function()
		if skipId and not skipped then
			skipButton.Text = "SKIP  ·  WAITING"
			Net.Request:FireServer("SkipCutscene", skipId)
		end
	end)
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
end

function Cutscene.active(): boolean
	return active
end

local function ease(x: number): number
	return 0.5 - math.cos(math.pi * math.clamp(x, 0, 1)) / 2
end

local function tween(inst: Instance, t: number, props: { [string]: any })
	TweenService:Create(inst, TweenInfo.new(t, Enum.EasingStyle.Sine), props):Play()
end

-- Is a Skip button up right now (the cursor shows for it: Main / Controls)?
function Cutscene.canSkip(): boolean
	return active and skipId ~= nil and not skipped and skipButton ~= nil and skipButton.Visible
end

-- The server ended scene `id` early (everyone clicked Skip).
function Cutscene.skip(id: any)
	if active and skipId ~= nil and skipId == id then
		skipped = true
	end
end

-- How many have clicked Skip so far, of how many.
function Cutscene.skipVotes(n: number, need: number)
	if active and skipId and not skipped then
		skipButton.Text = string.format("SKIP  ·  %d/%d", n, need)
	end
end

-- Plays the shots; returns when done (call from a spawned thread). `opts`: { skip = id }?
function Cutscene.play(shots: { { [string]: any } }, opts: { [string]: any }?)
	if not gui then
		build()
	end
	token += 1
	local myToken = token
	active = true
	skipped = false
	table.clear(sounds)
	skipId = if opts and typeof(opts.skip) == "number" then opts.skip else nil
	skipButton.Text = "SKIP  ›"
	skipButton.TextTransparency = 0.45
	skipButton.Visible = skipId ~= nil
	-- (No "E to search" over the shots: your frozen character is still standing by them.)
	ProximityPromptService.Enabled = false
	local cam = workspace.CurrentCamera
	-- Hide every other screen GUI for the duration.
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
			g.Enabled = false
			table.insert(hiddenGuis, g)
		end
	end
	local g = gui :: ScreenGui
	g.Enabled = true
	tween(topBar, 0.6, { Size = UDim2.fromScale(1, 0.11) })
	tween(bottomBar, 0.6, { Size = UDim2.fromScale(1, 0.11) })
	cam.CameraType = Enum.CameraType.Scriptable

	for _, shot in shots do
		if myToken ~= token or skipped then
			break
		end
		local duration = math.max(0.1, shot.time or 3)
		local from: CFrame = shot.from or cam.CFrame
		local to: CFrame = shot.to or from
		local fov0 = shot.fov or 60
		local fov1 = shot.toFov or fov0
		if shot.black then
			-- (A shot of nothing but sound and words, before the picture fades in.)
			fade.BackgroundTransparency = 0
		elseif shot.fadeIn then
			fade.BackgroundTransparency = 0
			tween(fade, math.min(1.2, duration * 0.4), { BackgroundTransparency = 1 })
		end
		if shot.sound then
			local snd = Audio.play(shot.sound, { Volume = shot.volume or 1, PlaybackSpeed = shot.pitch or 1 })
			if snd then
				table.insert(sounds, snd)
			end
			-- (`soundFor`: cut it off after that long, e.g. a relay that stops ticking when the lights die.)
			if snd and shot.soundFor then
				task.delay(shot.soundFor, function()
					if snd.Parent then
						snd:Stop()
						snd:Destroy()
					end
				end)
			end
		end
		-- Extra sounds at set moments in the shot: { at = seconds, sound = name, volume?, pitch? }.
		for _, cue in shot.cues or {} do
			task.delay(cue.at or 0, function()
				if myToken == token and not skipped then
					local snd = Audio.play(cue.sound, { Volume = cue.volume or 1, PlaybackSpeed = cue.pitch or 1 })
					if snd then
						table.insert(sounds, snd)
					end
				end
			end)
		end
		if shot.text then
			subtitle.Text = shot.text
			subtitle.TextTransparency = 1
			tween(subtitle, 0.5, { TextTransparency = 0 })
		elseif shot.text == nil and shot.keepText ~= true then
			tween(subtitle, 0.4, { TextTransparency = 1 })
		end
		if shot.fadeOut then
			task.delay(math.max(0, duration - 0.9), function()
				if myToken == token and not skipped then
					tween(fade, 0.8, { BackgroundTransparency = 0 })
				end
			end)
		end
		local start = os.clock()
		while true do
			local t = (os.clock() - start) / duration
			if t >= 1 or myToken ~= token or skipped then
				break
			end
			local k = ease(t)
			local cf = from:Lerp(to, k)
			if shot.focus and shot.focus.Parent then
				cf = CFrame.lookAt(cf.Position, (shot.focus :: BasePart).Position)
			end
			local sh = shot.shake or 0
			if sh > 0 then
				local n = os.clock() * 18
				cf *= CFrame.Angles(math.noise(n, 1) * sh, math.noise(n, 2) * sh, math.noise(n, 3) * sh * 0.5)
			end
			cam.CFrame = cf
			cam.FieldOfView = fov0 + (fov1 - fov0) * k
			RunService.RenderStepped:Wait()
		end
	end

	if myToken ~= token then
		return
	end
	skipButton.Visible = false
	if skipped then
		-- Cut to black, the scene's sounds fade out, then the camera comes back as usual.
		for _, snd in sounds do
			if snd.Parent then
				tween(snd, 0.4, { Volume = 0 })
				task.delay(0.45, function()
					snd:Stop()
				end)
			end
		end
		tween(fade, 0.3, { BackgroundTransparency = 0 })
		task.wait(0.4)
	end
	table.clear(sounds)
	tween(subtitle, 0.4, { TextTransparency = 1 })
	tween(topBar, 0.5, { Size = UDim2.fromScale(1, 0) })
	tween(bottomBar, 0.5, { Size = UDim2.fromScale(1, 0) })
	tween(fade, 0.5, { BackgroundTransparency = 1 })
	-- Hiding in a locker: its own scripted eye camera takes over again (UI/Scares).
	if not player:GetAttribute("Hidden") then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		-- Only the living get their own body back; the dead keep watching their friend.
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h and player:GetAttribute("Status") == "Alive" then
			cam.CameraSubject = h
			returnedEvent:Fire()
		end
	end
	task.wait(0.5)
	if myToken == token then
		g.Enabled = false
		active = false
		ProximityPromptService.Enabled = true
		for _, other in hiddenGuis do
			if other.Parent then
				other.Enabled = true
			end
		end
		table.clear(hiddenGuis)
		endedEvent:Fire()
	end
end

-- Abort (e.g. the round ended mid-scene).
function Cutscene.stop()
	token += 1
	if not active then
		return
	end
	active = false
	ProximityPromptService.Enabled = true
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	returnedEvent:Fire()
	skipped = false
	skipId = nil
	if gui then
		skipButton.Visible = false
		gui.Enabled = false
		topBar.Size = UDim2.fromScale(1, 0)
		bottomBar.Size = UDim2.fromScale(1, 0)
		fade.BackgroundTransparency = 1
		subtitle.TextTransparency = 1
	end
	for _, g in hiddenGuis do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hiddenGuis)
end

return Cutscene
