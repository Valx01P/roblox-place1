-- ModuleScript → Server.Nights.Career.ZipTies
-- Zip ties (docs/CAREER.md "P"). Anyone a part registers (residents, guests, guards; the police
-- may too) can be tied up while they're knocked out, cowering in a corner, or frozen in fear:
-- hold E for TIE_TIME ("Tie up") within REACH of them. It uses one of your zip ties (A's gear:
-- Game.CareerGear.spend(player, "ZipTie", 1)). Tied, they sit on the floor with their wrists
-- behind their back: they can't move or call, and knocked over they end up sitting tied again.
-- They can still be killed (the body stays). The prompt only shows on the screens of players who
-- have zip ties (client People).
-- A tie holds for LAST seconds (2026-12-15, the owner: "when we ziptie them there should also be a
-- timer, zip ties should only last a minute and a half"). The time left counts down over them
-- (client WakeTimers reads the tag TieTimer and the attributes TieAt, on the server's clock, and
-- TieFor), and when it's up they work the tie loose and get up: the bands are gone, they're
-- nobody's to hold any more and their part is told (handlers.onFreed: a resident hides again and
-- dials if you're still there, a guard is after you and radios it in). They can be tied again
-- with another tie. TIES_LAST = false: tied for the rest of the heist, as it was, and no timer.
--
--   ZipTies.register(model, { canTie = (player?) -> boolean, onTied = (player) -> (),
--                             onFreed = ((player?) -> ())? })   (player: whoever tied them)
--   ZipTies.isTied(model) -> boolean · ZipTies.tie(model, player?) (no tie spent: scripted use)
--   ZipTies.clear() · ZipTies.stop()     heist over
--   ZipTies.debug(d)                     night debug: ties [n] (lists the tied; gives you n ties)
--                                        · ties near (the nearest who can be is tied by you, no tie
--                                        spent) · ties soon (every tie gives in 5 seconds)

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
-- Players walk through someone tied (2026-12-18, the owner: "tied npcs should be walkable as
-- well"): Bystanders.pass, on at the tie and off when it gives. false: a tied person sat in a
-- doorway is in the way, as before.
local TIED_PASS = true
local TIES_LAST = true -- (false: a tie holds for the rest of the heist, as it did)
local LAST = 90 -- seconds a tie holds ("a minute and a half")
local TIMER_TAG = "TieTimer" -- (client WakeTimers counts it down over them)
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
	untilT: number?, -- (os.clock() at which the tie gives: TIES_LAST)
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

-- The countdown's marks, for whoever watches (client WakeTimers): `seconds` from now, or nil for none.
local function mark(model: Model, seconds: number?)
	if seconds then
		model:SetAttribute("TieFor", seconds)
		model:SetAttribute("TieAt", workspace:GetServerTimeNow() + seconds)
		CollectionService:AddTag(model, TIMER_TAG)
	elseif model:GetAttribute("TieAt") ~= nil then
		CollectionService:RemoveTag(model, TIMER_TAG)
		model:SetAttribute("TieAt", nil)
		model:SetAttribute("TieFor", nil)
	end
end

local function tie(e: Entry, by: Player?)
	if e.tied then
		return
	end
	e.tied = true
	e.by = by
	removePrompt(e)
	e.model:SetAttribute("Tied", true)
	if TIED_PASS then
		Bystanders.pass(e.model, true)
	end
	if TIES_LAST then
		e.untilT = os.clock() + LAST
		mark(e.model, LAST)
	end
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

-- The tie's given (LAST seconds on): the bands off, up off the floor, and their part's told. Only
-- called on someone alive and on their feet (well, sat): see entryTick.
local function free(e: Entry)
	local model, by = e.model, e.by
	e.tied = false
	e.by = nil
	e.untilT = nil
	model:SetAttribute("Tied", nil)
	mark(model, nil)
	if TIED_PASS then
		Bystanders.pass(model, false)
	end
	for _, handName in { "LeftHand", "RightHand" } do
		local hand = model:FindFirstChild(handName)
		local b = hand and hand:FindFirstChild("ZipTie")
		if b then
			b:Destroy()
		end
	end
	Bystanders.setPose(model, "stand") -- (off the seat, on their feet)
	kit.pose(model, {})
	if e.seat then
		e.seat:Destroy()
		e.seat = nil
	end
	kit.sfx("CareerZip", e.root, { Volume = 0.5, PlaybackSpeed = 0.8, RollOffMinDistance = 4, RollOffMaxDistance = 40 })
	local onFreed = e.handlers.onFreed
	if type(onFreed) == "function" then
		local ok, err = pcall(onFreed, if by and by.Parent then by else nil)
		if not ok then
			warn("[ZipTies] onFreed:", err)
		end
	end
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
	mark(model, nil)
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
		mark(model, nil) -- (no countdown over a body)
		if e.seat then
			e.seat:Destroy()
			e.seat = nil
		end
		return
	end
	if e.tied then
		local down = Bystanders.isDown(model)
		if e.untilT and os.clock() >= e.untilT and not down then
			free(e) -- (time's up; one who's out cold at that moment is free once they stir)
			return
		end
		-- (Knocked over and up again: sat back down, still tied.)
		local h = model:FindFirstChildOfClass("Humanoid")
		if h and not down and (h.SeatPart == nil or h.SeatPart ~= e.seat) then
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
		untilT = nil,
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
	local soonest = math.huge
	for _, e in entries do
		if e.tied then
			tied += 1
			if e.untilT then
				soonest = math.min(soonest, e.untilT - os.clock())
			end
		elseif e.prompt then
			ready += 1
		end
	end
	return string.format(
		"%d tied%s · %d could be (down, cowering or frozen)",
		tied,
		if soonest < math.huge then string.format(" (the first gives in %.0f s)", soonest) else "",
		ready
	)
end

-- Night debug: `career ties` lists them; `career ties 5` gives you five.
function ZipTies.debug(d: { [string]: any })
	d.ties = function(player: Player?, arg: any): string
		local a = string.lower(tostring(arg or ""))
		if a == "near" and player then
			-- (the nearest who can be tied right now is, by `player`, without spending one)
			local pr = kit.rootOf(player)
			local best, bestD = nil, math.huge
			for _, e in entries do
				local ok, can = pcall(e.handlers.canTie, nil)
				local dd = if pr then (e.root.Position - pr.Position).Magnitude else 0
				if ok and can == true and not e.tied and not Bystanders.isDead(e.model) and dd < bestD then
					best, bestD = e, dd
				end
			end
			if not best then
				return "nobody can be tied · " .. ZipTies.describe()
			end
			tie(best, player)
			return string.format("tied %s, %.0f studs off · %s", best.model.Name, bestD, ZipTies.describe())
		end
		if a == "soon" then
			local n = 0
			for _, e in entries do
				if e.tied and e.untilT then
					e.untilT = os.clock() + 5
					mark(e.model, 5)
					n += 1
				end
			end
			return string.format("%d ties give in 5 s · %s", n, ZipTies.describe())
		end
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
