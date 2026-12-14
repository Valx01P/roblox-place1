-- ModuleScript → Client.Nights.Career.Packs
-- The flying packs, client side (server Career/Packs wears them on your back and switches them;
-- shared Nights/Career's PACKS has their numbers; docs/CAREER.md).
--   • The switch: a pack's hotbar square (a switch square: UI/Hotbar.addSwitch) or J / a pad's
--     d-pad left asks the server ("Drive" { career = "Pack", act = "toggle", id? }). Nothing
--     changes hands: what you hold stays held, so a gun's drawn, aimed, fired and reloaded in the
--     air as on the ground. A press the server won't take blinks the square red (no words).
--   • Your own flight, while player attr CareerPack is that pack and its SpinUp is past: client
--     Career/Flight (the oxygen's own flight) with the pack's numbers. On the ground at the switch:
--     up off it. In the air: caught as you are. Set down on your feet and it idles on your back; a
--     jump (Space, A) takes you up again, as does going off a roof. No time limit.
--     Let go of (and you drop) while you're limp, downed, cuffed, held, hidden, seated, in a
--     cutscene; the 100% oxygen's own flight comes first.
--   • Into things (Shared's PACKS_RAM; a pack's Ram, Shared.PackCrash): going Ram or more, what
--     your body's about to meet (a box swept Look seconds ahead along your way) is told to the
--     server ("Drive" { career = "Pack", act = "ram", part, at, vel, normal }), which breaks it as
--     a car would, or knocks whoever it is flat, and answers what it cost you (Event "PackCrash",
--     slow, stagger): that share of your speed gone, and for the stagger you're carried on the way
--     you were going, wobbling, whatever you hold. What doesn't give stops you, as ever. The
--     chunks a wall goes to don't (on your own client they don't collide while a pack's on).
--   • A small panel while it's on (bottom right, the scooter's place): your speed and the keys.
--   • Everyone's packs (the model CareerPackWorn in a character), on every client, the wearer's
--     own included: the blades swing out and the rotor turns (its Motor6D's Transform, as client
--     Career/Scooter turns everyone's wheels), slowly: Shared's Turns a second in the air,
--     IdleTurns on the wearer's feet, RotorUp seconds to get there from still and RotorDown to
--     wind down, then round to where the blades fold. Solid blades, each one easy to follow with
--     your eye; no blur, nothing fades (the owner, 2026-12-14: "dude i should be able to see the
--     propeller blades spinning, i dont want to see a blur, its funnier if they spin and its slow
--     or something looking"). The status light; near the ground, a little dust; the small motor
--     chugging and a soft chop as each blade goes by (one you can count), heard from where it is.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)
local Flight = require(script.Parent.Flight)

local Packs = {}

local CRASH = Shared.PackCrash
local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil
local inited = false

local WORN = "CareerPackWorn" -- (server Career/Packs: the model in a character)
local ON = "CareerPack"
local DENIED = "CareerPackDenied"
local KEY = Enum.KeyCode.J -- the switch's own key...
local PAD = Enum.KeyCode.DPadLeft -- ...and a pad's
local BLOCKED = {
	"Ragdoll",
	"CareerDowned",
	"CareerCuffing",
	"Hidden",
	"InCutscene",
	"Grabbed",
	"Riding",
	"FreeCarSeat",
	"AtComputer",
	"Crawling",
}

-- The rotor, as everyone sees it (how fast it turns: Shared.Packs' Turns, IdleTurns, RotorUp, RotorDown).
local FOLD_TIME = 0.5 -- s for the blades to swing out, or back
local TURN_FROM = 0.7 -- of the way out: the blades start round from here
local CONE = 5 -- degrees the blades lift over level, turning flat out
local DROOP = 3 -- ...and hang under it, out but still
local CRAWL = 0.16 -- turns a second: the last of the wind-down, round to where the blades fold
local EARSHOT = 220 -- studs from the camera: past it, a pack's silent
local CHOP_FROM = 0.2 -- turns a second: slower than this, a blade going by makes no sound
local DUST_UNDER = 12 -- studs over the ground: nearer, it lifts a little dust off it
local LAMP_ON = Color3.fromRGB(120, 230, 140)
local LAMP_OFF = Color3.fromRGB(96, 34, 28)
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds" -- (the engine's own)

-- Each pack's flight, to client Career/Flight.
local SPECS: { [string]: Flight.Spec } = {}
for id, P in Shared.Packs do
	SPECS[id] = {
		Name = "CareerPackFly",
		Up = "CareerPackUp",
		Down = "CareerPackDown",
		Speed = P.Speed,
		Rise = P.Rise,
		Ramp = P.Ramp,
		Ceiling = P.Ceiling,
		Lean = P.Lean,
		LeanFP = P.LeanFP,
		Wind = "CareerOxygenWind", -- (the air past you: the oxygen's)
	}
end

type View = {
	model: Model,
	char: Model,
	id: string,
	mount: BasePart,
	rotor: Motor6D?,
	folds: { Motor6D },
	blades: number, -- how many (a chop for each, and where they come to rest)
	lamp: BasePart?,
	lampOn: boolean?,
	dustAt: Attachment?,
	dust: ParticleEmitter?,
	motor: Sound?,
	rate: number, -- turns a second, now
	angle: number, -- radians round
	fold: number, -- 0 folded .. 1 out
	swing: CFrame, -- (a blade's joint, as last worked out)
	foldBy: number, -- radians a blade's joint swings from folded to level
}

-- State --------------------------------------------------------------------------------------------

local views: { [Player]: View } = {}
local pendingLift = false
local crashAt = 0 -- (when your client last told the server of something in your way)
local fastAt = 0 -- (when you were last going your pack's Ram or more)
local staggerFrom, staggerUntil = 0, 0 -- (a crash's stagger: carried on, wobbling)
local word: Flight.Step = {} -- (this frame's word to Flight.step)
local lastPressed: string? = nil -- (the square pressed last: the one that blinks if it's refused)
local hud: { [string]: any } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
rayParams.IgnoreWater = false

local function bodyOf(): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return c, h, r
end

-- Your own flight ------------------------------------------------------------------------------------

-- The pack on your back (its gear id), if there's one.
local function wearing(): string?
	local c = player.Character
	local m = c and c:FindFirstChild(WORN)
	local id = m and m:GetAttribute("Pack")
	return if typeof(id) == "string" and Shared.Packs[id] then id else nil
end

-- A pack's on, it's up to speed, and nothing has hold of you.
local function armed(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	if not Shared.packFlying(player) or Shared.oxygenActive(player) then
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

-- Is a pack flying you right now (and which Spec)?
local function flyingSpec(): Flight.Spec?
	for _, spec in SPECS do
		if Flight.is(spec) then
			return spec
		end
	end
	return nil
end

-- Who `part` is of, if anybody's: "person" (a resident, a guard, the police, another player),
-- "creature", or "none" (dead, down: flown through). Nil: a thing.
local function whoOf(part: BasePart): (string?, Model?)
	local node: Instance? = part
	while node and node ~= workspace do
		if node:IsA("Model") then
			if node:GetAttribute("Bystander") ~= nil then
				return if node:GetAttribute("BystanderDead") then "none" else "person", node
			end
			local other = Players:GetPlayerFromCharacter(node)
			if other then
				local hum = node:FindFirstChildOfClass("Humanoid")
				return if other ~= player and hum and hum.Health > 0 then "person" else "none", node
			end
			if node:GetAttribute("Minion") ~= nil then
				return if node:GetAttribute("MinionState") == "Dead" then "none" else "creature", node
			end
		end
		node = node.Parent
	end
	return nil, nil
end

-- What a hit has already brought down, or thrown: a wall's chunks and a door's planks (the folders
-- server Career/Ram calls debris), a piece in the air. Looked past: who stood behind the wall is
-- next.
local DEBRIS = { CareerRubble = true, CareerDebris = true }
local function isLoose(part: BasePart): boolean
	if not part.Anchored then
		return true
	end
	local x = part.Parent
	for _ = 1, 3 do
		if not x or x == workspace then
			return false
		elseif DEBRIS[x.Name] then
			return true
		end
		x = x.Parent
	end
	return false
end

-- ...and flown through. A car drives through what a hit brought down (server Career/Ram); a body
-- on real physics would be stopped dead by the wall's own chunks in the air ahead of it. So on
-- your own client, while a pack's on, the chunks and planks in those folders don't collide (with
-- you: nobody else's game is touched, and they lie where the server lays them).
local ghosted: { [Instance]: boolean } = {}
local watched: { [Instance]: boolean } = {}
local ghostAt = 0
local function ghost(d: Instance)
	if d:IsA("BasePart") and d.CanCollide then
		d.CanCollide = false
	end
end
local function ghostFolder(f: Instance)
	if not DEBRIS[f.Name] then
		return
	end
	if not ghosted[f] then
		ghosted[f] = true
		f.DescendantAdded:Connect(function(d)
			if Shared.packOn(player) then
				ghost(d)
			end
		end)
		f.AncestryChanged:Connect(function()
			if not f:IsDescendantOf(workspace) then
				ghosted[f] = nil
			end
		end)
	end
	if Shared.packOn(player) then
		for _, d in f:GetDescendants() do
			ghost(d)
		end
	end
end
-- (The folders are made at a town's first wall down: watched for, so that wall's chunks are let
-- through as the hundredth's are.)
local function ghostDebris()
	local now = os.clock()
	if now - ghostAt < 1 then
		return
	end
	ghostAt = now
	local map = workspace:FindFirstChild("Map")
	local night = map and map:FindFirstChild("Career")
	for _, parent in { night :: Instance?, workspace } do
		if parent and not watched[parent] then
			watched[parent] = true
			parent.ChildAdded:Connect(ghostFolder)
			parent.AncestryChanged:Connect(function()
				if not parent:IsDescendantOf(game) then
					watched[parent] = nil
				end
			end)
		end
		if parent then
			for name in DEBRIS do
				local f = parent:FindFirstChild(name)
				if f then
					ghostFolder(f) -- (and what came down while the pack was off)
				end
			end
		end
	end
end

-- Going your pack's Ram or more: what's about to be in your body's way, told to the server (the
-- header's "Into things"). One word a Gap; the server's the judge of what gives.
local crashParams = RaycastParams.new()
crashParams.FilterType = Enum.RaycastFilterType.Exclude
local function crashStep(P: any, c: Model, r: BasePart)
	local ram = P.Ram
	local now = os.clock()
	if not ram then
		return
	end
	ghostDebris()
	if now - crashAt < CRASH.Gap then
		return
	end
	local v = r.AssemblyLinearVelocity
	local speed = v.Magnitude
	local meant = Flight.velocity()
	-- (As fast as that for real, or meaning to be and only just stopped by it: the wall got there
	-- before the server's word did.)
	if speed >= ram then
		fastAt = now
	elseif now - fastAt > CRASH.Late or meant.Magnitude < ram then
		return
	end
	local way = if speed >= ram then v else meant
	local dir = way.Unit
	local box = CFrame.lookAt(r.Position, r.Position + dir)
	local reach = dir * (math.max(speed, ram) * CRASH.Look + CRASH.Reach)
	local ignore: { Instance } = { c }
	for _ = 1, 5 do
		crashParams.FilterDescendantsInstances = ignore
		local res = workspace:Blockcast(box, CRASH.Sweep, reach, crashParams)
		local part = res and res.Instance
		if not res or not part or not part:IsA("BasePart") or part:IsA("Terrain") then
			return
		end
		local kind, who = whoOf(part)
		if kind == "none" or (kind == nil and (not part.CanCollide or isLoose(part))) then
			table.insert(ignore, who or part)
		else
			crashAt = now
			Net.Request:FireServer("Drive", {
				career = "Pack",
				act = "ram",
				part = part,
				at = res.Position,
				vel = way,
				normal = res.Normal,
			})
			return
		end
	end
end

-- What the server says is out of your way (a hit's answer): whoever you knocked flat, and what a
-- wall's bite left standing (PackCrash.Through). A car carries on through both; a body would be
-- stopped dead. So for a moment they don't collide, on your own client only, and they're solid
-- again once you're clear of them. (Not what the server's hidden since: that's its to bring back.)
local function passThrough(things: { any })
	local held: { { part: BasePart, look: number } } = {}
	local function take(d: Instance)
		if d:IsA("BasePart") and d.CanCollide then
			d.CanCollide = false
			table.insert(held, { part = d, look = d.Transparency })
		end
	end
	for _, x in things do
		if typeof(x) == "Instance" then
			take(x)
			if x:IsA("Model") then
				for _, d in x:GetDescendants() do
					take(d)
				end
			end
		end
	end
	local function back(tries: number)
		local _, _, r = bodyOf()
		local left = {}
		for _, h in held do
			local d = h.part
			if d.Parent and not d.CanCollide and d.Transparency == h.look then
				local near = r and (r.Position - d.Position).Magnitude < d.Size.Magnitude / 2 + 3
				if near and tries < CRASH.ThroughTries then
					table.insert(left, h)
				else
					d.CanCollide = true
				end
			end
		end
		held = left
		if #held > 0 then
			task.delay(CRASH.Through, back, tries + 1)
		end
	end
	if #held > 0 then
		task.delay(CRASH.Through, back, 1)
	end
end

-- The server's answer to it (Event "PackCrash"): `slow` of your speed gone, `stagger` seconds
-- carried on the way you were going, `who` and `through` out of it.
local function onCrash(slow: any, stagger: any, who: any, through: any)
	if not flyingSpec() then
		return
	end
	passThrough({ who })
	if typeof(through) == "table" then
		passThrough(through)
	end
	local k = math.clamp(tonumber(slow) or 0, 0, 0.95)
	Flight.setVelocity(Flight.velocity() * (1 - k))
	local s = math.clamp(tonumber(stagger) or 0, 0, 2)
	if s > 0 then
		staggerFrom = os.clock()
		staggerUntil = math.max(staggerUntil, staggerFrom + s)
	end
end

-- This frame's word to Flight.step: staggered, you're carried on and thrown about (it dies away).
local function stepWord(): Flight.Step?
	local now = os.clock()
	if now >= staggerUntil then
		return nil
	end
	local k = (staggerUntil - now) / math.max(staggerUntil - staggerFrom, 0.05)
	local a = math.rad(CRASH.Wobble) * k
	word.coast = true
	word.tilt = CFrame.Angles(math.sin(now * 31) * a * 0.6, 0, math.sin(now * 23 + 1) * a)
	return word
end

local function fly(dt: number)
	local on = Shared.packOn(player)
	local want = if on then SPECS[on] else nil
	local have = flyingSpec()
	if have then
		if have ~= want or not armed() then
			Flight.disengage()
		elseif Flight.step(dt, stepWord()) and on then
			local c, _, r = bodyOf()
			if c and r then
				crashStep(Shared.Packs[on], c, r)
			end
		end
		return
	end
	if not want then
		pendingLift = false
		return
	end
	local c, h, r = bodyOf()
	if c and h and r and armed() and not Flight.is() then
		-- (Just switched on: up off the ground, or caught in the air. After that: a jump, or off a roof.)
		local lift = Flight.takeoff(c, h, r, pendingLift)
		if pendingLift and lift == false and h.FloorMaterial ~= Enum.Material.Air then
			lift = true -- (standing on a crate's edge: the ground under the root is a way down, but you're on your feet)
		end
		pendingLift = false
		if lift ~= nil then
			Flight.engage(want, lift)
		end
	end
end

-- The switch -----------------------------------------------------------------------------------------

-- Is the switch yours to press right now (a pack on you, in a Career round, up and about)?
local function canPress(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	local _, h = bodyOf()
	if not h or h.Health <= 0 then
		return false
	end
	local C = ctx and ctx.Controls
	if C and ((C.inScene and C.inScene()) or (C.isMenuOpen and C.isMenuOpen())) then
		return false
	end
	return not player:GetAttribute("AtComputer") and not player:GetAttribute("Hidden")
end

-- `id`: that pack's square; none: the key (the one on your back).
local function press(id: string?)
	local which = id or wearing()
	lastPressed = if which then Shared.Packs[which].item else nil
	local A = ctx and ctx.Audio
	if A and typeof(A.play) == "function" then
		pcall(A.play, "Click", { Volume = 0.3, PlaybackSpeed = 0.7 })
	end
	Net.Request:FireServer("Drive", { career = "Pack", act = "toggle", id = id })
end

-- The panel ------------------------------------------------------------------------------------------

local function hintText(): string
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "Stick: where you look · A up · B down · d-pad left: off"
	elseif Theme.isTouch() then
		return "Stick: where you look · Up · Down · its square: off"
	end
	return "W where you look · Space up · C down · J off"
end

local function buildHud()
	local gui = Theme.screen("CareerPackHUD", 6)
	local touch = Theme.isTouch()
	local panel = Theme.panel({
		Name = "Pack",
		AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(1, 1),
		Position = if touch then UDim2.new(1, -16, 0, 70) else UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(if touch then 236 else 300, 88),
		Visible = false,
		Parent = gui,
	})
	hud.panel = panel
	hud.speed = Theme.label({
		Name = "Speed",
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.fromOffset(110, 48),
		Font = Theme.Bold,
		TextSize = 44,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "0",
		Parent = panel,
	})
	Theme.label({
		Name = "Unit",
		Position = UDim2.fromOffset(130, 24),
		Size = UDim2.fromOffset(60, 24),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = Vehicles.SpeedUnit,
		Parent = panel,
	})
	hud.name = Theme.label({
		Name = "Name",
		Position = UDim2.fromOffset(170, 24),
		Size = UDim2.new(1, -184, 0, 24),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		Parent = panel,
	})
	hud.hint = Theme.label({
		Name = "Hint",
		Position = UDim2.fromOffset(14, 58),
		Size = UDim2.new(1, -28, 0, 24),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		Parent = panel,
	})
end

local function updateHud()
	local panel = hud.panel
	if not panel then
		return
	end
	local on = Shared.packOn(player)
	panel.Visible = on ~= nil and player:GetAttribute("Status") == "Alive"
	if not panel.Visible or not on then
		return
	end
	local _, _, r = bodyOf()
	local speed = if flyingSpec() and r then r.AssemblyLinearVelocity.Magnitude else 0
	hud.speed.Text = tostring(math.floor(speed * Vehicles.SpeedScale + 0.5))
	local name = if flyingSpec() then "Flying" elseif Shared.packFlying(player) then "Idling" else "Starting"
	if hud.name.Text ~= name then
		hud.name.Text = name
	end
	local hint = hintText()
	if hud.hint.Text ~= hint then
		hud.hint.Text = hint
	end
end

-- Everyone's packs ---------------------------------------------------------------------------------

local function drop(p: Player)
	local v = views[p]
	if not v then
		return
	end
	views[p] = nil
	for _, x in { v.dustAt, v.motor } :: { Instance? } do
		if x then
			x:Destroy()
		end
	end
end

-- The rotor's joints as the view has them: turned, the blades swung out. (Before physics, where a
-- Motor6D's Transform counts, and again after it: stepViews, Packs.init.)
local function pose(v: View)
	if v.rotor then
		v.rotor.Transform = CFrame.Angles(0, v.angle, 0)
	end
	for _, j in v.folds do
		j.Transform = v.swing
	end
end

-- The view of `model`, once all of it has arrived. Nil: not yet.
local function bind(model: Model, char: Model): View?
	local id = model:GetAttribute("Pack")
	local mount = model:FindFirstChild("Mount")
	local count = model:GetAttribute("Count")
	if typeof(id) ~= "string" or not Shared.Packs[id] or not mount or not mount:IsA("BasePart") then
		return nil
	elseif typeof(count) ~= "number" or #model:GetDescendants() < count then
		return nil -- (still on its way in)
	end
	local v: View = {
		model = model,
		char = char,
		id = id,
		mount = mount,
		folds = {},
		blades = math.max(1, math.floor(tonumber(model:GetAttribute("Blades")) or 1)),
		rate = 0,
		angle = 0,
		fold = 0,
		swing = CFrame.identity,
		foldBy = math.rad(tonumber(model:GetAttribute("Fold")) or 0),
	}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			if d.Name == "Rotor" then
				v.rotor = d
			elseif d.Name == "BladeFold" then
				table.insert(v.folds, d)
			end
		elseif d:IsA("BasePart") and d.Name == "Lamp" then
			v.lamp = d
		end
	end
	return v
end

-- Dust off the ground under a low pack: an emitter of its own on the ground, moved with it.
local function dustFor(v: View, at: Vector3?, k: number)
	if not at or k <= 0 then
		if v.dust then
			v.dust.Rate = 0
		end
		return
	end
	if not v.dustAt or not v.dust then
		local a = Instance.new("Attachment")
		a.Name = "CareerPackDust"
		a.Parent = workspace.Terrain
		local e = Instance.new("ParticleEmitter")
		e.Texture = SMOKE_TEX
		e.Color = ColorSequence.new(Color3.fromRGB(176, 166, 148))
		e.LightEmission = 0
		e.LightInfluence = 1
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.6),
			NumberSequenceKeypoint.new(1, 2.6),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.86),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(0.5, 0.9)
		e.Speed = NumberRange.new(5, 10)
		e.Drag = 3
		e.EmissionDirection = Enum.NormalId.Top
		e.SpreadAngle = Vector2.new(84, 84) -- (out along the ground, all round)
		e.Acceleration = Vector3.new(0, 1.5, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.Rate = 0
		e.Parent = a
		v.dustAt, v.dust = a, e
	end
	(v.dustAt :: Attachment).WorldPosition = at + Vector3.new(0, 0.3, 0);
	(v.dust :: ParticleEmitter).Rate = 10 * k
end

-- The little motor, chugging: a loop on the pack while it's running and in earshot.
local function motorFor(v: View, near: boolean, own: boolean, k: number)
	local A = ctx and ctx.Audio
	if not near or k <= 0.01 or not A or typeof(A.loopAt) ~= "function" then
		if v.motor then
			v.motor:Destroy()
			v.motor = nil
		end
		return
	end
	if not v.motor then
		local ok, s = pcall(A.loopAt, "CareerPackMotor", v.mount, {
			Volume = 0,
			PlaybackSpeed = 0.8,
			RollOffMinDistance = 8,
			RollOffMaxDistance = 130,
		})
		v.motor = if ok then s else nil
	end
	if v.motor then
		-- (a chug that picks up a little, never a whine; on your own back: under what you need to hear)
		v.motor.Volume = (if own then 0.16 else 0.3) * math.min(1, k * 2.5)
		v.motor.PlaybackSpeed = 0.78 + 0.3 * k
	end
end

-- A blade going by: one soft whoosh, lower and quieter the slower it's turning.
local function chop(v: View, own: boolean, k: number)
	local A = ctx and ctx.Audio
	if A and typeof(A.playAt) == "function" then
		pcall(A.playAt, "CareerPackChop", v.mount, {
			Volume = (if own then 0.2 else 0.34) * (0.45 + 0.55 * k),
			PlaybackSpeed = 0.42 + 0.2 * k,
			RollOffMinDistance = 10,
			RollOffMaxDistance = 170,
		})
	end
end

local function viewStep(v: View, p: Player, dt: number, camPos: Vector3)
	local P = Shared.Packs[v.id]
	local hum = v.char:FindFirstChildOfClass("Humanoid")
	local on = p:GetAttribute(ON) == v.id and hum ~= nil and hum.Health > 0
	-- (Off the ground: nothing under the pack within a body's height or so. Seen the same from
	-- every client: no word from the wearer's own needed.)
	rayParams.FilterDescendantsInstances = { v.char }
	local under = workspace:Raycast(v.mount.Position, Vector3.new(0, -(DUST_UNDER + 8), 0), rayParams)
	local height = if under then v.mount.Position.Y - under.Position.Y else math.huge
	local up = on and height > 6.5
	-- The blades: out when it's switched on; back once the rotor's come to rest.
	local step = math.pi * 2 / v.blades
	local was = v.angle
	local want = if not on then 0 elseif up then P.Turns else P.IdleTurns
	local rested = false
	if v.fold < TURN_FROM and v.rate <= 0 then
		rested = not on -- (not out yet, or folded away)
	elseif want > v.rate then
		v.rate = math.min(want, v.rate + dt * P.Turns / math.max(P.RotorUp, 0.1))
	elseif on or v.rate > CRAWL then
		v.rate = math.max(want, if on then 0 else CRAWL, v.rate - dt * P.Turns / math.max(P.RotorDown, 0.1))
	else
		-- (the last of it: round, slowly, to where the blades fold, and stop there)
		local rest = math.ceil(v.angle / step - 0.001) * step
		local to = math.min(rest, v.angle + dt * CRAWL * math.pi * 2)
		v.angle = to
		if rest - to < 0.002 then
			v.angle = rest
			v.rate = 0
			rested = true
		end
	end
	if v.rate > 0 and (on or v.rate > CRAWL) then
		v.angle += dt * v.rate * math.pi * 2
	end
	-- (a blade's gone by: the chop)
	local near = (v.mount.Position - camPos).Magnitude < EARSHOT
	if near and v.rate >= CHOP_FROM and math.floor(v.angle / step) ~= math.floor(was / step) then
		chop(v, p == player, math.clamp(v.rate / P.Turns, 0, 1))
	end
	if v.angle > math.pi * 2 * 64 then
		v.angle -= math.pi * 2 * 64 -- (kept small: whole turns off, the blades where they were)
	end
	local foldTo = if on or not rested then 1 else 0
	if foldTo > v.fold then
		v.fold = math.min(1, v.fold + dt / FOLD_TIME)
	else
		v.fold = math.max(0, v.fold - dt / FOLD_TIME)
	end
	local k = math.clamp(v.rate / P.Turns, 0, 1)
	v.swing = CFrame.Angles(0, 0, v.foldBy * v.fold + math.rad(-DROOP + (CONE + DROOP) * k) * v.fold)
	pose(v)
	if v.lamp and v.lampOn ~= on then
		v.lampOn = on
		v.lamp.Color = if on then LAMP_ON else LAMP_OFF
		v.lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	-- A little dust off the ground under it, when that's near.
	local lift = 0
	if near and under and under.Material ~= Enum.Material.Water and k > 0.5 then
		lift = (k - 0.5) * 2 * math.clamp(1 - (height - 4) / DUST_UNDER, 0, 1)
	end
	dustFor(v, if under then under.Position else nil, lift)
	motorFor(v, near, p == player, if on then math.max(k, 0.25) else k)
end

local function stepViews(dt: number)
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local model = char and char:FindFirstChild(WORN)
		local v = views[p]
		if v and (v.model ~= model or v.char ~= char or not v.mount.Parent) then
			drop(p)
			v = nil
		end
		if model and model:IsA("Model") and char then
			if not v then
				v = bind(model, char)
				if v then
					views[p] = v
				end
			end
			if v then
				local ok, err = pcall(viewStep, v, p, dt, camPos)
				if not ok then
					warn("[Career/Packs] view:", err)
					drop(p)
				end
			end
		end
	end
end

-- Contract -----------------------------------------------------------------------------------------

function Packs.init(c: any)
	if inited then
		return
	end
	inited = true
	ctx = c or {}
	if next(Shared.Packs) == nil then
		return -- (every pack's switch is off: nothing here)
	end
	Flight.init(ctx)
	buildHud()
	player:GetAttributeChangedSignal(ON):Connect(function()
		-- (switched on: up you go once it's up to speed)
		pendingLift = Shared.packOn(player) ~= nil
	end)
	player:GetAttributeChangedSignal(DENIED):Connect(function()
		local hotbar = ctx.Hotbar
		if lastPressed and hotbar and typeof(hotbar.blink) == "function" then
			hotbar.blink(lastPressed)
		end
	end)
	player.CharacterAdded:Connect(function()
		pendingLift = false -- (a new body: Flight let go of the old one's constraints with it)
		staggerUntil = 0
	end)
	Net.Event.OnClientEvent:Connect(function(kind: string, slow: any, stagger: any, who: any, through: any)
		if kind == "PackCrash" then
			onCrash(slow, stagger, who, through)
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(fly, dt)
		if not ok then
			warn("[Career/Packs] flight:", err)
			pcall(Flight.disengage)
		end
		updateHud()
	end)
	-- (The rotors' joints: a Motor6D's Transform only counts set before physics, and is set again
	-- after it over whatever else posed the body this frame. As client Career/Scooter's wheels.)
	RunService.Stepped:Connect(function(_, dt)
		local ok, err = pcall(stepViews, dt)
		if not ok then
			warn("[Career/Packs] views:", err)
		end
	end)
	RunService.Heartbeat:Connect(function()
		for _, v in views do
			pose(v)
		end
	end)
	Players.PlayerRemoving:Connect(drop)
	-- The switch: each pack's square, and the key (passed on whenever it isn't yours to press: a
	-- pad's d-pad left is the spectator's and the store's too).
	local hotbar = ctx.Hotbar
	if hotbar and typeof(hotbar.addSwitch) == "function" then
		for id, P in Shared.Packs do
			hotbar.addSwitch(P.item, function()
				if canPress() then
					press(id)
				end
			end, function(): boolean
				return Shared.packOn(player) == id
			end)
		end
	end
	ContextActionService:BindAction("CareerPackKey", function(_, state)
		if state ~= Enum.UserInputState.Begin or not canPress() or not wearing() then
			return Enum.ContextActionResult.Pass
		end
		press(nil)
		return Enum.ContextActionResult.Sink
	end, false, KEY, PAD)
end

return Packs
