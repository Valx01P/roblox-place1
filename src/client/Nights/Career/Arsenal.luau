-- ModuleScript → Client.Nights.Career.Arsenal
-- The arsenal on your side (server Career/Arsenal; the switch and every number: ARSENAL in
-- Shared.Nights.Career). Every shot of these guns is drawn by the code that draws the police's
-- (client Career/Energy and Career/Cops, off the server's own events), so there's little here:
--   • Your click (client/Gun's Gun.onArsenal, after it has sent the shot): an empty cell clicks
--     and says nothing; a gun that fires at once kicks; one that charges (the Tesla gun, the
--     lance, the bomb launcher) kicks when the charge is done, and just before that tells the
--     server where you're looking by then ("Drive" { career = "Arsenal", look, origin }), so the
--     shot goes where you've turned to and not where you clicked.
--   • "CareerArsenal", "charge", shooter, id, seconds: the plasma bomb launcher charging in a
--     player's hands. Career/Energy draws an officer's (the green round him, the light, the
--     bolts off the cell, the hum) from his gun's core and where he stands; it's handed a
--     stand-in with the two it looks for (a "Gun" with its "Core", a "HumanoidRootPart"), kept
--     on the player's own.
--   • "CareerArsenal", "chargeEnd", shooter, id: a charge called off (put away, knocked down,
--     walked off): its glow goes out.
-- Inert with ARSENAL off, and until one of them is fired.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Gun = require(script.Parent.Parent.Parent.Gun)

local Arsenal = {}

local AIM_LEAD = 0.08 -- seconds before a charge ends that your aim is sent (it has to get there)
local HOLD_SLACK = 0.05 -- seconds before a held charge ends that letting go no longer calls it off (it's away)
local DRY_GAP = 0.35 -- seconds between two dry clicks (a held trigger)

local player = Players.LocalPlayer
local ctx: any = nil
local inited = false
local dryAt = -10
local chargeSeq = 0
-- The stand-ins up now: shooter → { model, conn }.
local standIns: { [Player]: any } = {}

local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.RespectCanCollide = true

local function energy(): any?
	local mod = script.Parent:FindFirstChild("Energy")
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

-- Where you're looking now, as client/Gun sends a click's: the camera's line; over the shoulder,
-- from your head at whatever's under the crosshair.
local function aim(gun: any): (Vector3?, Vector3?)
	local cam = workspace.CurrentCamera
	local c = player.Character
	if not cam or not c then
		return nil, nil
	end
	local look = cam.CFrame.LookVector
	local origin = cam.CFrame.Position
	local head = c:FindFirstChild("Head")
	if head and head:IsA("BasePart") and ctx.Avatar.isShoulderView() then
		local start = origin + look * math.max(0, (head.Position - origin):Dot(look))
		aimParams.FilterDescendantsInstances = { c }
		local hit = workspace:Raycast(start, look * gun.Range, aimParams)
		local target = if hit then hit.Position else start + look * gun.Range
		local toTarget = target - head.Position
		if toTarget.Magnitude > 2 then
			look = toTarget.Unit
			origin = head.Position
		end
	end
	return look, origin
end

-- client/Gun's hook: your click with one of these out, the shot already sent.
local function fired(gun: any, _muzzle: Vector3, _origin: Vector3, _look: Vector3, empty: boolean)
	if empty then
		local t = os.clock()
		if t - dryAt >= DRY_GAP then
			dryAt = t
			ctx.Audio.play("GunDry", { Volume = 0.8 })
		end
		return
	end
	if not gun.Charge then
		Gun.kick(gun)
		return
	end
	chargeSeq += 1
	local mine = chargeSeq
	task.delay(math.max(gun.Charge - AIM_LEAD, 0), function()
		if mine ~= chargeSeq or player:GetAttribute("Equipped") ~= gun.Id then
			return
		end
		local look, origin = aim(gun)
		if look then
			Net.Request:FireServer("Drive", { career = "Arsenal", look = look, origin = origin })
		end
	end)
	task.delay(gun.Charge, function()
		if mine == chargeSeq and player:GetAttribute("Equipped") == gun.Id then
			Gun.kick(gun)
		end
	end)
	-- A charge that lasts only while the button is down (the row's ChargeHold: the bomb launcher,
	-- Shared's BOMB_CHARGE_HOLD). Let go before it's done: no kick, no aim sent, and the server's
	-- told to call it off ("chargeEnd" comes back and the green goes out).
	local hotbar = ctx.Hotbar
	if gun.ChargeHold and hotbar and typeof(hotbar.isHeld) == "function" then
		local till = os.clock() + gun.Charge - HOLD_SLACK
		local conn: RBXScriptConnection
		conn = RunService.Heartbeat:Connect(function()
			if mine ~= chargeSeq or os.clock() >= till then
				conn:Disconnect()
			elseif not hotbar.isHeld() then
				conn:Disconnect()
				chargeSeq += 1
				Net.Request:FireServer("Drive", { career = "Arsenal", release = true })
			end
		end)
	end
end

local function part(name: string, at: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.one * 0.2
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = at
	return p
end

local function drop(shooter: Player)
	local s = standIns[shooter]
	if not s then
		return
	end
	standIns[shooter] = nil
	s.conn:Disconnect()
	local E = energy()
	if E and typeof(E.aimEnd) == "function" then
		pcall(E.aimEnd, s.model)
	end
	s.model:Destroy()
end

-- The bomb launcher charging in `shooter`'s hands for `seconds`.
local function charge(shooter: any, id: any, seconds: any)
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") or type(seconds) ~= "number" then
		return
	end
	local E = energy()
	local c = shooter.Character
	local held = c and c:FindFirstChild("Held" .. tostring(id))
	local gun = held and held:FindFirstChild("Gun")
	local core = gun and gun:FindFirstChild("Core")
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if
		not (E and typeof(E.charge) == "function" and core and core:IsA("BasePart") and root and root:IsA("BasePart"))
	then
		return
	end
	drop(shooter)
	local model = Instance.new("Model")
	model.Name = "ArsenalCharge"
	local stand = Instance.new("Model")
	stand.Name = "Gun"
	stand.Parent = model
	local at = part("Core", core.CFrame)
	at.Parent = stand
	local feet = part("HumanoidRootPart", root.CFrame)
	feet.Parent = model
	model.Parent = workspace
	local s = { model = model, conn = nil :: any }
	s.conn = RunService.RenderStepped:Connect(function()
		if core.Parent then
			at.CFrame = core.CFrame
		end
		if root.Parent then
			feet.CFrame = root.CFrame -- (one who charges on the move, BOMB_CHARGE_MOVING: the green goes with them)
		end
	end)
	standIns[shooter] = s
	local ok, err = pcall(E.charge, model, seconds, "bomb")
	if not ok then
		warn("[Career Arsenal] the charge:", err)
	end
	-- (Energy's own are gone by then.)
	task.delay(seconds + 0.5, function()
		if standIns[shooter] == s then
			drop(shooter)
		end
	end)
end

-- A charge called off: the bomb launcher's stand-in, or the glow on the Tesla gun's own core.
local function chargeEnd(shooter: any, id: any)
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") then
		return
	end
	if shooter == player then
		chargeSeq += 1 -- (no kick, no aim sent)
	end
	drop(shooter)
	local c = shooter.Character
	local held = c and c:FindFirstChild("Held" .. tostring(id))
	local E = energy()
	if held and E and typeof(E.aimEnd) == "function" then
		pcall(E.aimEnd, held)
	end
end

function Arsenal.init(context: any)
	if inited or not Shared.Arsenal then
		return
	end
	inited = true
	ctx = context
	Gun.onArsenal = fired
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any)
		if kind ~= "CareerArsenal" then
			return
		end
		if what == "charge" then
			charge(a, b, c)
		elseif what == "chargeEnd" then
			chargeEnd(a, b)
		end
	end)
	Players.PlayerRemoving:Connect(drop)
end

return Arsenal
