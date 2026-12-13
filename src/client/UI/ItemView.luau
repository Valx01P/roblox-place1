-- ModuleScript → Client.UI.ItemView
-- An item's own model as its picture, wherever it has no uploaded image (Config.IconImages): the
-- hotbar's square, the store's row and page, the buy card, the lobby's shop, Career's inventory.
-- (As Career's loot, client Career/LootView: the thing itself, not a photo of it.)
-- server/Gun puts a still copy of the model in ReplicatedStorage.ItemModels.<Id> (the gun's own
-- frame: barrel along -Z, up +Y). It's shown from its right side and a little above, the barrel
-- to the right and tipped up, fitted to the frame.
--   ItemView.has(id) -> boolean                   is there a model to show for it?
--   ItemView.set(holder, id?, dim?) -> boolean    show `id` in `holder` (nil, or no model: clear
--                                                 it); `dim` 0..1 fades it (not yours yet).
--                                                 True if it's showing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemView = {}

local FOLDER = "ItemModels"
local FOV = 24
local VIEW_DIR = Vector3.new(1, 0.2, -0.22).Unit -- (from its right, a little above and ahead)
local TIP = math.rad(16) -- the barrel's tip up, across the square
local FILL = 0.8 -- (of the bounding sphere's fit: tighter, a long thing fills more of the square)

local function template(id: string?): Model?
	if not id or id == "" then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(FOLDER)
	local tpl = folder and folder:FindFirstChild(id)
	return if tpl and tpl:IsA("Model") then tpl else nil
end

function ItemView.has(id: string?): boolean
	return template(id) ~= nil
end

local function viewOf(holder: GuiObject): ViewportFrame
	local v = holder:FindFirstChild("ItemView")
	if v and v:IsA("ViewportFrame") then
		return v
	end
	local vf = Instance.new("ViewportFrame")
	vf.Name = "ItemView"
	vf.Size = UDim2.fromScale(1, 1)
	vf.BackgroundTransparency = 1
	vf.Ambient = Color3.fromRGB(150, 150, 156)
	vf.LightColor = Color3.fromRGB(255, 248, 236)
	vf.LightDirection = Vector3.new(-0.7, -1, 0.5) -- (from over the viewer's shoulder)
	vf.ZIndex = holder.ZIndex
	local cam = Instance.new("Camera")
	cam.FieldOfView = FOV
	cam.Parent = vf
	vf.CurrentCamera = cam
	vf.Parent = holder
	return vf
end

function ItemView.set(holder: GuiObject, id: string?, dim: number?): boolean
	local tpl = template(id)
	local key = if tpl then tostring(id) else ""
	local old = holder:FindFirstChild("ItemView")
	if holder:GetAttribute("ItemViewId") == key and (key == "" or old) then
		if old and old:IsA("ViewportFrame") then
			old.ImageTransparency = dim or 0
			old.Visible = key ~= ""
		end
		return key ~= ""
	end
	if not tpl then
		if old then
			old:Destroy()
		end
		holder:SetAttribute("ItemViewId", nil)
		return false
	end
	local vf = viewOf(holder)
	for _, c in vf:GetChildren() do
		if not c:IsA("Camera") then
			c:Destroy()
		end
	end
	local m = tpl:Clone()
	m.Parent = vf
	local cf, size = m:GetBoundingBox()
	local r = math.max(size.Magnitude / 2, 0.05)
	local dist = r / math.sin(math.rad(FOV / 2)) * FILL
	local cam = vf.CurrentCamera
	if cam then
		cam.CFrame = CFrame.lookAt(cf.Position + VIEW_DIR * dist, cf.Position) * CFrame.Angles(0, 0, -TIP)
	end
	vf.ImageTransparency = dim or 0
	vf.Visible = true
	holder:SetAttribute("ItemViewId", key)
	return true
end

return ItemView
