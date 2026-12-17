-- Player input: hold B wind the flashlight · hold Shift sprint · C crouch · V view · Tab frees the
-- cursor · E / Space leaves a hiding spot. Works on gamepad and touch through ContextActionService.
-- Clicking, F and the 1-9 item keys live in UI/Hotbar (click with the flashlight out toggles it;
-- F switches to it from any item and toggles it; Q turns the hotbar's page once there are more
-- than ten things on it). Hold Left Alt: free look (client/FreeLook).
-- E is the prompts' key (take, open, unlock: ProximityPrompts; client/Reach), and with a weapon in
-- hand and nothing in reach for it to work it uses the weapon, as the click does (UI/Hotbar, which
-- also keeps a held weapon firing). F with a lit gun in hand steps the gun light full → low → off
-- (UI/Hotbar.lightKey), through Controls.toggleFlashlight for the on and the off.

local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)
local Avatar = require(script.Parent.Avatar)
local Dodge = require(script.Parent.Dodge) -- (the dodge roll: Tab, Config.DodgeRoll)

local Controls = {}
Controls.stamina = 1
Controls.onNeedLight = nil :: (() -> ())? -- put the flashlight back in your hand (Hotbar)
Controls.weight = nil :: (() -> number)? -- × your pace: a heavy gun in hand (client/Gun)
-- Your pace is something else's to say (Career's scooter: its own speed, while you ride). This
-- loop writes WalkSpeed every rendered frame, and a ride that wrote its own before physics still
-- rolled at this one's 12: 15 mph on the speedo, whatever it asked for (lead, 2026-12-13).
Controls.pace = nil :: (() -> number?)?
-- The crank's key handler (bind sets it): for whoever shares its key (client Career/BagBar, B).
Controls.windAction = nil :: ((any, Enum.UserInputState) -> Enum.ContextActionResult)?

local player = Players.LocalPlayer
local gs = Net.gameState()
local sprintHeld = false
local sprinting = false
local crouching = false
local winding = false
local crankSound: Sound? = nil
local lastSprint = 0
local fovTween: Tween? = nil

local function send(action: string, value: any)
	Net.Request:FireServer(action, value)
end

local function status(): string
	return player:GetAttribute("Status") or "Lobby"
end

local function canMove(): boolean
	local s = status()
	return s == "Alive" or s == "Lobby"
end

local function humanoid(): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function difficulty()
	return Config.getDifficulty(gs:GetAttribute("Mode"))
end

-- A night's opening (the intro cards: phase "Intro") or a cutscene is playing, or you're at
-- Career's shop computer (AtComputer): clicks and the light key do nothing (no clicking the torch
-- on and off through the story).
function Controls.inScene(): boolean
	return status() == "Alive"
		and (
			gs:GetAttribute("Phase") == "Intro"
			or player:GetAttribute("InCutscene") == true
			or player:GetAttribute("AtComputer") == true
		)
end

function Controls.toggleFlashlight()
	if not canMove() or player:GetAttribute("FreeCarSeat") == 1 or Controls.inScene() then -- (not while driving)
		return
	end
	local on = not Avatar.isLightOn()
	if on and (player:GetAttribute("Battery") or 0) <= 0 then
		local night = Config.getDifficulty(gs:GetAttribute("Mode"))
		Controls.notify(night.DeadLightHint or "Flashlight dead! Hold B to wind it up.")
		return
	end
	if on and not Config.lightSource(player, Controls.equipped()) then -- (the torch, or a gun with the gun light)
		return
	end
	Avatar.setPredictedLight(on) -- instant click; the server attribute confirms it
	Audio.play("Click", { Volume = 0.55, PlaybackSpeed = if on then 1.05 else 0.92 })
	send("Flashlight", on)
end

-- First person locks the mouse; a key frees it for clicking UI (a visible Modal button does
-- that): the key over Tab (Config.Dodge.CursorKey); Tab itself with Config.DodgeOnJump on.
local cursorButton: TextButton? = nil
function Controls.setCursorFree(free: boolean)
	if not cursorButton then
		local gui = Instance.new("ScreenGui")
		gui.Name = "Cursor"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 50
		local b = Instance.new("TextButton")
		b.Name = "Free"
		b.Size = UDim2.fromOffset(1, 1)
		b.BackgroundTransparency = 1
		b.Text = ""
		b.Modal = true
		b.Visible = false
		b.Parent = gui
		gui.Parent = player:WaitForChild("PlayerGui")
		cursorButton = b
	end
	(cursorButton :: TextButton).Visible = free
