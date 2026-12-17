-- ModuleScript → Server.Nights.Career.Body
-- The body in career mode (docs/CAREER.md): falling, the Recovery and Conditioning upgrades on
-- every body, and the Headlamp upgrade's lamp. Only while a career session runs.
--   Falls: measured here on the server from the body's own motion (no client report): the
--   highest point since the feet left the ground, to where they land. A storey is STOREY studs
--   (the town's houses are 10.6 floor to floor, the apartment block 11); FALL_HURT turns storeys
--   into health. Never a teleport (a step further than the body's speed explains), a slow way
--   down (a ladder, the lift over a sill: no more than its speed could have built), water, or
--   while seated, riding, ragdolled, down, hidden, grabbed, anchored or in a cutscene. Under
--   the nitrogen (CareerTonicUntil = the server time it wears off) nothing up to
--   TONIC_FREE storeys, half above. In the nitro sneakers (Shared.sneakersOn) nothing from
--   Shared.Sneakers.Free studs or less, their own jump with a little over, and all of it above.
--   A fall that kills: DeathCause "Fell" (not Attacked: Round gets them up at the safest spawn).
--   Recovery (Shared "Regen"): after `after` s without losing health, `regen[level]` health a
--   second, on top of the body's own; never the downed or the dead, and the wounded only once
--   their wound is healing (Career/Wounds' WOUND_HEALS: the player attribute CareerHealing).
--   Conditioning (Shared "Health"): Upgrades.applyHealth on every fresh body.
--   Headlamp (CareerHeadlamp = true): a lamp strapped round the head ("Headlamp", built and
--   kept here); client Avatar lights it from FlashlightOn whenever Config.headlamp says so. On a
--   job it comes on by itself (every new heist, and again after a car, a fall, a hiding place)
--   until you switch it off: CareerHeadlampOff, your F (server Survivors).
--   Anyone out of the session (back to camp from the base) has every upgrade's effect taken off.
--   Body.debug(d)   career fall <storeys> · career body [max | reset | <Id>=<level>]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Upgrades = require(script.Parent.Upgrades)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: its field doesn't break a fall)

local Body = {}

-- Tunables ---------------------------------------------------------------------------------------------

local STOREY = 11 -- studs
-- Storeys dropped → health lost, straight lines between (100 to start; Conditioning up to 175).
local FALL_HURT = {
	{ 1.5, 0 },
	{ 2, 2 }, -- (two storeys: hardly anything)
	{ 2.5, 6 },
	{ 3, 15 }, -- (three: a little)
	{ 3.5, 38 },
	{ 4, 72 }, -- (four: a lot)
	{ 4.5, 115 },
	{ 5, 160 }, -- (five: dead, or as good as)
	{ 6, 250 },
}
local TONIC_FREE = 2.5 -- storeys the tonic makes nothing of
local TONIC_MULT = 0.5 -- and what's left of the rest
local FEET_REACH = 1.6 -- studs under the feet that still count as on the ground (stairs, slopes)
local FEET_RADIUS = 0.7 -- the ground check's sphere (an edge under a heel still holds you)
local TELEPORT_SLACK = 12 -- studs a step may cover past what the body's speed explains (lag)
local SPEED_SLACK = 0.08 -- s of the last speed seen, and...
local DROP_SLACK = 3 -- ...studs, on top of what that speed could have fallen
local GRACE = 0.75 -- s after being put somewhere (or let go) before a landing counts
local TICK = 0.25 -- s between Recovery's and the headlamp's checks

-- State ----------------------------------------------------------------------------------------------

type Fall = {
	root: BasePart,
	air: boolean,
	peak: number,
	vmax: number,
	last: Vector3,
	speed: number,
	calm: number,
}
type Hurt = { hum: Humanoid, hp: number, hurtAt: number }

local Game: any = nil
local gs = Net.gameState()
local falls: { [Player]: Fall } = {}
local flew: { [Player]: boolean } = {} -- (a pack had them at the last look: Shared.packFlying)
local hurts: { [Player]: Hurt } = {}
local regen: any = nil
for _, u in Shared.Upgrades do
	if u.id == "Regen" then
		regen = u
	end
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = false -- (water is found, and lands softly)

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function running(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") ~= nil
end

local function inSession(p: Player): boolean
	return running() and Game ~= nil and Game.Survivors.inMatch(p)
end

local function bodyOf(p: Player): (Model?, Humanoid?, BasePart?)
	local c = p.Character
	if not c then
		return nil, nil, nil
	end
	return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Falling -------------------------------------------------------------------------------------------

-- Root to the soles, standing.
local function standHeight(h: Humanoid, root: BasePart): number
	if h.RigType == Enum.HumanoidRigType.R6 then
		return root.Size.Y / 2 + 2
	end
	return h.HipHeight + root.Size.Y / 2
end

-- What's under the feet (within FEET_REACH), or nil in the air.
local function groundUnder(h: Humanoid, root: BasePart): RaycastResult?
	local reach = standHeight(h, root) + FEET_REACH - FEET_RADIUS
	return workspace:Spherecast(root.Position, FEET_RADIUS, Vector3.new(0, -math.max(0.5, reach), 0), groundParams)
end

-- Anything that moves the body for them, or holds it: not a fall.
local function canFall(p: Player, h: Humanoid, root: BasePart): boolean
	return p:GetAttribute("Status") == "Alive"
		and h.Health > 0
		and not root.Anchored
		and h.SeatPart == nil
		and not h.Sit
		and not p:GetAttribute("Riding")
		and not p:GetAttribute("FreeCarSeat")
		and not p:GetAttribute("Ragdoll")
		and not p:GetAttribute("CareerDowned")
		and not p:GetAttribute("Hidden")
		and not p:GetAttribute("Crawling")
		and not p:GetAttribute("InCutscene")
		and not p:GetAttribute("Grabbed")
		-- (100% oxygen, or a pack that's switched on: flying, not falling. Worn off or switched off
		-- up there, the fall counts from where it went. Shared.flying; the oxygen alone till 2026-12-14.)
		and not Shared.flying(p)
end

-- Health a drop of `storeys` takes (the tonic's share off).
local function hurtFor(p: Player, storeys: number): number
	local tonic = p:GetAttribute("CareerTonicUntil")
	local dosed = typeof(tonic) == "number" and tonic > serverNow()
	if dosed and storeys <= TONIC_FREE then
		return 0
	end
	-- (The nitro sneakers: their own jump is over the storey and a half a fall counts from.)
	local S = Shared.Sneakers
	if S and Shared.sneakersOn(p) and storeys * STOREY <= S.Free then
		return 0
	end
	local hp = 0
	if storeys >= FALL_HURT[#FALL_HURT][1] then
		hp = FALL_HURT[#FALL_HURT][2]
	else
		for i = 2, #FALL_HURT do
			local a, b = FALL_HURT[i - 1], FALL_HURT[i]
			if storeys < b[1] then
				hp = if storeys <= a[1] then a[2] else a[2] + (b[2] - a[2]) * (storeys - a[1]) / (b[1] - a[1])
				break
			end
		end
	end
	return math.floor(hp * (if dosed then TONIC_MULT else 1) + 0.5)
end

-- Is `body` protected from a fall: a ForceField on it that isn't a dodge roll's (server/Dodge)?
-- A roll is no way out of a fall: its field is looked past, and `land` takes the health itself.
local function shielded(body: Instance): boolean
	for _, x in body:GetChildren() do
		if x:IsA("ForceField") and x.Name ~= Dodge.FIELD then
			return true
		end
	end
	return false
end

-- They hit the ground from `storeys` up. Returns the health it took.
local function land(p: Player, h: Humanoid, storeys: number): number
	local hp = hurtFor(p, storeys)
	local body = h.Parent
	if hp < 1 or h.Health <= 0 or (body and shielded(body)) then
		return 0
	end
	if Game and Game.Brawl and Game.Brawl.hazard(p, hp) then
		return hp -- (a town brawl, Career/Brawl: the fall's off the brawl's health, and its to count)
	end
	if hp >= h.Health then
		p:SetAttribute("Attacked", nil)
		p:SetAttribute("DeathCause", "Fell")
		Net.Event:FireAllClients("Feed", p.DisplayName .. " fell to their death.")
	end
	if body and body:FindFirstChild(Dodge.FIELD) then
		h.Health = math.max(0, h.Health - hp) -- (mid dodge roll: TakeDamage would be stopped by its field)
	else
		h:TakeDamage(hp)
	end
	return hp
end

local function fallStep(p: Player, now: number, dt: number)
	local _, h, root = bodyOf(p)
	if not h or not root or not canFall(p, h, root) then
		falls[p] = nil
		-- (Held up by a pack: switched off up there, what follows is a fall from its first moment,
		-- with no GRACE: that would forgive any drop under 55 studs and kill at the next stud.)
		flew[p] = if h and root and Shared.packFlying(p) then true else nil
		return
	end
	local pos = root.Position
	local v = root.AssemblyLinearVelocity
	local speed = v.Magnitude
	local f = falls[p]
	if not f or f.root ~= root then
		-- (A new body, or back on their own feet: from here, after a moment to settle.)
		falls[p] = {
			root = root,
			air = false,
			peak = pos.Y,
			vmax = 0,
			last = pos,
			speed = speed,
			calm = if flew[p] then now else now + GRACE,
		}
		flew[p] = nil
		return
	end
	local moved = (pos - f.last).Magnitude
	local explained = math.max(speed, f.speed) * dt * 1.5 + TELEPORT_SLACK
	f.last, f.speed = pos, speed
	if moved > explained then
		-- Put somewhere (a respawn, the truck, a scripted move): nothing fell.
		f.air = false
		f.calm = now + GRACE
		return
	end
	local ground = groundUnder(h, root)
	if not f.air then
		if not ground then
			f.air = true
			f.peak = pos.Y
			f.vmax = math.max(0, -v.Y)
		end
		return
	end
	f.peak = math.max(f.peak, pos.Y)
	f.vmax = math.max(f.vmax, -v.Y)
	if not ground then
		return
	end
	f.air = false
	if now < f.calm or ground.Material == Enum.Material.Water then
		return
	end
	local drop = f.peak - (ground.Position.Y + standHeight(h, root))
	-- (Never more than the speed seen could have built: a ladder or a climb isn't a fall.)
	local g = math.max(1, workspace.Gravity)
	drop = math.min(drop, f.vmax * f.vmax / (2 * g) + f.vmax * SPEED_SLACK + DROP_SLACK)
	if drop > STOREY then
		land(p, h, drop / STOREY)
	end
end

-- Recovery and Conditioning -------------------------------------------------------------------------

local function healStep(p: Player, h: Humanoid, now: number, dt: number)
	local s = hurts[p]
	if not s or s.hum ~= h then
		s = { hum = h, hp = h.Health, hurtAt = now }
		hurts[p] = s
		pcall(Upgrades.applyHealth, p) -- (a fresh body: Conditioning on it too)
	end
	if h.Health < s.hp - 0.01 then
		s.hurtAt = now
	end
	local lv = Upgrades.level(p, "Regen")
	local rates = regen and regen.regen
	local rate = if lv > 0 and rates then rates[math.min(lv, #rates)] else nil
	if
		rate
		and h.Health > 0
		and h.Health < h.MaxHealth
		and now - s.hurtAt >= (regen.after or 6)
		and p:GetAttribute("Status") == "Alive"
		-- (a wound that's healing, Career/Wounds' WOUND_HEALS, takes the upgrade's rate too)
		and (not p:GetAttribute("CareerWounded") or p:GetAttribute("CareerHealing") == true)
		and not p:GetAttribute("CareerDowned")
	then
		h.Health = math.min(h.MaxHealth, h.Health + rate * dt)
	end
	s.hp = h.Health
end

-- The headlamp ---------------------------------------------------------------------------------------

local LAMP = "Headlamp"

-- A band round the head at the brow and a lamp on the front of it. Its lights start off; every
-- client switches them (client Avatar). Welds named AccessoryWeld: torn apart, it stays on the
-- head like a hat (Survivors.ripApart spares those).
local function buildHeadlamp(head: BasePart): Model
	local model = Instance.new("Model")
	model.Name = LAMP
	-- (R6's head part is wider than the head looks.)
	local hs = Vector3.new(math.min(head.Size.X, 1.4), head.Size.Y, math.min(head.Size.Z, 1.4))
	local y = hs.Y * 0.18
	local function piece(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = head.CFrame * at
		local w = Instance.new("Weld")
		w.Name = "AccessoryWeld"
		w.Part0 = head
		w.Part1 = p
		w.C0 = at
		w.Parent = p
		p.Parent = model
		return p
	end
	local strap = Color3.fromRGB(24, 24, 26)
	local band = piece(
		"Band",
		Vector3.new(hs.X + 0.08, 0.16, 0.05),
		CFrame.new(0, y, -hs.Z / 2 - 0.02),
		strap,
		Enum.Material.Fabric
	)
	piece(
		"BandBack",
		Vector3.new(hs.X + 0.08, 0.16, 0.05),
		CFrame.new(0, y, hs.Z / 2 + 0.02),
		strap,
		Enum.Material.Fabric
	)
	for _, side in { -1, 1 } do
		piece(
			if side < 0 then "BandLeft" else "BandRight",
			Vector3.new(0.05, 0.16, hs.Z + 0.08),
			CFrame.new(side * (hs.X / 2 + 0.02), y, 0),
			strap,
			Enum.Material.Fabric
		)
	end
	local front = -hs.Z / 2 - 0.05
	piece(
		"Housing",
		Vector3.new(0.36, 0.26, 0.18),
		CFrame.new(0, y, front - 0.09),
		Color3.fromRGB(40, 40, 44),
		Enum.Material.SmoothPlastic
	)
	local lens = piece(
		"Lens",
		Vector3.new(0.03, 0.2, 0.2),
		CFrame.new(0, y, front - 0.19) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(255, 214, 160),
		Enum.Material.Glass
	)
	lens.Shape = Enum.PartType.Cylinder
	local emitter = piece(
		"Emitter",
		Vector3.new(0.1, 0.1, 0.1),
		CFrame.new(0, y, front - 0.26),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic
	)
	emitter.Transparency = 1
	-- (Built like the flashlight's: client Avatar drives them, the super bulb included.)
	local beam = Instance.new("SpotLight")
	beam.Name = "Beam"
	beam.Face = Enum.NormalId.Front
	beam.Range = 50
	beam.Angle = 75
	beam.Brightness = 1.7
	beam.Color = Color3.fromRGB(255, 206, 150)
	beam.Shadows = true
	beam.Enabled = false
	beam.Parent = emitter
	local spill = Instance.new("SpotLight")
	spill.Name = "Spill"
	spill.Face = Enum.NormalId.Front
	spill.Range = 12
	spill.Angle = 140
	spill.Brightness = 1.1
	spill.Color = Color3.fromRGB(255, 202, 146)
	spill.Shadows = false
	spill.Enabled = false
	spill.Parent = emitter
	model.PrimaryPart = band
	model.Parent = head.Parent
	return model
end

-- On the head of everyone with the upgrade tonight (rebuilt on a new head: a late avatar swaps
-- it), off everyone else.
local lampPhase: { [Player]: any } = {} -- (the phase each was last seen in: a new heist, lit again)
local function headlampStep(p: Player)
	local phase = Net.gameState():GetAttribute("CareerPhase")
	if phase == "Heist" and lampPhase[p] ~= "Heist" then
		p:SetAttribute("CareerHeadlampOff", nil)
	end
	lampPhase[p] = phase
	local c, h = bodyOf(p)
	local head = c and c:FindFirstChild("Head") :: BasePart?
	local have = c and c:FindFirstChild(LAMP)
	local want = p:GetAttribute("CareerHeadlamp") == true and head ~= nil and h ~= nil and h.Health > 0
	if have then
		local band = have:FindFirstChild("Band")
		local weld = band and band:FindFirstChild("AccessoryWeld") :: Weld?
		if weld and weld.Part0 == head and (want or (h and h.Health <= 0)) then
			return -- (a body keeps its lamp)
		end
		have:Destroy()
	end
	if want and c and head then
		buildHeadlamp(head)
	end
	-- On by itself on a job, until you switch it off (F: Survivors keeps CareerHeadlampOff, your
	-- say). Back on once it can be: out of the car, up off the ground, out of hiding.
	if
		want
		and p:GetAttribute("CareerHeadlampOff") ~= true
		and p:GetAttribute("FlashlightOn") ~= true
		and phase == "Heist"
		and p:GetAttribute("Status") == "Alive"
		and not p:GetAttribute("Ragdoll")
		and not p:GetAttribute("Hidden")
		and not p:GetAttribute("InCutscene")
		and p:GetAttribute("FreeCarSeat") ~= 1
		and (p:GetAttribute("Battery") or 0) > 0
	then
		p:SetAttribute("FlashlightOn", true)
	end
end

-- The loop --------------------------------------------------------------------------------------------

local function refreshFilter()
	local list = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	groundParams.FilterDescendantsInstances = list
end

local acc = 0
local function step(dt: number)
	local now = os.clock()
	local on = running()
	if on then
		refreshFilter()
		for _, p in Players:GetPlayers() do
			if Game.Survivors.inMatch(p) then
				fallStep(p, now, dt)
			end
		end
	elseif next(falls) then
		table.clear(falls)
	end
	acc += dt
	if acc < TICK then
		return
	end
	local span = acc
	acc = 0
	for _, p in Players:GetPlayers() do
		if inSession(p) then
			local _, h = bodyOf(p)
			if h then
				healStep(p, h, now, span)
			end
		else
			hurts[p] = nil
			-- Out of the session (back to camp from the base): none of it goes with them.
			if
				p:GetAttribute("CareerNoiseMult") ~= nil
				or p:GetAttribute("CareerHeadlamp") ~= nil
				or p:GetAttribute("CareerHeavy") ~= nil
			then
				Upgrades.clear(p)
			end
		end
		headlampStep(p)
	end
end

-- Contract -------------------------------------------------------------------------------------------

local inited = false
function Body.init(game_: any, _out: any?, _ctx: any?)
	Game = game_
	if inited then
		return
	end
	inited = true
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[Career Body]", err)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		falls[p] = nil
		flew[p] = nil
		hurts[p] = nil
		lampPhase[p] = nil
	end)
end

function Body.onPlayerRespawned(player: Player)
	falls[player] = nil
	hurts[player] = nil
end

-- Studio: `night career fall 3` (land from 3 storeys up, tonic and all) · `night career body`
-- (what the body has) · `body max` / `body reset` (every body upgrade to the top / none) ·
-- `body Quiet=2` (one of them to a level).
local BODY_IDS = { "Quiet", "Health", "Regen", "Headlamp", "Heavy" }
function Body.debug(d: { [string]: any })
	d.fall = function(player: Player, arg: any): string
		local _, h = bodyOf(player)
		if not h then
			return "fall: no character"
		end
		local storeys = tonumber(arg) or 3
		local before = h.Health
		local took = land(player, h, storeys)
		return string.format(
			"fall %.1f storeys (%d studs): -%d health, %.0f → %.0f / %.0f",
			storeys,
			math.floor(storeys * STOREY + 0.5),
			took,
			before,
			h.Health,
			h.MaxHealth
		)
	end
	d.body = function(player: Player, arg: any): string
		local what = tostring(arg or "")
		local lower = string.lower(what)
		local id, lv = string.match(what, "^(%a+)=(%d+)$")
		for _, u in Shared.Upgrades do
			if not table.find(BODY_IDS, u.id) then
				continue
			end
			if lower == "max" then
				Game.Data.setCareerLevel(player, u.id, #u.prices)
			elseif lower == "reset" then
				Game.Data.setCareerLevel(player, u.id, 0)
			elseif id and string.lower(id) == string.lower(u.id) then
				Game.Data.setCareerLevel(player, u.id, math.min(tonumber(lv) or 0, #u.prices))
			end
		end
		if inSession(player) then
			Upgrades.apply(player)
		end
		local _, h = bodyOf(player)
		local levels = {}
		for _, uid in BODY_IDS do
			table.insert(levels, uid .. " " .. Upgrades.level(player, uid))
		end
		local tonic = player:GetAttribute("CareerTonicUntil")
		return string.format(
			"body: %s · health %.0f / %.0f · noise ×%s · headlamp %s · heavy %s · tonic %s",
			table.concat(levels, ", "),
			if h then h.Health else 0,
			if h then h.MaxHealth else 0,
			tostring(player:GetAttribute("CareerNoiseMult") or 1),
			tostring(player:GetAttribute("CareerHeadlamp") == true),
			tostring(player:GetAttribute("CareerHeavy") or 0),
			if typeof(tonic) == "number" and tonic > serverNow()
				then string.format("%.0fs left", tonic - serverNow())
				else "no"
		)
	end
end

return Body
