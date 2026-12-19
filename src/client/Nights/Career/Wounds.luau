-- ModuleScript → Client.Nights.Career.Wounds
-- Wounds on your screen (server: Nights/Career/Wounds; docs/CAREER.md phase 2b, "K: wounds"):
--   Plates (CareerArmor): small pale shields just above the lives hearts, one a plate left; a
--   plate taking a round ("CareerWounds" "plate") is a short grey flash at the screen's edge and a
--   dull thunk.
--   Wounded (CareerWounded): a slow dark-red pulse at the edges.
--   Downed (CareerDowned): the screen dims and greys, a slow crawl (crouched, WalkSpeed CRAWL, no
--   jumping), and one quiet line, "Bleeding out", over a thin bar running down to CareerBleedAt.
--   Your own "Patch up" prompt is hidden here (it's for your teammates).
--   Down with a medkit on you (server Wounds' DOWN_SELF_MEDKIT, 2026-12-18): a button over the
--   line, USE MEDKIT, and the H key (SELF_KEY): either asks the server ({ career = "SelfMedkit" }),
--   and the line reads "Patching up" while it works. The down state locks the hotbar, so this
--   doesn't go through it; a phone taps the button.
--   Patching yourself up (CareerPatching): "Patching up" over a thin bar. No big red text.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)

local WoundsFx = {}

local player = Players.LocalPlayer
local Audio: any = nil
local Controls: any = nil

local CRAWL = 3
local SELF_KEY = Enum.KeyCode.H -- (your own medkit while down; its row is in UI/KeyList)
local KIT_ATTR = "CareerCount_Medkit" -- (Shared.Nights.Career's countAttr("Medkit"))
local BLEED = 40 -- (server Wounds' BLEED: the bar's full length)
local OFF_WHITE = Color3.fromRGB(232, 224, 210)
local PLATE = Color3.fromRGB(196, 200, 204)
local BLOOD = Color3.fromRGB(96, 10, 12)

local gui: ScreenGui? = nil
local pips: Frame? = nil
local edges: { Frame } = {}
local flashEdges: { Frame } = {}
local shade: Frame? = nil
local line: TextLabel? = nil
local barTrack: Frame? = nil
local bar: Frame? = nil
local grade: ColorCorrectionEffect? = nil
local kitButton: TextButton? = nil
local wasDown = false

-- Down with a medkit on them, and not already at it: their own medkit is theirs to ask for.
local function canSelfKit(): boolean
	local n = player:GetAttribute(KIT_ATTR)
	local done = player:GetAttribute("CareerPatching")
	return player:GetAttribute("Status") == "Alive"
		and player:GetAttribute("CareerDowned") == true
		and typeof(n) == "number"
		and n > 0
		and not (typeof(done) == "number" and done > workspace:GetServerTimeNow())
end

local function selfKit()
	if canSelfKit() then
		Net.Request:FireServer("Drive", { career = "SelfMedkit" })
	end
end

local function edgeSet(parent: Instance, color: Color3, list: { Frame })
	-- Four gradient strips round the screen, dark at the edge and fading in.
	local specs = {
		{ UDim2.fromScale(1, 0.22), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.22), UDim2.fromScale(0, 0.78), -90 },
		{ UDim2.fromScale(0.16, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.16, 1), UDim2.fromScale(0.84, 0), 180 },
	}
	for _, s in specs do
		local f = Instance.new("Frame")
		f.Size = s[1]
		f.Position = s[2]
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		local g = Instance.new("UIGradient")
		g.Rotation = s[3]
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = f
		f.Parent = parent
		table.insert(list, f)
	end
end

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "CareerWounds"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 35
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Parent = g
	shade = dim
	table.clear(edges)
	table.clear(flashEdges)
	edgeSet(g, BLOOD, edges)
	edgeSet(g, PLATE, flashEdges)
	-- (The plates: above the hearts, client/UI/HUD's lives line at the bottom left.)
	local row = Instance.new("Frame")
	row.Name = "Plates"
	row.AnchorPoint = Vector2.new(0, 1)
	row.Position = UDim2.new(0, 24, 1, -88)
	row.Size = UDim2.fromOffset(160, 12)
	row.BackgroundTransparency = 1
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 4)
	layout.Parent = row
	row.Parent = g
	pips = row
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 1)
	l.Position = UDim2.new(0.5, 0, 1, -132)
	l.Size = UDim2.fromOffset(400, 28)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Oswald
	l.TextSize = 22
	l.TextColor3 = OFF_WHITE
	l.TextTransparency = 1
	l.Text = ""
	l.Parent = g
	line = l
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0.5, 1)
	track.Position = UDim2.new(0.5, 0, 1, -122)
	track.Size = UDim2.fromOffset(180, 2)
	track.BackgroundColor3 = OFF_WHITE
	track.BackgroundTransparency = 1
	track.BorderSizePixel = 0
	track.Parent = g
	barTrack = track
	local b = Instance.new("Frame")
	b.Size = UDim2.fromScale(1, 1)
	b.BackgroundColor3 = OFF_WHITE
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Parent = track
	bar = b
	-- (Server Wounds' DOWN_SELF_MEDKIT: big enough for a thumb, over the line.)
	local kb = Instance.new("TextButton")
	kb.Name = "UseMedkit"
	kb.AnchorPoint = Vector2.new(0.5, 1)
	kb.Position = UDim2.new(0.5, 0, 1, -168)
	kb.Size = UDim2.fromOffset(230, 46)
	kb.BackgroundColor3 = Color3.fromRGB(122, 34, 32)
	kb.BackgroundTransparency = 0.1
	kb.BorderSizePixel = 0
	kb.Font = Enum.Font.Oswald
	kb.TextSize = 22
	kb.TextColor3 = OFF_WHITE
	kb.Text = "USE MEDKIT"
	kb.Visible = false
	local kc = Instance.new("UICorner")
	kc.CornerRadius = UDim.new(0, 6)
	kc.Parent = kb
	kb.Activated:Connect(selfKit)
	kb.Parent = g
	kitButton = kb
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	return g
end

local function setPips(n: number)
	local row = pips
	if not row then
		return
	end
	local have = 0
	for _, c in row:GetChildren() do
		if c:IsA("Frame") then
			have += 1
			c.Visible = have <= n
		end
	end
	for _ = have + 1, n do
		local p = Instance.new("Frame")
		p.Size = UDim2.fromOffset(9, 12)
		p.BackgroundColor3 = PLATE
		p.BackgroundTransparency = 0.2
		p.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 3)
		corner.Parent = p
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(30, 30, 32)
		stroke.Transparency = 0.4
		stroke.Thickness = 1
		stroke.Parent = p
		p.Parent = row
	end
