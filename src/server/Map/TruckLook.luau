-- ModuleScript → ServerScriptService.Server.Map.TruckLook
-- The box truck's outside detail, for both builders of it: the crew's own (Nights/Career/Base
-- buildTruck) and the lobby's four (Map/TruckLobby). 2026-12-14, the owner asked for a pass over
-- the whole game "to ensure it looks good and not too blocky or simplistic"; from the street the
-- truck was a white box on wheels with a smaller box for a cab.
--
-- TruckLook.detail(put) adds, in the truck's own frame (its nose at -Z, the ground at y 0):
--   the box    panel seams, a livery stripe and the haulier's name down each side, marker lamps
--              along the sill, tail lamps and clearance lamps at the back, a plate
--   under it   a tool box opposite the fuel tank, side guard rails between the axles
--   the wheels a rim and a hub cap on each outer wheel
--   the cab    door seams, a step and a fender flare each side, an exhaust stack behind it, a
--              visor over the windscreen, a wind deflector on the roof, grille bars, indicators,
--              a plate
-- Every piece is trim: nothing collides with it, no ray or touch finds it, it casts no shadow.
-- `put` is the builder's own part maker (name, size, the CFrame in the truck's frame, colour,
-- material, props), so the pieces are the truck model's parts and move with it.
--
-- TruckLook.ON = false: the trucks exactly as they were.

local TruckLook = {}

TruckLook.ON = true
-- No two of a truck's faces lie in one plane (2026-12-18, the owner: "there's some clipping for
-- the truck like the stuff outside of it and its interior, like the surface of the truck"). Two
-- faces of different colours in the same plane flicker through each other as the view moves. A
-- count in a test window found 55 such pairs on the crew's truck and 35 on each of the lobby's
-- (the rear posts and the header in the box's sides, the skirts and roof trims at its ends, the
-- panel seams under the stripes, the headlamps in the grille, the job board's frame in a rub
-- rail, and the joins of the bench, the workbench, the pegboard and the cargo crates). Each now
-- stands 0.03 or more proud of what it lies on, or stops short of it. Read by both builders of
-- the truck (Nights/Career/Base, Map/TruckLobby) and by Map/YardLook's pieces in its box, through
-- TruckLook.proud. false: every face where it was.
TruckLook.CLEAN_FACES = true
-- `new` with CLEAN_FACES on, `old` with it off.
function TruckLook.proud<T>(new: T, old: T): T
	return if TruckLook.CLEAN_FACES then new else old
end
-- The name down the box's sides ("": none). It is the depot's own name: the lobby's sign board
-- and the fence's site both read LATE SHIFT SUPPLY, so these are that firm's trucks.
TruckLook.NAME = "LATE SHIFT SUPPLY"

type Put = (
	name: string,
	size: Vector3,
	lcf: CFrame,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
) -> Part

local M = Enum.Material
local DECO = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }

