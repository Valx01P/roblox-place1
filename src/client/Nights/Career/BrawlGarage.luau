-- ModuleScript → Client.Nights.Career.BrawlGarage
-- The town brawl's car, moped and attack helicopter, client side (shared BrawlGarage: the switch,
-- the numbers, the squares; server Career/BrawlGarage stands them and keeps them).
--   • The squares: each kind's hotbar square (a switch square: UI/Hotbar.addSwitch, as a pack's)
--     asks the server ("Drive" { career = "BrawlGarage", act = "use", id }). It's lit while yours
--     stands (player attribute BrawlGarageOut_<kind>). What you hold stays held. A press the
--     server won't take blinks the square red (no words).
--   • The helicopter's rockets: at the stick of a brawl's helicopter (its model carries the
--     attribute BrawlGarage = "Heli"), R (a pad's left trigger, a touch button) sends one where
--     the view's middle points ("Drive" { career = "BrawlGarage", act = "rocket", aim }), no
--     more often than RocketGap. The rest of flying it, its guns included, is client
--     Career/Chopper's, as for any of them; a car and a moped are client Vehicles/FreeCar's and
--     Career/Moped's.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local G = require(ReplicatedStorage.Shared.BrawlGarage)

local Garage = {}

local player = Players.LocalPlayer
local ROCKET = "BrawlHeliRocket"
local PRIORITY = 3600 -- (the helicopter's own keys': above the hotbar)
local RANGE = 400 -- studs the aim's looked for

local ctx: any = nil
local gs = Net.gameState()
local lastPressed: string? = nil -- (the square pressed last: the one that blinks if it's refused)
local bound = false
local lastRocket = -99
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude

-- The squares ----------------------------------------------------------------------------------------

local function canPress(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return false
	end
	local C = ctx and ctx.Controls
	if C and ((C.inScene and C.inScene()) or (C.isMenuOpen and C.isMenuOpen())) then
		return false
	end
	return not player:GetAttribute("AtComputer") and not player:GetAttribute("Hidden")
end

local function press(id: string)
	lastPressed = G.Kinds[id].item
	local A = ctx and ctx.Audio
	if A and typeof(A.play) == "function" then
		pcall(A.play, "Click", { Volume = 0.3, PlaybackSpeed = 0.7 })
	end
	Net.Request:FireServer("Drive", { career = "BrawlGarage", act = "use", id = id })
end

-- The rockets ------------------------------------------------------------------------------------------

-- The brawl's helicopter you're at the stick of, if you are.
local function flown(): Model?
	if player:GetAttribute("ChopperSeat") ~= 1 then
		return nil
	end
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	local model = seat and seat.Parent
	if model and model:IsA("Model") and model:GetAttribute(G.Mark) == "Heli" and not model:GetAttribute("Wrecked") then
		return model
	end
	return nil
end

local function fireRocket()
	local model = flown()
	local camera = workspace.CurrentCamera
	local now = os.clock()
	if not model or not camera or now - lastRocket < G.RocketGap then
		return
	end
	lastRocket = now
	-- (The point the view's middle is on, as the pods' aim: looked for from the helicopter on.)
	local cf = camera.CFrame
	local look = cf.LookVector
	local root = model.PrimaryPart
	local start = cf.Position + look * math.max(0, if root then (root.Position - cf.Position):Dot(look) else 0)
	aimParams.FilterDescendantsInstances = { model, player.Character :: Instance }
	local hit = workspace:Raycast(start, look * RANGE, aimParams)
	Net.Request:FireServer("Drive", {
		career = "BrawlGarage",
		act = "rocket",
		aim = if hit then hit.Position else start + look * RANGE,
	})
end

local function bindRocket(on: boolean)
	if on == bound then
		return
	end
	bound = on
	if on then
		ContextActionService:BindActionAtPriority(ROCKET, function(_, state)
			if state == Enum.UserInputState.Begin then
				fireRocket()
			end
			return Enum.ContextActionResult.Sink
		end, true, PRIORITY, Enum.KeyCode.R, Enum.KeyCode.ButtonL2)
		ContextActionService:SetTitle(ROCKET, "Rocket")
		ContextActionService:SetPosition(ROCKET, UDim2.new(1, -270, 1, -190))
	else
		ContextActionService:UnbindAction(ROCKET)
	end
end

-- Contract -------------------------------------------------------------------------------------------

function Garage.init(context: any)
	ctx = context
	if not G.On then
		return -- (BRAWL_GARAGE is off, or there's no brawl in this build: nothing here)
	end
	local hotbar = ctx.Hotbar
	if hotbar and typeof(hotbar.addSwitch) == "function" then
		for id, kind in G.Kinds do
			hotbar.addSwitch(kind.item, function()
				if canPress() then
					press(id)
				end
			end, function(): boolean
				return player:GetAttribute(kind.out) == true
			end)
		end
	end
	player:GetAttributeChangedSignal(G.Denied):Connect(function()
		if lastPressed and hotbar and typeof(hotbar.blink) == "function" then
			hotbar.blink(lastPressed)
		end
	end)
	-- (The rocket key is the pilot's only, and only a brawl's helicopter's: bound while that's so.)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.15 then
			acc = 0
			bindRocket(flown() ~= nil)
		end
	end)
end

return Garage
