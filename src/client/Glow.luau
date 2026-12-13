-- ModuleScript → StarterPlayerScripts.Client.Glow
-- A faint white glow on what you can use, as you come up to it: a searchable bag, a door, a
-- locker to hide in, a note. It fades in from about 13 studs and is fullest at a prompt's own
-- reach, so in the dark you can tell a crate you can open from one that's only scenery. It stays
-- faint on purpose (this is a dark horror game, not a pickup sparkle).
--
--   • Every ProximityPrompt in the world is tracked as it appears (workspace.DescendantAdded), never
--     by scanning the workspace each frame. A few times a second the nearest usable ones are picked.
--   • Only the nearest MAX light up (Roblox draws at most 31 Highlights in all, and other effects
--     may want some).
--   • Not lit: anything already searched (server/Search marks the part "Searched"; a locker you
--     searched stays dark even though you can still hide in it), disabled prompts, prompts out of
--     reach on this screen (reach 0: client/Reach in a
--     car, the car's own seat logic), anything on a player (yours or a friend's), and everything
--     while prompts are off (a cutscene), or while you're hiding, crawling, dead or down.
--   • What lights up is the prompt's object: the smallest-looking whole thing it belongs to (a
--     cooler, a locker, a chair). A big model (the car, the bus, a building) only lights the
--     prompt's own part, and an invisible part (a hide's trigger) lights nothing on its own. A model
--     holding more than one searchable (a row of desks) lights only the one you're at.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Seated = require(ReplicatedStorage.Shared.Seated)

local Glow = {}