local PAINT = Color3.fromRGB(178, 176, 168) -- (the trucks' old white)
local SEAM = Color3.fromRGB(140, 139, 133)
local TRIM = Color3.fromRGB(120, 122, 124)
local STEEL = Color3.fromRGB(92, 94, 98)
local DARK = Color3.fromRGB(34, 34, 36)
local STRIPE = Color3.fromRGB(150, 78, 44) -- a faded rust orange
local STRIPE_LOW = Color3.fromRGB(52, 60, 78) -- the navy line under it
local INK = Color3.fromRGB(52, 60, 78)
local AMBER = Color3.fromRGB(190, 120, 50)
local RED = Color3.fromRGB(150, 34, 28)
local PLATE = Color3.fromRGB(206, 202, 186)

-- The cargo box, as both builders have it: its sides' outer faces, front and rear edges, sill and top.
local BOX = { x = 4.8, z0 = -5.5, z1 = 11, y0 = 3.6, y1 = 12 }

local function upright(x: number, y: number, z: number): CFrame
	-- (a Cylinder's axis is its X: stood up)
	return CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(90))
end

function TruckLook.detail(put: Put)
	if not TruckLook.ON then
		return
	end
	local proud = TruckLook.proud
	-- (CLEAN_FACES: the stripes are 0.04 proud of the panel seams they cross, which they were 0.01
	-- proud of, and the name is over both.)
	local stripeT, stripeAt = proud(0.08, 0.04), proud(0.04, 0.03)
	local len, mid = BOX.z1 - BOX.z0, (BOX.z0 + BOX.z1) / 2
	local stripeLen = len - proud(0.62, 0.5) -- (...and stop short of the corner posts, 0.02 prouder still)
	for _, side in { -1, 1 } do
		local face = side * BOX.x
		-- The box's side: seams between its panels, the stripe, the name, the sill's markers.
		for _, z in { -1.4, 2.75, 6.9 } do
			put("Seam", Vector3.new(0.05, 7.6, 0.1), CFrame.new(face + side * 0.015, 7.8, z), SEAM, M.Metal, DECO)
		end
		put(
			"Stripe",
			Vector3.new(stripeT, 1.2, stripeLen),
			CFrame.new(face + side * stripeAt, 5.3, mid),
			STRIPE,
			M.SmoothPlastic,
			DECO
		)
		put(
			"Stripe",
			Vector3.new(stripeT, 0.22, stripeLen),
			CFrame.new(face + side * stripeAt, 4.45, mid),
			STRIPE_LOW,
			M.SmoothPlastic,
			DECO
		)
		if TruckLook.NAME ~= "" then
			local sign = put(
				"Livery",
				Vector3.new(0.04, 2.2, 11),
				CFrame.new(face + side * proud(0.07, 0.04), 8.7, mid),
				PAINT,
				M.SmoothPlastic,
				DECO
			)
			sign.Transparency = 1
			local gui = Instance.new("SurfaceGui")
			gui.Face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			gui.LightInfluence = 1
			gui.MaxDistance = 220
			gui.Parent = sign
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.Oswald
			label.TextScaled = true
			label.Text = TruckLook.NAME
			label.TextColor3 = INK
			label.TextTransparency = 0.18 -- (sun-faded)
			label.Parent = gui
		end
		for _, z in { BOX.z0 + 0.9, mid, BOX.z1 - 0.9 } do
			put(
				"Marker",
				Vector3.new(0.1, 0.22, 0.5),
				CFrame.new(face + side * 0.05, 3.95, z),
				AMBER,
				M.SmoothPlastic,
				DECO
			)
		end
		-- The back: a tail lamp and an indicator on each corner post.
		put(
			"TailLamp",
			Vector3.new(0.42, 1.0, 0.08),
			CFrame.new(side * 4.56, 4.4, BOX.z1 + 0.3),
			RED,
			M.SmoothPlastic,
			DECO
		)
		put(
			"TailLamp",
			Vector3.new(0.42, 0.45, 0.08),
			CFrame.new(side * 4.56, 5.25, BOX.z1 + 0.3),
			AMBER,
			M.SmoothPlastic,
			DECO
		)
		put(
			"Marker",
			Vector3.new(0.4, 0.2, 0.1),
			CFrame.new(side * 4.3, 11.75, BOX.z1 + 0.31),
			RED,
			M.SmoothPlastic,
			DECO
		)
		-- Under the box: a guard rail between the axles, on two hangers.
		put("GuardRail", Vector3.new(0.16, 0.16, 5.4), CFrame.new(side * 4.62, 1.95, 0.4), TRIM, M.Metal, DECO)
		for _, z in { -2.1, 2.9 } do
			-- (CLEAN_FACES: the hangers' inner faces were in the skirt's.)
			put(
				"GuardRail",
				Vector3.new(0.14, 1.3, 0.14),
				CFrame.new(side * proud(4.66, 4.62), 2.6, z),
				TRIM,
				M.Metal,
				DECO
			)
		end
		-- The outer wheels: a rim round the hub, a cap on it.
		for _, w in { { -9.8, 4.1 }, { 5.5, 4.75 }, { 8.8, 4.75 } } do
			local z, outer = w[1], w[2]
			put("Rim", Vector3.new(0.06, 2.5, 2.5), CFrame.new(side * (outer + 0.615), 1.7, z), STEEL, M.Metal, {
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
			})
			put("HubCap", Vector3.new(0.2, 0.62, 0.62), CFrame.new(side * (outer + 0.72), 1.7, z), DARK, M.Metal, {
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
			})
		end
		-- The cab: its door's seams, a step, a flare over the wheel, an indicator on the bumper.
		for _, z in { -6.9, -11.95 } do
			put("DoorSeam", Vector3.new(0.04, 4.6, 0.08), CFrame.new(side * 4.51, 6.1, z), DARK, M.SmoothPlastic, DECO)
		end
		put(
			"DoorSeam",
			Vector3.new(0.04, 0.08, 5.05),
			CFrame.new(side * 4.51, 3.84, -9.43),
			DARK,
			M.SmoothPlastic,
			DECO
		)
		put("Step", Vector3.new(0.75, 0.22, 1.7), CFrame.new(side * 4.8, 2.75, -7.6), DARK, M.DiamondPlate, DECO)
		-- (CLEAN_FACES: the flare's underside was in the cab's.)
		put(
			"Fender",
			Vector3.new(0.55, 0.3, 4.3),
			CFrame.new(side * 4.62, proud(3.59, 3.55), -9.8),
			DARK,
			M.SmoothPlastic,
			DECO
		)
		put("Indicator", Vector3.new(1.0, 0.3, 0.1), CFrame.new(side * 3.5, 2.45, -14.12), AMBER, M.SmoothPlastic, DECO)
	end
	-- Clearance lamps over the back, a plate on the bumper.
	for _, x in { -0.7, 0, 0.7 } do
		put("Marker", Vector3.new(0.4, 0.2, 0.1), CFrame.new(x, 11.75, BOX.z1 + 0.31), RED, M.SmoothPlastic, DECO)
	end
	put("Plate", Vector3.new(1.5, 0.5, 0.06), CFrame.new(3.4, 2.2, BOX.z1 + 0.34), PLATE, M.SmoothPlastic, DECO)
	-- A tool box under the right side, opposite the tank.
	put("ToolBox", Vector3.new(1.5, 1.3, 2.8), CFrame.new(4.0, 2.45, -3.9), DARK, M.Metal, DECO)
	put("ToolBox", Vector3.new(0.06, 0.16, 2.3), CFrame.new(4.78, 2.75, -3.9), TRIM, M.Metal, DECO)
	-- The cab's nose: bars across the grille, a plate.
	for _, y in { 3.15, 3.6, 4.05 } do
		put("GrilleBar", Vector3.new(6.2, 0.12, 0.1), CFrame.new(0, y, -13.76), TRIM, M.Metal, DECO)
	end
	put("Plate", Vector3.new(1.6, 0.7, 0.06), CFrame.new(0, 2.3, -14.13), PLATE, M.SmoothPlastic, DECO)
	-- Over the windscreen a visor, on the roof a wind deflector up to the box's height.
	put(
		"Visor",
		Vector3.new(8.7, 0.22, 1.15),
		CFrame.new(0, 8.86, -13.05) * CFrame.Angles(math.rad(-14), 0, 0),
		DARK,
		M.SmoothPlastic,
		DECO
	)
	local rise, run = 2.7, 5.2
	put(
		"Deflector",
		Vector3.new(8.5, 0.22, math.sqrt(rise * rise + run * run)),
		CFrame.new(0, 9.0 + rise / 2 + 0.1, -11.9 + run / 2) * CFrame.Angles(-math.atan2(rise, run), 0, 0), -- (its back end up)
		PAINT,
		M.SmoothPlastic,
		DECO
	)
	for _, x in { -3.2, 3.2 } do
		put(
			"DeflectorStay",
			Vector3.new(0.16, rise - 0.2, 0.16),
			CFrame.new(x, 9.0 + (rise - 0.2) / 2, -7.0),
			TRIM,
			M.Metal,
			DECO
		)
	end
	-- The exhaust: a stack up the back of the cab, on the tank's side.
	put("Exhaust", Vector3.new(9.2, 0.5, 0.5), upright(-3.7, 3.6 + 4.6, -5.93), TRIM, M.Metal, {
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	put("ExhaustShield", Vector3.new(0.75, 2.6, 0.2), CFrame.new(-3.7, 7.2, -6.2), DARK, M.DiamondPlate, DECO)
end

return TruckLook
