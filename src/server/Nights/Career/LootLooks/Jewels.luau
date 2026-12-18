-- ModuleScript → Server.Nights.Career.LootLooks.Jewels
-- The pearls (Career/LootLooks), built here from parts: the generated necklace was a bare loop of
-- beads with no tray under it, and the generated earrings two plain white balls
-- (docs/LOOT-MODELS.md). The necklace lies on a jeweller's pad, its pearls graded from the clasp
-- to the front; each earring is a pearl drop under a gold cap, a small stone and its hook.
-- A build wins over a mesh of the same id, so the packs that list those two meshes (Small,
-- Heirlooms) are left as they were: take this file away and the generated ones are back.

local Kit = require(script.Parent.Kit)

local box, ycyl, zcyl, ball, rod, egg = Kit.box, Kit.ycyl, Kit.zcyl, Kit.ball, Kit.rod, Kit.egg
local V = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal

local builds: { [string]: () -> (Model, BasePart) } = {}

-- (smooth, not Fabric: that reads as blotches on something this small)
local VELVET = rgb(26, 32, 62)
local EDGE = rgb(46, 56, 98)
local PEARL = rgb(244, 238, 224)
local GOLD = rgb(214, 182, 100)
local SHEEN = 0.12

-- A pad lying flat with rounded corners: w wide, t thick, l long, corner radius r, its middle at
-- height y. The first box is returned (a Handle).
local function pad(m: Model, w: number, t: number, l: number, r: number, y: number, c: Color3): Part
	local first = box(m, w, t, l - 2 * r, 0, y, 0, c)
	box(m, w - 2 * r, t - 0.002, l, 0, y, 0, c)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			ycyl(m, t - 0.002, 2 * r, sx * (w / 2 - r), y, sz * (l / 2 - r), c)
		end
	end
	return first
end

-- The pearl necklace: one strand laid in a loop on a jeweller's pad, the pearls growing from the
-- clasp at the back to the largest at the front. About 40 parts.
builds.Pearls = function()
	local m = Instance.new("Model")
	local handle = pad(m, 0.68, 0.02, 0.68, 0.08, 0.01, EDGE)
	pad(m, 0.62, 0.024, 0.62, 0.06, 0.03, VELVET)
	local top = 0.042
	local a, b, r = 0.24, 0.225, 0.232
	local gap = math.rad(10)
	-- (th runs round the loop from the clasp, at the back)
	local th = gap
	while true do
		local d = 0.048 + 0.03 * (1 - math.cos(th)) / 2
		local half = d / 2 / r
		if th + half > 2 * math.pi - gap then
			break
		end
		th += half
		ball(m, d, a * math.sin(th), top + d / 2 - 0.004, b * math.cos(th), PEARL, SMOOTH, SHEEN)
		th += half
	end
	-- (the clasp: a gold barrel and the ring it hooks into)
	box(m, 0.07, 0.034, 0.034, 0, top + 0.018, b, GOLD, METAL, { sh = "Cyl", rf = 0.3 })
	for _, s in { -1, 1 } do
		ball(m, 0.03, s * 0.044, top + 0.018, b - 0.002, GOLD, METAL, 0.3)
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- The pearl earrings: a pair lying on a small pad, each a pearl drop under a gold cap, a small
-- cut stone above it and the wire hook that goes through the ear. About 30 parts.
builds.Earrings = function()
	local m = Instance.new("Model")
	local handle = pad(m, 0.42, 0.024, 0.34, 0.05, 0.012, EDGE)
	pad(m, 0.37, 0.026, 0.29, 0.04, 0.036, VELVET)
	local top = 0.049
	for _, s in { -1, 1 } do
		local x = s * 0.095
		egg(m, 0.09, 0.09, 0.114, x, top + 0.043, -0.068, PEARL, SMOOTH, SHEEN)
		zcyl(m, 0.024, 0.052, x, top + 0.045, -0.006, GOLD, METAL, 0.3)
		ball(m, 0.032, x, top + 0.044, 0.016, GOLD, METAL, 0.3)
		box(m, 0.036, 0.036, 0.036, x, top + 0.036, 0.048, rgb(214, 232, 246), SMOOTH, { r = V(45, 45, 0), rf = 0.35 })
		-- (the hook: out behind the stone, round and back along its outer side)
		local y = top + 0.01
		local pts = {
			V(x, y + 0.014, 0.058),
			V(x, y, 0.104),
			V(x + s * 0.02, y, 0.126),
			V(x + s * 0.045, y, 0.119),
			V(x + s * 0.056, y, 0.09),
			V(x + s * 0.056, y, 0.046),
		}
		for i = 1, #pts - 1 do
			local over = (pts[i + 1] - pts[i]).Unit * 0.004
			rod(m, pts[i] - over, pts[i + 1] + over, 0.016, GOLD, METAL, 0.3)
		end
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

return { builds = builds }
