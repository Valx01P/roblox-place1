-- ModuleScript → Client.Nights.Career.Heat
-- The police after you, on screen (server Career/Cops; docs/CAREER.md, part K): two quiet lines
-- under the clock, off-white Oswald over a thin red rule, only on a heist.
--   • A call's car on its way (GameState CareerPoliceETA: the server time the soonest one pulls
--     up): "Police on the way · 0:42", each second; then "Police are here." a moment as one does
--     (CareerPoliceHere).
--   • A cop sees you (player CareerSpottedAt, a fresh sighting): "Spotted by the police." and a
--     soft crackle of their radio; then "Wanted · 0:30" down to CareerWantedUntil (back to 0:30
--     whenever one sees you again), and "Lost them." when it runs out (the attribute left in the
--     past; cleared, it just goes).
-- While you're wanted the police chase cue plays (Sounds CareerCopChase), quiet, fading in and out:
-- the one chase with music (the user's call; the teacher's chases still have none).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local Heat = {}

local MUSIC_VOL = 0.25
local FADE_IN = 1.5
local FADE_OUT = 3
local SPOTTED_FOR = 2.5 -- seconds "Spotted by the police." holds before the countdown
local LOST_FOR = 3
local HERE_FOR = 4
local TICK = 0.2
local C = Theme.Colors

type Row = { frame: Frame, text: TextLabel, rule: Frame, shown: boolean }

local player = Players.LocalPlayer
local gs = Net.gameState()
local Audio: any = nil
local callRow: Row
local wantedRow: Row
local spottedUntil, lostUntil, hereUntil = 0, 0, 0
local wasWanted = false
local music: Sound? = nil
local musicTween: Tween? = nil
local musicOn = false

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function inHeist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

-- 0:42 (1:05 past a minute).
local function clock(secs: number): string
	local s = math.max(0, math.ceil(secs))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function makeRow(parent: Instance, order: number): Row
	local f = Theme.new("Frame", {
		Name = "Row" .. order,
		LayoutOrder = order,
		Size = UDim2.fromOffset(320, 24),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = parent,
	})
	local text = Theme.new("TextLabel", {
		Size = UDim2.new(1, 0, 1, -3),
		BackgroundTransparency = 1,
		Font = Theme.Title,
		TextSize = 17,
		TextColor3 = C.Text,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Text = "",
		Parent = f,
	})
	local rule = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(28, 1),
		BackgroundColor3 = C.Accent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = f,
	})
	return { frame = f, text = text, rule = rule, shown = false }
end

local function show(row: Row, text: string)
	row.text.Text = text
	if row.shown then
		return
	end
	row.shown = true
	row.frame.Visible = true
	Theme.tween(row.text, 0.35, { TextTransparency = 0.1, TextStrokeTransparency = 0.7 })
	Theme.tween(row.rule, 0.35, { BackgroundTransparency = 0.25 })
end

local function hide(row: Row)
	if not row.shown then
		return
	end
	row.shown = false
	Theme.tween(row.text, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
	Theme.tween(row.rule, 0.5, { BackgroundTransparency = 1 }).Completed:Once(function()
		if not row.shown then
			row.frame.Visible = false
		end
	end)
end

-- The chase cue: in over FADE_IN to MUSIC_VOL, out over FADE_OUT (and gone).
local function setMusic(on: boolean)
	if on == musicOn then
		return
	end
	musicOn = on
	if musicTween then
		musicTween:Cancel()
		musicTween = nil
	end
	if on then
		if not (music and music.Parent) then
			music = if Audio then Audio.loop("CareerCopChase", { Volume = 0 }) else nil
		end
		local s = music
		if s then
			local tw = TweenService:Create(s, TweenInfo.new(FADE_IN, Enum.EasingStyle.Sine), { Volume = MUSIC_VOL })
			musicTween = tw
			tw:Play()
		end
		return
	end
	local s = music
	if not s then
		return
	end
	local tw = TweenService:Create(s, TweenInfo.new(FADE_OUT, Enum.EasingStyle.Sine), { Volume = 0 })
	musicTween = tw
	tw.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and not musicOn and music == s then
			music = nil
			s:Destroy()
		end
	end)
	tw:Play()
end

-- Spotted: a short, quiet crackle of their radio.
local function crackle()
	if not Audio then
		return
	end
	local start = math.random() * 4
	local s = Audio.play("CareerDispatch", {
		Volume = 0.3,
		PlaybackSpeed = 1.04,
		PlaybackRegionsEnabled = true,
		PlaybackRegion = NumberRange.new(start, start + 0.8),
	})
	if s then
		task.delay(2, function()
			s:Destroy() -- (a playback region's end may never fire Ended)
		end)
	end
end

local function update()
	local now = serverNow()
	local heist = inHeist()
	-- The call. (Only while you're up, 2026-12-13: dead or down, "Police on the way" over your
	-- body read as if they were still coming for you.)
	local up = heist and player:GetAttribute("Status") == "Alive"
	local eta = gs:GetAttribute("CareerPoliceETA")
	if up and now < hereUntil then
		show(callRow, "Police are here.")
	elseif up and typeof(eta) == "number" then
		show(callRow, "Police on the way · " .. clock(eta - now))
	else
		hide(callRow)
	end
	-- You.
	local untilT = player:GetAttribute("CareerWantedUntil")
	local wanted = up and typeof(untilT) == "number" and untilT > now
	if wanted then
		wasWanted = true
		lostUntil = 0
		show(wantedRow, if now < spottedUntil then "Spotted by the police." else "Wanted · " .. clock(untilT - now))
	else
		if up and wasWanted and typeof(untilT) == "number" then
			lostUntil = now + LOST_FOR -- (ran out: they've lost you)
		end
		wasWanted = false
		if up and now < lostUntil then
			show(wantedRow, "Lost them.")
		else
			hide(wantedRow)
		end
	end
	setMusic(wanted)
end

function Heat.init(ctx: any)
	Audio = ctx and ctx.Audio
	local gui = Theme.screen("CareerHeat", 6)
	local holder = Theme.new("Frame", {
		Name = "Heat",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 68), -- (under the clock and its line)
		Size = UDim2.fromOffset(320, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	callRow = makeRow(holder, 1)
	wantedRow = makeRow(holder, 2)
	player:GetAttributeChangedSignal("CareerSpottedAt"):Connect(function()
		local at = player:GetAttribute("CareerSpottedAt")
		if typeof(at) == "number" and serverNow() - at < 3 and inHeist() then
			spottedUntil = at + SPOTTED_FOR
			crackle()
			update()
		end
	end)
	gs:GetAttributeChangedSignal("CareerPoliceHere"):Connect(function()
		local at = gs:GetAttribute("CareerPoliceHere")
		if typeof(at) == "number" and serverNow() - at < 5 then
			hereUntil = at + HERE_FOR
			update()
		end
	end)
	for _, attr in { "CareerWantedUntil", "Status" } do
		player:GetAttributeChangedSignal(attr):Connect(update)
	end
	for _, attr in { "CareerPoliceETA", "Mode", "CareerPhase" } do
		gs:GetAttributeChangedSignal(attr):Connect(update)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= TICK then
			acc = 0
			update()
		end
	end)
	update()
end

return Heat