end

local function plateHit()
	ensureGui()
	for _, f in flashEdges do
		f.BackgroundTransparency = 0.45
		TweenService:Create(f, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	end
	if Audio then
		Audio.play("CareerThud", { Volume = 0.6, PlaybackSpeed = 0.5 })
	end
end

local function setGrade(on: boolean)
	if on and not (grade and grade.Parent) then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name = "CareerDowned"
		g.Saturation = 0
		g.Brightness = 0
		g.Parent = Lighting
		grade = g
		TweenService:Create(g, TweenInfo.new(1.2), { Saturation = -0.85, Brightness = -0.08, Contrast = 0.08 }):Play()
	elseif not on and grade then
		grade:Destroy()
		grade = nil
	end
end

local function step()
	ensureGui()
	local alive = player:GetAttribute("Status") == "Alive"
	local plates = player:GetAttribute("CareerArmor")
	setPips(if alive and typeof(plates) == "number" then math.max(0, math.floor(plates)) else 0)
	local isDown = alive and player:GetAttribute("CareerDowned") == true
	local wounded = alive and player:GetAttribute("CareerWounded") == true
	-- The wounded pulse (not while down: the dim takes over).
	local pulse = if wounded and not isDown then 0.78 + 0.12 * math.sin(os.clock() * 2.4) else 1
	for _, f in edges do
		f.BackgroundTransparency = pulse
	end
	local now = workspace:GetServerTimeNow()
	local dim = shade :: Frame
	local l, track, b = line :: TextLabel, barTrack :: Frame, bar :: Frame
	local kb = kitButton
	if kb then
		local show = isDown and canSelfKit()
		if kb.Visible ~= show then
			kb.Visible = show
		end
		if show then
			local text = if UserInputService.KeyboardEnabled then "USE MEDKIT   " .. SELF_KEY.Name else "USE MEDKIT"
			if kb.Text ~= text then
				kb.Text = text
			end
		end
	end
	if isDown then
		local at = player:GetAttribute("CareerBleedAt")
		local left = if typeof(at) == "number" then math.clamp((at - now) / BLEED, 0, 1) else 1
		local done = player:GetAttribute("CareerPatching")
		dim.BackgroundTransparency = 0.55
		l.Text = if typeof(done) == "number" and done > now then "Patching up" else "Bleeding out"
		l.TextTransparency = 0.1
		track.BackgroundTransparency = 0.75
		b.BackgroundTransparency = 0.15
		b.Size = UDim2.fromScale(left, 1)
	else
		dim.BackgroundTransparency = 1
		local done = player:GetAttribute("CareerPatching")
		if alive and typeof(done) == "number" and done > now then
			l.Text = "Patching up"
			l.TextTransparency = 0.15
			track.BackgroundTransparency = 0.75
			b.BackgroundTransparency = 0.15
			b.Size = UDim2.fromScale(1 - math.clamp((done - now) / 3, 0, 1), 1)
		else
			l.TextTransparency = 1
			track.BackgroundTransparency = 1
			b.BackgroundTransparency = 1
		end
	end
	setGrade(isDown)
	if isDown ~= wasDown then
		wasDown = isDown
		if Controls and Controls.setCrouch then
			pcall(Controls.setCrouch, isDown)
		end
	end
	-- Your own "Patch up" prompt is your teammates'.
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local pr = root and root:FindFirstChild("CareerPatchUp")
	if pr and pr:IsA("ProximityPrompt") and pr.Enabled then
		pr.Enabled = false
	end
end

function WoundsFx.init(ctx)
	Audio = ctx.Audio
	Controls = ctx.Controls
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any)
		if kind ~= "CareerWounds" then
			return
		end
		if what == "plate" then
			plateHit()
		end
	end)
	-- (Server Wounds' DOWN_SELF_MEDKIT: the key, and a test's hand on the key and the button,
	-- the server's debug `career selfkit key | click`.)
	UserInputService.InputBegan:Connect(function(input: InputObject, typing: boolean)
		if not typing and input.KeyCode == SELF_KEY then
			selfKit()
		end
	end)
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any)
		if kind == "HotbarKey" and (a == "selfkit-key" or a == "selfkit-click") then
			selfKit()
		end
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("[Career Wounds]", err)
		end
	end)
	-- Down: a crawl. (After client/Controls sets its speeds each frame, before the step moves you.)
	RunService.PreSimulation:Connect(function()
		if player:GetAttribute("CareerDowned") ~= true or player:GetAttribute("Status") ~= "Alive" then
			return
		end
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if h then
			h.WalkSpeed = math.min(h.WalkSpeed, CRAWL)
			h.JumpHeight = 0
		end
	end)
end

return WoundsFx
