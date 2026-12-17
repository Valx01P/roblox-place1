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
-- Large, and at one height (2026-12-16, the owner: "when an npc is zip tied or knocked out with a
-- bat, the time they are knocked out, the number, should be floating directly above them in a
-- more obvious way", and the same day: "it just hovers above their heads and that looks fine
-- until they're on the ground and the modal is on the floor with them and players cant see it,
-- it should always have a fixed height above npcs and not move even if they're on the ground").
-- BIG_TIMERS = true: the number is a dark plate BIG.W by BIG.H studs with the count on it and the
-- line under the count, and it belongs to no part of the body. Its middle is BIG.Height studs
-- straight up from the floor under them (a ray down from the chest: the floor they are on, a
-- step of the stairs, the bed they lie on; an upstairs floor, not the ground outside), over
-- where the chest is: where it would be over the head of someone standing, and the same place
-- whether they stand, sit tied or lie flat. It hangs from a point of its own in the world (an
-- Attachment this module moves), so it never tilts, sinks or swings with a body that falls; it
-- follows them if they slide or are moved.
-- Its size is set each frame from how far the camera is (BillboardGui's own distance limits did
-- nothing in Studio 0.751): BIG.W by BIG.H between BIG.Near and BIG.Far studs, where the scene's
-- perspective sizes it; nearer it is made smaller in studs so it is never a wall across the
-- screen, and farther it is made larger (up to BIG.Grow times) so it is as large on the screen
-- BIG.Grow times BIG.Far studs away as at BIG.Far. It grows about its middle, which stays put.
-- It is drawn in the scene (not on top of it), so it is behind a wall when it is, and so it is
-- kept out of what is round it: under a ceiling it grows only as far as the ceiling (BIG.Clear
-- under it); only where the ceiling itself is lower than its height (under the stairs) does it
-- come down, to hang beneath that, small (BIG.Least); a lamp's shade or a shelf where it would
-- hang doesn't bring it down, it steps away from it; and each frame it steps aside from a wall
-- its end would be in, as seen from this camera (and is made narrower between two). Lit by
-- nothing: the same at night. The same colours and the same count for the knocked out and the
-- tied.
-- BIG_TIMERS = false: the small number OVER_BODY studs over the body, exactly as it was.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local WakeTimers = {}

local KO_TIMERS = true
local TIE_TIMERS = true
local OVER_BODY_ON = true
local BIG_TIMERS = true

local TAG = "WakeTimer"
local TIE_TAG = "TieTimer"
local RANGE = 120 -- studs it can be read from
local WARN = 3 -- the last seconds: amber, then red
local TIE_WARN = 10 -- (a tie's: a longer warning for a longer wait)
local OVER_BODY = 3 -- studs over the middle of the body
local ROOM = { Gap = 0.5, Clear = 0.8, Least = 0.9 } -- (how often it looks up; kept under what's there; never lower than)
-- BIG_TIMERS. (The plate, in studs. Its middle over the floor under them. How far under the
-- chest that floor is looked for. What is lower than Over studs over the floor is furniture
-- they are under, not a ceiling: the number hangs above it. The distances between which the
-- scene sizes it, and how much larger than itself it is made beyond them. Kept this far under
-- what is overhead, and this far from a wall beside it; how far it steps from a small thing in
-- its way. The least it shrinks to. How long after it appears it looks for the floor every tick,
-- while they fall.)
local BIG = {
	W = 3.4,
	H = 1.75,
	Height = 6.5,
	Drop = 12,
	Over = 4.2,
	Near = 9,
	Far = 18,
	Grow = 2.2,
	Clear = 0.25,
	Side = 0.2,
	Step = 0.8,
	Least = 0.55,
	Settle = 3,
}
local PLATE = Color3.fromRGB(14, 12, 14) -- (UI/Theme's Panel)
local CALM = Color3.fromRGB(240, 240, 244)
local SOON = Color3.fromRGB(240, 186, 70)
local NOW = Color3.fromRGB(226, 70, 58)

type Timer = {
	gui: BillboardGui,
	label: TextLabel,
	fill: Frame,
	shown: number,
	part: BasePart,
	lookedAt: number,
	-- (BIG_TIMERS)
	plate: Frame?,
	anchor: Attachment?, -- the point in the world it hangs from
	skip: { Instance }, -- what its rays pass through: the body, and every player
	born: number,
	lookedFrom: Vector3, -- where the chest was when the floor was last looked for
	floor: number, -- the floor under them (world Y)
	mid: number, -- its middle over that floor (BIG.Height, or less under something low)
	roof: number, -- how far over its middle it may reach
	aside: Vector3, -- a step away from a small thing that is where it would hang
	wide: number, -- how much of BIG.W the plate takes (by how many digits)
	base: Vector3, -- its middle, before it steps aside from a wall
	side: number, -- how far it has stepped aside, along the camera's right
	drawn: number, -- of BIG.W by BIG.H, as it is now
}

local SPOTS = {
	Vector3.zero,
	Vector3.new(1, 0, 0),
	Vector3.new(-1, 0, 0),
	Vector3.new(0, 0, 1),
	Vector3.new(0, 0, -1),
}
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
		if t.anchor then
			t.anchor:Destroy()
		end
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

-- BIG_TIMERS: the floor under them and the room over it, looked for as they fall and then every
-- ROOM.Gap seconds, or as soon as they have moved.
local function hang(model: Instance, t: Timer)
	local part = t.part
	if not t.anchor or not part.Parent then
		return
	end
	local now = os.clock()
	local at = part.Position
	if now - t.born >= BIG.Settle and now - t.lookedAt < ROOM.Gap and (at - t.lookedFrom).Magnitude < 0.3 then
		return
	end
	t.lookedAt, t.lookedFrom = now, at
	local skip: { Instance } = { model }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	t.skip = skip
	overParams.FilterDescendantsInstances = skip
	local under = workspace:Raycast(at + Vector3.new(0, 0.6, 0), Vector3.new(0, -BIG.Drop, 0), overParams)
	local floor = if under then under.Position.Y else at.Y - 1
	-- (Five looks up: over the chest and a stud to each side of it. Most of them stopped low: a
	-- low ceiling, or the stairs they are under, and it hangs beneath that at its smallest. One
	-- or two: a lamp's shade, a shelf on the wall: it stays at its height, a step away from it.)
	local least = BIG.H * BIG.Least / 2
	local reach = Vector3.new(0, BIG.Height - BIG.Over + BIG.H * BIG.Grow / 2 + BIG.Clear, 0)
	local low, lowest, open = 0, math.huge, math.huge
	local away = Vector3.zero
	for _, spot in SPOTS do
		local over = workspace:Raycast(Vector3.new(at.X, floor + BIG.Over, at.Z) + spot, reach, overParams)
		if over then
			local free = over.Position.Y - floor - BIG.Clear -- (its top may come this high)
			if free < BIG.Height + least then
				low += 1
				lowest = math.min(lowest, free)
				away -= spot
			else
				open = math.min(open, free)
			end
		end
	end
	local mid, roof, aside = BIG.Height, least, Vector3.zero
	if low >= 3 then
		mid = lowest - least
	else
		roof = math.max(open - mid, least)
		aside = away * BIG.Step
	end
	t.floor, t.mid, t.roof, t.aside = floor, mid, roof, aside
end

-- BIG_TIMERS: the number as a thing in the scene: a dark plate BIG.W by BIG.H studs with the
-- count on it and the line under the count, hung from a point of its own BIG.Height over the
-- floor under them.
local function buildBig(model: Model): Timer?
	local part = middle(model)
	if not part then
		return nil
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = "WakeTimerAnchor"
	anchor.Parent = workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Name = "WakeTimer"
	gui.Adornee = anchor
	gui.Size = UDim2.fromScale(BIG.W, BIG.H)
	gui.AlwaysOnTop = false -- (behind a wall, no number: it gives nobody away)
	gui.LightInfluence = 0
	gui.MaxDistance = RANGE
	gui.ResetOnSpawn = false
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.AnchorPoint = Vector2.new(0.5, 0)
	plate.Position = UDim2.fromScale(0.5, 0)
	plate.Size = UDim2.fromScale(0.66, 1)
	plate.BackgroundColor3 = PLATE
	plate.BackgroundTransparency = 0.3
	plate.BorderSizePixel = 0
	plate.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.22, 0)
	corner.Parent = plate
	local label = Instance.new("TextLabel")
	label.Name = "Seconds"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.06, 0.03)
	label.Size = UDim2.fromScale(0.88, 0.74)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = CALM
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextStrokeTransparency = 0.2
	label.Text = ""
	label.Parent = plate
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.fromScale(0.5, 0.91)
	back.Size = UDim2.fromScale(0.8, 0.1)
	back.BackgroundColor3 = Color3.fromRGB(60, 56, 60)
	back.BackgroundTransparency = 0.2
	back.BorderSizePixel = 0
	back.Parent = plate
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = CALM
	fill.BorderSizePixel = 0
	fill.Parent = back
	local t: Timer = {
		gui = gui,
		label = label,
		fill = fill,
		shown = -1,
		part = part,
		lookedAt = 0,
		plate = plate,
		anchor = anchor,
		skip = { model },
		born = os.clock(),
		lookedFrom = part.Position,
		floor = part.Position.Y - 1,
		mid = BIG.Height,
		roof = math.huge,
		aside = Vector3.zero,
		wide = 0.66,
		base = part.Position,
		side = 0,
		drawn = 1,
	}
	hang(model, t)
	t.base = Vector3.new(part.Position.X, t.floor + t.mid, part.Position.Z) + t.aside
	anchor.WorldPosition = t.base
	gui.Parent = player:WaitForChild("PlayerGui")
	return t
end

-- BIG_TIMERS, each frame: where it is and how large, for where they are and where the camera is.
-- Its middle follows the chest across the floor (eased: a body that rolls doesn't shake it) at
-- the height `hang` found, never the body's own. Between BIG.Near and BIG.Far it is BIG.W by
-- BIG.H and the scene's perspective does the rest; nearer and farther it is made smaller and
-- larger in studs so that on the screen it stays what it was at that limit, as far as the room
-- overhead and BIG.Grow allow. Then it steps aside, along the screen, from a wall an end of it
-- would be in (between two it sits in the middle, no wider than the gap).
local function place(t: Timer, cam: Camera, dt: number)
	local part, anchor = t.part, t.anchor
	if not anchor or not part.Parent then
		return
	end
	local ease = 1 - math.exp(-12 * dt)
	local at = part.Position
	local want = Vector3.new(at.X, t.floor + t.mid, at.Z) + t.aside
	local base = if (want - t.base).Magnitude > 12 then want else t.base:Lerp(want, ease)
	t.base = base
	local d = (base - cam.CFrame.Position).Magnitude
	local k = math.min(d / math.clamp(d, BIG.Near, BIG.Far), BIG.Grow, 2 * t.roof / BIG.H)
	local right = cam.CFrame.RightVector
	local side = 0
	if d <= RANGE then
		local width = BIG.W * t.wide * k
		local half = width / 2 + BIG.Side
		overParams.FilterDescendantsInstances = t.skip
		local a = workspace:Raycast(base, right * half, overParams)
		local b = workspace:Raycast(base, -right * half, overParams)
		if a and b then
			side = (a.Distance - b.Distance) / 2
			local gap = a.Distance + b.Distance - 2 * BIG.Side
			if gap < width then
				k *= math.max(gap / width, BIG.Least)
			end
		elseif a then
			side = a.Distance - half
		elseif b then
			side = half - b.Distance
		end
	end
	t.side += (side - t.side) * ease
	local to = base + right * t.side
	if (to - anchor.WorldPosition).Magnitude > 0.004 then
		anchor.WorldPosition = to
	end
	if math.abs(k - t.drawn) > 0.004 * t.drawn then
		t.drawn = k
		t.gui.Size = UDim2.fromScale(BIG.W * k, BIG.H * k)
	end
end

local function build(model: Model): Timer?
	if BIG_TIMERS then
		return buildBig(model)
	end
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
	return {
		gui = gui,
		label = label,
		fill = fill,
		shown = -1,
		part = part,
		lookedAt = 0,
		plate = nil,
		anchor = nil,
		skip = {},
		born = os.clock(),
		lookedFrom = part.Position,
		floor = 0,
		mid = 0,
		roof = 0,
		aside = Vector3.zero,
		wide = 1,
		base = part.Position,
		side = 0,
		drawn = 1,
	}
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
	if BIG_TIMERS then
		hang(model, t)
	else
		room(model, t)
	end
	local n = math.ceil(secs)
	if n ~= t.shown then
		t.shown = n
		t.label.Text = if n >= 60 then string.format("%d:%02d", n // 60, n % 60) else tostring(n)
		if t.plate then
			-- (the plate as wide as what's on it: "1:30" takes the whole width, "15" less)
			t.wide = if n >= 60 then 1 elseif n >= 10 then 0.66 else 0.5
			t.plate.Size = UDim2.fromScale(t.wide, 1)
		end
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
	if BIG_TIMERS then
		RunService.RenderStepped:Connect(function(dt)
			local cam = workspace.CurrentCamera
			if not cam or next(timers) == nil then
				return
			end
			for _, t in timers do
				place(t, cam, dt)
			end
		end)
	end
end

return WakeTimers
