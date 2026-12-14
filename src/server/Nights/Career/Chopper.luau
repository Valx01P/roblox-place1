-- ModuleScript → Server.Nights.Career.Chopper
-- The station's helicopter (docs/CAREER.md, its last bullets: STATION_ROOF). 2026-12-14, the
-- owner: "there's a helicopter on the roof".
--
-- A heist's start stands one on the police station's helipad (Neighborhood/PoliceStation's
-- STATION_ROOF: out.PoliceStation.house.heli.pad, a CFrame on the pad facing the way its nose
-- points), shut down: rotors still, lights out, no sound. With no pad in the town (the switch
-- off) there's none, and this part does nothing.
-- The body is the police helicopter's (Career/Helicopter.build: the same hull, boom, skids and
-- rotors on their Motor6Ds), made the station's own here: another name and no police tag (so
-- nothing of Career/Helicopter's, server or client, takes it for the one in the air: no rotor
-- spin, no searchlight, not a target of the wanted's guns as that one is), its searchlight's
-- loose parts and shafts taken off, its flight constraints off, its engine sounds stopped, its
-- lights out, the rotors' blur hidden. That body is all CanCollide false (it flies through
-- anything), so this one gets unseen boxes welded on that do collide: the cabin, the boom, the
-- fin and the two skids. Nobody walks through it where it stands.
--
--   Chopper.model() -> Model?        the one on the pad (nil: none tonight)
--   Debug: `career chopper [state | roof]` (state: where it stands; roof: puts you on the
--   station's roof, by the pad).

local CollectionService = game:GetService("CollectionService")

local Helicopter = require(script.Parent.Helicopter)

local Chopper = {}

local SKID = 4.75 -- studs from the body's middle down to the skids' underside

local ctx: any = nil
local map: any = nil
local parked: Model? = nil

-- The station's record of its roof: { pad = CFrame, roof = CFrame }, or nil.
local function roof(): any?
	local ps = map and map.PoliceStation
	local house = type(ps) == "table" and ps.house
	local h = type(house) == "table" and house.heli
	if type(h) == "table" and typeof(h.pad) == "CFrame" then
		return h
	end
	return nil
end

-- The body, standing with its skids on `at` (a CFrame on the ground, facing the way its nose
-- points), shut down and anchored. Not parented.
local function body(at: CFrame): Model
	local craft = Helicopter.build(at * CFrame.new(0, SKID, 0))
	local m: Model = craft.model
	local root: BasePart = craft.root
	m.Name = "StationHelicopter"
	CollectionService:RemoveTag(m, Helicopter.TAG)
	m:SetAttribute("Hp", nil)
	m:SetAttribute("MaxHp", nil)
	craft.head:Destroy()
	craft.spot:Destroy()
	craft.move.Enabled = false
	craft.turn.Enabled = false
	for _, d in m:GetDescendants() do
		if d:IsA("Beam") or (d:IsA("ObjectValue") and d.Name == "Target") then
			d:Destroy()
		elseif d:IsA("Sound") then
			d:Stop()
		elseif d:IsA("PointLight") then
			d.Enabled = false
		elseif d:IsA("BasePart") and d.Name == "Disc" then
			d.Transparency = 1
		end
	end
	-- What of it is solid.
	for _, c in
		{
			{ "Cabin", Vector3.new(6.4, 6, 12.6), CFrame.new(0, -0.2, -0.4) },
			{ "Boom", Vector3.new(1.8, 2, 14), CFrame.new(0, 1, 14.6) },
			{ "Fin", Vector3.new(0.6, 5, 2.6), CFrame.new(0, 3.2, 21.4) },
			{ "SkidL", Vector3.new(0.6, 0.6, 11.4), CFrame.new(-3.1, -4.45, -0.4) },
			{ "SkidR", Vector3.new(0.6, 0.6, 11.4), CFrame.new(3.1, -4.45, -0.4) },
		}
	do
		local p = Instance.new("Part")
		p.Name = "Solid" .. c[1]
		p.Size = c[2]
		p.CFrame = root.CFrame * c[3]
		p.Transparency = 1
		p.CanCollide = true
		p.CanQuery = false -- (a round finds the body it can see, not this)
		p.CanTouch = false
		p.CastShadow = false
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		p.Parent = m
	end
	root.Anchored = true
	return m
end

local function remove()
	local m = parked
	parked = nil
	if m then
		m:Destroy()
	end
end

function Chopper.model(): Model?
	local m = parked
	return if m and m.Parent then m else nil
end

function Chopper.init(_game: any, out: any, context: any)
	map = out
	ctx = context
end

-- A heist's start: the helicopter on the pad.
function Chopper.start(out: any?)
	remove()
	if type(out) == "table" then
		map = out
	end
	local r = roof()
	local top = ctx and ctx.root
	if not r or not top then
		return
	end
	local m = body(r.pad)
	m.Parent = top:FindFirstChild("Heist") or top
	parked = m
end

function Chopper.clear()
	remove()
end

function Chopper.rebuild(out: any)
	remove()
	map = out
end

function Chopper.debug(d: { [string]: any })
	-- career chopper [state | roof]
	d.chopper = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or "state"))
		local r = roof()
		if what == "roof" then
			local char = player.Character
			if not r or typeof(r.roof) ~= "CFrame" then
				return "the station has no roof to stand on (STATION_ROOF is off, or no station)"
			elseif not char then
				return "no character"
			end
			char:PivotTo(r.roof + Vector3.new(0, 3.2, 0))
			return "on the station's roof, facing the pad"
		end
		local m = Chopper.model()
		if not r then
			return "no helipad in this town (STATION_ROOF is off, or no station)"
		elseif not m then
			return "a pad, and nothing on it (no heist running)"
		end
		local p = m:GetPivot().Position
		local on = p - r.pad.Position
		return string.format(
			"parked on the pad at %.0f, %.0f, %.0f (%.1f over it, %.1f off its middle)",
			p.X,
			p.Y,
			p.Z,
			on.Y,
			Vector3.new(on.X, 0, on.Z).Magnitude
		)
	end
end

return Chopper
