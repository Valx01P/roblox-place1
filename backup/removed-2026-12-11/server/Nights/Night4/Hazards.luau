-- ModuleScript → Server.Nights.Night4.Hazards
-- Things in the dark that give you away (all telegraphed, all re-rolled every round, more of
-- them on Hard):
--   RottenPlank  a darker, sagging dock plank: step on it and it cracks loud underfoot
--   Floorboard   a warped board upstairs (lodge, director's house, barn loft): your foot goes
--                through — it hurts, and the whole building hears
--   Twigs        dry branches across a path: snap, unless you crouch-walk
--   Cans         a tin-can line strung across a path or a doorway: walk into it and it rattles
--                (crouch to step over)
--   Glass        broken glass under a smashed window: crunches unless you crouch
--   Wasps        a paper nest under the eaves: get close at a walk and they come out
--   Water        (always) deep water: swimming is slow and loud, and a torch dunked under dies

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(ReplicatedStorage.Shared.Nights.Night4)
local Kit = require(script.Parent.Kit)

local Hazards = {}

local Game
local data: { [string]: any } = {}
local folder: Folder? = nil
local root: Instance? = nil
local active: { { [string]: any } } = {}
local running = false
local token = 0
local mode: any = nil
local swimNoise: { [Player]: number } = {}
local dunked: { [Player]: number } = {}
local inWaterFn: ((Player) -> boolean)? = nil
local L = Data.Layout
local O = L.Origin

local function sfx(name: string, pos: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, pos, props)
end

local function crouched(p: Player): boolean
	return p:GetAttribute("Crouching") == true
end

local function speed(r: BasePart): number
	local v = r.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function hurt(p: Player, n: number)
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if h and h.Health > n + 1 then
		h:TakeDamage(n)
	end
end

local function count(easy: number, medium: number, hard: number): number
	local m = mode and mode.Mode or "Medium"
	return if m == "Easy" then easy elseif m == "Hard" then hard else medium
end

-- Builders ------------------------------------------------------------------------------------------

local function plankAt(f: Folder, cf: CFrame, size: Vector3)
	local p = Kit.deco(
		f,
		Vector3.new(size.X, 0.12, size.Z),
		cf * CFrame.new(0, 0.06, 0),
		Color3.fromRGB(58, 48, 38),
		Enum.Material.WoodPlanks
	)
	p.Name = "RottenPlank"
	-- Telegraph: a few splits and a sag.
	Kit.deco(
		f,
		Vector3.new(size.X * 0.7, 0.14, 0.08),
		cf * CFrame.new(0, 0.07, size.Z * 0.15) * CFrame.Angles(0, 0.05, 0),
		Color3.fromRGB(30, 26, 22),
		Enum.Material.Wood
	)
	return p
end

local function twigsAt(f: Folder, at: Vector3, rng: Random)
	for i = 1, 4 do
		local len = rng:NextNumber(1.6, 3.2)
		Kit.deco(
			f,
			Vector3.new(0.14, 0.14, len),
			CFrame.new(at + Vector3.new(rng:NextNumber(-1.2, 1.2), 0.08, rng:NextNumber(-1.2, 1.2)))
				* CFrame.Angles(0, rng:NextNumber() * 6, 0.05 * i),
			Color3.fromRGB(96, 78, 58),
			Enum.Material.Wood
		)
	end
end

local function cansAt(f: Folder, a: Vector3, b: Vector3)
	for _, e in { a, b } do
		Kit.part(
			f,
			Vector3.new(0.3, 1.6, 0.3),
			CFrame.new(e + Vector3.new(0, 0.6, 0)),
			Color3.fromRGB(90, 72, 50),
			Enum.Material.Wood,
			{ Name = "Stake" }
		)
	end
	local mid = (a + b) / 2 + Vector3.new(0, 0.9, 0)
	local wire = Kit.deco(
		f,
		Vector3.new(0.05, 0.05, (b - a).Magnitude),
		CFrame.lookAt(mid, b + Vector3.new(0, 0.9, 0)),
		Color3.fromRGB(170, 170, 160),
		Enum.Material.Metal
	)
	wire.Name = "Wire"
	wire:SetAttribute("Floating", true)
	for i = 1, 4 do
		local at = a:Lerp(b, i / 5) + Vector3.new(0, 0.62, 0)
		local can = Kit.deco(
			f,
			Vector3.new(0.5, 0.42, 0.42),
			CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(140, 120, 90),
			Enum.Material.Metal
		)
		can.Shape = Enum.PartType.Cylinder
		can:SetAttribute("Floating", true)
	end
end

local function glassAt(f: Folder, cf: CFrame, size: Vector2, rng: Random)
	for _ = 1, 7 do
		local p = Kit.deco(
			f,
			Vector3.new(rng:NextNumber(0.3, 0.9), 0.05, rng:NextNumber(0.2, 0.7)),
			cf
				* CFrame.new(rng:NextNumber(-size.X / 2, size.X / 2), 0.03, rng:NextNumber(-size.Y / 2, size.Y / 2))
				* CFrame.Angles(0, rng:NextNumber() * 6, 0),
			Color3.fromRGB(150, 170, 172),
			Enum.Material.Glass,
			{ Transparency = 0.35, Reflectance = 0.2 }
		)
		p.Name = "Shard"
	end
end

local function nestAt(f: Folder, at: Vector3): BasePart
	local n = Kit.ball(
		f,
		at,
		1.8,
		Color3.fromRGB(140, 132, 116),
		Enum.Material.Fabric,
		{ CanCollide = false, CanQuery = false }
	)
	n.Name = "WaspNest"
	n.Size = Vector3.new(1.6, 2.1, 1.6)
	local stalk = Kit.deco(
		f,
		Vector3.new(0.2, 1.2, 0.2),
		CFrame.new(at + Vector3.new(0, 1.4, 0)),
		Color3.fromRGB(70, 58, 44),
		Enum.Material.Wood
	)
	stalk.Name = "NestStalk"
	return n
end

-- Candidate spots -----------------------------------------------------------------------------------

local function pathPoints(): { { a: Vector3, b: Vector3 } }
	local list = {}
	for _, path in data.Paths or {} do
		local pts = path.points
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			if (b - a).Magnitude > 12 then
				local mid = a:Lerp(b, 0.5)
				local dir = (b - a).Unit
				local nrm = Vector2.new(-dir.Y, dir.X) * ((path.half or 3) + 1)
				table.insert(
					list,
					{ a = Kit.ground(mid.X - nrm.X, mid.Y - nrm.Y), b = Kit.ground(mid.X + nrm.X, mid.Y + nrm.Y) }
				)
			end
		end
	end
	return list
end

local function shuffle(list: { any }, rng: Random): { any }
	local t = table.clone(list)
	for i = #t, 2, -1 do
		local j = rng:NextInteger(1, i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

-- Round setup --------------------------------------------------------------------------------------------

function Hazards.reset(difficulty, rng: Random)
	mode = difficulty
	token += 1
	table.clear(active)
	table.clear(swimNoise)
	table.clear(dunked)
	if folder then
		folder:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Hazards"
	f.Parent = root
	folder = f

	-- Rotten planks on the docks.
	local docks = shuffle(data.Docks or {}, rng)
	for i = 1, math.min(#docks, count(2, 4, 6)) do
		local d = docks[i]
		local along = rng:NextNumber(-0.4, 0.4) * d.size.Z
		local cf = d.cf * CFrame.new(0, d.size.Y / 2, along)
		local size = Vector3.new(math.min(d.size.X - 0.5, 5), 0.2, 2.2)
		local p = plankAt(f, cf, size)
		table.insert(active, { kind = "RottenPlank", pos = p.Position, r = 2.4, part = p, dy = 4 })
	end
	-- Weak boards upstairs.
	local floors = shuffle(data.Floors or {}, rng)
	for i = 1, math.min(#floors, count(1, 3, 5)) do
		local fl = floors[i]
		local x = rng:NextNumber(math.min(fl.a.X, fl.b.X) + 2, math.max(fl.a.X, fl.b.X) - 2)
		local z = rng:NextNumber(math.min(fl.a.Z, fl.b.Z) + 2, math.max(fl.a.Z, fl.b.Z) - 2)
		local cf = CFrame.new(x, fl.y, z)
		local p = plankAt(f, cf, Vector3.new(2.4, 0.2, 3.2))
		p.Name = "WarpedBoard"
		table.insert(active, { kind = "Floorboard", pos = p.Position, r = 2, part = p, dy = 4 })
	end
	-- Broken glass under windows.
	local glass = shuffle(data.Glass or {}, rng)
	for i = 1, math.min(#glass, count(3, 6, 9)) do
		local g = glass[i]
		glassAt(f, g.cf, g.size or Vector2.new(3, 2), rng)
		table.insert(active, { kind = "Glass", pos = g.cf.Position, r = 2.4, dy = 4 })
	end
	-- Twigs and can lines across the camp's paths (and the roadside stops).
	local paths = shuffle(pathPoints(), rng)
	local nCans = count(2, 4, 6)
	local nTwigs = count(4, 7, 10)
	for i, seg in paths do
		if i <= nCans then
			cansAt(f, seg.a, seg.b)
			table.insert(active, { kind = "Cans", pos = (seg.a + seg.b) / 2, r = 3, dy = 5 })
		elseif i <= nCans + nTwigs then
			local at = seg.a:Lerp(seg.b, 0.5)
			twigsAt(f, at, rng)
			table.insert(active, { kind = "Twigs", pos = at, r = 2.4, dy = 5 })
		else
			break
		end
	end
	for _, zone in { "Gas", "Motel", "RV", "Tower" } do
		local nodes = shuffle((data.Nodes and data.Nodes[zone]) or {}, rng)
		for i = 1, math.min(#nodes, count(1, 2, 2)) do
			local g = Kit.floorAt(nodes[i] + Vector3.new(0, 1, 0), 10)
			if g then
				twigsAt(f, g, rng)
				table.insert(active, { kind = "Twigs", pos = g, r = 2.4, dy = 5 })
			end
		end
	end
	-- Wasps under a few eaves (anything in the camp nodes' neighbourhood with a roof above it).
	local campNodes = shuffle((data.Nodes and data.Nodes.Camp) or {}, rng)
	local placed = 0
	for _, n in campNodes do
		if placed >= count(1, 2, 3) then
			break
		end
		local up = workspace:Raycast(n + Vector3.new(0, 1, 0), Vector3.new(0, 18, 0))
		if up and up.Instance and up.Instance:IsDescendantOf(root :: Instance) then
			local at = up.Position - Vector3.new(0, 1.3, 0)
			local nest = nestAt(f, at)
			table.insert(active, { kind = "Wasps", pos = at, r = 9, part = nest, dy = 14 })
			placed += 1
		end
	end
end

-- Triggers ---------------------------------------------------------------------------------------------

local function trigger(h: { [string]: any }, p: Player, r: BasePart)
	local t = os.clock()
	if (h.cool or 0) > t then
		return
	end
	local pos = r.Position
	if h.kind == "RottenPlank" then
		h.cool = t + 6
		sfx("N4Splinter", h.pos, { Volume = 1.1 })
		Game.Noise.emit(h.pos, 70, "Plank", p)
		Game.Nights.notify(p, "The rotten plank cracks under you.", Color3.fromRGB(255, 196, 120))
		if h.part then
			h.part.Color = Color3.fromRGB(30, 24, 20)
		end
	elseif h.kind == "Floorboard" then
		if h.used then
			return
		end
		h.used = true
		sfx("N4Splinter", h.pos, { Volume = 1.3, PlaybackSpeed = 0.8 })
		sfx("N4Thud", h.pos, { Volume = 1 })
		Game.Noise.emit(h.pos, 90, "Floor", p)
		hurt(p, 12)
		Game.Nights.notify(p, "Your foot goes through a rotten board.", Color3.fromRGB(255, 196, 120))
		if h.part then
			h.part.Transparency = 1
		end
	elseif h.kind == "Twigs" then
		if crouched(p) or speed(r) < 3 then
			return
		end
		h.cool = t + 4
		sfx("N4Twig", h.pos, { Volume = 1 })
		Game.Noise.emit(h.pos, 40, "Twig", p)
	elseif h.kind == "Cans" then
		if crouched(p) then
			return
		end
		h.cool = t + 5
		sfx("N4Cans", h.pos, { Volume = 1.3 })
		Game.Noise.emit(h.pos, 95, "Cans", p)
		Game.Nights.notify(p, "Tin cans on a string: a trap for campers sneaking out.", Color3.fromRGB(255, 196, 120))
	elseif h.kind == "Glass" then
		if crouched(p) or speed(r) < 3 then
			return
		end
		h.cool = t + 3
		sfx("N4Glass", h.pos, { Volume = 0.9 })
		Game.Noise.emit(h.pos, 45, "Glass", p)
	elseif h.kind == "Wasps" then
		local close = (pos - h.pos).Magnitude < 6
		if not close and (crouched(p) or speed(r) < 3) then
			return
		end
		h.cool = t + 30
		h.swarmUntil = t + 8
		Net.Event:FireAllClients("Night4", "Wasps", h.part, true)
		sfx("N4Wasps", h.pos, { Volume = 1.3 })
		Game.Noise.emit(h.pos, 50, "Wasps", p)
		Game.Nights.notify(p, "Wasps. A nest in the eaves, and you've stirred it.", Color3.fromRGB(255, 196, 120))
		local my = token
		task.delay(8, function()
			if my == token and h.part then
				Net.Event:FireAllClients("Night4", "Wasps", h.part, false)
			end
		end)
	end
end

local function waterTick(p: Player, r: BasePart, dt: number)
	if not inWaterFn or not inWaterFn(p) then
		dunked[p] = nil
		return
	end
	local t = os.clock()
	if t > (swimNoise[p] or 0) then
		swimNoise[p] = t + 1.6
		sfx("N4Swim", r.Position, { Volume = 0.7 })
		Game.Noise.emit(r.Position, 55, "Swim", p)
		Net.Event:FireAllClients("Night4", "Splash", r.Position)
	end
	-- Under the surface long enough and the torch shorts out.
	dunked[p] = (dunked[p] or 0) + dt
	if dunked[p] > 1.5 and p:GetAttribute("FlashlightOn") then
		p:SetAttribute("FlashlightOn", false)
		local b = p:GetAttribute("Battery") or 0
		p:SetAttribute("Battery", math.max(0, b - 25))
		Game.Nights.notify(p, "Water kills your flashlight. Wind it once you're out.", Color3.fromRGB(170, 200, 230))
	end
end

local function loop(my: number)
	local last = os.clock()
	while running and my == token do
		task.wait(0.15)
		local t = os.clock()
		local dt = math.min(t - last, 0.5)
		last = t
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if not r or p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") then
				continue
			end
			local feet = r.Position - Vector3.new(0, 3, 0)
			for _, h in active do
				local d = Vector2.new(h.pos.X - feet.X, h.pos.Z - feet.Z).Magnitude
				if d < h.r and math.abs(h.pos.Y - feet.Y) < (h.dy or 4) then
					trigger(h, p, r)
				end
				-- A swarm stings whoever stays near.
				if h.kind == "Wasps" and (h.swarmUntil or 0) > t and (r.Position - h.pos).Magnitude < 15 then
					h.sting = h.sting or {}
					if (h.sting[p] or 0) < t then
						h.sting[p] = t + 1.2
						hurt(p, 5)
						Net.Event:FireClient(p, "Bitten", h.pos, 6)
					end
				end
			end
			waterTick(p, r, dt)
		end
	end
end

function Hazards.start()
	running = true
	task.spawn(loop, token)
end

function Hazards.stop()
	running = false
	token += 1
end

function Hazards.onPlayerDied(p: Player)
	swimNoise[p] = nil
	dunked[p] = nil
end

function Hazards.describe(): { string }
	local counts: { [string]: number } = {}
	for _, h in active do
		counts[h.kind] = (counts[h.kind] or 0) + 1
	end
	local out = {}
	for k, n in counts do
		table.insert(out, k .. " ×" .. n)
	end
	table.sort(out)
	return out
end

function Hazards.init(game_, out, inWater: (Player) -> boolean)
	Game = game_
	data = out
	root = out.Root
	inWaterFn = inWater
	local _ = O
end

return Hazards