end

function Controls.isCursorFree(): boolean
	return cursorButton ~= nil and cursorButton.Visible
end

function Controls.setCrouch(value: boolean)
	if value == crouching then
		return
	end
	if value and (player:GetAttribute("Hidden") or not canMove()) then
		return
	end
	crouching = value
	send("Crouch", value)
end

function Controls.isCrouching(): boolean
	return crouching
end

function Controls.isSprinting(): boolean
	return sprinting
end

function Controls.notify(_text: string) end -- replaced by HUD
function Controls.isMenuOpen(): boolean -- replaced by Main (a panel's up: the buy confirm, a tent...)
	return false
end

-- What's in hand, including a switch the server hasn't confirmed yet (replaced by Hotbar).
-- Checking only the server attribute made "switch back to the light and relight it" fail
-- whenever the round trip took longer than the relight delay.
function Controls.equipped(): string
	return player:GetAttribute("Equipped") or "Flashlight"
end

local function setWinding(value: boolean)
	if value == winding then
		return
	end
	winding = value
	send("Wind", value)
	if crankSound then
		crankSound:Destroy()
		crankSound = nil
	end
	if value then
		crankSound = Audio.loop("Crank", { Volume = 0.45 })
	end
end

local function setFov(target: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if fovTween then
		fovTween:Cancel()
	end
	fovTween = TweenService:Create(cam, TweenInfo.new(0.35), { FieldOfView = target })
	fovTween:Play()
end

local function bind()
	-- (2026-12-15: named and kept as Controls.windAction, so the key can be shared. In a Career
	-- round B tapped is the hotbar's bag page and B held is still this, the crank: client
	-- Career/BagBar takes the key first and hands the hold on here.)
	local function wind(_, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			local night = Config.getDifficulty(gs:GetAttribute("Mode"))
			if night.WindEnabled == false and player:GetAttribute("Status") == "Alive" then
				Controls.notify(night.NoWindHint or "The crank is jammed solid.")
			elseif canMove() and not player:GetAttribute("Hidden") and not player:GetAttribute("Ragdoll") then
				-- Winding cranks the flashlight, so it has to be in your hand.
				if (player:GetAttribute("Equipped") or "Flashlight") ~= "Flashlight" and Controls.onNeedLight then
					Controls.onNeedLight()
				end
				setWinding(true)
			end
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			setWinding(false)
		end
		return Enum.ContextActionResult.Sink
	end
	Controls.windAction = wind
	ContextActionService:BindAction("GigglesWind", wind, true, Enum.KeyCode.B, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle("GigglesWind", "Wind")
	ContextActionService:SetPosition("GigglesWind", UDim2.new(1, -250, 1, -110))

	ContextActionService:BindAction("GigglesSprint", function(_, state)
		sprintHeld = state == Enum.UserInputState.Begin
		-- Shift from a crouch means "get up and go": stand, and the run starts straight away.
		if sprintHeld and crouching then
			Controls.setCrouch(false)
		end
		return Enum.ContextActionResult.Pass
	end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("GigglesSprint", "Run")
	ContextActionService:SetPosition("GigglesSprint", UDim2.new(1, -130, 1, -230))

	ContextActionService:BindAction("GigglesCrouch", function(_, state)
		if state == Enum.UserInputState.Begin then
			Controls.setCrouch(not crouching)
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle("GigglesCrouch", "Crouch")
	ContextActionService:SetPosition("GigglesCrouch", UDim2.new(1, -250, 1, -230))

	ContextActionService:BindAction("GigglesView", function(_, state)
		if state == Enum.UserInputState.Begin then
			Avatar.toggleView() -- (no line on the screen: the camera moving is the answer)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.V, Enum.KeyCode.DPadUp)

	-- (Tab, till the dodge roll took it: Config.DodgeOnJump. The key over it then.)
	ContextActionService:BindAction("GigglesCursor", function(_, state)
		if state == Enum.UserInputState.Begin then
			Controls.setCursorFree(not Controls.isCursorFree())
		end
		return Enum.ContextActionResult.Sink
	end, false, if Config.DodgeRoll and not Config.DodgeOnJump then Config.Dodge.CursorKey else Enum.KeyCode.Tab)
end

-- While hidden, E / Space / jump leaves the hiding spot.
function Controls.setHiddenMode(hidden: boolean)
	if hidden then
		setWinding(false)
		sprintHeld = false
		ContextActionService:BindActionAtPriority("GigglesLeave", function(_, state)
			if state == Enum.UserInputState.Begin then
				send("Unhide")
			end
			return Enum.ContextActionResult.Sink
		end, true, 3000, Enum.KeyCode.E, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
		ContextActionService:SetTitle("GigglesLeave", "Leave")
		ContextActionService:SetPosition("GigglesLeave", UDim2.new(1, -130, 1, -110))
	else
		ContextActionService:UnbindAction("GigglesLeave")
	end
end

-- Career's heavy carry and the nitrogen (Shared.Nights.Career's heavyLevel and Tonic; server
-- Career/Handling sets CarryingHeavy and CareerTonicUntil). Something heavy in your hands on a job
-- at heavy level 1 (Heavy lifting 1, no tonic): HEAVY_WALK of your pace and no running; level 2:
-- as you are. The tonic: running × Tonic.Run, jumps Tonic.Jump high, no wind lost, and a faint
-- cold cast over everything while it lasts (fading out its last few seconds).
-- The nitro sneakers (Shared.Nights.Career's NITRO_SNEAKERS, sneakersOn): the tonic's run and its
-- jump for as long as they're on your feet, by the same sums, and nothing else of it: the wind's
-- still spent, and there's no cast.
local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local HEAVY_WALK = 0.6
local TINT_FADE = 3 -- seconds before the tonic ends that its cast starts to go
local tonicTint: ColorCorrectionEffect? = nil
local tintTween: Tween? = nil
local tintOn = false

-- (burdened: slow and no running; tonic: on; sneakers: on your feet), on a Career job only.
local function careerLegs(): (boolean, boolean, boolean)
	if gs:GetAttribute("Mode") ~= "Career" or status() ~= "Alive" then
		return false, false, false
	end
	local tonic = CareerShared.tonicActive(player)
	local burdened = player:GetAttribute("CarryingHeavy") == true
		and gs:GetAttribute("CareerPhase") == "Heist"
		and CareerShared.heavyLevel(player) < 2
	return burdened, tonic, CareerShared.sneakersOn(player)
end

local function setTint(on: boolean)
	local cam = workspace.CurrentCamera
	if tonicTint and cam and tonicTint.Parent ~= cam then
		tonicTint.Parent = cam -- (a new camera)
	end
	if on == tintOn or not cam then
		return
	end
	tintOn = on
	if not tonicTint then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "CareerTonic"
		cc.Parent = cam
		tonicTint = cc
	end
	if tintTween then
		tintTween:Cancel()
	end
	tintTween = TweenService:Create(tonicTint :: ColorCorrectionEffect, TweenInfo.new(if on then 0.8 else TINT_FADE), {
		TintColor = if on then Color3.fromRGB(232, 236, 255) else Color3.new(1, 1, 1),
		Saturation = if on then 0.08 else 0,
		Contrast = if on then 0.05 else 0,
	})
	tintTween:Play()
end

function Controls.init()
	bind()
	Dodge.init({ Controls = Controls })
	player:GetAttributeChangedSignal("Status"):Connect(function()
		if not canMove() then
			setWinding(false)
			Controls.setCrouch(false)
		end
		if status() == "Alive" and cursorButton then
			Controls.setCursorFree(false)
		end
		crouching = false
	end)
	player.CharacterAdded:Connect(function()
		crouching = false
		setWinding(false)
		Controls.stamina = 1
	end)

	-- Roblox draws its arrow over our crosshair in first person and over the world in third
	-- person, so it stays hidden in play and only shows while the cursor is freed for clicking
	-- UI: Tab (lobby nights, hotbar) or a panel (the buy confirm, a tent, a padlock...).
	-- (MouseBehavior can't tell us that: it keeps reading LockCenter while a Modal button frees
	-- the mouse, so both are checked by name.)
	local iconShown: boolean? = nil
	RunService.RenderStepped:Connect(function()
		-- (And while you're down or out of the night, watching: the bar's arrows and GET BACK UP
		-- are there to be clicked, and the mouse was free all along, only unseen.)
		local st = status()
		local show = Controls.isCursorFree() or Controls.isMenuOpen() or st == "Dead" or st == "Escaped"
		if iconShown ~= show then
			iconShown = show
			UserInputService.MouseIconEnabled = show
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		local h = humanoid()
		if not h then
			return
		end
		local mode = difficulty()
		local moving = h.MoveDirection.Magnitude > 0.1
		local hidden = player:GetAttribute("Hidden")
		-- A night hazard's doing (server sets these): held fast (a bear trap) or limping after.
		local snared = player:GetAttribute("Snared") == true
		local limping = player:GetAttribute("Limping") == true
		-- (Career: something heavy in both hands, the nitrogen: careerLegs above.)
		local burdened, tonic, sneakers = careerLegs()
		local untilT = player:GetAttribute("CareerTonicUntil")
		setTint(tonic and typeof(untilT) == "number" and untilT - workspace:GetServerTimeNow() > TINT_FADE)
		local wantSprint = sprintHeld
			and moving
			and not crouching
			and not winding
			and not hidden
			and not snared
			and not limping
			and not burdened
			and canMove()
		-- (Upgrades, the career mode's: player attributes the server sets. Nil elsewhere.)
		local staminaSecs = mode.StaminaSeconds * (tonumber(player:GetAttribute("StaminaMult")) or 1)
		local walkBonus = tonumber(player:GetAttribute("WalkBonus")) or 0
		local runBonus = tonumber(player:GetAttribute("RunBonus")) or 0
		if wantSprint and Controls.stamina > 0 then
			if not tonic then
				Controls.stamina = math.max(0, Controls.stamina - dt / staminaSecs)
			end
			lastSprint = os.clock()
		elseif os.clock() - lastSprint > Config.StaminaRegenDelay then
			Controls.stamina = math.min(1, Controls.stamina + dt / staminaSecs * Config.StaminaRegenRate)
		end
		local nowSprinting = wantSprint and Controls.stamina > 0
		if nowSprinting ~= sprinting then
			sprinting = nowSprinting
			send("Sprint", sprinting)
			setFov(if sprinting then 80 else 70)
		end
		local speed = if limping then Config.WalkSpeed * 0.8 else Config.WalkSpeed + walkBonus
		if hidden or snared or not canMove() then
			speed = 0
		elseif winding then
			speed = Config.WindingSpeed
		elseif crouching then
			speed = Config.CrouchSpeed
		elseif sprinting then
			speed = Config.RunSpeed + runBonus
			if tonic or sneakers then
				-- (The nitrogen's × counts the shoes' first three levels, as it always did; shoes
				-- past that run as fast as it by themselves, and it adds nothing to those. The
				-- nitro sneakers: the same sum, breath or no breath.)
				local T = CareerShared.Tonic
				speed = math.max(speed, (Config.RunSpeed + math.min(runBonus, T.Shoes or runBonus)) * T.Run)
			end
		end
		if burdened then
			speed *= HEAVY_WALK
		end
		if Controls.weight then
			speed *= Controls.weight()
		end
		if status() == "Lobby" and not winding and not crouching then
			speed = if sprinting then Config.RunSpeed else Config.WalkSpeed + 2
		end
		if Controls.pace and speed > 0 then
			speed = Controls.pace() or speed -- (held fast or hidden, speed 0: that stands)
		end
		-- (Mid dodge roll, client/Dodge: the burst's own pace, so the legs don't pull against it,
		-- and no jump till it's over.)
		local roll = Dodge.pace()
		if roll and speed > 0 then
			speed = roll
		end
		h.WalkSpeed = speed
		-- (Career's Spring heels: CareerJumpHeight, set by server Career/Upgrades on a job night.)
		local jumpUp = tonumber(player:GetAttribute("CareerJumpHeight")) or 0
		if crouching or snared or Dodge.isRolling() then
			h.JumpHeight = 0
		elseif tonic or sneakers then
			-- (over an estate wall, up to a first-floor sill; the nitro sneakers: the same)
			h.JumpHeight = math.max(CareerShared.Tonic.Jump, jumpUp)
		else
			h.JumpHeight = if status() == "Lobby" then 7.2 else math.max(4.5, jumpUp)
		end
	end)
end

return Controls
