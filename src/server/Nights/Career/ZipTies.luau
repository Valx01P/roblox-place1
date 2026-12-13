-- ModuleScript → Server.Nights.Career.ZipTies
-- Zip ties (docs/CAREER.md "P"). Anyone a part registers (residents, guests, guards; the police
-- may too) can be tied up while they're knocked out, cowering in a corner, or frozen in fear:
-- hold E for TIE_TIME ("Tie up") within REACH of them. It uses one of your zip ties (A's gear:
-- Game.CareerGear.spend(player, "ZipTie", 1)). Tied, they sit on the floor with their wrists
-- behind their back for the rest of the heist: they can't move or call, and knocked over they
-- end up sitting tied again. They can still be killed (the body stays). The prompt only shows on
-- the screens of players who have zip ties (client People).
--
--   ZipTies.register(model, { canTie = (player?) -> boolean, onTied = (player) -> () })
--   ZipTies.isTied(model) -> boolean · ZipTies.tie(model, player?) (no tie spent: scripted use)
--   ZipTies.clear() · ZipTies.stop()     heist over
--   ZipTies.debug(d)                     night debug: ties [n] (lists the tied; gives you n ties)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)
local Residents = require(script.Parent.Residents)
local kit = Residents.kit

local ZipTies = {}

local TIE_TIME = 1.5
local REACH = 5 -- (the prompt's reach; the server allows a little more)
local PROMPT_TAG = "CareerTiePrompt" -- (client People shows it only to players with zip ties)
local GEAR_ID = "ZipTie"
local COUNT_ATTR = "CareerCount_ZipTie"
local QUIET = Color3.fromRGB(226, 220, 208)
local BAND = Color3.fromRGB(16, 16, 18)

type Entry = {
	model: Model,
	root: BasePart,
	handlers: { [string]: any },
	prompt: ProximityPrompt?,
	tied: boolean,
	seat: Seat?,
	by: Player?,
}

local Game: any = nil
local started = false
local entries: { [Model]: Entry } = {}

-- Spending one ------------------------------------------------------------------------------------

local function count(player: Player): number
	local gear = Game and Game.CareerGear
	if gear and type(gear.count) == "function" then
		local ok, n = pcall(gear.count, player, GEAR_ID)
		if ok and type(n) == "number" then
			return n
		end
	end
	local v = player:GetAttribute(COUNT_ATTR)
	return if typeof(v) == "number" then v else 0
end

local function spend(player: Player): boolean
	local gear = Game and Game.CareerGear
	if gear and type(gear.spend) == "function" then
		local ok, res = pcall(gear.spend, player, GEAR_ID, 1)
		return ok and res == true
	end
	-- (No Game.CareerGear yet: the attribute itself.)
	local n = player:GetAttribute(COUNT_ATTR)
	if typeof(n) == "number" and n >= 1 then
		player:SetAttribute(COUNT_ATTR, if n - 1 > 0 then n - 1 else nil)
		return true
	end
	return false
end

local function give(player: Player, n: number): number
	local gear = Game and Game.CareerGear
	if gear and type(gear.give) == "function" then
		local ok, res = pcall(gear.give, player, GEAR_ID, n)
		if ok and type(res) == "number" then
			return res
		end
	end
	local have = player:GetAttribute(COUNT_ATTR)
	local now = (if typeof(have) == "number" then have else 0) + n
	player:SetAttribute(COUNT_ATTR, now)
	return n
end

-- Tied --------------------------------------------------------------------------------------------

local function removePrompt(e: Entry)
	if e.prompt then
		e.prompt:Destroy()
		e.prompt = nil
	end
end

local function band(model: Model, handName: string)
	local hand = model:FindFirstChild(handName) :: BasePart?
	if not hand or hand:FindFirstChild("ZipTie") then
		return
	end
	local p = Instance.new("Part")
	p.Name = "ZipTie"
	p.Size = Vector3.new(hand.Size.X + 0.08, 0.1, hand.Size.Z + 0.08)
	p.Color = BAND
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = hand.CFrame * CFrame.new(0, hand.Size.Y * 0.3, 0)
	local w = Instance.new("WeldConstraint")
	w.Part0 = hand
	w.Part1 = p
	w.Parent = p
	p.Parent = hand
end

-- Sat down on the floor where they are (a seat of their own under them), wrists behind.
local function seatDown(e: Entry)
	local root = e.root
	if not root.Parent or Bystanders.isDown(e.model) or Bystanders.isDead(e.model) then
		return
	end
	local seat = e.seat
	if not seat or not seat.Parent then
		local s = Instance.new("Seat")
		s.Name = "TiedSeat"
		s.Size = Vector3.new(2, 0.2, 2)
		s.Transparency = 1
		s.Anchored = true
		s.CanCollide = false
		s.CanQuery = false
		s.CanTouch = false
		s.CastShadow = false
		s.Parent = kit.folder()
		e.seat = s
		seat = s
	end
	local floor = kit.floorAt(root.Position, 7) or (root.Position - Vector3.new(0, 3, 0))
	local look = kit.flat(root.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1);
	(seat :: Seat).CFrame = CFrame.lookAt(floor + Vector3.new(0, 0.1, 0), floor + Vector3.new(0, 0.1, 0) + look)
	Bystanders.setPose(e.model, "sit", seat)
	kit.pose(e.model, { tied = true })
end

local function tie(e: Entry, by: Player?)
	if e.tied then
		return
	end
	e.tied = true
	e.by = by
	removePrompt(e)
	e.model:SetAttribute("Tied", true)
	local onTied = e.handlers.onTied
	if type(onTied) == "function" then
		local ok, err = pcall(onTied, by)
		if not ok then
			warn("[ZipTies] onTied:", err)
		end
	end
	band(e.model, "LeftHand")
	band(e.model, "RightHand")
	kit.sfx(
		"CareerZip",
		e.root,
		{ Volume = 0.75, PlaybackSpeed = 1.55, RollOffMinDistance = 4, RollOffMaxDistance = 40 }
	)
	seatDown(e) -- (silent: a building's people say only "Help!" and "What was that?")
end

local function tryTie(e: Entry, player: Player)
	if e.tied or not e.model.Parent or Bystanders.isDead(e.model) then
		return
	end
	if player:GetAttribute("Status") ~= "Alive" or Seated.vehicle(player.Character) then
		return
	end
	if
		player:GetAttribute("CarryingHeavy") == true -- (both hands on something: Career/Handling)
		or player:GetAttribute("Ragdoll")
		or player:GetAttribute("CareerDowned")
	then
		return
	end
	local pr = kit.rootOf(player)
	if not pr or (pr.Position - e.root.Position).Magnitude > REACH + 3 then
		return
	end
	local can = e.handlers.canTie
	local ok, yes = pcall(can, player)
	if not ok or yes ~= true then
		return
	end
	if not spend(player) then
		Net.Event:FireClient(player, "Notify", "No zip ties.", QUIET)
		return
	end
	tie(e, player)
end

local function makePrompt(e: Entry)
	local at = e.model:FindFirstChild("UpperTorso") :: BasePart? or e.root
	local p = Instance.new("ProximityPrompt")
	p.Name = "TiePrompt"
	p.ActionText = "Tie up"
	p.ObjectText = "Zip tie"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.HoldDuration = TIE_TIME
	p.MaxActivationDistance = REACH
	p.RequiresLineOfSight = false
	p.Parent = at
	CollectionService:AddTag(p, PROMPT_TAG)
	p.Triggered:Connect(function(player)
		tryTie(e, player)
	end)
	e.prompt = p
end

local function forget(model: Model)
	local e = entries[model]
	if not e then
		return
	end
	entries[model] = nil
	removePrompt(e)
	if e.seat then
		e.seat:Destroy()
		e.seat = nil
	end
end

local function entryTick(e: Entry)
	local model = e.model
	if not model.Parent then
		forget(model)
		return
	end
	if Bystanders.isDead(model) then
		removePrompt(e)
		if e.seat then
			e.seat:Destroy()
			e.seat = nil
		end
		return
	end
	if e.tied then
		-- (Knocked over and up again: sat back down, still tied.)
		local h = model:FindFirstChildOfClass("Humanoid")
		if h and not Bystanders.isDown(model) and (h.SeatPart == nil or h.SeatPart ~= e.seat) then
			seatDown(e)
		end
		return
	end
	local ok, can = pcall(e.handlers.canTie, nil)
	local want = ok and can == true
	if want and not e.prompt then
		makePrompt(e)
	elseif not want and e.prompt then
		removePrompt(e)
	end
end

-- Public -------------------------------------------------------------------------------------------------

function ZipTies.register(model: Model, handlers: { [string]: any })
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or type(handlers) ~= "table" or type(handlers.canTie) ~= "function" then
		return
	end
	entries[model] = {
		model = model,
		root = root,
		handlers = handlers,
		prompt = nil,
		tied = false,
		seat = nil,
		by = nil,
	}
	model.Destroying:Connect(function()
		forget(model)
	end)
end

function ZipTies.isTied(model: Model): boolean
	local e = entries[model]
	return e ~= nil and e.tied
end

-- Tied up without spending one (a night's own script, or the debug).
function ZipTies.tie(model: Model, by: Player?): boolean
	local e = entries[model]
	if not e or e.tied or Bystanders.isDead(model) then
		return false
	end
	tie(e, by)
	return true
end

function ZipTies.clear()
	for model in entries do
		forget(model)
	end
	table.clear(entries)
end

function ZipTies.stop()
	ZipTies.clear()
end

function ZipTies.describe(): string
	local tied, ready = 0, 0
	for _, e in entries do
		if e.tied then
			tied += 1
		elseif e.prompt then
			ready += 1
		end
	end
	return string.format("%d tied · %d could be (down, cowering or frozen)", tied, ready)
end

-- Night debug: `career ties` lists them; `career ties 5` gives you five.
function ZipTies.debug(d: { [string]: any })
	d.ties = function(player: Player?, arg: any): string
		local n = tonumber(arg)
		if player and n and n > 0 then
			give(player, math.floor(n))
			return string.format("%s has %d zip ties · %s", player.Name, count(player), ZipTies.describe())
		end
		return ZipTies.describe()
	end
	d.zipties = d.ties
end

function ZipTies.init(game_: any)
	Game = if type(game_) == "table" and game_.Houses == nil then game_ else Game
	if started then
		return
	end
	started = true
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 or next(entries) == nil then
			return
		end
		acc = 0
		for _, e in entries do
			local ok, err = pcall(entryTick, e)
			if not ok then
				warn("[ZipTies]", err)
			end
		end
	end)
end

return ZipTies
