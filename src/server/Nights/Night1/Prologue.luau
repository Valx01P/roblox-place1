-- ModuleScript → ServerScriptService.Server.Nights.Night1.Prologue
-- The first few minutes of Night 1, before the school's chain: what anyone would actually do.
--   Car      you're all in the crashed car, the radio playing. The driver tries the key (W)
--   Inspect  it won't start: get out and look it over (the hood, the tires). What's broken
--            is news to everybody, and the car's own fix-it list shows up (Car.sideText)
--   School   no signal out here. Through the trees there's a school: a phone? tools? anyone?
--   Done     at the gate: it's chained shut. From here Objectives' "Woods" text takes over
--            (read the notice board, find the bolt cutters...)
-- Until the car's been looked over (Car, Inspect) nobody gets farther than TETHER studs from it:
-- the first task teaches you to read the objective panel (client Night1 holds you at the edge
-- and points at the panel; the server pulls back anyone past TETHER + TETHER_SLACK). After that
-- you're trusted: roam anywhere. Whoever reaches the gate first ends the prologue.
-- Objectives asks for the HUD text / markers through hooks.stageText / hooks.stageWhere.

local Players = game:GetService("Players")

local Prologue = {}

local GATE_REACH = 24 -- studs from the gate that count as "there"
local TETHER = 30 -- how far from the car anyone gets before it's been looked over
local TETHER_SLACK = 8

local Game
local Car
local state = "Done"
local token = 0

local function notify(player: Player?, text: string, color: Color3?)
	Game.Objectives.notify(player, text, color)
end

local gs = require(game:GetService("ReplicatedStorage").Shared.Net).gameState()

local function carCenter(): Vector3?
	local info = Game.Map.Woods.Car
	return info and info.Model and info.Model:GetPivot().Position
end

local function setTether()
	local on = state == "Car" or state == "Inspect"
	local center = if on then carCenter() else nil
	gs:SetAttribute("Tether", center)
	gs:SetAttribute("TetherRadius", if center then TETHER else nil)
end

local function set(s: string)
	if state == s then
		return
	end
	state = s
	setTether()
	Game.Objectives.refresh()
end

-- The backstop: anyone well past the tether (lag, a glitch, a shove) is put back at its edge.
local function holdNearCar()
	local center = gs:GetAttribute("Tether")
	if typeof(center) ~= "Vector3" then
		return
	end
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if r and hum and not hum.SeatPart and not r.Anchored then
			local off = Vector3.new(r.Position.X - center.X, 0, r.Position.Z - center.Z)
			if off.Magnitude > TETHER + TETHER_SLACK then
				local at = center + off.Unit * (TETHER - 3)
				p.Character:PivotTo(
					CFrame.new(
						Vector3.new(at.X, r.Position.Y + 1, at.Z),
						Vector3.new(center.X, r.Position.Y + 1, center.Z)
					)
				)
			end
		end
	end
end

local function driverSeated(): boolean
	local info = Game.Map.Woods.Car
	local seat = info and info.Driver
	return seat ~= nil and seat.Occupant ~= nil
end

function Prologue.state(): string
	return state
end

-- The HUD line for the Woods stage while the prologue runs (nil: Objectives' own text).
function Prologue.text(stage: string): string?
	if stage ~= "Woods" or state == "Done" then
		return nil
	end
	if state == "Car" then
		if driverSeated() then
			return "Engine's dead. DRIVER: try the engine (E, or hold W)"
		end
		return "Engine's dead. Get in the DRIVER'S seat (E)"
	elseif state == "Inspect" then
		return "It won't start. Get out (SPACE), check the HOOD and TIRES"
	end
	return "No signal. Find the old SCHOOL through the trees. A phone? Anyone?"
end

-- The HUD's short goal and its thought for the Woods stage while the prologue runs.
function Prologue.goal(stage: string): (string?, string?)
	if stage ~= "Woods" or state == "Done" then
		return nil, nil
	end
	if state == "Car" then
		local thought = "It just died. Out here, of all places."
		if driverSeated() then
			return "Try the engine", thought
		end
		return "Get in the driver's seat", thought
	elseif state == "Inspect" then
		local thought = "It won't turn over. I should take a look."
		-- One line on the checklist, its count going up (HUD: only the digits change, so it's
		-- updated in place rather than ticked off and rewritten).
		local looked = (if Car.looked("bonnet") then 1 else 0) + (if Car.looked("tyres") then 1 else 0)
		return string.format("Check the hood and tires (%d/2)", looked), thought
	end
	return "Find the school through the trees",
		"No signal, and the car's going nowhere. There was a school back up the road. Maybe someone's there."
end

function Prologue.where(stage: string): { any }?
	if stage ~= "Woods" or state == "Done" then
		return nil
	end
	local woods = Game.Map.Woods
	local info = woods.Car
	if not info then
		return nil
	end
	if state == "Car" then
		return { info.Spots.DriverDoor }
	elseif state == "Inspect" then
		return { info.Spots.Engine, info.Spots.Tyre }
	end
	return { woods.Gate.Position }
end

local function watch(myToken: number)
	local woods = Game.Map.Woods
	local gate = woods.Gate.Position
	local flags = Game.Objectives.flags
	while myToken == token and state ~= "Done" do
		task.wait(0.5)
		if myToken ~= token then
			return
		end
		if Game.Objectives.stage ~= "Woods" or flags.gateNoteRead then
			set("Done")
			return
		end
		holdNearCar()
		for _, p in Players:GetPlayers() do
			local r = Game.Survivors.isAlive(p) and Game.Survivors.root(p)
			if r and (r.Position - gate).Magnitude < GATE_REACH then
				notify(
					nil,
					p.DisplayName .. " reached the school. The gate's CHAINED. Nobody gets in... or out.",
					Color3.fromRGB(255, 210, 150)
				)
				set("Done")
				return
			end
		end
	end
end

function Prologue.build(game_, car)
	Game = game_
	Car = car
	Car.hooks.tried = function()
		if state == "Car" then
			set("Inspect")
		else
			Game.Objectives.refresh()
		end
	end
	Car.hooks.inspected = function(all: boolean)
		if state == "Car" then
			set("Inspect")
		end
		if all and state == "Inspect" then
			set("School")
		else
			Game.Objectives.refresh()
		end
	end
end

function Prologue.reset()
	token += 1
	state = "Car"
	setTether()
	task.spawn(watch, token)
end

function Prologue.stop()
	token += 1
	state = "Done"
	setTether()
end

return Prologue
