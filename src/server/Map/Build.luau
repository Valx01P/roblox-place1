-- Small helpers for constructing the map out of anchored parts.

local Build = {}

local PART_DEFAULTS = {
	Anchored = true,
	TopSurface = Enum.SurfaceType.Smooth,
	BottomSurface = Enum.SurfaceType.Smooth,
	CastShadow = true,
}

-- Creates an instance, applies props (Parent last), returns it.
function Build.new(className: string, props: { [string]: any }?): any
	local inst = Instance.new(className)
	if inst:IsA("BasePart") then
		for k, v in PART_DEFAULTS do
			(inst :: any)[k] = v
		end
	end
	local parent = nil
	if props then
		for k, v in props do
			if k == "Parent" then
				parent = v
			elseif k == "Children" then
				for _, child in v do
					child.Parent = inst
				end
			else
				(inst :: any)[k] = v
			end
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Build.part(props: { [string]: any }): Part
	return Build.new("Part", props)
end

-- Axis-aligned block from two opposite corners.
function Build.block(parent: Instance, min: Vector3, max: Vector3, props: { [string]: any }?): Part
	local size = Vector3.new(math.abs(max.X - min.X), math.abs(max.Y - min.Y), math.abs(max.Z - min.Z))
	local p = Build.part(props or {})
	p.Size = size
	p.CFrame = CFrame.new((min + max) / 2)
	p.Parent = parent
	return p
end

function Build.folder(name: string, parent: Instance): Folder
	local f = parent:FindFirstChild(name)
	if f then
		return f :: Folder
	end
	return Build.new("Folder", { Name = name, Parent = parent })
end

function Build.model(name: string, parent: Instance): Model
	return Build.new("Model", { Name = name, Parent = parent })
end

export type Opening = {
	at: number, -- distance along the wall from its start to the opening's center
	width: number,
	bottom: number, -- height above the wall base
	top: number,
	glass: boolean?,
	boarded: boolean?,
}

export type WallOptions = {
	baseY: number,
	height: number,
	thickness: number?,
	material: Enum.Material?,
	color: Color3?,
	openings: { Opening }?,
	name: string?,
}

-- Builds an axis-aligned wall between two XZ points (Vector2 x=X, y=Z), cutting the
-- requested door/window openings out of it. Returns the created parts.
function Build.wall(parent: Instance, a: Vector2, b: Vector2, opts: WallOptions): { Part }
	local thickness = opts.thickness or 1
	local alongX = math.abs(a.Y - b.Y) < 1e-3
	local startV, endV = a, b
	if (alongX and a.X > b.X) or (not alongX and a.Y > b.Y) then
		startV, endV = b, a
	end
	local length = (endV - startV).Magnitude
	local dir = (endV - startV).Unit
	local parts = {}

	local function piece(s0: number, s1: number, y0: number, y1: number, material, color, transparency)
		if s1 - s0 < 0.05 or y1 - y0 < 0.05 then
			return nil
		end
		local center = startV + dir * ((s0 + s1) / 2)
		local size
		if alongX then
			size = Vector3.new(s1 - s0, y1 - y0, thickness)
		else
			size = Vector3.new(thickness, y1 - y0, s1 - s0)
		end
		local p = Build.part({
			Name = opts.name or "Wall",
			Size = size,
			CFrame = CFrame.new(center.X, opts.baseY + (y0 + y1) / 2, center.Y),
			Material = material,
			Color = color,
			Transparency = transparency or 0,
			Parent = parent,
		})
		table.insert(parts, p)
		return p
	end

	local material = opts.material or Enum.Material.Plaster
	local color = opts.color or Color3.fromRGB(150, 150, 135)
	local openings = table.clone(opts.openings or {})
	table.sort(openings, function(x, y)
		return x.at < y.at
	end)

	local cursor = 0
	for _, o in openings do
		local s0 = math.clamp(o.at - o.width / 2, 0, length)
		local s1 = math.clamp(o.at + o.width / 2, 0, length)
		piece(cursor, s0, 0, opts.height, material, color)
		piece(s0, s1, 0, o.bottom, material, color)
		piece(s0, s1, o.top, opts.height, material, color)
		if o.glass then
			local g = piece(s0, s1, o.bottom, o.top, Enum.Material.Glass, Color3.fromRGB(40, 50, 60), 0.55)
			if g then
				g.Name = "Window"
				g.CastShadow = false
			end
		end
		if o.boarded then
			-- A few rough planks nailed across the opening.
			local mid = startV + dir * ((s0 + s1) / 2)
			local h0, h1 = opts.baseY + o.bottom, opts.baseY + o.top
			for i = 1, 3 do
				local y = h0 + (h1 - h0) * (i / 4)
				local tilt = math.rad(math.random(-14, 14))
				local cf = CFrame.new(mid.X, y, mid.Y)
				if not alongX then
					cf *= CFrame.Angles(0, math.pi / 2, 0)
				end
				cf *= CFrame.Angles(0, 0, tilt)
				Build.part({
					Name = "Plank",
					Size = Vector3.new(o.width + 1.2, 0.9, 0.3),
					CFrame = cf * CFrame.new(0, 0, -thickness / 2 - 0.2),
					Material = Enum.Material.WoodPlanks,
					Color = Color3.fromRGB(95, 70, 48),
					Parent = parent,
				})
				Build.part({
					Name = "Plank",
					Size = Vector3.new(o.width + 1.2, 0.9, 0.3),
					CFrame = cf * CFrame.new(0, 0, thickness / 2 + 0.2),
					Material = Enum.Material.WoodPlanks,
					Color = Color3.fromRGB(95, 70, 48),
					Parent = parent,
				})
			end
		end
		cursor = s1
	end
	piece(cursor, length, 0, opts.height, material, color)
	return parts
end

-- A surface label (signs, chalkboard writing). Face defaults to Front.
function Build.label(part: BasePart, text: string, props: { [string]: any }?): SurfaceGui
	local gui = Build.new("SurfaceGui", {
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40,
		LightInfluence = 1,
		Parent = part,
	})
	local label = Build.new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = text,
		TextScaled = true,
		Font = Enum.Font.SpecialElite,
		TextColor3 = Color3.fromRGB(230, 230, 220),
		Parent = gui,
	})
	if props then
		for k, v in props do
			if k == "Face" or k == "LightInfluence" or k == "PixelsPerStud" then
				(gui :: any)[k] = v
			else
				(label :: any)[k] = v
			end
		end
	end
	return gui
end

-- Rotates a model-less group of parts: helper to place a CFrame relative to an origin.
function Build.at(origin: CFrame, x: number, y: number, z: number): CFrame
	return origin * CFrame.new(x, y, z)
end

return Build
