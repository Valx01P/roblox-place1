-- ModuleScript → Client.FreeLook
-- Free look: hold Left Alt (a pad: click the right stick in, again to let go) and you keep going
-- the way you were looking when you pressed it, while the mouse turns only the view: look behind
-- you on the run, or fly (Career's 100% oxygen) one way and shoot another.
--   • On foot, first or third person: W/A/S/D move by that locked heading; run, crouch and jump
--     work as ever. The body still turns with the view (the Humanoid's own CameraRelative turn,
--     untouched), so the gun and the torch arm stay on the crosshair, the first-person body and
--     its camera offset stay right, and shots still go from the camera (client/Gun). Going the
--     other way from the look, the legs run as they do backing up with S.
--   • Flying: Career/Oxygen flies by `FreeLook.frame()` (the whole look, pitch too, at the press)
--     instead of the camera; Space / C still go straight up and down.
--   • The scooter: Career/Scooter keeps its heading instead of easing round to the look.
--   • Let go: camera-relative again. It lets go by itself (and wants a fresh press after) on death,
--     a new body, a seat or a car, hiding, the intro or a cutscene, grabbed, down, cuffed,
--     ragdolled, crawling, the computer, the Roblox menu, a panel or Tab freeing the mouse, the
--     camera taken, or the window losing focus (Alt-Tab).
--   • While it's on: a quiet "FREE LOOK" under the crosshair, and the local attr FreeLook (never
--     replicates). Testing: setting the local attr FreeLookTest true / nil is a pad's click.
-- The move is the PlayerModule ControlModule's own: its moveFunction is wrapped and, while on, the
-- stick / WASD go by the locked heading (so whatever stops the controls stops this too).
-- To take it out: this file, its line in Main, the FreeLook lines in Career/Oxygen (fly) and
-- Career/Scooter (drive), and the "Alt" in UI/Lobby's controls and Oxygen's hint.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.UI.Theme)

local FreeLook = {}

local player = Players.LocalPlayer
local deps: any = {}
local inited = false

