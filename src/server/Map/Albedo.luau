-- ModuleScript → ServerScriptService.Server.Map.Albedo
-- Evens out how pale or dark the built world is painted, so a torch lights it the way it lights
-- real surfaces. The palette ran from near-black (carpet, concrete, deep wood: 2–6% of white)
-- to pure white plastic and chalk. Under one light those swallowed the beam or blew out to
-- white, which read as the light "reacting" wildly to each material. Real surfaces are rarely
-- below ~15% or above ~85%, so very dark colours are lifted, very pale ones are compressed and
-- the middle is left alone, keeping each colour's hue. The night stays dark: that comes from the
-- lighting, not from black paint.
--
-- Skipped: glowing / glass / force-field parts, mostly transparent parts, textured meshes and
-- SurfaceAppearances (their texture carries the look), anything inside a Humanoid model
-- (monsters, minions, bodies), parts named like holes or eyes, and anything with a KeepColor
-- attribute on itself or an ancestor.

local Albedo = {}

local SKIP_MATERIAL = {
	[Enum.Material.Neon] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.ForceField] = true,
}
-- Names of parts that are meant to read as black: openings, eye holes, mouths.
local SKIP_NAMES = { "Eye", "Pupil", "Socket", "Mouth", "Grin", "Hole", "Void", "Crack", "Slot", "Gap", "Pit", "Abyss" }

local FLOOR_TOP = 0.3 -- below this (perceived brightness, 0..1) colours are lifted
local CEIL_START = 0.75 -- above this they are compressed
local CEIL_SLOPE = 0.44 -- pure white lands at ~0.86

local done: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function luma(c: Color3): number
	return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end

local function target(l: number): number
	if l < FLOOR_TOP then
		-- 0 → 0.15, 0.1 → 0.2, 0.3 → 0.3: the darkest lift most and it meets the middle smoothly.
		return 0.15 + 0.5 * l
	elseif l > CEIL_START then
		return CEIL_START + (l - CEIL_START) * CEIL_SLOPE
	end
	return l
end

function Albedo.color(c: Color3): Color3
	local l = luma(c)
	local want = target(l)
	if math.abs(want - l) < 1e-3 then
		return c
	end
	if l < 0.01 then
		-- Too dark to keep a hue: a dark neutral.
		return Color3.new(want, want, want)
	end
	local k = want / l
	return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
end

local function named(part: BasePart): boolean
	local n = part.Name
	for _, word in SKIP_NAMES do
		if string.find(n, word, 1, true) then
			return true
		end
	end
	return false
end

local function skip(part: BasePart): boolean
	if SKIP_MATERIAL[part.Material] or part.Transparency > 0.5 or named(part) then
		return true
	end
	if part:IsA("MeshPart") and part.TextureID ~= "" then
		return true
	end
	if part:FindFirstChildOfClass("SurfaceAppearance") then
		return true
	end
	local node: Instance? = part
	while node and node ~= workspace do
		if node:GetAttribute("KeepColor") then
			return true
		end
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return true
		end
		node = node.Parent
	end
	return false
end

local function apply(part: BasePart)
	if done[part] then
		return
	end
	done[part] = true
	if not skip(part) then
		part.Color = Albedo.color(part.Color)
	end
end

-- Normalize everything under root now, and anything added under it later (nights built into
-- the map, props spawned at round start). Each part is only ever adjusted once.
function Albedo.watch(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			apply(d)
		end
	end
	root.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			-- Deferred: builders usually parent a part before they finish setting it up.
			task.defer(function()
				if d.Parent then
					apply(d)
				end
			end)
		end
	end)
end

return Albedo
