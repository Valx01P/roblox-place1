-- A camera for cover pictures (the game page's thumbnails and icon), for a test window only.
--
--   python3 tools/studio/studio.py lua Client tools/studio/cover_cam.luau     (once per playtest)
--
-- It does nothing until the camera carries the attribute `CoverMode`; set it, and the others,
-- from a second Client script. While a mode is set the HUD is off and every frame is drawn from
-- the cover camera; clear the attribute to hand the view back.
--
--   CoverMode  "follow"  CoverOff / CoverAim are offsets in the body's own frame, flattened:
--                        x right, y up, -z ahead. (3, -1, -8) is ahead of a rider, low, to
--                        their right; aim (0, 1.5, 0) looks at their chest.
--              "orbit"   CoverOff / CoverAim are world offsets from the body.
--              "world"   CoverCF is the camera's CFrame, fixed. Best for a jump: the ground and
--                        whatever stands on it stay in the frame.
--   CoverFOV   the field of view (the game's own is put back each frame).
--   CoverYawDir (Vector3) + CoverYawFrames (8): the game's own camera turned to look that way,
--              for those frames. The scooter and the body steer by it.
--
-- Why it hands the camera back: the scooter steers toward the camera's look on
-- `RunService.Stepped`, after the frame is drawn, and the rest of the game reads the camera at
-- the start of the next frame. Leave the cover camera in place and a rider turns to where the
-- lens looks and rides off the road. So the game's own CFrame is saved before the cover camera
-- goes in (render priority Last + 5) and put back on Stepped and at First.
--
-- Who faces the lens (seen 2026-12-16): a rider on the scooter keeps the scooter's heading, so
-- a camera ahead of them shows their face. A player on foot is turned by the game to face the
-- way the cover camera looks, whatever the mode, so on foot they are always seen from behind.
--
-- Before setting a mode, press V with no mode set until the game is in third person (the
-- camera 8 studs from the head): in first person the game hides the player's own body, and V
-- with a mode set reads as third person already and goes back to first.
--
-- Instances and attributes only; no game module is required (CLAUDE.md).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer

for _, name in { "CoverCam", "CoverCamUndo", "CoverYaw" } do
	pcall(function()
		RunService:UnbindFromRenderStep(name)
	end)
end

local real: CFrame? = nil
local realFov: number? = nil

local function handBack()
	local cam = workspace.CurrentCamera
	if cam and real then
		cam.CFrame = real
		if realFov then
			cam.FieldOfView = realFov
		end
	end
	real = nil
end

RunService:BindToRenderStep("CoverCamUndo", Enum.RenderPriority.First.Value, handBack)
RunService.Stepped:Connect(handBack)

RunService:BindToRenderStep("CoverYaw", Enum.RenderPriority.Camera.Value + 20, function()
	local cam = workspace.CurrentCamera
	local frames = cam and cam:GetAttribute("CoverYawFrames")
	if cam and typeof(frames) == "number" and frames > 0 then
		local dir = cam:GetAttribute("CoverYawDir")
		if typeof(dir) ~= "Vector3" or dir.Magnitude < 0.01 then
			dir = Vector3.new(-1, 0, 0)
		end
		local focus = cam.Focus.Position
		cam.CFrame = CFrame.lookAt(focus - dir.Unit * 8 + Vector3.new(0, 2.2, 0), focus)
		cam:SetAttribute("CoverYawFrames", frames - 1)
	end
end)

RunService:BindToRenderStep("CoverCam", Enum.RenderPriority.Last.Value + 5, function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local mode = cam:GetAttribute("CoverMode")
	if not mode or mode == "" then
		return
	end
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if gui then
		for _, screen in gui:GetChildren() do
			if screen:IsA("ScreenGui") and screen.Enabled then
				screen:SetAttribute("CoverHid", true) -- (so a script can put them back)
				screen.Enabled = false
			end
		end
	end
	real, realFov = cam.CFrame, cam.FieldOfView
	local fov = cam:GetAttribute("CoverFOV")
	if typeof(fov) == "number" then
		cam.FieldOfView = fov
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local off = cam:GetAttribute("CoverOff")
	local aim = cam:GetAttribute("CoverAim")
	if mode == "world" then
		local cf = cam:GetAttribute("CoverCF")
		if typeof(cf) == "CFrame" then
			cam.CFrame = cf
		end
	elseif root and root:IsA("BasePart") and typeof(off) == "Vector3" and typeof(aim) == "Vector3" then
		if mode == "orbit" then
			cam.CFrame = CFrame.lookAt(root.Position + off, root.Position + aim)
		elseif mode == "follow" then
			local look = root.CFrame.LookVector
			local flat = CFrame.lookAt(root.Position, root.Position + Vector3.new(look.X, 0, look.Z))
			cam.CFrame = CFrame.lookAt(flat:PointToWorldSpace(off), flat:PointToWorldSpace(aim))
		end
	end
end)

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
end)

return "cover camera installed"
