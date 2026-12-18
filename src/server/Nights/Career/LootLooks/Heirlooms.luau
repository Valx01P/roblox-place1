-- ModuleScript → Server.Nights.Career.LootLooks.Heirlooms
-- The fourth batch (Career/LootLooks): what the rich homes, the mansion and the abandoned house
-- keep, and the jeweller's small pieces. Generated meshes (their templates are in
-- ServerStorage.CreatorStore.Loot), but for the silver tea set, which is built here from parts:
-- three rolls of it came out a pot with no tray, a tray with no cream jug and a tray on its edge.

local Kit = require(script.Parent.Kit)

local box, ycyl, ball, rod, egg = Kit.box, Kit.ycyl, Kit.ball, Kit.rod, Kit.egg
local V = Vector3.new
local rgb = Color3.fromRGB
local METAL = Enum.Material.Metal

local builds: { [string]: () -> (Model, BasePart) } = {}

local SILVER = rgb(236, 238, 244)
local BAND = rgb(188, 192, 202) -- (an engraved band, the tray's polished well)
local SHINE = 0.2

-- Rods through `pts` one after another (a bent spout, a looped handle), d thick: each runs a
-- little into the next, so a bend shows no gap.
local function run(m: Model, pts: { Vector3 }, d: number)
	for i = 1, #pts - 1 do
		local over = (pts[i + 1] - pts[i]).Unit * d * 0.25
		rod(m, pts[i] - over, pts[i + 1] + over, d, SILVER, METAL, SHINE)
	end
end

-- Points round a circle standing upright at depth z (a handle seen from the side): its middle
-- (cx, cy), radius r, from a0 to a1 degrees (0 is +X, 90 is up) in n steps.
local function loop(cx: number, cy: number, z: number, r: number, a0: number, a1: number, n: number): { Vector3 }
	local pts = {}
	for i = 0, n do
		local a = math.rad(a0 + (a1 - a0) * i / n)
		table.insert(pts, V(cx + r * math.cos(a), cy + r * math.sin(a), z))
	end
	return pts
end

-- A pot's belly on its foot ring, an engraved band round its widest: w wide, h tall, standing on
-- height y at (x, z).
local function belly(m: Model, x: number, z: number, y: number, w: number, h: number)
	ycyl(m, 0.04, w * 0.54, x, y + 0.018, z, SILVER, METAL, SHINE)
	egg(m, w, h, w, x, y + 0.03 + h / 2, z, SILVER, METAL, SHINE)
	ycyl(m, 0.014, w + 0.008, x, y + 0.03 + h / 2, z, BAND, METAL, SHINE)
end

-- A domed lid with a ball knob, its rim at height y.
local function lid(m: Model, x: number, z: number, y: number, w: number)
	ycyl(m, 0.028, w * 0.92, x, y, z, SILVER, METAL, SHINE)
	egg(m, w, w * 0.5, w, x, y + 0.012, z, SILVER, METAL, SHINE)
	ycyl(m, 0.05, w * 0.14, x, y + w * 0.27, z, SILVER, METAL, SHINE)
	ball(m, w * 0.3, x, y + w * 0.25 + 0.05, z, SILVER, METAL, SHINE)
end

-- A silver tea service: a teapot, a lidded sugar bowl and a cream jug on an oval tray with a
-- rolled rim and a handle at each end. 72 parts.
builds.SilverTeaSet = function()
	local m = Instance.new("Model")
	local L, R = 0.31, 0.41 -- (half the tray's straight run, its ends' radius)
	local handle = box(m, 2 * L, 0.035, 2 * R, 0, 0.0175, 0, SILVER, METAL, { rf = SHINE })
	box(m, 2 * L, 0.012, 2 * R - 0.14, 0, 0.039, 0, BAND, METAL, { rf = 0.3 })
	for _, s in { -1, 1 } do
		ycyl(m, 0.033, 2 * R, s * L, 0.0165, 0, SILVER, METAL, SHINE)
		ycyl(m, 0.01, 2 * R - 0.14, s * L, 0.039, 0, BAND, METAL, 0.3)
		-- (the rim: a rod down each long side, bent round each end)
		rod(m, V(-L - 0.01, 0.05, s * (R - 0.02)), V(L + 0.01, 0.05, s * (R - 0.02)), 0.05, SILVER, METAL, SHINE)
		local round = {}
		for i = 0, 6 do
			local a = math.rad(-90 + 180 * i / 6)
			table.insert(round, V(s * (L + (R - 0.02) * math.cos(a)), 0.05, (R - 0.02) * math.sin(a)))
		end
		run(m, round, 0.05)
		-- (the handle: up and out from the rim, a grip across)
		run(m, {
			V(s * (L + R - 0.03), 0.05, -0.11),
			V(s * (L + R + 0.055), 0.15, -0.11),
			V(s * (L + R + 0.055), 0.15, 0.11),
			V(s * (L + R - 0.03), 0.05, 0.11),
		}, 0.04)
	end
	local top = 0.045 -- (the well's face: what the pieces stand on)

	-- The teapot: its spout to the tray's end, its handle looped behind.
	local tx, tz = 0.34, 0
	belly(m, tx, tz, top, 0.46, 0.36)
	lid(m, tx, tz, top + 0.375, 0.22)
	local spout = { V(tx + 0.16, 0.2, tz), V(tx + 0.27, 0.23, tz), V(tx + 0.325, 0.32, tz), V(tx + 0.365, 0.42, tz) }
	rod(m, spout[1], spout[2], 0.1, SILVER, METAL, SHINE)
	ball(m, 0.092, spout[2].X, spout[2].Y, tz, SILVER, METAL, SHINE)
	rod(m, spout[2], spout[3], 0.08, SILVER, METAL, SHINE)
	ball(m, 0.074, spout[3].X, spout[3].Y, tz, SILVER, METAL, SHINE)
	rod(m, spout[3], spout[4], 0.06, SILVER, METAL, SHINE)
	ball(m, 0.068, spout[4].X, spout[4].Y, tz, SILVER, METAL, SHINE)
	run(m, loop(tx - 0.25, 0.27, tz, 0.115, 50, 310, 7), 0.045)

	-- The sugar bowl: lidded, an ear on each side.
	local bx, bz = -0.2, 0.1
	belly(m, bx, bz, top, 0.28, 0.2)
	lid(m, bx, bz, top + 0.215, 0.19)
	for _, s in { -1, 1 } do
		run(m, {
			V(bx + s * 0.115, 0.215, bz),
			V(bx + s * 0.185, 0.235, bz),
			V(bx + s * 0.2, 0.185, bz),
			V(bx + s * 0.125, 0.13, bz),
		}, 0.03)
	end

	-- The cream jug: a flared neck with a pouring lip, a handle behind.
	local kx, kz = -0.53, -0.12
	belly(m, kx, kz, top, 0.2, 0.22)
	ycyl(m, 0.06, 0.13, kx, 0.285, kz, SILVER, METAL, SHINE)
	ycyl(m, 0.016, 0.165, kx, 0.318, kz, SILVER, METAL, SHINE)
	ycyl(m, 0.012, 0.115, kx, 0.324, kz, rgb(70, 72, 80), METAL)
	rod(m, V(kx - 0.04, 0.312, kz), V(kx - 0.115, 0.338, kz), 0.06, SILVER, METAL, SHINE)
	run(m, loop(kx + 0.085, 0.19, kz, 0.075, 125, -125, 6), 0.028)

	m.WorldPivot = CFrame.identity
	return m, handle
end

return {
	builds = builds,
	meshes = {
		"CrystalBowl",
		"Candelabra",
		"OldRadio",
		"MirrorBall",
		"AntiqueClock",
		"OldJewelryBox",
		"CashTin",
		"PocketWatch",
		"Bracelet",
		"Earrings",
	},
	-- (the bracelet's gold came out the colour of butter: tinted to gold, its ruby still red)
	tints = { Bracelet = rgb(255, 206, 116) },
}
