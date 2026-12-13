-- Brightness: a player setting for anyone who finds the nights too dark. Level 0 is the look as
-- designed; each step up (to MAX) lifts the picture a little: a touch more exposure, and the
-- blacks raised a hair so the darkest corners aren't crushed to nothing. Even the top level stays
-- dark and moody: it's for seeing where you're going, not for turning night into day.
--
-- K steps it up (and from the top back to 0), at the campfire or out in a night (the lobby's
-- controls list it); the level shows for a moment at the top centre, in quiet off-white. Saved
-- with the player's data: player attribute "Brightness" (server/Data), changed through Request
-- "Brightness".
--
-- It never fights the night lighting. Atmosphere (and anything else) owns Lighting's exposure,
-- ambient and the area grades; this adds its own ColorCorrection ("PlayerBrightness") on top,
-- and an exposure offset over whatever value someone else last wrote, re-added whenever they
-- write a new one (Atmosphere only writes when its own target moves: a grade blending, a
-- lightning flash).

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.UI.Theme)

local Brightness = {}

local MAX = 4 -- (server/Data clamps to the same)
local KEY = Enum.KeyCode.K
-- Level 0..MAX (index + 1): `exposure` is added to Lighting.ExposureCompensation (stops), `lift`
-- is the ColorCorrection brightness (raises the blacks), `contrast` the ColorCorrection contrast
-- (negative eases the place's own heavy contrast, which crushes the dark to pure black).
type Level = { exposure: number, lift: number, contrast: number }
local LEVELS: { Level } = {
	{ exposure = 0, lift = 0, contrast = 0 },
	{ exposure = 0.15, lift = 0.006, contrast = -0.025 },
	{ exposure = 0.3, lift = 0.012, contrast = -0.05 },
	{ exposure = 0.45, lift = 0.018, contrast = -0.075 },
	{ exposure = 0.6, lift = 0.025, contrast = -0.1 },
}
local READOUT_TIME = 1.8 -- s the level stays up after a change

local player = Players.LocalPlayer
local level = 0
-- Changed here this session: the local choice wins over a saved one that arrives late.
local touched = false
local listeners: { (number) -> () } = {}

function Brightness.level(): number
	return level
end

function Brightness.max(): number
	return MAX
end

-- `fn(level)` whenever the level changes (the lobby's controls line shows it).
function Brightness.onChanged(fn: (number) -> ())
	table.insert(listeners, fn)
end

local function setLevel(n: number): boolean
	n = math.clamp(math.floor(n), 0, MAX)
	if n == level then
		return false
	end
	level = n
	for _, fn in listeners do
		task.spawn(fn, level)
	end
	return true
end

function Brightness.init()
	-- What's applied now, eased towards the level's (a change fades in over a moment).
	local shown: Level = { exposure = 0, lift = 0, contrast = 0 }

	local function makeGrade(): ColorCorrectionEffect
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "PlayerBrightness"
		cc.Enabled = false
		cc.Parent = Lighting
		return cc
	end
	local grade = makeGrade()

	-- The exposure: everyone else's value plus ours. `ours` is what this last wrote, so any other
	-- value seen is someone else's new base.
	local theirs = Lighting.ExposureCompensation
	local ours: number? = nil
	local function syncExposure()
		local live = Lighting.ExposureCompensation
		if ours == nil or math.abs(live - (ours :: number)) > 1e-4 then
			theirs = live
		end
		local want = theirs + shown.exposure
		if math.abs(want - live) > 1e-4 then
			ours = want
			Lighting.ExposureCompensation = want
		else
			ours = live
		end
	end
	Lighting:GetPropertyChangedSignal("ExposureCompensation"):Connect(syncExposure)

	local function ease(from: number, to: number, k: number): number
		local v = from + (to - from) * k
		return if math.abs(to - v) < 1e-4 then to else v
	end
	-- After everything else this frame (Atmosphere grades on RenderStepped), so a write of theirs
	-- never reaches the screen without ours on top.
	local gradeLift, gradeContrast = 0, 0 -- (what the grade was last given)
	RunService:BindToRenderStep("GigglesBrightness", Enum.RenderPriority.Last.Value + 1, function(dt)
		local goal = LEVELS[level + 1]
		local k = 1 - math.exp(-dt * 6)
		shown.exposure = ease(shown.exposure, goal.exposure, k)
		shown.lift = ease(shown.lift, goal.lift, k)
		shown.contrast = ease(shown.contrast, goal.contrast, k)
		if grade.Parent ~= Lighting then
			grade = makeGrade() -- (something cleared Lighting's effects)
			gradeLift, gradeContrast = 0, 0
		end
		local on = shown.lift ~= 0 or shown.contrast ~= 0
		if grade.Enabled ~= on then
			grade.Enabled = on
		end
		if gradeLift ~= shown.lift or gradeContrast ~= shown.contrast then
			gradeLift, gradeContrast = shown.lift, shown.contrast
			grade.Brightness = gradeLift
			grade.Contrast = gradeContrast
		end
		syncExposure()
	end)

	-- The readout: a quiet caption and a row of pips, top centre, for a moment after a change.
	local gui = Theme.screen("Brightness", 4)
	local readout = Theme.new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 100), -- (under the night's timer)
		Size = UDim2.fromOffset(240, 40),
		BackgroundColor3 = Color3.fromRGB(10, 9, 12), -- (a faint backing: it can sit over a fire)
		BackgroundTransparency = 0.45,
		GroupTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	Theme.corner(readout, 6)
	local caption = Theme.new("TextLabel", {
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Font = Theme.Title,
		TextSize = 17,
		TextColor3 = Color3.fromRGB(226, 218, 204),
		Text = "",
		Parent = readout,
	})
	local pips: { Frame } = {}
	local PIP_W, PIP_GAP = 22, 5
	local rowWidth = MAX * PIP_W + (MAX - 1) * PIP_GAP
	for i = 1, MAX do
		pips[i] = Theme.new("Frame", {
			Position = UDim2.new(0.5, -rowWidth / 2 + (i - 1) * (PIP_W + PIP_GAP), 0, 26),
			Size = UDim2.fromOffset(PIP_W, 3),
			BackgroundColor3 = Color3.fromRGB(226, 218, 204),
			BorderSizePixel = 0,
			Parent = readout,
		})
	end
	local shownAt = 0
	local function showReadout()
		caption.Text = if level == 0
			then "Brightness · as intended"
			else string.format("Brightness · %d / %d", level, MAX)
		for i, pip in pips do
			pip.BackgroundTransparency = if i <= level then 0.15 else 0.8
		end
		readout.Visible = true
		Theme.tween(readout, 0.2, { GroupTransparency = 0.1 })
		shownAt = os.clock()
		local mine = shownAt
		task.delay(READOUT_TIME, function()
			if shownAt == mine then
				Theme.tween(readout, 0.6, { GroupTransparency = 1 })
			end
		end)
	end

	ContextActionService:BindAction("GigglesBrightness", function(_, state)
		if state == Enum.UserInputState.Begin then
			touched = true
			setLevel((level + 1) % (MAX + 1))
			Net.Request:FireServer("Brightness", level)
			showReadout()
		end
		return Enum.ContextActionResult.Sink
	end, false, KEY)

	-- The saved level, once the server has read it (and whenever it changes there).
	local function fromSave()
		local v = player:GetAttribute("Brightness")
		if not touched and typeof(v) == "number" then
			setLevel(v)
		end
	end
	player:GetAttributeChangedSignal("Brightness"):Connect(fromSave)
	fromSave()
end

return Brightness