local NEAR = 7 -- studs: full (faint) glow from here in (about a prompt's reach)
local FAR = 13.5 -- nothing past this
local MAX = 6 -- highlights at once
local BIG = 10 -- a model longer than this on any side lights only the prompt's own part
local FILL = 0.95 -- fill transparency at full glow
local OUTLINE = 0.78 -- outline transparency at full glow
local PICK_EVERY = 0.12 -- seconds between picks of what's nearest
local FADE = 5 -- per second, toward the wanted glow
local COLOR = Color3.new(1, 1, 1)

local player = Players.LocalPlayer

type Slot = { hl: Highlight, target: Instance?, a: number, goal: number }

local prompts: { [ProximityPrompt]: boolean } = {}
-- What lights up for a prompt (false: nothing does), and each model's size, worked out once.
local targets: { [ProximityPrompt]: Instance | false } = setmetatable({}, { __mode = "k" }) :: any
local sizes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
-- The searchable parts (server/Search "Searchable") inside each lit model, worked out once.
local searchables: { [Instance]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any
local slots: { Slot } = {}

local function track(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		prompts[inst] = true
		targets[inst] = nil
	end
end

local function untrack(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		prompts[inst] = nil
		targets[inst] = nil
	end
end

local function longest(m: Model): number
	local s = sizes[m]
	if s == nil then
		local ok, ext = pcall(function()
			return m:GetExtentsSize()
		end)
		s = if ok then math.max(ext.X, ext.Y, ext.Z) else math.huge
		sizes[m] = s
	end
	return s
end

-- The part a prompt hangs on (directly, or through an attachment).
local function holderOf(prompt: ProximityPrompt): BasePart?
	local h = prompt.Parent
	if h and h:IsA("Attachment") then
		h = h.Parent
	end
	return if h and h:IsA("BasePart") then h else nil
end

-- Where the prompt is measured from (as Roblox measures its reach).
local function placeOf(prompt: ProximityPrompt, holder: BasePart): Vector3
	local p = prompt.Parent
	return if p and p:IsA("Attachment") then p.WorldPosition else holder.Position
end

-- On somebody: a player's character is a model straight under workspace.
local function onPlayer(inst: Instance): boolean
	local top = inst
	while top.Parent and top.Parent ~= workspace do
		top = top.Parent
	end
	return top:IsA("Model") and Players:GetPlayerFromCharacter(top) ~= nil
end

-- The nearest small visible part of `model` within 3 studs of `pos` (a panel, a wheel; never the
-- whole body), or nil.
local PART_REACH = 3
local PART_MAX = 8 -- studs: anything longer is the body itself, not the bit you'd use
local function partAt(model: Model, pos: Vector3, skip: BasePart): BasePart?
	local best: BasePart? = nil
	local bestD = PART_REACH
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= skip and d.Transparency < 0.95 then
			local s = d.Size
			if math.max(s.X, s.Y, s.Z) <= PART_MAX then
				local lp = d.CFrame:PointToObjectSpace(pos)
				local half = s / 2
				local inside = Vector3.new(
					math.clamp(lp.X, -half.X, half.X),
					math.clamp(lp.Y, -half.Y, half.Y),
					math.clamp(lp.Z, -half.Z, half.Z)
				)
				local dist = (lp - inside).Magnitude
				if dist < bestD then
					best, bestD = d, dist
				end
			end
		end
	end
	return best
end

-- The searchable parts in `inst` (itself included), once.
local function searchablesIn(inst: Instance): { BasePart }
	local list = searchables[inst]
	if not list then
		local found: { BasePart } = {}
		if inst:IsA("BasePart") and inst:GetAttribute("Searchable") then
			table.insert(found, inst)
		end
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("Searchable") then
				table.insert(found, d)
			end
		end
		searchables[inst] = found
		list = found
	end
	return list
end

-- Already gone through: a searchable in it has been searched.
local function searched(inst: Instance): boolean
	for _, part in searchablesIn(inst) do
		if part:GetAttribute("Searched") == true then
			return true
		end
	end
	return false
end

-- What lights up for `prompt`: the largest model round its part that's still small (a cooler,
-- a locker, a chair) and holds no other searchable, else the part itself if it can be seen,
-- else nothing.
local function targetOf(prompt: ProximityPrompt): Instance?
	local cached = targets[prompt]
	if cached ~= nil then
		return cached or nil
	end
	local holder = holderOf(prompt)
	local found: Instance? = nil
	if holder and holder:IsDescendantOf(workspace) and not onPlayer(holder) then
		local best: Model? = nil
		local big: Model? = nil
		local a = holder.Parent
		while a and a ~= workspace do
			if a:IsA("Model") then
				if longest(a) > BIG then
					big = a
					break -- (whatever holds a big model is bigger still)
				end
				local own = searchablesIn(a)
				if #own > 1 or (#own == 1 and own[1] ~= holder) then
					break -- (a row of desks: only the one you're at)
				end
				best = a
			end
			a = a.Parent
		end
		if best then
			found = best
		elseif holder.Transparency < 0.95 then
			found = holder
		elseif big then
			-- An invisible spot on something big (the car's hood, a wheel): light the small
			-- visible part right there instead, if there is one.
			found = partAt(big, placeOf(prompt, holder), holder)
		end
	end
	targets[prompt] = found or false
	return found
end

local function newSlot(): Slot
	local hl = Instance.new("Highlight")
	hl.Name = "InteractGlow"
	hl.FillColor = COLOR
	hl.OutlineColor = COLOR
	hl.FillTransparency = 1
	hl.OutlineTransparency = 1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Enabled = false
	return { hl = hl, target = nil, a = 0, goal = 0 }
end

-- The glow wanted at `d` studs: none at FAR, all of it from NEAR in (smoothstep between).
local function strength(d: number): number
	local k = math.clamp((FAR - d) / (FAR - NEAR), 0, 1)
	return k * k * (3 - 2 * k)
end

local function blocked(char: Model?): boolean
	if not char or not ProximityPromptService.Enabled then
		return true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return true
	end
	local crawling = player:GetAttribute("Crawling")
	return player:GetAttribute("Hidden") == true
		or (crawling ~= nil and crawling ~= false and crawling ~= "")
		or player:GetAttribute("InCutscene") == true
		or player:GetAttribute("Ragdoll") == true
end

-- Which objects should glow now, and how much: { target → strength }, the nearest MAX.
local function pick(): { [Instance]: number }
	local want: { [Instance]: number } = {}
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or blocked(char) then
		return want
	end
	local origin = root.Position
	local vehicle = Seated.vehicle(char)
	local near: { { t: Instance, d: number } } = {}
	for prompt in prompts do
		if not prompt.Enabled or prompt.MaxActivationDistance <= 0 then
			continue
		end
		local holder = holderOf(prompt)
		if not holder then
			continue
		end
		local d = (placeOf(prompt, holder) - origin).Magnitude
		if d >= FAR or (vehicle and not prompt:IsDescendantOf(vehicle)) then
			continue
		end
		if holder:GetAttribute("Searched") == true then
			continue
		end
		local t = targetOf(prompt)
		if t and t ~= char and not t:IsDescendantOf(char) and not searched(t) then
			table.insert(near, { t = t, d = d })
		end
	end
	table.sort(near, function(x, y)
		return x.d < y.d
	end)
	local n = 0
	for _, e in near do
		if want[e.t] == nil then
			want[e.t] = strength(e.d)
			n += 1
			if n >= MAX then
				break
			end
		end
	end
	return want
end

local function apply(want: { [Instance]: number })
	-- Keep what's still wanted; let the rest fade out.
	for _, s in slots do
		if s.target and want[s.target] ~= nil and s.target.Parent then
			s.goal = want[s.target]
			want[s.target] = nil
		else
			s.goal = 0
		end
	end
	-- New ones take a free slot (or the faintest one fading out).
	for t, g in want do
		local free: Slot? = nil
		for _, s in slots do
			if s.goal == 0 and (free == nil or s.a < free.a) then
				free = s
			end
		end
		if not free then
			break
		end
		free.target = t
		free.a = 0
		free.goal = g
		free.hl.Adornee = t
	end
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	for _, s in slots do
		s.a += (s.goal - s.a) * math.min(1, dt * FADE)
		local on = s.target ~= nil and s.a > 0.01 and s.target.Parent ~= nil
		if on then
			if cam and s.hl.Parent ~= cam then
				s.hl.Parent = cam -- (client only: under the camera, which nothing replicates)
			end
			s.hl.FillTransparency = 1 - (1 - FILL) * s.a
			s.hl.OutlineTransparency = 1 - (1 - OUTLINE) * s.a
		elseif s.goal == 0 and s.target then
			s.target = nil
			s.hl.Adornee = nil
		end
		if s.hl.Enabled ~= on then
			s.hl.Enabled = on
		end
	end
end

function Glow.init()
	for _ = 1, MAX do
		table.insert(slots, newSlot())
	end
	workspace.DescendantAdded:Connect(track)
	workspace.DescendantRemoving:Connect(untrack)
	task.defer(function()
		for _, d in workspace:GetDescendants() do
			track(d)
		end
	end)
	local acc = PICK_EVERY
	RunService.RenderStepped:Connect(function(dt)
		acc += dt
		if acc >= PICK_EVERY then
			acc = 0
			local ok, want = pcall(pick)
			apply(if ok then want else {})
		end
		step(dt)
	end)
	-- (A prompt that's moved re-enters through DescendantAdded, so its object is worked out
	-- again; a model that's moved forgets its size the same way.)
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			sizes[d] = nil
		end
	end)
end

return Glow
