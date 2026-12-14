-- ModuleScript → Client.Nights.Career.Oxygen
-- 100% oxygen's flight and fire, your own (server Career/Oxygen; docs/CAREER.md, "As built (oxygen,
-- demolition)"). The server takes the breath and writes CareerOxygenAt / CareerOxygenUntil; this
-- flies you while it's on:
--   • Up: Shared.Oxygen.Breath after the breath your feet leave the ground. Later in the dose, back
--     on the ground: a jump (Space, A) takes you up again, as does going off a roof.
--   • Flying (client Career/Flight, the kernel the packs fly by too, since 2026-12-14: the code
--     below this point of the list moved there whole, and SPEC is the oxygen's numbers for it):
--     a LinearVelocity and an AlignOrientation on your root, PlatformStand on. Forward goes
--     where the camera looks (up and down too), back and the sides by the camera; Space / A rises
--     and C / Ctrl / B sinks (touch: Up and Down buttons). Speed studs/s flat out, Ramp s to get
--     there; let go and you hang there, drifting a little. No higher than Ceiling over the ground
--     under you, and the town's edges push back. The body leans into it (less in first person).
--     Free look (Left Alt held, client/FreeLook): forward, back and the sides go by the look you
--     had at the press instead, the view and the aim free (the body still turns with the view).
--   • The last Warn seconds (more when you're high: time to get down): breaths short and laboured,
--     the screen's edges greying, and you're brought down to the ground, gently. Land on your feet.
--   • It ends cleanly (the constraints gone, your legs back) when the dose does, on a new body,
--     ragdolled, downed, in a cutscene, seated, held or hidden, or frozen in place. Worn off up
--     there, you fall (server Career/Body counts that one).
--   • Fire from the fingertips: flying with the flashlight, the bat or nothing in hand (Config.Hands),
--     the hotbar's click
--     (mouse, R2, the touch Use button; UI/Hotbar.addIntercept, after Carry and the book) is a
--     fireball from your left hand to the crosshair, as far off as that is (Range, the town's edge:
--     Shared.fireReach), drawn here at once (client/Flame.fireball) and sent as a "Drive"
--     { career = "Oxygen", fire = true, ... }. Tapped, ClickGap apart at the least; held down, one
--     every Cooldown. (E doesn't throw it any more: it switches the view, UI/Hotbar.)
-- Inert until the server gives you a dose: Career only.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Flame = require(script.Parent.Parent.Parent.Flame)
local Flight = require(script.Parent.Flight)

local Oxygen = {}

local O = Shared.Oxygen
local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil
local inited = false

-- The oxygen's flight, to client Career/Flight: its names on your root and in ContextActionService,
-- and its numbers.
local SPEC: Flight.Spec = {
	Name = "CareerOxygenFly",
	Up = "CareerOxygenUp",
	Down = "CareerOxygenDown",
	Speed = O.Speed,
	Rise = O.Rise,
	Ramp = O.Ramp,
	Ceiling = O.Ceiling,
	Lean = 68, -- degrees, flat out, third person
	LeanFP = 18, -- ...first person
	Wind = "CareerOxygenWind",
}
local BLOCKED = {
	"Ragdoll",
	"CareerDowned",
	"Hidden",
	"InCutscene",
	"Grabbed",
	"Riding",
	"FreeCarSeat",
	"AtComputer",
	"Crawling",
}
local WINDOW_TAG = "CareerWindow" -- (a fireball goes through the glass: the server breaks each pane)
local GREY = Color3.fromRGB(38, 38, 40)
local QUIET = Color3.fromRGB(220, 212, 196)

-- State --------------------------------------------------------------------------------------------

local pendingLift = false
local held = false -- (the click held down: it keeps firing)
local lastFire = -99
local hinted = false
local nextBreath = 0
local panted = false
local edges: ScreenGui? = nil
local edgeFrames: { Frame } = {}
local fog: Frame? = nil
local grade: ColorCorrectionEffect? = nil
local maskHidden = false

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
rayParams.IgnoreWater = false

local function audio(): any
	return ctx and ctx.Audio
end

local function play(name: string, props: { [string]: any })
	local A = audio()
	if A and typeof(A.play) == "function" then
		pcall(A.play, name, props)
	end
end

local function bodyOf(): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return c, h, r
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function untilT(): number?
	local u = player:GetAttribute("CareerOxygenUntil")
	return if typeof(u) == "number" then u else nil
end

local function breathEnd(): number
	local at = player:GetAttribute("CareerOxygenAt")
	return if typeof(at) == "number" then at + O.Breath else 0
end

-- The dose is on, you're past the breath, and nothing has hold of you.
local function armed(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	if not Shared.oxygenActive(player) or now() < breathEnd() then
		return false
	end
	for _, a in BLOCKED do
		if player:GetAttribute(a) then
			return false
		end
	end
	local _, h, r = bodyOf()
	return h ~= nil and r ~= nil and h.Health > 0 and not r.Anchored and h.SeatPart == nil and not h.Sit
end

local heights = Flight.heights
local firstPerson = Flight.firstPerson

-- The screen: grey edges, the mask's fog ------------------------------------------------------------

local function screen()
	if edges and edges.Parent then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "CareerOxygen"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.Enabled = false
	table.clear(edgeFrames)
	local specs = {
		{ size = UDim2.fromScale(0.26, 1), pos = UDim2.fromScale(0, 0), rot = 0 },
		{ size = UDim2.fromScale(0.26, 1), pos = UDim2.fromScale(0.74, 0), rot = 180 },
		{ size = UDim2.fromScale(1, 0.3), pos = UDim2.fromScale(0, 0), rot = 90 },
		{ size = UDim2.fromScale(1, 0.3), pos = UDim2.fromScale(0, 0.7), rot = 270 },
	}
	for _, s in specs do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = GREY
		f.BackgroundTransparency = 1
		f.Size = s.size
		f.Position = s.pos
		local g = Instance.new("UIGradient")
		g.Rotation = s.rot
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.7),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
		f.Parent = gui
		table.insert(edgeFrames, f)
	end
	local m = Instance.new("Frame")
	m.Name = "Fog"
	m.BorderSizePixel = 0
	m.BackgroundColor3 = Color3.fromRGB(222, 234, 230)
	m.BackgroundTransparency = 1
	m.AnchorPoint = Vector2.new(0.5, 1)
	m.Position = UDim2.fromScale(0.5, 1)
	m.Size = UDim2.fromScale(0.8, 0.32)
	local g = Instance.new("UIGradient")
	g.Rotation = 270
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.6, 0.85),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = m
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = m
	m.Parent = gui
	fog = m
	gui.Parent = player:WaitForChild("PlayerGui")
	edges = gui
end

-- k 0..1 of grey at the edges (and the colour going out of things); `mist` 0..1 of the mask's fog.
local function shade(k: number, mist: number)
	if k <= 0.001 and mist <= 0.001 then
		if edges then
			edges.Enabled = false
		end
		if grade then
			grade:Destroy()
			grade = nil
		end
		return
	end
	screen()
	local gui = edges :: ScreenGui
	gui.Enabled = true
	for _, f in edgeFrames do
		f.BackgroundTransparency = 1 - 0.85 * k
	end
	if fog then
		fog.BackgroundTransparency = 1 - 0.32 * mist
	end
	if k > 0.001 then
		if not grade or not grade.Parent then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "CareerOxygenGrey"
			cc.Parent = Lighting
			grade = cc
		end
		local cc = grade :: ColorCorrectionEffect
		cc.Saturation = -0.65 * k
		cc.Brightness = -0.04 * k
		cc.Contrast = 0.05 * k
	elseif grade then
		grade:Destroy()
		grade = nil
	end
end

-- Flight ------------------------------------------------------------------------------------------------

local function hint()
	if hinted then
		return
	end
	hinted = true
	local HUD = ctx and ctx.HUD
	if not HUD or typeof(HUD.notify) ~= "function" then
		return
	end
	local kind = UserInputService:GetLastInputType()
	local text
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		text = "Look where you want to go. The stick takes you there; Up and Down. Use throws fire."
	elseif kind.Name:sub(1, 7) == "Gamepad" then
		text = "Look where you want to go. The stick takes you there, A up, B down. R2 throws fire."
			.. " Click the right stick in to fly on while you aim round."
	else
		text = "Look where you want to go. W takes you there, Space up, C down. Click throws fire."
			.. " Hold Alt to fly on while you aim round."
	end
	pcall(HUD.notify, text, QUIET)
end

local function flying(): boolean
	return Flight.is(SPEC)
end

local function engage(lift: boolean)
	if flying() then
		return
	end
	if Flight.engage(SPEC, lift) then
		hint()
	end
end

local function disengage()
	if not flying() then
		return
	end
	held = false
	Flight.disengage()
end

local function fly(dt: number)
	Flight.step(dt, { left = (untilT() or now()) - now(), warn = O.Warn })
end

-- Fire from the fingertips ------------------------------------------------------------------------------

local function fingertip(c: Model): Vector3?
	local hand = (c:FindFirstChild("LeftHand") or c:FindFirstChild("Left Arm")) :: BasePart?
	if not hand or not hand:IsA("BasePart") then
		local head = c:FindFirstChild("Head") :: BasePart?
		return head and head.Position
	end
	return (hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - 0.15, 0)).Position
end

local function canFire(): boolean
	if not flying() then
		return false
	end
	local hotbar = ctx and ctx.Hotbar
	local item = if hotbar and typeof(hotbar.equipped) == "function" then hotbar.equipped() else "Flashlight"
	return item == "Flashlight" or item == "Bat" or item == Config.Hands
end

local function shoot(gap: number)
	local t = os.clock()
	if t - lastFire < gap then
		return
	end
	local c = player.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	local cam = workspace.CurrentCamera
	if not c or not head or not cam then
		return
	end
	local from = fingertip(c)
	if not from then
		return
	end
	lastFire = t
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	-- Where it'll land, near enough as the server casts it: through every player and the glass, as
	-- far as its Range or the town's edge.
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, pane in CollectionService:GetTagged(WINDOW_TAG) do
		table.insert(skip, pane)
	end
	rayParams.FilterDescendantsInstances = skip
	local reach = Shared.fireReach(origin, look, (origin - head.Position).Magnitude + O.Range)
	local hit = workspace:Raycast(origin, look * reach, rayParams)
	local to = if hit then hit.Position else origin + look * reach
	pcall(Flame.fireball, from, to, O.BoltSpeed)
	Net.Request:FireServer("Drive", {
		career = "Oxygen",
		fire = true,
		look = look,
		origin = origin,
		head = head.Position,
		hand = from,
	})
end

-- (UI/Hotbar.addIntercept: the click, flying with empty hands. `repeated`: not a fresh click but
-- the hotbar's own repeat of one held down: the held pace.)
local function mine(repeated: boolean): boolean
	if not canFire() then
		return false
	end
	if repeated then
		shoot(O.Cooldown)
	else
		held = true
		shoot(O.ClickGap)
	end
	return true
end

local function stillHeld(): boolean
	if not held then
		return false
	end
	local C = ctx and ctx.Controls
	if C and ((C.isCursorFree and C.isCursorFree()) or (C.isMenuOpen and C.isMenuOpen())) then
		return false
	end
	local mouse = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	local pad = false
	pcall(function()
		pad = UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2)
	end)
	-- (The hotbar's own word on it too: the touch Use button, E with a weapon in hand.)
	local hotbar = ctx and ctx.Hotbar
	local bar = hotbar ~= nil and typeof(hotbar.isHeld) == "function" and hotbar.isHeld() == true
	held = mouse or pad or bar -- (let go: a touch tap is one fireball)
	return held
end

-- The breath you hear, and the screen ------------------------------------------------------------------

local function breathing(c: Model?)
	local u = untilT()
	if not u or not Shared.oxygenActive(player) then
		panted = false
		shade(0, 0)
		return
	end
	local n = now()
	local left = u - n
	local drop = Flight.drop()
	if not flying() then
		local _, h, r = bodyOf()
		drop = if c and h and r then heights(c, h, r) else 0
	end
	local warnFor = math.max(O.Warn, drop / 70 + 1.5)
	local k = if left < warnFor then math.clamp(1 - left / warnFor, 0, 1) else 0
	local t = os.clock()
	if n >= breathEnd() and t >= nextBreath then
		if k > 0 then
			nextBreath = t + 1.1 - 0.35 * k
			play(if math.random() < 0.5 then "CareerOxygenInhale" else "CareerOxygenExhale", {
				Volume = 0.16 + 0.2 * k,
				PlaybackSpeed = 0.82 + math.random() * 0.12,
			})
		else
			nextBreath = t + 3.2 + math.random() * 0.6
			play("CareerOxygenExhale", { Volume = 0.1, PlaybackSpeed = 0.88 + math.random() * 0.08 })
		end
	end
	if left < 3 and not panted then
		panted = true
		play("CareerOxygenPant", { Volume = 0.26, PlaybackSpeed = 0.9 })
	end
	-- (The mask's fog in first person: a breath's mist at the bottom of the view; the mask itself
	-- out of your eyes.)
	local mist = 0
	local fp = c ~= nil and firstPerson(c)
	if fp then
		local phase = (math.sin(t * (if k > 0 then 5.5 else 2)) + 1) / 2
		mist = 0.35 + 0.65 * phase
	end
	local mask = c and c:FindFirstChild("CareerOxygenMask")
	if mask and (fp or maskHidden) then
		maskHidden = fp
		for _, p in mask:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = if fp then 1 else 0
			end
		end
	end
	shade(k, mist)
end

-- The loop ----------------------------------------------------------------------------------------------

local function step(dt: number)
	local c, h, r = bodyOf()
	if flying() then
		if not armed() then
			disengage()
		else
			fly(dt)
			if flying() and stillHeld() and canFire() then
				shoot(O.Cooldown)
			end
		end
	elseif c and h and r and armed() then
		-- (A fresh breath: up off the ground. Later in the dose: a jump, or off a roof.)
		local lift = Flight.takeoff(c, h, r, pendingLift)
		pendingLift = false
		if lift ~= nil then
			engage(lift)
		end
	end
	if not flying() then
		held = false
	end
	breathing(c)
end

-- Contract ----------------------------------------------------------------------------------------------

function Oxygen.init(c: any)
	if inited then
		return
	end
	inited = true
	ctx = c
	Flight.init(c)
	player:GetAttributeChangedSignal("CareerOxygenAt"):Connect(function()
		-- (a fresh breath: up you go once it's taken)
		pendingLift = typeof(player:GetAttribute("CareerOxygenAt")) == "number"
		nextBreath = 0
		panted = false
	end)
	player:GetAttributeChangedSignal("CareerOxygenUntil"):Connect(function()
		panted = false
	end)
	player.CharacterAdded:Connect(function()
		-- (a new body: Flight let go of the old one's constraints with it)
		held = false
		pendingLift = false
	end)
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[Career/Oxygen] client:", err)
			pcall(disengage)
		end
	end)
	-- The click (hotbar), after whatever's there (client Carry first).
	local hotbar = c and c.Hotbar
	if not hotbar then
		return
	end
	hotbar.addIntercept(mine, 3)
end

return Oxygen
