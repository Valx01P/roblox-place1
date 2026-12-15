-- ModuleScript → Client.WakeTimers
-- A countdown over whoever is knocked out cold (2026-12-14, the owner: "when an npc is knocked
-- out, there should be a timer like number count down of when they'll wake back up"). Anyone the
-- server has out for a few seconds or more (server/Bystanders: a resident, a clerk, a security
-- guard; the tag WakeTimer and the attributes WakeAt, on the server's clock, and WakeFor) has the
-- seconds left over them, a whole number that ticks down, with a thin line under it that runs out
-- with the time. The last WARN seconds it turns from white to amber to red: they're about to get
-- up. It goes the moment they stir (or die). It is hidden by a wall its owner is behind, everyone
-- sees it, and it is a number, not a line of words.
-- KO_TIMERS = false: no countdown (the server's marks stay: nothing reads them).
-- Where it hangs (2026-12-15, the owner: "the timer for when they're knocked out should float above
-- their body, not their head on the ground"): over the middle of the body, OVER_BODY studs up in
-- the world however they lie, so it stands above the whole of them and not at one end, down by
-- the floor. Under something (a counter's edge, a table, a low ceiling: looked for every ROOM_GAP
-- seconds) it comes down to hang just beneath it, never inside it. OVER_BODY_ON = false: over the
-- head, as it was.
-- The same countdown over whoever is zip-tied (the same day: "when we ziptie them there should also
-- be a timer, zip ties should only last a minute and a half"): server Career/ZipTies' tag TieTimer
-- and attributes TieAt and TieFor. Minutes and seconds while there's a minute or more (1:30), the
-- last TIE_WARN seconds amber then red. Tied and out cold at once, it's the tie's that shows: that
-- is how long they're yours. TIE_TIMERS = false: none over the tied.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local WakeTimers = {}

local KO_TIMERS = true
local TIE_TIMERS = true
local OVER_BODY_ON = true

local TAG = "WakeTimer"
local TIE_TAG = "TieTimer"
local RANGE = 120 -- studs it can be read from
local WARN = 3 -- the last seconds: amber, then red
local TIE_WARN = 10 -- (a tie's: a longer warning for a longer wait)
local OVER_BODY = 3 -- studs over the middle of the body
local ROOM = { Gap = 0.5, Clear = 0.8, Least = 0.9 } -- (how often it looks up; kept under what's there; never lower than)
local CALM = Color3.fromRGB(240, 240, 244)
local SOON = Color3.fromRGB(240, 186, 70)
local NOW = Color3.fromRGB(226, 70, 58)

type Timer = { gui: BillboardGui, label: TextLabel, fill: Frame, shown: number, part: BasePart, lookedAt: number }

local overParams = RaycastParams.new()
overParams.FilterType = Enum.RaycastFilterType.Exclude
overParams.RespectCanCollide = true -- (solid things only: not a room's unseen box)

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

-- The middle of the body: the chest, else the root.
local function middle(model: Model): BasePart?
	for _, name in { "UpperTorso", "Torso", "HumanoidRootPart" } do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			return p
		end
	end
	return model.PrimaryPart
end

local function build(model: Model): Timer?
	local head = model:FindFirstChild("Head")
	local part = if OVER_BODY_ON then middle(model) elseif head and head:IsA("BasePart") then head else model.PrimaryPart
	if not part then
		return nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "WakeTimer"
	gui.Adornee = part
	gui.Size = UDim2.fromOffset(64, 34)
	-- (Over them as they lie or sit: straight up in the world, whichever way the part's turned.)
	gui.StudsOffsetWorldSpace = Vector3.new(0, if OVER_BODY_ON then OVER_BODY else part.Size.Y / 2 + 1.5, 0)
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
	return { gui = gui, label = label, fill = fill, shown = -1, part = part, lookedAt = 0 }
end

-- How far over the body it hangs: OVER_BODY, or less under something solid.
local function room(model: Instance, t: Timer)
	local now = os.clock()
	if not OVER_BODY_ON or now - t.lookedAt < ROOM.Gap or not t.part.Parent then
		return
	end
	t.lookedAt = now
	overParams.FilterDescendantsInstances = { model, player.Character :: Instance }
	local hit = workspace:Raycast(t.part.Position, Vector3.new(0, OVER_BODY + ROOM.Clear, 0), overParams)
	local up = if hit then math.clamp(hit.Distance - ROOM.Clear, ROOM.Least, OVER_BODY) else OVER_BODY
	if math.abs(t.gui.StudsOffsetWorldSpace.Y - up) > 0.05 then
		t.gui.StudsOffsetWorldSpace = Vector3.new(0, up, 0)
	end
end

-- The seconds left as the server has them (its clock, so everyone reads the same number), of how
-- many, and how many of the last are a warning. A tie's first, when there is one running.
local function left(model: Instance): (number?, number, number)
	local now = workspace:GetServerTimeNow()
	if TIE_TIMERS then
		local at, span = model:GetAttribute("TieAt"), model:GetAttribute("TieFor")
		if typeof(at) == "number" and at > now then
			return at - now, if typeof(span) == "number" and span > 0 then span else 1, TIE_WARN
		end
	end
	if not KO_TIMERS then
		return nil, 1, WARN
	end
	local at, span = model:GetAttribute("WakeAt"), model:GetAttribute("WakeFor")
	if typeof(at) ~= "number" then
		return nil, 1, WARN
	end
	return at - now, if typeof(span) == "number" and span > 0 then span else 1, WARN
end

local function refresh(model: Instance)
	local secs, span, warn = left(model)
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
	room(model, t)
	local n = math.ceil(secs)
	if n ~= t.shown then
		t.shown = n
		t.label.Text = if n >= 60 then string.format("%d:%02d", n // 60, n % 60) else tostring(n)
	end
	local color = if secs >= warn then CALM elseif secs >= warn / 2 then SOON else NOW
	t.label.TextColor3 = color
	t.fill.BackgroundColor3 = color
	t.fill.Size = UDim2.fromScale(math.clamp(secs / span, 0, 1), 1)
end

function WakeTimers.init()
	if inited or not (KO_TIMERS or TIE_TIMERS) then
		return
	end
	inited = true
	local function untagged(model: Instance)
		if not (CollectionService:HasTag(model, TAG) or CollectionService:HasTag(model, TIE_TAG)) then
			drop(model)
		end
	end
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(untagged)
	CollectionService:GetInstanceRemovedSignal(TIE_TAG):Connect(untagged)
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
		for _, model in CollectionService:GetTagged(TIE_TAG) do
			refresh(model)
		end
		for model in timers do
			untagged(model)
		end
	end)
end

return WakeTimers
