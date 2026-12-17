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
-- Its switch is the chip in the screen's bottom right corner (MUSIC_SWITCH, below).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local Heat = {}

-- (2026-12-16, the owner: "cut the party music and police music by 50%". It was 0.25.)
local MUSIC_VOL = 0.125
local FADE_IN = 1.5
local FADE_OUT = 3
local SPOTTED_FOR = 2.5 -- seconds "Spotted by the police." holds before the countdown
local LOST_FOR = 3
local HERE_FOR = 4
local TICK = 0.2
local C = Theme.Colors
-- The police music's switch (2026-12-15, the owner: "also have an option to turn off the police
-- music, like that you can click on it, maybe on the top left or something, idk, or bottom right,
-- yeah, bottom right would be good"). true: while you're in the career mode a chip stands in the
-- screen's bottom right corner, in the hotbar chips' look: MUSIC_KEY's cap, "MUSIC", ON or OFF.
-- A click on it (Tab frees the mouse) or the key turns the chase cue off, and back on. Off, the
-- cue fades out if it's playing and never starts; the radio's crackle and the two lines under
-- the clock are as ever. The choice is each player's own and is saved with their data: player
-- attribute "PoliceMusicOff" (server/Data), changed through Request "PoliceMusic".
-- `false`: no chip and no key, and the cue plays for everyone as before (a saved "off" isn't read).
local MUSIC_SWITCH = true
-- (2026-12-16, the owner: "maybe you can add a mini map or map as well by pressing m". M is the
-- big map's while Config.BigMap is on (client Career/Map), and this is the key beside it; the
-- chip's cap says which. With the big map off the key is M, as it was.)
local MUSIC_KEY = if Config.BigMap then Enum.KeyCode.N else Enum.KeyCode.M
local CHIP_W, CHIP_H = 56, 64 -- (the hotbar's squares are 64 high: its chip stands level with them)
local GOLD = Color3.fromRGB(255, 196, 90) -- (the hotbar's key caps)
local OFF_TEXT = Color3.fromRGB(226, 84, 70)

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
local musicOff = false -- (MUSIC_SWITCH: their choice)
local musicTouched = false -- changed here this session: it wins over a saved one that arrives late
local musicChip: TextButton? = nil
local musicState: TextLabel? = nil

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

-- The gauges that take the bottom right corner while you ride, drive or fly, each a panel 24 px
-- off the corner: how far up from the screen's foot a chip must sit to stand clear of whichever
-- is showing (0: none is). This module's chip and client Career/Session's MENU chip both ask.
local CORNER = {
	{ "CareerScooterHUD", "Speedo" },
	{ "CareerPackHUD", "Pack" },
	{ "FreeCarHUD", "Speedo" },
	{ "ChopperHUD", "Panel" },
}
function Heat.cornerRaise(): number
	local raise = 0
	local pg = player:FindFirstChildOfClass("PlayerGui")
	for _, path in CORNER do
		local g = pg and pg:FindFirstChild(path[1])
		local panel = g and g:FindFirstChild(path[2])
		if panel and panel:IsA("GuiObject") and panel.Visible then
			raise = math.max(raise, math.ceil(panel.AbsoluteSize.Y) + 32)
		end
	end
	return raise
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
	setMusic(wanted and not musicOff)
	-- The switch's chip: in the career mode, clear of the gauges that take the same corner while
	-- you ride, drive or fly (the scooter's, a pack's, a car's, the helicopter's: 24 px off the
	-- corner, each its own height. The car's and the helicopter's covered it until 2026-12-16).
	local chip = musicChip
	if chip then
		chip.Visible = gs:GetAttribute("Mode") == "Career"
		if chip.Visible and not Theme.isTouch() then
			local raise = Heat.cornerRaise()
			chip.Position = if raise > 0 then UDim2.new(1, -24, 1, -raise) else UDim2.new(1, -18, 1, -14)
		end
	end
end

-- The switch (MUSIC_SWITCH): `off` their choice now. `mine`: made here (a click, the key), so the
-- server is told and it's saved; otherwise it's the saved one arriving.
local function setMusicOff(off: boolean, mine: boolean)
	if mine then
		musicTouched = true
	end
	if off ~= musicOff then
		musicOff = off
		if mine then
			Net.Request:FireServer("PoliceMusic", not off)
		end
	end
	local state = musicState
	if state then
		state.Text = if musicOff then "OFF" else "ON"
		state.TextColor3 = if musicOff then OFF_TEXT else C.Text
	end
	update()
end

local function buildMusicChip(gui: ScreenGui)
	local touch = Theme.isTouch()
	local chip = Theme.new("TextButton", {
		Name = "PoliceMusic",
		-- (A touch screen's own buttons take the bottom right: there it's under the money.)
		AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(1, 1),
		Position = if touch then UDim2.new(1, -16, 0, 136) else UDim2.new(1, -18, 1, -14),
		Size = UDim2.fromOffset(CHIP_W, CHIP_H),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		Parent = gui,
	})
	Theme.corner(chip, 9)
	Theme.stroke(chip, C.Stroke, 2)
	local cap = Theme.label({
		Name = "Key",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 7),
		Size = UDim2.fromOffset(26, 22),
		BackgroundColor3 = C.PanelLight,
		BackgroundTransparency = 0,
		Font = Theme.Bold,
		TextSize = 15,
		TextColor3 = GOLD,
		TextWrapped = false,
		Text = MUSIC_KEY.Name,
		Parent = chip,
	})
	Theme.corner(cap, 5)
	Theme.stroke(cap, C.Muted, 1)
	-- (the key's own letter on this keyboard's layout, if the engine knows it)
	local ok, letter = pcall(function()
		return UserInputService:GetStringForKeyCode(MUSIC_KEY)
	end)
	if ok and typeof(letter) == "string" and letter ~= "" then
		cap.Text = string.upper(letter)
	end
	cap.Visible = not touch -- (no keyboard: a tap on the chip is the switch)
	Theme.label({
		Name = "Word",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 32),
		Size = UDim2.new(1, 0, 0, 12),
		Font = Theme.Bold,
		TextSize = 10,
		TextColor3 = C.Muted,
		TextWrapped = false,
		Text = "MUSIC",
		Parent = chip,
	})
	musicState = Theme.label({
		Name = "State",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.new(1, 0, 0, 16),
		Font = Theme.Bold,
		TextSize = 14,
		TextColor3 = C.Text,
		TextWrapped = false,
		Text = "ON",
		Parent = chip,
	})
	musicChip = chip
	chip.Activated:Connect(function()
		setMusicOff(not musicOff, true)
	end)
	ContextActionService:BindAction("CareerPoliceMusic", function(_, state)
		if state ~= Enum.UserInputState.Begin or gs:GetAttribute("Mode") ~= "Career" then
			return Enum.ContextActionResult.Pass
		end
		setMusicOff(not musicOff, true)
		return Enum.ContextActionResult.Sink
	end, false, MUSIC_KEY)
	-- The saved choice, once the server has read it (and whenever it changes there).
	local function fromSave()
		local v = player:GetAttribute("PoliceMusicOff")
		if typeof(v) == "boolean" and not musicTouched then
			setMusicOff(v, false)
		end
	end
	player:GetAttributeChangedSignal("PoliceMusicOff"):Connect(fromSave)
	fromSave()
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
	if MUSIC_SWITCH then
		buildMusicChip(gui)
	end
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
