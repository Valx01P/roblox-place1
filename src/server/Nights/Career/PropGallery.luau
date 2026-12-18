-- ModuleScript → Server.Nights.Career.PropGallery
-- Studio only: every kind of furniture and fitting the houses are furnished with, stood in rows
-- to look at and to photograph (the loot has Career/LootGallery; this is the same for what the
-- loot stands on). A closed room 500 studs over wherever you stand, as dark as a house inside:
-- each kind stands on the floor on the footprint a room gives it, its back to the wall, under a
-- plate with its name, the look it wears and what it is made of.
--
--   night props [lit | dark | old | old,dark] [kind,kind,...]   build it (all kinds, or just those)
--               lit: the room's own lamps. dark: none, and torches like the flashlight's.
--               old: every kind as it was before Shared.CareerLooks' NEW_HOUSE_PROPS (the builds
--               of Neighborhood/FurnitureDetail), whatever the switch says.
--   night props go      stand in it
--   night props clear   take it away
--   night props list    the kinds, one a line: the look each wears, its parts and triangles
--
-- Returns what tools/studio/prop_gallery.py needs to photograph it: each sheet's middle and box,
-- and the kinds on it. Nothing here runs unless the debug hook calls it, and nothing it builds is
-- in a house: the pieces are made by the houses' own builders, into this room.

local Furniture = require(script.Parent.Neighborhood.Furniture)

local Gallery = {}