local ACTION = "GigglesFreeLook"
local KEY = Enum.KeyCode.LeftAlt
local PAD = Enum.KeyCode.ButtonR3 -- (over the default camera's R3 zoom: V / d-pad up switch views)
local PRIORITY = 2500 -- (over the default camera's bindings, 2000)
local BLOCKERS = {
	"Hidden",
	"Ragdoll",
	"CareerDowned",
	"CareerCuffing",
	"Grabbed",
	"Crawling",
	"InCutscene",
	"AtComputer",
	"FreeCarSeat",
	"Riding",
	"Finisher",
}

local lock: CFrame? = nil -- the view's turn at the press (pitch too: the flight's)
local flat: CFrame? = nil -- ...its heading alone (on foot)
local byPad = false -- (a pad's click toggles; the key is held)
local hint: TextLabel? = nil

local function humanoid(): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

-- Something has you, or has the mouse: no free look.
local function blocked(): boolean
	local status = player:GetAttribute("Status")
	if status ~= "Alive" and status ~= "Lobby" then
		return true
	end
	for _, a in BLOCKERS do
		if player:GetAttribute(a) then
			return true
		end
	end
	local h = humanoid()
	if not h or h.Health <= 0 or h.SeatPart or h.Sit then
		return true
	end
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType ~= Enum.CameraType.Custom or GuiService.MenuIsOpen then
		return true
	end
	local C, S = deps.Controls, deps.Scares
	if C and (C.inScene() or C.isMenuOpen() or C.isCursorFree()) then
		return true
	end
	return S ~= nil and S.isCameraLocked()
end

local function show(on: boolean)
	if hint and hint.Visible ~= on then
		hint.Visible = on
	end
	if (player:GetAttribute("FreeLook") == true) ~= on then
		player:SetAttribute("FreeLook", if on then true else nil) -- (local only: never replicates)
	end
end

local function release()
	lock, flat, byPad = nil, nil, false
	show(false)
end

local function press(pad: boolean)
	local cam = workspace.CurrentCamera
	if not cam or blocked() then
		return
	end
	local look = cam.CFrame.LookVector
	local heading = Vector3.new(look.X, 0, look.Z)
	if heading.Magnitude < 0.05 then -- (straight up or down: the body's way)
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		heading = if root then root.CFrame.LookVector * Vector3.new(1, 0, 1) else Vector3.zero
	end
	if heading.Magnitude < 0.05 then
		return
	end
	lock = cam.CFrame.Rotation
	flat = CFrame.lookAt(Vector3.zero, heading.Unit)
	byPad = pad
	show(true)
end

-- Is free look on right now?
function FreeLook.active(): boolean
	return lock ~= nil
end

-- The way you were looking at the press (a rotation: LookVector, RightVector, pitch included), or
-- nil when free look's off. (Career/Oxygen flies by it.)
function FreeLook.frame(): CFrame?
	return lock
end

-- The ControlModule's move while it's on: the stick / WASD by the locked heading (the whole look
-- in water, as the default does), not the camera.
local function wrapMove(controls: any)
	local base = controls.moveFunction
	controls.moveFunction = function(plr: Player, vector: Vector3, relative: boolean?)
		local h = humanoid()
		if not flat or not h or h.PlatformStand or vector.Magnitude < 1e-4 then
			return base(plr, vector, relative)
		end
		local ok, raw = pcall(function()
			return controls:GetMoveVector()
		end)
		if not ok or typeof(raw) ~= "Vector3" or raw.Magnitude < 1e-4 then
			return base(plr, vector, relative) -- (no keys held: whatever the module meant)
		end
		local by = if h:GetState() == Enum.HumanoidStateType.Swimming then lock else flat
		return base(plr, (by :: CFrame):VectorToWorldSpace(Vector3.new(raw.X, 0, raw.Z)), false)
	end
end

local function hookControls()
	local ok, controls = pcall(function()
		local pm = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
		return pm and (require(pm :: ModuleScript) :: any):GetControls()
	end)
	if ok and controls and typeof(controls.moveFunction) == "function" then
		wrapMove(controls)
	else
		warn("[FreeLook] no ControlModule.moveFunction: free look won't hold your heading on foot")
	end
end

local function buildHint()
	local gui = Theme.screen("FreeLook", 3)
	hint = Theme.new("TextLabel", {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 14), -- (under the crosshair: UI/HUD)
		Size = UDim2.fromOffset(120, 14),
		BackgroundTransparency = 1,
		Font = Theme.Title,
		Text = "FREE LOOK",
		TextSize = 12,
		TextColor3 = Theme.Colors.Text,
		TextTransparency = 0.5,
		Visible = false,
		Parent = gui,
	})
end

function FreeLook.init(dependencies: any)
	if inited then
		return
	end
	inited = true
	deps = dependencies or {}
	buildHint()
	task.spawn(hookControls)
	ContextActionService:BindActionAtPriority(ACTION, function(_, state, input)
		local pad = input.KeyCode == PAD
		if state == Enum.UserInputState.Begin then
			if pad and lock then
				release()
			else
				press(pad)
			end
		elseif (state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel) and not pad and not byPad then
			release()
		end
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, KEY, PAD)
	-- (Before the ControlModule's move, at Input: let go the frame anything takes hold.)
	RunService:BindToRenderStep("GigglesFreeLook", Enum.RenderPriority.Input.Value - 1, function()
		if lock and (blocked() or (not byPad and not UserInputService:IsKeyDown(KEY))) then
			release()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(release)
	player.CharacterAdded:Connect(release)
	-- (Testing: a Client execute_luau setting the local attr FreeLookTest is a pad's click: on / off.)
	player:GetAttributeChangedSignal("FreeLookTest"):Connect(function()
		if player:GetAttribute("FreeLookTest") then
			press(true)
		else
			release()
		end
	end)
end

return FreeLook
