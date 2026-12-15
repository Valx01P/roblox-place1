-- ModuleScript → Client.HealthBars
-- A health bar over whoever is being hurt (2026-12-14, the owner: "if i shoot at a helicopter, it
-- should have hp, just like a car so i can take it down, when i shoot at cops they should also
-- have an hp bar, security too, and monsters, tho i might revert that if i dont like the hp bars,
-- but add them for now, maybe make it some flag so its a quick revert"). Cars have theirs already
-- (client CarHealth, as it was); this is the same bar for the rest:
--   an officer, a security guard, a creature, the teacher: any model tagged HpBar with the
--   attribute HpBar, 0..1 of its health (server/HpBar: whoever keeps its health says it there);
--   the police helicopter: tagged CareerPoliceHeli, attributes Hp and MaxHp (Career/Helicopter).
-- Each time one's health drops, a bar shows over it for SHOW seconds, green down to red, and then
-- goes. Nothing over one that's whole and let be; gone with it, or a moment after it's dead. A
-- bar is hidden by a wall its owner is behind (not always on top: it tells nobody where someone
-- is), everyone sees it, and it says nothing in words.
-- HP_BARS = false: none of these bars (the cars' stay: they were there before).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local HealthBars = {}

local HP_BARS = true

local SHOW = 5 -- seconds a bar stays after the last blow
local GONE = 1.2 -- ...after the one that killed it
local FULL = Color3.fromRGB(96, 200, 110)
local HALF = Color3.fromRGB(232, 190, 72)
local LOW = Color3.fromRGB(214, 62, 52)

-- What gets a bar: a tag, the attributes that change with its health, how to read the share left,
-- and the bar's size in pixels and reach in studs.
type Kind = {
	tag: string,
	attrs: { string },
	read: (Model) -> number?,
	width: number,
	height: number,
	range: number,
}

local KINDS: { Kind } = {
	{
		tag = "HpBar",
		attrs = { "HpBar" },
		read = function(model: Model): number?
			local k = model:GetAttribute("HpBar")
			return if typeof(k) == "number" then k else nil
		end,
		width = 64,
		height = 7,
		range = 180,
	},
	{
		tag = "CareerPoliceHeli",
		attrs = { "Hp", "MaxHp" },
		read = function(model: Model): number?
			local hp, max = model:GetAttribute("Hp"), model:GetAttribute("MaxHp")
			if typeof(hp) ~= "number" or typeof(max) ~= "number" or max <= 0 then
				return nil
			end
			return hp / max
		end,
		width = 130,
		height = 10,
		range = 700,
	},
}

type Bar = { gui: BillboardGui, fill: Frame, hideAt: number }

local player = Players.LocalPlayer
local bars: { [Instance]: Bar } = {}
local last: { [Instance]: number } = {}
local watching: { [Instance]: { RBXScriptConnection } } = {}
local inited = false

local function colorOf(k: number): Color3
	if k >= 0.5 then
		return HALF:Lerp(FULL, (k - 0.5) * 2)
	end
	return LOW:Lerp(HALF, k * 2)
end

local function drop(model: Instance)
	local b = bars[model]
	if b then
		bars[model] = nil
		b.gui:Destroy()
	end
end

-- Where the bar hangs: over a body's head (it follows the head down when the body falls), or
-- over the top of anything else.
local function anchor(model: Model): (BasePart?, Vector3)
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") and model:FindFirstChildOfClass("Humanoid") then
		return head, Vector3.new(0, head.Size.Y / 2 + 1.1, 0)
	end
	local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not part then
		return nil, Vector3.zero
	end
	local cf, size = model:GetBoundingBox()
	return part, Vector3.new(0, cf.Position.Y + size.Y / 2 - part.Position.Y + 1.4, 0)
end

local function build(model: Model, kind: Kind): Bar?
	local part, offset = anchor(model)
	if not part then
		return nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Adornee = part
	gui.Size = UDim2.fromOffset(kind.width, kind.height)
	gui.StudsOffsetWorldSpace = offset
	gui.AlwaysOnTop = false -- (behind a wall, no bar: it gives nobody away)
	gui.LightInfluence = 0
	gui.MaxDistance = kind.range
	gui.ResetOnSpawn = false
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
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
	fill.Position = UDim2.fromOffset(1, 1)
	fill.Size = UDim2.new(1, -2, 1, -2)
	fill.BorderSizePixel = 0
	fill.Parent = back
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, fill = fill, hideAt = 0 }
end

local function show(model: Model, kind: Kind, share: number)
	local b = bars[model]
	if not b then
		b = build(model, kind)
		if not b then
			return
		end
		bars[model] = b
	end
	local k = math.clamp(share, 0, 1)
	b.fill.Size = UDim2.new(k, if k > 0 then -2 else 0, 1, -2)
	b.fill.BackgroundColor3 = colorOf(k)
	b.hideAt = os.clock() + (if k <= 0 then GONE else SHOW)
end

local function changed(model: Model, kind: Kind)
	local share = kind.read(model)
	if not share then
		last[model] = nil
		drop(model)
		return
	end
	local was = last[model] or 1
	last[model] = share
	-- (Hurt: there it is. Healing while it's up: it says so, and stays no longer for it.)
	if share < was - 1e-4 then
		show(model, kind, share)
	elseif bars[model] then
		local b = bars[model]
		local hideAt = b.hideAt
		show(model, kind, share)
		b.hideAt = hideAt
	end
end

local function watch(inst: Instance, kind: Kind)
	-- (Never over your own head: Career's town brawl tags every fighter's body, yours with them.)
	if watching[inst] or not inst:IsA("Model") or inst == player.Character then
		return
	end
	local share = kind.read(inst)
	last[inst] = share
	local conns = {}
	for _, attr in kind.attrs do
		table.insert(
			conns,
			inst:GetAttributeChangedSignal(attr):Connect(function()
				changed(inst, kind)
			end)
		)
	end
	watching[inst] = conns
	-- (Tagged as it's first hurt: the blow that tagged it is already in the number.)
	if share and share < 1 - 1e-4 and kind.tag == "HpBar" then
		show(inst, kind, share)
	end
end

local function unwatch(inst: Instance)
	local conns = watching[inst]
	if conns then
		for _, c in conns do
			c:Disconnect()
		end
		watching[inst] = nil
	end
	last[inst] = nil
	drop(inst)
end

function HealthBars.init()
	if inited or not HP_BARS then
		return
	end
	inited = true
	for _, kind in KINDS do
		for _, inst in CollectionService:GetTagged(kind.tag) do
			watch(inst, kind)
		end
		CollectionService:GetInstanceAddedSignal(kind.tag):Connect(function(inst)
			watch(inst, kind)
		end)
		CollectionService:GetInstanceRemovedSignal(kind.tag):Connect(unwatch)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local t = os.clock()
		for model, b in bars do
			if not model:IsDescendantOf(workspace) or t >= b.hideAt then
				drop(model)
			end
		end
	end)
end

return HealthBars