local UP = 500 -- studs over the player
local ROOM_H = 13
local ROOM_FRONT = 34 -- studs of floor in front of the pieces (the camera's)
local SHEET_W = 30 -- studs of wall to a sheet, at the most
local MARGIN = 1.4 -- studs between pieces
local GAP = 8 -- studs between sheets
local DEPTH = 9 -- how far out from the wall a sheet's pieces may stand
local PLATE_Y = 9.3 -- the plates' height on the wall
local WALL = Color3.fromRGB(150, 146, 136)
local FLOOR = Color3.fromRGB(104, 100, 94)
local PLATE = Color3.fromRGB(24, 24, 26)
local TEXT = Color3.fromRGB(236, 230, 214)
local DIM = Color3.fromRGB(170, 164, 150)
local TORCH = Color3.fromRGB(255, 206, 150) -- (client Avatar's LIGHT_COLOR)
-- { angle, range, brightness, shadows }: client Avatar's LAYERS (near, spill, throw).
local TORCH_LAYERS = { { 150, 12, 1.8, false }, { 100, 30, 1.2, true }, { 45, 60, 1.1, true } }
local TORCH_BACK = 11 -- studs in front of the wall a torch is held
local TORCH_SPAN = 10 -- studs of wall to a torch

local function box(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function text(parent: Instance, y: number, h: number, str: string, color: Color3, bold: boolean)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.new(0, 6, y, 0)
	t.Size = UDim2.new(1, -12, h, 0)
	t.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	t.Text = str
	t.TextColor3 = color
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Parent = parent
end

local function plate(parent: Instance, cf: CFrame, w: number, title: string, under: string)
	local p = box(parent, Vector3.new(w, 1.1, 0.06), cf, PLATE, Enum.Material.SmoothPlastic)
	p.Name = "Plate"
	p.CanCollide = false
	p.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 90
	gui.LightInfluence = 0 -- (read in the dark too)
	gui.Parent = p
	text(gui, 0.04, 0.5, title, TEXT, true)
	text(gui, 0.56, 0.4, under, DIM, false)
end

local function folder(): Folder?
	local f = workspace:FindFirstChild("PropGallery")
	return if f and f:IsA("Folder") then f else nil
end

local function clear()
	local f = folder()
	if f then
		f:Destroy()
	end
end

local function setMode(f: Folder, dark: boolean)
	f:SetAttribute("Mode", if dark then "dark" else "lit")
	for _, d in f:GetDescendants() do
		if d:IsA("Light") and d:GetAttribute("Gallery") then
			d.Enabled = (d:GetAttribute("Torch") == true) == dark
		end
	end
end

-- What a stood piece is made of: its look ("mesh": a generated mesh of ours, "store": a Creator
-- Store model, "build": parts put together in code), its parts, and its triangles where the
-- templates say (a part build's are not counted: a block is 12, a cylinder some 100).
local function madeOf(f: Instance): (string, number, number)
	local parts, meshes, tris = 0, 0, 0
	local mesh, built = false, false
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d:IsA("MeshPart") then
				meshes += 1
			end
		end
		if d:IsA("Model") then
			local look = d:GetAttribute("PropLook")
			if look == "build" then
				built = true
			elseif look ~= nil then
				mesh = true
			end
			local n = d:GetAttribute("Triangles")
			if typeof(n) == "number" then
				tris += n
			end
		end
	end
	local look = if mesh then "mesh" elseif built then "build" elseif meshes > 0 then "store" else "parts"
	return look, parts, tris
end

local function describe(look: string, parts: number, tris: number): string
	local s = string.format("%s  ·  %d part%s", look, parts, if parts == 1 then "" else "s")
	if tris > 0 then
		s ..= string.format("  ·  %d tris", tris)
	end
	return s
end

type Stand = { kind: string, name: string, w: number, d: number, h: number, opts: { [string]: any }? }

-- One piece into its own folder at `cf`, by the builders in force (or the ones before the switch).
local function stand(f: Instance, it: Stand, cf: CFrame, old: boolean): (string, number, number)
	local builders = if old then Furniture.before else Furniture.builders
	local build = builders[it.kind]
	local own = Instance.new("Folder")
	own.Name = it.name
	own.Parent = f
	if not build then
		return "?", 0, 0
	end
	local opts = table.clone(it.opts or {})
	local ok, err = pcall(build, own, cf, Random.new(7), opts)
	if not ok then
		warn("[PropGallery] " .. it.name .. ": " .. tostring(err))
		return "?", 0, 0
	end
	return madeOf(own)
end

local function wanted(only: string?): { Stand }
	local want: { [string]: boolean }? = nil
	if only and only ~= "" then
		want = {}
		for id in string.gmatch(only, "[^,%s]+") do
			want[string.lower(id)] = true
		end
	end
	local list: { Stand } = {}
	for _, it in Furniture.gallery() do
		if not want or want[string.lower(it.name)] or want[it.kind] then
			table.insert(list, it)
		end
	end
	return list
end

local function build(player: Player, mode: string, only: string?): any
	clear()
	local old = string.find(mode, "old", 1, true) ~= nil
	local dark = string.find(mode, "dark", 1, true) ~= nil
	local c = player.Character
	local at = if c then c:GetPivot().Position else Vector3.zero
	local origin = CFrame.new(math.floor(at.X), math.floor(at.Y) + UP, math.floor(at.Z))
	local f = Instance.new("Folder")
	f.Name = "PropGallery"
	f:SetAttribute("Origin", origin)
	f.Parent = workspace
	-- Sheets: the kinds in order, as many to a sheet as its wall holds.
	local sheets: { any } = {}
	local x0 = 0
	local cur: { any }? = nil
	local function close()
		local s = cur
		if not s then
			return
		end
		local width = s.used
		-- (the picture's box: from the floor to over the plates)
		local high = PLATE_Y + 1.5
		local mid = origin * CFrame.new(x0 + width / 2, high / 2 - 0.3, -DEPTH / 2)
		table.insert(sheets, {
			name = string.format("P%d", #sheets + 1),
			x = mid.Position.X,
			y = mid.Position.Y,
			z = mid.Position.Z,
			w = width + 1,
			h = high,
			d = DEPTH,
			front = math.max(s.tall, 3) + 0.5,
			ids = table.concat(s.ids, ","),
		})
		-- Lit: two soft lamps and one that casts shadows. Dark: a torch to every TORCH_SPAN studs.
		local function holder(name: string, cf: CFrame): Part
			local p = box(f, Vector3.new(0.2, 0.2, 0.2), cf, WALL, Enum.Material.SmoothPlastic)
			p.Name = name
			p.Transparency = 1
			p.CanCollide = false
			p.CanQuery = false
			p.CastShadow = false
			return p
		end
		for i, dx in { -width / 4, width / 4, 0 } do
			local key = i == 3
			local l = Instance.new("PointLight")
			l.Range = 48
			l.Brightness = if key then 0.75 else 0.32
			l.Shadows = key
			l.Color = Color3.fromRGB(255, 244, 228)
			l:SetAttribute("Gallery", true)
			l.Parent = holder(
				"Lamp",
				origin * CFrame.new(x0 + width / 2 + dx, if key then 11.5 else 10, if key then -17 else -12)
			)
		end
		local n = math.max(1, math.floor(width / TORCH_SPAN + 0.5))
		for i = 1, n do
			local x = x0 + (i - 0.5) * width / n
			local eye = origin * CFrame.new(x, 5.5, -TORCH_BACK - DEPTH / 2)
			local aim = origin * CFrame.new(x, 2.5, -1.5)
			local torch = holder("Torch", CFrame.lookAt(eye.Position, aim.Position))
			for _, layer in TORCH_LAYERS do
				local l = Instance.new("SpotLight")
				l.Face = Enum.NormalId.Front
				l.Angle = layer[1]
				l.Range = layer[2]
				l.Brightness = layer[3]
				l.Shadows = layer[4]
				l.Color = TORCH
				l:SetAttribute("Torch", true)
				l:SetAttribute("Gallery", true)
				l.Parent = torch
			end
		end
		x0 += width + GAP
		cur = nil
	end
	local rows: { string } = {}
	for _, it in wanted(only) do
		local cell = it.w + MARGIN
		if cur and cur.used + cell > SHEET_W then
			close()
		end
		cur = cur or { used = 0, tall = 0, ids = {} }
		local s = cur :: any
		local x = x0 + s.used + cell / 2
		-- (its back to the wall at z = 0, its front toward -Z, where the camera is)
		local cf = origin * CFrame.new(x, 0, -it.d / 2 - 0.05)
		local look, parts, tris = stand(f, it, cf, old)
		plate(
			f,
			origin * CFrame.new(x, PLATE_Y, -0.04),
			math.max(cell - 0.3, 2.2),
			it.name,
			describe(look, parts, tris)
		)
		table.insert(rows, string.format("%-14s %s", it.name, describe(look, parts, tris)))
		table.insert(s.ids, it.name)
		s.used += cell
		s.tall = math.max(s.tall, it.h)
		task.wait()
	end
	close()
	-- The room round them: shut, so no sky light gets in (a house at night).
	local lx0, lx1 = -GAP, math.max(x0, GAP)
	local z0, z1 = -ROOM_FRONT, 0
	local cx, cz = (lx0 + lx1) / 2, (z0 + z1) / 2
	local lx, lz = lx1 - lx0, z1 - z0
	local plaster = Enum.Material.SmoothPlastic
	box(f, Vector3.new(lx + 2, 1, lz + 2), origin * CFrame.new(cx, -0.5, cz), FLOOR, Enum.Material.Concrete).Name =
		"Floor"
	box(f, Vector3.new(lx + 2, 1, lz + 2), origin * CFrame.new(cx, ROOM_H + 0.5, cz), WALL, plaster).Name = "Ceiling"
	box(f, Vector3.new(lx + 2, ROOM_H, 1), origin * CFrame.new(cx, ROOM_H / 2, z1 + 0.5), WALL, plaster).Name = "Wall"
	box(f, Vector3.new(lx + 2, ROOM_H, 1), origin * CFrame.new(cx, ROOM_H / 2, z0 - 0.5), WALL, plaster).Name = "Wall"
	box(f, Vector3.new(1, ROOM_H, lz + 2), origin * CFrame.new(lx0 - 0.5, ROOM_H / 2, cz), WALL, plaster).Name = "Wall"
	box(f, Vector3.new(1, ROOM_H, lz + 2), origin * CFrame.new(lx1 + 0.5, ROOM_H / 2, cz), WALL, plaster).Name = "Wall"
	-- (a piece's own lamp, the floor lamp's and the lantern's, stays as it is in both modes)
	setMode(f, dark)
	return { mode = f:GetAttribute("Mode"), old = old, count = #rows, sheets = sheets, rows = rows }
end

function Gallery.run(player: Player, what: any, arg: any): any
	local w = string.lower(tostring(what or "lit"))
	-- (`night career props "lit armchair,washer"`: one argument, the kinds after the mode)
	if arg == nil then
		local first, rest = string.match(w, "^(%S+)%s+(.+)$")
		if first then
			w, arg = first, rest
		end
	end
	if w == "clear" then
		clear()
		return "cleared"
	elseif w == "go" then
		local f = folder()
		local origin = f and f:GetAttribute("Origin")
		local c = player.Character
		if typeof(origin) ~= "CFrame" or not c then
			return "no gallery (night props lit)"
		end
		c:PivotTo(origin * CFrame.new(8, 4, -16))
		return "in the gallery"
	elseif w == "list" then
		local scratch = Instance.new("Folder")
		local rows = {}
		for _, it in wanted(if typeof(arg) == "string" then arg else nil) do
			local look, parts, tris = stand(scratch, it, CFrame.new(0, 0, 0), false)
			local was, wasParts = stand(scratch, it, CFrame.new(0, 0, 0), true)
			table.insert(
				rows,
				string.format("%-14s %-34s was %s, %d parts", it.name, describe(look, parts, tris), was, wasParts)
			)
		end
		scratch:Destroy()
		return table.concat(rows, "\n")
	end
	return build(player, w, if typeof(arg) == "string" then arg else nil)
end

return Gallery
