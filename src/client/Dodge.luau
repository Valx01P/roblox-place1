-- ModuleScript → Client.Dodge
-- The dodge roll, your own half (Config.DodgeRoll, Config.Dodge: the owner's words are there).
--   • The press, now (Config.DodgeOnJump off): the roll's own key, Tab (Config.Dodge.Key), on
--     the ground or in the air, no jump before it; from a crouch you stand into it. A phone has
--     a Roll button (the same action's). A pad has no button to spare: A again in the air, the
--     way below. The key's sunk: it's nothing else's.
--   • The press, as it was (Config.DodgeOnJump on, and a pad's A either way): off the ground by
--     a jump, a new press of jump is a roll. Space and a pad's A
--     come through ContextActionService one step over the player module's own jump and are
--     always passed on, so the jump is untouched, and whatever takes Space for itself sinks it
--     above this and never lets it get here: a pack's way up (Career/Flight), the scooter's trick
--     (Career/Scooter), the struggle in a grip or in the cuffs (UI/Struggle, Career/Cops), a car's
--     or the helicopter's keys, the way out of a hiding place. A phone's jump button has no key:
--     every frame it's held asks to jump again, so a press of it is an ask that comes
--     Config.Dodge.Tap or more after the last (the scooter's own rule for it).
--     The press that jumps is never a roll (your feet are still down), and holding the key is one
--     press. A second press that comes before your feet have left the ground is kept
--     Config.Dodge.Keep seconds. Walking off an edge is no jump: no roll.
--   • Who may: the same as the server asks (server/Dodge.cannot), read from the same attributes,
--     and nothing with a panel up or a text box in hand. The server has the last word: it gets
--     "Dodge", and its yes is your attribute `Rolls` ticking up. The roll starts at the press all
--     the same; one the server hasn't answered in Config.Dodge.Confirm seconds stops there.
--     (Config.DodgeSpam, 2026-12-16: no wait after a roll, and a press made during one, of the
--     key or of jump, is kept and starts the next from the very step that one ends in.)
--   • The burst: Config.Dodge.Time seconds along the way you were going (where you're steering:
--     the humanoid's move direction; steering nowhere, the way you're moving, if you are; standing
--     still, the way your body faces), flat out at Config.Dodge.Speed and
--     down to a walk over the last of it. Only along the ground: what's up and down is left to
--     gravity, so a roll neither holds you up nor cancels a fall. Each step, before the physics,
--     your root's flat velocity is set and the humanoid is told the same way at the same pace
--     (Dodge.pace: client/Controls writes it as the walk speed), so nothing fights it and nothing
--     is left behind: no constraint, no force. Something solid ahead at chest height ends the
--     burst at once (the turn finishes where you are). It ends at its time, or when you die,
--     leave your body, sit, or are held by anything.
--   • The turn everyone sees is client/Avatar's (Avatar.roll, and `Rolls` for everyone else). The
--     camera never turns: in first person the body ducks and the eye with it.
--   • A roll the server starts (Studio: `night career dodge roll`) is `Rolls` ticking up with
--     nothing asked: it's rolled from wherever you stand.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Avatar = require(script.Parent.Avatar)

local Dodge = {}

local D = Config.Dodge
-- (One over the player module's own jump, which is bound at Medium, and under everything of the
-- game's that takes Space for itself: those are at High, 3000.)
local PRIORITY = Enum.ContextActionPriority.Medium.Value + 1
local MARGIN = 0.1 -- seconds over the server's cooldown before asking again (the network's jitter)
local QUICK = 0.2 -- seconds: a press this soon after the last came before the jump had begun
local AHEAD = 1.4 -- studs past a step's travel the way ahead is looked at
local CHEST = 0.9 -- the radius of that look, at the root's height
local GOING = 4 -- studs a second along the ground: slower than this with nothing steered is standing
-- (The roll's own key: on your feet or in the air. Not climbing, swimming or anything else.)
local KEY_STATES = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Landed] = true,
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
}

type Roll = {
	t0: number,
	dir: Vector3,
	confirmed: boolean, -- the server's said yes
	blocked: boolean, -- something solid was ahead: the burst's over, the turn goes on
}

local player = Players.LocalPlayer
local gs = Net.gameState()
local deps: any = nil
local rolling: Roll? = nil
local readyAt = 0 -- os.clock() the next press may roll
local jumped = false -- off the ground by a jump, not off an edge
local lastPress = -10
local wantUntil = 0 -- a press that came early: tried again until then
local queued: string? = nil -- Config.DodgeSpam: a press made during a roll ("key" / "jump"): the next roll's
local lastAsk = 0 -- (a phone's jump button: os.clock() it last asked to jump)
local rollsSeen = 0

local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.RespectCanCollide = true
castParams.IgnoreWater = true

local function body(): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	if not c then
		return nil, nil, nil
	end
	local root = c:FindFirstChild("HumanoidRootPart")
	return c, c:FindFirstChildOfClass("Humanoid"), if root and root:IsA("BasePart") then root else nil
end

-- Why you can't roll (nil: you can), the cooldown and the jump aside: server/Dodge.cannot's list.
local function cannot(h: Humanoid, root: BasePart): string?
	local status = player:GetAttribute("Status") or "Lobby"
	if status ~= "Alive" and status ~= "Lobby" then
		return "not in play"
	end
	if h.Health <= 0 then
		return "no body"
	end
	if
		h.SeatPart
		or h.Sit
		or player:GetAttribute("Riding")
		or player:GetAttribute("FreeCarSeat")
		or player:GetAttribute("ChopperSeat")
	then
		return "in a seat"
	end
	if player:GetAttribute("CareerScooter") then
		return "on the scooter"
	end
	if CareerShared.packOn(player) or CareerShared.flying(player) or h.PlatformStand then
		return "flying"
	end
	if player:GetAttribute("CareerDowned") then
		return "down"
	end
	if player:GetAttribute("Ragdoll") then
		return "knocked flat"
	end
	if
		player:GetAttribute("Grabbed")
		or player:GetAttribute("Snared")
		or player:GetAttribute("CareerTased")
		or player:GetAttribute("CareerCuffing")
		or root.Anchored
	then
		return "held"
	end
	if player:GetAttribute("Hidden") or player:GetAttribute("Crawling") then
		return "hidden"
	end
	if
		player:GetAttribute("InCutscene")
		or player:GetAttribute("AtComputer")
		or (status == "Alive" and gs:GetAttribute("Phase") == "Intro")
	then
		return "in a scene"
	end
	if player:GetAttribute("Tent") then
		return "in a truck"
	end
	if
		status == "Alive"
		and gs:GetAttribute("Mode") == "Career"
		and gs:GetAttribute("CareerPhase") == "Heist"
		and player:GetAttribute("CarryingHeavy") == true
		and CareerShared.heavyLevel(player) < 2
	then
		return "hauling something heavy"
	end
	return nil
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.1 then f.Unit else nil
end

-- The way you're going: where you steer; steering nowhere, the way you're moving (a walk the
-- game gave you, or whatever threw you); standing, the way your body faces.
local function heading(h: Humanoid, root: BasePart): Vector3
	local v = root.AssemblyLinearVelocity
	local going = Vector3.new(v.X, 0, v.Z)
	return flat(h.MoveDirection)
		or (if going.Magnitude > GOING then going.Unit else nil)
		or flat(root.CFrame.LookVector)
		or Vector3.new(0, 0, -1)
end

local function stop()
	local r = rolling
	if not r then
		return
	end
	rolling = nil
	-- (Config.DodgeSpam: nothing to wait for. The server takes the next ask a little early.)
	readyAt = os.clock() + (if Config.DodgeSpam then 0 else D.Cooldown + MARGIN)
	local _, h, root = body()
	local t = os.clock() - r.t0
	if t < D.Time then
		Avatar.rollStop() -- (cut short: the turn ends with it)
		-- (Nothing of the burst is left on you: no faster than a walk the way it was going.)
		if root and h and h.Health > 0 and not r.blocked then
			local v = root.AssemblyLinearVelocity
			local along = v:Dot(r.dir)
			if along > Config.WalkSpeed then
				root.AssemblyLinearVelocity = v - r.dir * (along - Config.WalkSpeed)
			end
		end
	end
end

-- `asked`: by your own press (the server's yes is still to come); else the server started it.
local function start(dir: Vector3, asked: boolean)
	rolling = { t0 = os.clock(), dir = dir, confirmed = not asked, blocked = false }
	wantUntil = 0
	queued = nil
	Avatar.roll()
end

-- A press that asks for a roll: the roll's own key (`key`: on the ground or in the air), or a
-- press of jump in the air from a jump. A roll, if you may. True if one started.
local function try(key: boolean?): boolean
	if rolling or os.clock() < readyAt or not (key or jumped) then
		return false
	end
	local _, h, root = body()
	if not h or not root then
		return false
	end
	local state = h:GetState()
	if key then
		if not KEY_STATES[state] then
			return false
		end
	elseif state ~= Enum.HumanoidStateType.Jumping and state ~= Enum.HumanoidStateType.Freefall then
		return false
	end
	if cannot(h, root) or (deps and deps.Controls.isMenuOpen()) or UserInputService:GetFocusedTextBox() then
		return false
	end
	if key and deps and deps.Controls.setCrouch then
		deps.Controls.setCrouch(false) -- (from a crouch: up and over)
	end
	start(heading(h, root), true)
	Net.Request:FireServer("Dodge")
	return true
end

local function press()
	local now = os.clock()
	local quick = now - lastPress < QUICK
	lastPress = now
	if try() then
		return
	end
	if rolling and Config.DodgeSpam then
		queued = "jump" -- (pressed while rolling: the next roll, as this one ends)
	elseif quick and not rolling and now >= readyAt then
		wantUntil = now + D.Keep -- (a double press quicker than the jump: kept till your feet are off)
	end
end

-- The roll's own key. (Config.DodgeSpam: pressed while rolling, it's the next roll's.)
local function pressKey()
	if not try(true) and rolling and Config.DodgeSpam then
		queued = "key"
	end
end

-- Flat out, then down to a walk over the last of it.
local function speedAt(t: number): number
	local hold = D.Time * (1 - D.Ease)
	if t <= hold then
		return D.Speed
	end
	local k = math.clamp((t - hold) / math.max(D.Time - hold, 0.01), 0, 1)
	return D.Speed + (Config.WalkSpeed - D.Speed) * k
end

-- Your pace this frame while the burst lasts (client/Controls: the walk speed, and no jump).
function Dodge.pace(): number?
	local r = rolling
	if not r or r.blocked then
		return nil
	end
	return speedAt(os.clock() - r.t0)
end

function Dodge.isRolling(): boolean
	return rolling ~= nil
end

-- Before each physics step: the burst.
local function step(dt: number)
	local r = rolling
	if not r then
		if wantUntil > 0 then
			if os.clock() > wantUntil or try() then
				wantUntil = 0
			end
		end
		return
	end
	local c, h, root = body()
	local t = os.clock() - r.t0
	if not c or not h or not root or t >= D.Time or (not r.confirmed and t >= D.Confirm) or cannot(h, root) ~= nil then
		local again = queued
		queued = nil
		stop()
		-- (Config.DodgeSpam: a press made during that roll is the next one, from this same step.)
		if again and t >= D.Time then
			try(again == "key")
		end
		return
	end
	if r.blocked then
		return
	end
	local speed = speedAt(t)
	castParams.FilterDescendantsInstances = { c }
	castParams.CollisionGroup = root.CollisionGroup -- (what your body goes through is no wall)
	local hit = workspace:Spherecast(root.Position, CHEST, r.dir * (speed * dt + AHEAD), castParams)
	if hit and math.abs(hit.Normal.Y) < 0.6 then
		-- A wall, a fence, somebody: no further. What you still carry toward it is taken off.
		r.blocked = true
		local v = root.AssemblyLinearVelocity
		local into = v:Dot(r.dir)
		if into > 0 then
			root.AssemblyLinearVelocity = v - r.dir * into
		end
		return
	end
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(r.dir.X * speed, v.Y, r.dir.Z * speed)
end

-- The server's word: `Rolls` ticked up. Your own roll's yes; or, with none going, a roll of its own
-- starting (Studio's `night career dodge roll`: the way it names, RollWay, else as a press).
local function onRolls()
	local n = tonumber(player:GetAttribute("Rolls")) or 0
	if n == rollsSeen then
		return
	end
	rollsSeen = n
	local r = rolling
	if r then
		r.confirmed = true
		return
	end
	if not Config.DodgeRoll then
		return
	end
	local _, h, root = body()
	if not h or not root or cannot(h, root) then
		return
	end
	local way = player:GetAttribute("RollWay")
	start((if typeof(way) == "Vector3" then flat(way) else nil) or heading(h, root), false)
end

local function watch(c: Model)
	jumped = false
	rolling = nil
	wantUntil = 0
	queued = nil
	local h = c:WaitForChild("Humanoid", 10)
	if not h or not h:IsA("Humanoid") then
		return
	end
	h.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			jumped = true
		elseif new ~= Enum.HumanoidStateType.Freefall then
			jumped = false -- (down, or anything else: the next press is a jump's)
		end
	end)
end

function Dodge.init(d: any)
	if deps then
		return
	end
	deps = d or {}
	if not Config.DodgeRoll then
		return -- (off: no key bound, nothing asked, nothing answered)
	end
	rollsSeen = tonumber(player:GetAttribute("Rolls")) or 0
	player:GetAttributeChangedSignal("Rolls"):Connect(onRolls)
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player.CharacterAdded:Connect(watch)

	local function onJump(_, state: Enum.UserInputState, input: InputObject)
		if state == Enum.UserInputState.Begin then
			-- (A pad's A on a selected button is that button's.)
			if input.KeyCode ~= Enum.KeyCode.ButtonA or GuiService.SelectedObject == nil then
				press()
			end
		end
		return Enum.ContextActionResult.Pass -- (always: the jump is the player module's)
	end
	if Config.DodgeOnJump then
		ContextActionService:BindActionAtPriority(
			"GigglesDodge",
			onJump,
			false,
			PRIORITY,
			Enum.KeyCode.Space,
			Enum.KeyCode.ButtonA
		)
		UserInputService.JumpRequest:Connect(function()
			local t = os.clock()
			local fresh = t - lastAsk >= D.Tap
			lastAsk = t
			if fresh and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
				press()
			end
		end)
	else
		-- The roll's own key, and on a phone its own button (left of Crouch).
		ContextActionService:BindActionAtPriority("GigglesRoll", function(_, state: Enum.UserInputState)
			if state == Enum.UserInputState.Begin then
				pressKey()
			end
			return Enum.ContextActionResult.Sink
		end, true, PRIORITY, D.Key)
		ContextActionService:SetTitle("GigglesRoll", "Roll")
		ContextActionService:SetPosition("GigglesRoll", UDim2.new(1, -370, 1, -230))
		-- (A pad has no button to spare: A again in the air, as it was.)
		ContextActionService:BindActionAtPriority("GigglesDodge", onJump, false, PRIORITY, Enum.KeyCode.ButtonA)
	end

	RunService.PreSimulation:Connect(step)
	-- (After the player module's own word on which way you go, each frame: the roll's.)
	RunService:BindToRenderStep("GigglesDodgeMove", Enum.RenderPriority.Input.Value + 1, function()
		local r = rolling
		if r and not r.blocked then
			local _, h = body()
			if h then
				h:Move(r.dir, false)
			end
		end
	end)
end

return Dodge
