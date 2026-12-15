-- ModuleScript → Client.WakeTimers
-- A countdown over whoever is knocked out cold (2026-12-14, the owner: "when an npc is knocked
-- out, there should be a timer like number count down of when they'll wake back up"). Anyone the
-- server has out for a few seconds or more (server/Bystanders: a resident, a clerk, a security
-- guard; the tag WakeTimer and the attributes WakeAt, on the server's clock, and WakeFor) has the
-- seconds left over them, a whole number that ticks down, with a thin line under it that runs out
-- with the time. The last WARN seconds it turns from white to amber to red: they're about to get
-- up. It goes the moment they stir (or die). Like the health bars it hangs over the head where
-- the body lies, it is hidden by a wall its owner is behind, everyone sees it, and it is a number,
-- not a line of words.
-- KO_TIMERS = false: no countdown (the server's marks stay: nothing reads them).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local WakeTimers = {}

local KO_TIMERS = true

local TAG = "WakeTimer"
local RANGE = 120 -- studs it can be read from
local WARN = 3 -- the last seconds: amber, then red
local CALM = Color3.fromRGB(240, 240, 244)
local SOON = Color3.fromRGB(240, 186, 70)
local NOW = Color3.fromRGB(226, 70, 58)

type Timer = { gui: BillboardGui, label: TextLabel, fill: Frame, shown: number }

local player = Players.LocalPlayer
local timers: { [Instance]: Timer } = {}
local inited = false

local function drop(model: Instance)
	local t = timers[model]
	if t then
		timers[model] = nil
		t.gui:Destroy()
	end
end

local function build(model: Model): Timer?
	local head = model:FindFirstChild("Head")
	local part = if head and head:IsA("BasePart") then head else model.PrimaryPart
	if not part then
		return nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "WakeTimer"
	gui.Adornee = part
	gui.Size = UDim2.fromOffset(54, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, part.Size.Y / 2 + 1.5, 0) -- (over them as they lie)
	gui.AlwaysOnTop = false -- (behind a wall, no number: it gives nobody away)
	gui.LightInfluence = 0
	gui.MaxDistance = RANGE
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.Name = "Seconds"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, -7)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 24
	label.TextColor3 = CALM
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextStrokeTransparency = 0.25
	label.Text = ""
	label.Parent = gui
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.fromScale(0.5, 1)
	back.Size = UDim2.fromOffset(40, 4)
	back.BackgroundColor3 = Color3.fromRGB(12, 10, 12)
	back.BackgroundTransparency = 0.3
	back.BorderSizePixel = 0
	back.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(0, 0, 0)
	stroke.Transparency = 0.2
	stroke.Thickness = 1
	stroke.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = CALM
	fill.BorderSizePixel = 0
	fill.Parent = back
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, label = label, fill = fill, shown = -1 }
end

-- The seconds left as the server has them (its clock, so everyone reads the same number).
local function left(model: Instance): (number?, number)
	local at, span = model:GetAttribute("WakeAt"), model:GetAttribute("WakeFor")
	if typeof(at) ~= "number" then
		return nil, 1
	end
	return at - workspace:GetServerTimeNow(), if typeof(span) == "number" and span > 0 then span else 1
end

local function refresh(model: Instance)
	local secs, span = left(model)
	if not secs or secs <= 0 or not model:IsDescendantOf(workspace) or not model:IsA("Model") then
		drop(model)
		return
	end
	local t = timers[model]
	if not t then
		t = build(model)
		if not t then
			return
		end
		timers[model] = t
	end
	local n = math.ceil(secs)
	if n ~= t.shown then
		t.shown = n
		t.label.Text = tostring(n)
	end
	local color = if secs >= WARN then CALM elseif secs >= WARN / 2 then SOON else NOW
	t.label.TextColor3 = color
	t.fill.BackgroundColor3 = color
	t.fill.Size = UDim2.fromScale(math.clamp(secs / span, 0, 1), 1)
end

function WakeTimers.init()
	if inited or not KO_TIMERS then
		return
	end
	inited = true
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(drop)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.05 then
			return
		end
		acc = 0
		for _, model in CollectionService:GetTagged(TAG) do
			refresh(model)
		end
		for model in timers do
			if not CollectionService:HasTag(model, TAG) then
				drop(model)
			end
		end
	end)
end

return WakeTimers
