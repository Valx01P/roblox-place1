-- ModuleScript → Client.Nights.Career.LootView
-- The inventory's pictures of loot (client Career/Bag, Career/Inventory), with no uploaded images:
-- the kind's own model (server Career/Loot builds ReplicatedStorage.CareerLootModels.<id>) in a
-- small ViewportFrame, seen from the front right and a little above, fitted to the frame.
--   LootView.set(holder: GuiObject, id: string?)   show kind `id` in `holder`; nil clears it
-- (Not built yet: it stays blank and the next set() tries again.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LootView = {}

local FOV = 28
local VIEW_DIR = Vector3.new(0.62, 0.55, -1).Unit -- (front is -Z)
local FILL = 0.82 -- (of the bounding sphere's fit: a little tighter, corners may crop)

local function viewOf(holder: GuiObject): ViewportFrame
	local v = holder:FindFirstChild("LootView")
	if v and v:IsA("ViewportFrame") then
		return v
	end
	local vf = Instance.new("ViewportFrame")
	vf.Name = "LootView"
	vf.Size = UDim2.fromScale(1, 1)
	vf.BackgroundTransparency = 1
	vf.Ambient = Color3.fromRGB(112, 112, 120)
	vf.LightColor = Color3.fromRGB(255, 250, 240)
	vf.LightDirection = Vector3.new(-0.3, -1, 0.8)
	local cam = Instance.new("Camera")
	cam.FieldOfView = FOV
	cam.Parent = vf
	vf.CurrentCamera = cam
	vf.Parent = holder
	return vf
end

function LootView.set(holder: GuiObject, id: string?)
	local key = if id then tostring(id) else ""
	if holder:GetAttribute("LootViewId") == key then
		return
	end
	local old = holder:FindFirstChild("LootView")
	if key == "" and not old then
		return
	end
	local vf = viewOf(holder)
	for _, c in vf:GetChildren() do
		if not c:IsA("Camera") then
			c:Destroy()
		end
	end
	holder:SetAttribute("LootViewId", nil)
	if key == "" then
		return
	end
	local folder = ReplicatedStorage:FindFirstChild("CareerLootModels")
	local tpl = folder and folder:FindFirstChild(key)
	if not (tpl and tpl:IsA("Model")) then
		return
	end
	local m = tpl:Clone()
	m.Parent = vf
	local cf, size = m:GetBoundingBox()
	local r = math.max(size.Magnitude / 2, 0.05)
	local dist = r / math.sin(math.rad(FOV / 2)) * FILL
	local cam = vf.CurrentCamera
	if cam then
		cam.CFrame = CFrame.lookAt(cf.Position + VIEW_DIR * dist, cf.Position)
	end
	holder:SetAttribute("LootViewId", key)
end

return LootView
