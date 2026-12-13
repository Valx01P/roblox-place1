-- ModuleScript → ServerScriptService.Server.Nights.Night1.Radio
-- The car radio still works (unless the battery's dead). The night starts with it playing;
-- E on the dash turns the dial: 88.1 WLCR (late-night oldies) → 101.5 (the news, and what
-- the news says about tonight) → the dead air between stations → OFF → back round.
-- The server only keeps the dial, as attributes on the car model:
--   RadioStation  "Off" | "Oldies" | "News" | "Static"
--   RadioStart    server time the station was tuned in (clients sync their playback to it)
--   RadioSeed     the oldies' running order this round
--   RadioWarpAt   once a round, the song on 88.1 slows down and something counts to twenty
-- Every client plays it from the dash speaker (Client.Nights.Night1.Radio). It is NOISE: a
-- radio playing in the woods carries, and the monster has very good hearing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)

local Radio = {}

local DIAL = { "Oldies", "News", "Static", "Off" }
local LABEL = {
	Off = "Car radio",
	Oldies = "88.1 WLCR · oldies",
	News = "101.5 · the late news",
	Static = "between stations",
}
local NOISE = 34 -- a car radio, windows up
local WARP_AFTER = { 45, 100 } -- seconds of 88.1 before the song goes wrong (once a round)

local Game
local car: Model? = nil
local speaker: BasePart? = nil
local prompt: ProximityPrompt? = nil
local powered: () -> boolean = function()
	return true
end
local token = 0
local warped = false

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function sfx(name: string, where: BasePart, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, where, props)
end

local function station(): string
	return car and car:GetAttribute("RadioStation") or "Off"
end

local function setStation(name: string)
	local m = car
	if not m then
		return
	end
	m:SetAttribute("RadioStation", name)
	m:SetAttribute("RadioStart", now())
	if name == "Oldies" and not warped and m:GetAttribute("RadioWarpAt") == 0 then
		m:SetAttribute("RadioWarpAt", now() + math.random(WARP_AFTER[1], WARP_AFTER[2]))
	end
	if prompt then
		prompt.ActionText = if name == "Off" then "Turn on" else "Turn the dial"
		prompt.ObjectText = LABEL[name] or "Car radio"
	end
end

local function noiseLoop(myToken: number)
	while myToken == token do
		task.wait(3)
		local s = speaker
		if myToken ~= token or not s then
			break
		end
		if station() ~= "Off" then
			Game.Noise.emit(s.Position, NOISE, "Radio")
		end
		-- The warp happened (the clients play it); it doesn't come back.
		local m = car
		local at = m and m:GetAttribute("RadioWarpAt") or 0
		if not warped and at > 0 and now() > at + 8 then
			warped = true
		end
	end
end

function Radio.build(game_, info: { [string]: any }, isPowered: () -> boolean)
	Game = game_
	powered = isPowered
	car = info.Model
	local root = info.Root :: BasePart
	-- The speaker sits in the middle of the dash: the prompt shows from every seat.
	local p = Instance.new("Part")
	p.Name = "RadioSpeaker"
	p.Size = Vector3.new(0.6, 0.3, 0.3)
	p.CFrame = root.CFrame * CFrame.new(0.3, 3.85, -2.55)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = info.Model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = p
	weld.Parent = p
	speaker = p
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = "Turn on"
	pr.ObjectText = LABEL.Off
	pr.HoldDuration = 0
	pr.MaxActivationDistance = 5.5
	pr.RequiresLineOfSight = false
	-- (Its own key: from the driver's seat the ignition's E is just as close.)
	pr.KeyboardKeyCode = Enum.KeyCode.R
	pr.GamepadKeyCode = Enum.KeyCode.ButtonY
	pr.Parent = p
	prompt = pr
	pr.Triggered:Connect(function(player)
		if not Game.Survivors.isAlive(player) then
			return
		end
		if not powered() then
			sfx("N1RadioClick", p, { Volume = 0.6 })
			Game.Objectives.notify(
				player,
				"Nothing. The radio's as dead as the battery.",
				Color3.fromRGB(255, 200, 120)
			)
			return
		end
		local cur = station()
		local nextName = DIAL[1]
		for i, name in DIAL do
			if name == cur then
				nextName = DIAL[i % #DIAL + 1]
				break
			end
		end
		sfx(if nextName == "Off" or cur == "Off" then "N1RadioClick" else "N1RadioTune", p, { Volume = 0.7 })
		setStation(nextName)
	end)
	info.Model:SetAttribute("RadioStation", "Off")
	info.Model:SetAttribute("RadioStart", 0)
	info.Model:SetAttribute("RadioSeed", 0)
	info.Model:SetAttribute("RadioWarpAt", 0)
end

-- A new round: the radio's on (it was playing when you hit the tree), unless there's no power.
function Radio.reset()
	token += 1
	warped = false
	local m = car
	if not m then
		return
	end
	m:SetAttribute("RadioSeed", math.random(1, 1e6))
	m:SetAttribute("RadioWarpAt", 0)
	setStation(if powered() then "Oldies" else "Off")
	task.spawn(noiseLoop, token)
end

-- Power back (a new battery): it comes back on where the dial was left... which is off.
function Radio.powerChanged()
	if not powered() then
		setStation("Off")
	end
end

function Radio.stop()
	token += 1
	if car then
		setStation("Off")
	end
end

return Radio
