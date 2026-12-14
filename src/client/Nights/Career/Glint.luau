-- ModuleScript → Client.Nights.Career.Glint
-- A glint on what's worth stealing (docs/LOOT-MODELS.md): on a job, loot near you catches the
-- light now and then, a small four-pointed twinkle on its top that's gone in half a second. It
-- says "that one's worth taking" from across a dark room without a word on the screen: no label,
-- no arrow, no outline (UI/Glow's faint outline still comes on at arm's length, for everything
-- you can use).
--
--   • Only on this screen, only near: loot (tag "CareerLoot") between NEAR and RANGE studs off
--     that's in front of the camera and lying still (not in someone's hands or flying). Nearer
--     than NEAR it stops: there the thing itself is plain to see, and a star in your face isn't
--     quiet. The nearest MAX take turns; the dearer a thing is, the oftener it glints.
--   • Cheap: nothing runs per item per frame. A few times a second the near ones are picked from
--     the tagged list; a twinkle is one of POOL BillboardGuis (four thin frames), moved to the
--     item for half a second. The world hides it like anything else (it isn't drawn through walls).
--   • Off with the looks' switch (Shared.CareerLooks: NEW_LOOT_MODELS off, or OLD.Glint).
-- Inert unless GameState.Mode == "Career" and the phase is the heist.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)
local Net = require(ReplicatedStorage.Shared.Net)

local Glint = {}

local TAG = "CareerLoot"
-- The owner, 2026-12-14: "i like how stealable loot sparkles, if we can increase that a bit more
-- that'd be nice". MORE turns the whole thing up: each item glints MORE times as often, half
-- again as many take turns and show at once, and the star and its reach grow by half of it.
-- 1 = as it was the day before (every 2 to 6 s, 8 taking turns, 4 at once, 0.6 studs, 32 studs).
local MORE = 1.5
local RANGE = 32 * (1 + (MORE - 1) / 2) -- studs from the camera
local NEAR = 7 -- nothing nearer than this (about a prompt's reach: UI/Glow's outline is on by then)
local MAX = math.floor(8 * MORE + 0.5) -- items taking turns at once
local POOL = math.floor(4 * MORE + 0.5) -- twinkles on screen at once
local PICK_EVERY = 0.3 -- seconds between picks of what's near
local LIFE = 0.55 -- seconds a twinkle lasts
local SIZE = 0.6 * (1 + (MORE - 1) / 2) -- studs across at its fullest, at NEAR (it grows with the distance: SPREAD)
local SPREAD = 0.045 -- studs wider for each stud further off (so it stays about as big on the screen)
local PEAK = 0.1 -- its transparency at its fullest (0 = solid)
local COLOR = Color3.fromRGB(255, 246, 222)

local player = Players.LocalPlayer
local gs = Net.gameState()
local rng = Random.new()

type Spark = { gui: BillboardGui, rays: { Frame }, t0: number, busy: boolean, size: number }

local loot: { [Model]: boolean } = {}
local due: { [Model]: number } = {} -- when each near item glints next
local sparks: { Spark } = {}

local function ray(parent: Instance, w: number, h: number, rot: number): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(w, h)
	f.Rotation = rot
	f.BackgroundColor3 = COLOR
	local g = Instance.new("UIGradient")
	g.Rotation = if h > w then 90 else 0
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
	f.Parent = parent
	return f
end

local function newSpark(): Spark
	local gui = Instance.new("BillboardGui")
	gui.Name = "LootGlint"
	gui.Size = UDim2.fromScale(SIZE, SIZE)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = RANGE + 8
	gui.ResetOnSpawn = false -- (or the first death takes the pool with it: PlayerGui clears on respawn)
	gui.Enabled = false
	local rays = {
		ray(gui, 1, 0.09, 0),
		ray(gui, 0.09, 1, 0),
		ray(gui, 0.55, 0.06, 45),
		ray(gui, 0.06, 0.55, 45),
	}
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, rays = rays, t0 = 0, busy = false, size = SIZE }
end

-- How long until `m` glints again: 2 to 6 seconds over MORE, sooner for what's worth more.
local function pause(m: Model): number
	local value = tonumber(m:GetAttribute("Value")) or 0
	return math.clamp(6 - value / 120, 2, 6) * rng:NextNumber(0.7, 1.3) / MORE
end

local function on(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

-- The near ones, nearest first: lying still, in front of the camera.
local function near(): { Model }
	local cam = workspace.CurrentCamera
	if not cam or not on() then
		return {}
	end
	local eye, look = cam.CFrame.Position, cam.CFrame.LookVector
	local found: { { m: Model, d: number } } = {}
	for m in loot do
		local h = m.PrimaryPart
		if h and h.Anchored then
			local to = h.Position - eye
			local d = to.Magnitude
			if d < RANGE and d > NEAR and to:Dot(look) > d * 0.35 then
				table.insert(found, { m = m, d = d })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	local list = {}
	for i = 1, math.min(MAX, #found) do
		list[i] = found[i].m
	end
	return list
end

local function twinkle(m: Model, now: number)
	local h = m.PrimaryPart
	if not h then
		return
	end
	for _, s in sparks do
		if not s.busy then
			-- (somewhere on its top, toward the camera's side)
			local _, size = m:GetBoundingBox()
			s.gui.Adornee = h
			s.gui.StudsOffsetWorldSpace = Vector3.new(
				rng:NextNumber(-0.3, 0.3) * size.X,
				size.Y * rng:NextNumber(0.35, 0.5),
				rng:NextNumber(-0.3, 0.3) * size.Z
			) + (m:GetPivot().Position + Vector3.new(0, size.Y / 2, 0) - h.Position)
			local cam = workspace.CurrentCamera
			local far = if cam then (h.Position - cam.CFrame.Position).Magnitude else NEAR
			s.size = SIZE + math.max(0, far - NEAR) * SPREAD
			s.t0 = now
			s.busy = true
			s.gui.Enabled = true
			return
		end
	end
end

local function step(now: number)
	for _, s in sparks do
		if s.busy then
			local k = (now - s.t0) / LIFE
			if k >= 1 or not s.gui.Adornee or not s.gui.Adornee.Parent then
				s.busy = false
				s.gui.Enabled = false
				s.gui.Adornee = nil
			else
				-- (out and back in, turning a little)
				local a = math.sin(k * math.pi)
				s.gui.Size = UDim2.fromScale(s.size * (0.35 + 0.65 * a), s.size * (0.35 + 0.65 * a))
				for i, f in s.rays do
					f.BackgroundTransparency = 1 - (1 - PEAK) * a
					f.Rotation = (if i > 2 then 45 else 0) + k * 30
				end
			end
		end
	end
end

function Glint.init(_ctx: any)
	if not Looks.on("Glint") then
		return
	end
	for _ = 1, POOL do
		table.insert(sparks, newSpark())
	end
	local function track(inst: Instance)
		if inst:IsA("Model") then
			loot[inst] = true
		end
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		track(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		loot[inst :: any] = nil
		due[inst :: any] = nil
	end)
	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		acc += dt
		if acc >= PICK_EVERY then
			acc = 0
			local list = near()
			local keep: { [Model]: number } = {}
			for _, m in list do
				local at = due[m] or (now + pause(m) * rng:NextNumber(0.1, 0.6))
				if now >= at then
					twinkle(m, now)
					at = now + pause(m)
				end
				keep[m] = at
			end
			due = keep
		end
		step(now)
	end)
end

return Glint
