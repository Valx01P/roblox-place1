-- ModuleScript → Server.Nights.Career.LootGallery
-- Studio only: every kind of loot at once, to look at and to photograph (docs/LOOT-MODELS.md: the
-- review step). A closed room 500 studs over wherever you stand, so it's as dark as a house inside:
-- the kinds stand on stepped shelves, a sheet for each size class (S, M, L: as many as it takes),
-- each with a plate under it (its id, size class and base value; its name; which look it wears).
--
--   night gallery [lit | dark | old | old,dark] [Id,Id,...]   build it (all kinds, or just those)
--                 lit: the room's own lamps. dark: none, and at each sheet a torch like the
--                 flashlight's (client Avatar's layers). old: every kind in its old build
--                 (Loot.spawnAt's opts.look = "old"), whatever the switch says.
--   night gallery go      stand in it (walk about, pick things up: they're real loot)
--   night gallery clear   take it away
--
-- Returns what tools/studio/loot_gallery.py needs to photograph it: each sheet's middle, width and
-- height, and the ids on it. Nothing here runs unless the debug hook calls it.

local Gallery = {}

type Class = { cell: number, rise: number, depth: number, cols: number, rows: number, plate: number }
-- A sheet's grid by size class: cell width, a shelf's height over the one in front, its depth,
-- how tall its plates are.
local CLASSES: { [string]: Class } = {
	S = { cell = 2.4, rise = 1.9, depth = 1.8, cols = 6, rows = 3, plate = 0.62 },
	M = { cell = 3.6, rise = 2.7, depth = 2.4, cols = 5, rows = 3, plate = 0.8 },
	L = { cell = 6.6, rise = 5.8, depth = 4.4, cols = 4, rows = 2, plate = 1.2 },
}
local ORDER = { "S", "M", "L" }
local FIRST = 1.1 -- the front shelf's height
local GAP = 6 -- studs between sheets
local UP = 500 -- studs over the player
local ROOM_H = 20
local ROOM_FRONT = 30 -- studs of floor in front of the shelves (the camera's)
local SHELF = Color3.fromRGB(104, 76, 52)
local WALL = Color3.fromRGB(146, 138, 124)
local FLOOR = Color3.fromRGB(86, 64, 46)
local PLATE = Color3.fromRGB(24, 24, 26)
local TEXT = Color3.fromRGB(236, 230, 214)
local DIM = Color3.fromRGB(170, 164, 150)
local TORCH = Color3.fromRGB(255, 206, 150) -- (client Avatar's LIGHT_COLOR)
-- { angle, range, brightness, shadows }: client Avatar's LAYERS (near, spill, throw).
local TORCH_LAYERS = { { 150, 12, 1.8, false }, { 100, 30, 1.2, true }, { 45, 60, 1.1, true } }
local TORCH_BACK = 7 -- studs in front of a sheet a torch is held (about how near you'd stand)
local TORCH_SPAN = 8 -- studs of shelf to a torch
local LAMP_FILL, LAMP_KEY = 0.3, 0.7 -- the lit room's lamps (brighter washes pale things out)

local function money(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return "$" .. out
end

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

-- The plate under a kind: "Id   S  $40" over its name and the look it wears.
local function plate(parent: Instance, cf: CFrame, size: Vector2, kind: any, look: string)
	local p = box(parent, Vector3.new(size.X, size.Y, 0.06), cf, PLATE, Enum.Material.SmoothPlastic)
	p.Name = "Plate"
	p.CanCollide = false
	p.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 120
	gui.LightInfluence = 0 -- (read in the dark too)
	gui.Parent = p
	text(gui, 0.04, 0.5, string.format("%s   %s  %s", kind.id, kind.size, money(kind.value)), TEXT, true)
	text(gui, 0.56, 0.4, string.format("%s  ·  %s", kind.name, look), DIM, false)
end

local function folder(): Folder?
	local f = workspace:FindFirstChild("LootGallery")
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
		if d:IsA("Light") then
			d.Enabled = (d:GetAttribute("Torch") == true) == dark
		end
	end
end

-- One sheet of kinds of one class, its left end at `x0`: shelves, plates, the loot, its lamps
-- and its torch. Returns what the photographer needs.
local function sheet(Loot: any, f: Folder, origin: CFrame, x0: number, c: Class, kinds: { any }, old: boolean): any
	local width = c.cols * c.cell
	local rows = math.ceil(#kinds / c.cols)
	local ids = {}
	for r = 0, rows - 1 do
		local top = FIRST + r * c.rise
		local shelf = box(
			f,
			Vector3.new(width + 0.6, top, c.depth),
			origin * CFrame.new(x0 + width / 2, top / 2, r * c.depth + c.depth / 2),
			SHELF,
			Enum.Material.Wood
		)
		shelf.Name = "Shelf"
		for i = 1, c.cols do
			local kind = kinds[r * c.cols + i]
			if not kind then
				break
			end
			local x = x0 + (i - 0.5) * c.cell
			local at = origin * CFrame.new(x, top, r * c.depth + c.depth * 0.55)
			local ok, m =
				pcall(Loot.spawnAt, kind.id, at, { heist = false, parent = f, look = if old then "old" else nil })
			if not ok then
				warn("[LootGallery] " .. kind.id .. ": " .. tostring(m))
			end
			local look = if not ok
				then "?"
				elseif typeof(Loot.lookOf) == "function" then Loot.lookOf(kind.id, old)
				else "parts"
			local size = Vector2.new(c.cell - 0.25, c.plate)
			plate(f, origin * CFrame.new(x, top - 0.05 - c.plate / 2, r * c.depth - 0.04), size, kind, look)
			table.insert(ids, kind.id)
		end
		task.wait()
	end
	local height = FIRST + (rows - 1) * c.rise + c.rise
	local deep = rows * c.depth
	local mid = origin * CFrame.new(x0 + width / 2, height / 2, deep / 2)
	local function holder(name: string, cf: CFrame): Part
		local p = box(f, Vector3.new(0.2, 0.2, 0.2), cf, WALL, Enum.Material.SmoothPlastic)
		p.Name = name
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		return p
	end
	-- Lit: two soft lamps in front and above, and one that casts shadows (so shapes read).
	for i, dx in { -width / 4, width / 4, 0 } do
		local key = i == 3
		local at = origin * CFrame.new(x0 + width / 2 + dx, height + (if key then 5 else 3), if key then -9 else -5)
		local l = Instance.new("PointLight")
		l.Range = 44
		l.Brightness = if key then LAMP_KEY else LAMP_FILL
		l.Shadows = key
		l.Color = Color3.fromRGB(255, 244, 228)
		l.Parent = holder("Lamp", at)
	end
	-- Dark: torches held TORCH_BACK studs in front and a little above, one to every TORCH_SPAN
	-- studs of shelf (one alone leaves the ends of a sheet black).
	local n = math.max(1, math.floor(width / TORCH_SPAN + 0.5))
	for i = 1, n do
		local x = x0 + (i - 0.5) * width / n
		local eye = origin * CFrame.new(x, height + 1.5, -TORCH_BACK)
		local aim = origin * CFrame.new(x, height * 0.4, deep / 2)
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
			l.Parent = torch
		end
	end
	-- (x, y, z: the middle of its box; w, h, d: the box; front: how high its front shelf's things reach)
	return {
		x = mid.Position.X,
		y = mid.Position.Y,
		z = mid.Position.Z,
		w = width + 1.2,
		h = height,
		d = deep,
		front = FIRST + c.rise,
		ids = table.concat(ids, ","),
	}
end

local function build(Loot: any, player: Player, mode: string, only: string?): any
	clear()
	local old = string.find(mode, "old", 1, true) ~= nil
	local dark = string.find(mode, "dark", 1, true) ~= nil
	local want: { [string]: boolean }? = nil
	if only and only ~= "" then
		want = {}
		for id in string.gmatch(only, "[^,%s]+") do
			want[id] = true
		end
	end
	local byClass: { [string]: { any } } = { S = {}, M = {}, L = {} }
	for _, k in Loot.CATALOGUE do
		if (not want or want[k.id]) and byClass[k.size] then
			table.insert(byClass[k.size], k)
		end
	end
	local c = player.Character
	local at = if c then c:GetPivot().Position else Vector3.zero
	local origin = CFrame.new(math.floor(at.X), math.floor(at.Y) + UP, math.floor(at.Z))
	local f = Instance.new("Folder")
	f.Name = "LootGallery"
	f:SetAttribute("Origin", origin)
	f.Parent = workspace
	local sheets = {}
	local x = 0
	local deepest = 0
	for _, size in ORDER do
		local cls = CLASSES[size]
		local list = byClass[size]
		local per = cls.cols * cls.rows
		local n = 0
		for i = 1, #list, per do
			n += 1
			local s = sheet(Loot, f, origin, x, cls, table.move(list, i, math.min(#list, i + per - 1), 1, {}), old)
			s.name = string.format("%s%d", size, n)
			table.insert(sheets, s)
			x += cls.cols * cls.cell + GAP
			deepest = math.max(deepest, cls.rows * cls.depth)
		end
	end
	-- The room round them: shut, so no sky light gets in (a house at night).
	local x0, x1 = -GAP, math.max(x, GAP)
	local z0, z1 = -ROOM_FRONT, deepest
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local lx, lz = x1 - x0, z1 - z0
	local plaster = Enum.Material.SmoothPlastic
	box(f, Vector3.new(lx + 2, 1, lz + 2), origin * CFrame.new(cx, -0.5, cz), FLOOR, Enum.Material.WoodPlanks).Name =
		"Floor"
	box(f, Vector3.new(lx + 2, 1, lz + 2), origin * CFrame.new(cx, ROOM_H + 0.5, cz), WALL, plaster).Name = "Ceiling"
	box(f, Vector3.new(lx + 2, ROOM_H, 1), origin * CFrame.new(cx, ROOM_H / 2, z1 + 0.5), WALL, plaster).Name = "Wall"
	box(f, Vector3.new(lx + 2, ROOM_H, 1), origin * CFrame.new(cx, ROOM_H / 2, z0 - 0.5), WALL, plaster).Name = "Wall"
	box(f, Vector3.new(1, ROOM_H, lz + 2), origin * CFrame.new(x0 - 0.5, ROOM_H / 2, cz), WALL, plaster).Name = "Wall"
	box(f, Vector3.new(1, ROOM_H, lz + 2), origin * CFrame.new(x1 + 0.5, ROOM_H / 2, cz), WALL, plaster).Name = "Wall"
	setMode(f, dark)
	local count = 0
	for _, s in sheets do
		for _ in string.gmatch(s.ids, "[^,]+") do
			count += 1
		end
	end
	return { mode = f:GetAttribute("Mode"), old = old, count = count, sheets = sheets }
end

function Gallery.run(Loot: any, player: Player, what: any, arg: any): any
	local w = string.lower(tostring(what or "lit"))
	if w == "clear" then
		clear()
		return "cleared"
	elseif w == "go" then
		local f = folder()
		local origin = f and f:GetAttribute("Origin")
		local c = player.Character
		if typeof(origin) ~= "CFrame" or not c then
			return "no gallery (night gallery lit)"
		end
		c:PivotTo(origin * CFrame.new(8, 4, -8) * CFrame.Angles(0, math.pi, 0))
		return "in the gallery"
	end
	return build(Loot, player, w, if typeof(arg) == "string" then arg else nil)
end

return Gallery
