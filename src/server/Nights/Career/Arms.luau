-- ModuleScript → Server.Nights.Career.Arms
-- The heavy weapons' Career side (docs/CAREER.md, phase 2e "Arms"): the fire staff's bolt, the
-- molotov's burst and the minigun's belt. Fire, wherever it comes from, is server/Flame's: every
-- patch burns a minute and dies away, sets creatures alight and hurts people who walk in, and never
-- a player (nothing here asks Flame to).
--   • The fire staff (Config.Guns.FireStaff, .Bolt): server/Gun checks the click (owned, in hand,
--     on your feet, off its cooldown) and hands it here (Gun.bolt). The bolt flies straight from
--     the head down the look at BoltSpeed, out to Range (2026-12-13: 3000 studs, from the sky to
--     the ground and across the town; no further than the town's edge, Shared.fireReach), along
--     Gun.cast's path: through every
--     player (it never hurts one), anything you'd walk through and the panes. It stops at the
--     first creature, the teacher, person, car or solid thing. Every client draws it
--     ("CareerBolt": shooter, from, to, speed; client Career/Arms, the shooter's own from the
--     click). Each pane on its way breaks as the bolt reaches it (Handling.breakWindow), from any
--     distance.
--   • Where it lands, when it gets there: a fire patch on the ground under the spot, and 0-2 more
--     spattered 5-6 studs off (the same side of any wall); creatures and the teacher within
--     BoltRadius hurt (BoltDamage) and alight (Flame.igniteNear); people within it hit as by a round
--     (Bystanders.shot: police count it, residents die of it); a car struck takes BoltCarDamage
--     (Gun.carHit: FreeCar blows it past its hp, and Career/Wrecks makes a car left in the fire go
--     up). Noise "Flame" there (gun.Noise), and a third of it where it's thrown.
--   • The molotov (Career/Grenades throws it and calls Arms.molotov where it breaks): the bottle's
--     shatter and the whoomph ("CareerMolotov" to every client: client Career/Arms), Noise "Glass"
--     70 and "Flame" 140, then MOLOTOV_FIRES patches: one under the spot and the rest in a ring
--     round it (5.6-6 studs: Config.Flame.PatchMerge is 5, so they don't fold into one), each on
--     the floor and on the same side of any wall. Through a window the fuel carries on in past the
--     glass. Creatures within MOLOTOV_SPLASH catch at once.
--   • The minigun's belt (Config.Guns.Minigun, AmmoAttr): Gun.fillBelts at every job's start, at
--     7 AM and at a session's start.
--   • The napalm launcher's globs (server/Flame flies them): Flame.paneHit, set here, breaks a pane
--     outright as one gets there (Handling.breakWindow), and the glob carries on in.
--   Debug (`night career <sub>`): `arms` (the minigun, the fire staff, a full belt, 3 molotovs),
--   `belt [n]` (the minigun's belt: full, or n), `fires [out]` (how many patches burn / put them out),
--   `bolt [degrees]` (one bolt of the staff from your head at that pitch: where it landed, on what),
--   `rates [seconds]` (every weapon's tap / hold / server pace, and the uses the server let through:
--   Gun.rates), `gunlight [full|low|off]` (the gun light's setting, as F steps it: Gun.debugLight).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Handling = require(script.Parent.Handling)
local Storage = require(script.Parent.Storage)

local Arms = {}

local WINDOW_TAG = "CareerWindow"
local EXTRA_FIRES = { 0.55, 0.25 } -- a bolt's chance of a second patch, and then a third
local SPATTER = { 5.2, 6 } -- studs out from the first (PatchMerge is 5: nearer would just feed it)
local MOLOTOV_FIRES = { 5, 7 } -- patches a bottle lights
local MOLOTOV_RING = { 5.6, 6 } -- the ring's radius
local MOLOTOV_SPLASH = 6 -- creatures this close catch at once
local MOLOTOV_NOISE_GLASS = 70
local MOLOTOV_NOISE_FIRE = 140
local THROW_NOISE = 1 / 3 -- of the staff's Noise, where the bolt leaves
local CAST_PASSES = 48 -- things a bolt flies through on its way, at the most (Gun.cast's 12 is for 200 studs)

local Game: any = nil
local inited = false
local rng = Random.new()
local job = 0 -- (a job's start and end drop whatever's still in the air)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

-- Every player's character (a bolt goes through them; fire never lands on them).
local function characters(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- The world's floor and walls: not players, creatures, people or the fire itself.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = false

local function refreshGround()
	local skip = characters()
	for _, name in { "Minions", "Flames" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	local B = Game and Game.Bystanders
	if B then
		for model in B.shootable() do
			table.insert(skip, model)
		end
	end
	groundParams.FilterDescendantsInstances = skip
end

-- The floor under `at` (stepped `normal` off whatever it struck first, so a wall's spot drops to the
-- floor at its foot): nil over nothing within 16, or onto water.
local function groundUnder(at: Vector3, normal: Vector3?): Vector3?
	local start = at + (if normal then normal * 0.8 else Vector3.zero) + Vector3.new(0, 0.6, 0)
	local r = workspace:Raycast(start, Vector3.new(0, -16, 0), groundParams)
	if r and r.Material ~= Enum.Material.Water then
		return r.Position
	end
	return nil
end

-- `dist` studs from `center` (a floor point) toward `angle`, on the floor there: nil when a wall
-- (or a step up) is in the way, or there's no floor.
local function spotFrom(center: Vector3, angle: number, dist: number): Vector3?
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local lift = Vector3.new(0, 1.2, 0)
	if workspace:Raycast(center + lift, dir * dist, groundParams) then
		return nil -- (the fire stays this side of the wall)
	end
	local r = workspace:Raycast(center + lift + dir * dist, Vector3.new(0, -4, 0), groundParams)
	if r and r.Material ~= Enum.Material.Water then
		return r.Position
	end
	return nil
end

local function flame(): any
	return Game and Game.Flame
end

-- The fire staff ---------------------------------------------------------------------------------------

-- The bolt arrives at `at` (`hit`: Gun.cast's, nil for open air at the end of its range).
local function land(player: Player, gun: any, at: Vector3, hit: any, look: Vector3)
	local F = flame()
	local radius = gun.BoltRadius or 4
	refreshGround()
	if hit and hit.kind == "Car" and Game.Gun and Game.Gun.carHit then
		Game.Gun.carHit(hit.part, gun.BoltCarDamage or 10, player)
	end
	-- The fire: under the spot, and a spatter or two round it.
	if F then
		local ground = groundUnder(at, if hit then hit.normal else nil)
		if ground and typeof(F.spill) == "function" then
			F.spill(ground, player)
			local a = rng:NextNumber(0, math.pi * 2)
			for i, chance in EXTRA_FIRES do
				if rng:NextNumber() >= chance then
					break
				end
				local spot = spotFrom(ground, a + (i - 1) * 2.4, rng:NextNumber(SPATTER[1], SPATTER[2]))
				if spot then
					F.spill(spot, player, { glow = 0 })
				end
			end
		elseif ground then
			F.patch(ground, player)
		end
		if typeof(F.igniteNear) == "function" then
			local struck = hit and (hit.kind == "Minion" or hit.kind == "Monster") and hit.who or nil
			F.igniteNear(at, radius, player, { damage = gun.BoltDamage or 2, hit = struck })
		end
	end
	-- People: hit as by a round.
	local B = Game.Bystanders
	if B then
		for model, root in B.shootable() do
			local struck = hit ~= nil and hit.kind == "Bystander" and hit.who == model
			if (struck or (root.Position - at).Magnitude <= radius + 1) and not B.isDead(model) then
				local away = flatUnit(root.Position - at, flatUnit(look, Vector3.xAxis))
				local ok, err =
					pcall(B.shot, model, at, player, away * (gun.Force or 26) + Vector3.new(0, gun.Lift or 12, 0))
				if not ok then
					warn("[Career] a fire bolt's hit failed:", err)
				end
			end
		end
	end
	if Game.Noise then
		Game.Noise.emit(at, gun.Noise or 110, "Flame", player)
	end
end

-- Gun.bolt: one bolt from `from` down `look` (server/Gun has checked the click). As far as the
-- staff's Range and no further than the town's edge (Shared.fireReach). Returns where it ends and
-- Gun.cast's hit there (the debug's; nil, nil with no Gun).
local function fly(player: Player, gun: any, from: Vector3, look: Vector3, inRound: boolean): (Vector3?, any)
	local G = Game.Gun
	if not G or typeof(G.cast) ~= "function" then
		return nil, nil
	end
	local range = Shared.fireReach(from, look, gun.Range or 120)
	local speed = math.max(gun.BoltSpeed or 150, 1)
	local panes: { { pane: BasePart, d: number } } = {}
	local hit = G.cast(player, from, look * range, {
		ignore = characters(),
		passes = CAST_PASSES,
		glass = function(part: BasePart, at: Vector3): boolean
			if CollectionService:HasTag(part, WINDOW_TAG) and not Handling.isBroken(part) then
				table.insert(panes, { pane = part, d = (at - from).Magnitude })
				return true -- (it breaks as the bolt gets there, below)
			end
			return false
		end,
	})
	local to = if hit then hit.position else from + look * range
	Net.Event:FireAllClients("CareerBolt", player, from, to, speed)
	if not inRound then
		return to, hit -- (the lobby: the look of it, nothing more)
	end
	if Game.Noise then
		Game.Noise.emit(from, (gun.Noise or 110) * THROW_NOISE, "Flame", player)
	end
	local mine = job
	for _, p in panes do
		task.delay(p.d / speed, function()
			if mine == job and p.pane.Parent and not Handling.isBroken(p.pane) then
				Handling.breakWindow(p.pane, player, look * 60)
			end
		end)
	end
	task.delay((to - from).Magnitude / speed, function()
		if mine ~= job then
			return
		end
		local ok, err = pcall(land, player, gun, to, hit, look)
		if not ok then
			warn("[Career] a fire bolt's landing failed:", err)
		end
	end)
	return to, hit
end

-- The molotov -------------------------------------------------------------------------------------------

-- A bottle breaks at `at` (`vel`: how it was going; `pane`: the window it went through, broken
-- already by Handling.sweepPanes). Career/Grenades calls it.
function Arms.molotov(at: Vector3, by: Player?, vel: Vector3?, pane: BasePart?)
	local F = flame()
	local dir = flatUnit(vel or Vector3.zero, Vector3.zero)
	-- (Through a window the burning fuel goes on in, past the glass.)
	local center = if pane then at + dir * 1.6 else at
	Net.Event:FireAllClients("CareerMolotov", at)
	if Game.Noise then
		Game.Noise.emit(at, MOLOTOV_NOISE_GLASS, "Glass", by)
		Game.Noise.emit(at, MOLOTOV_NOISE_FIRE, "Flame", by)
	end
	if not F then
		return
	end
	refreshGround()
	local ground = groundUnder(center, nil)
	if not ground and pane then
		ground = groundUnder(at, nil) -- (nothing inside? then where it broke)
	end
	if ground then
		local spill = if typeof(F.spill) == "function"
			then F.spill
			else function(p: Vector3, who: Player?, _opts: any?): boolean
				F.patch(p, who)
				return true
			end
		spill(ground, by)
		local ring = rng:NextInteger(MOLOTOV_FIRES[1], MOLOTOV_FIRES[2]) - 1
		-- (Six round it only just clear each other: no wobble then.)
		local wobble = if ring >= 6 then 0.04 else 0.15
		local a0 = rng:NextNumber(0, math.pi * 2)
		for i = 1, ring do
			local a = a0 + (i / ring) * math.pi * 2 + rng:NextNumber(-wobble, wobble)
			local spot = spotFrom(ground, a, rng:NextNumber(MOLOTOV_RING[1], MOLOTOV_RING[2]))
			if spot then
				spill(spot, by, { glow = 0 })
			end
		end
	end
	if typeof(F.igniteNear) == "function" then
		F.igniteNear(center, MOLOTOV_SPLASH, by, { damage = 1 })
	end
end

-- Hooks -------------------------------------------------------------------------------------------------

local function fillAll()
	local G = Game and Game.Gun
	if not G or typeof(G.fillBelts) ~= "function" then
		return
	end
	for _, p in Players:GetPlayers() do
		pcall(G.fillBelts, p)
	end
end

function Arms.init(game_: any, _out: any?, _ctx: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	if Game and Game.Gun then
		Game.Gun.bolt = fly
	end
	-- The napalm launcher's globs (server/Flame flies them): a pane they get to breaks outright, and
	-- they carry on in past it, as the bolt and a molotov's fuel do.
	local F = flame()
	if F then
		F.paneHit = function(part: BasePart, by: Player?, _at: Vector3, dir: Vector3): boolean
			if CollectionService:HasTag(part, WINDOW_TAG) and not Handling.isBroken(part) then
				Handling.breakWindow(part, by, dir * 60)
				return true
			end
			return false
		end
	end
end

-- A session's start.
function Arms.reset(_difficulty: any?)
	job += 1
	fillAll()
end

-- A job's start: a full belt each.
function Arms.start(_out: any?)
	job += 1
	fillAll()
end

-- 7 AM (and a session's end): nothing still in the air lands, and the belts are full for the next.
function Arms.clear()
	job += 1
	fillAll()
end

function Arms.stop()
	job += 1
end

-- Studio helpers ----------------------------------------------------------------------------------------

function Arms.debug(d: { [string]: any })
	-- `career arms`: the minigun and the fire staff (brought), a full belt and 3 molotovs.
	d.arms = function(player: Player)
		local G = Game and Game.Gun
		if not G then
			return "no Gun"
		end
		G.grant(player, "Minigun")
		G.grant(player, "FireStaff")
		local molotovs = Storage.giveGear(player, "Molotov", 3)
		return string.format(
			"minigun (belt %s), fire staff, %d molotovs",
			tostring(player:GetAttribute(Config.Guns.Minigun.AmmoAttr)),
			molotovs
		)
	end
	-- `career belt [n]`: the minigun's belt full (or n rounds).
	d.belt = function(player: Player, n: any)
		local gun = Config.Guns.Minigun
		local G = Game and Game.Gun
		if not G or not Game.Data.ownsGear(player, gun.Id) then
			return "no minigun (career arms)"
		end
		if tonumber(n) then
			player:SetAttribute(gun.AmmoAttr, math.clamp(math.floor(tonumber(n) :: number), 0, gun.Belt))
		else
			G.fillBelts(player, gun.Id)
		end
		return string.format("belt %s / %d", tostring(player:GetAttribute(gun.AmmoAttr)), gun.Belt)
	end
	-- `career fires`: how many patches are burning; `career fires out`: every one out.
	d.fires = function(_player: Player, what: any)
		local F = flame()
		if not F then
			return "no Flame"
		end
		if what == "out" then
			F.clear()
			return "out"
		end
		return string.format("%d patches burning (cap %d)", F.count(), Config.Flame.PatchCap)
	end
	-- `career bolt [degrees]`: one bolt of the fire staff from your head the way you face, tipped
	-- `degrees` up from level (-20 by default; -90 straight down); no staff needed, no cooldown.
	-- Waits till it lands: on what, where, how far and how long it flew, its radius, and what's
	-- burning after it (the patches it lit, the creatures alight).
	d.bolt = function(player: Player, degrees: any): any
		local F = flame()
		local c = player.Character
		local head = c and c:FindFirstChild("Head")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not F or not head or not root or not head:IsA("BasePart") or not root:IsA("BasePart") then
			return "no Flame, or no character"
		end
		local gun = Config.Guns.FireStaff
		local pitch = math.rad(math.clamp(tonumber(degrees) or -20, -90, 90))
		local face = flatUnit(root.CFrame.LookVector, Vector3.zAxis)
		local look = (face * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)).Unit
		local from = head.Position
		local patches, alight = F.count(), F.alight()
		local to, hit = fly(player, gun, from, look, player:GetAttribute("Status") == "Alive")
		if not to then
			return "no Gun.cast"
		end
		local flight = (to - from).Magnitude / math.max(gun.BoltSpeed or 150, 1)
		task.wait(flight + 0.3)
		return {
			On = if hit then hit.kind else "Air (the end of its reach)",
			Landed = to,
			Flew = string.format("%.2f s, %.0f studs", flight, (to - from).Magnitude),
			Radius = gun.BoltRadius or 4,
			Lit = F.count() - patches,
			Alight = string.format("%d (%d before it)", F.alight(), alight),
			Patches = (F.count()),
		}
	end
	-- `career rates [seconds]`: every weapon's pace (tap / hold / what the server holds it to) and
	-- what the server let through of yours in the last few seconds (5; 10 at most): Gun.rates.
	d.rates = function(player: Player, seconds: any)
		local G = Game and Game.Gun
		if not G or typeof(G.rates) ~= "function" then
			return "no Gun"
		end
		return G.rates(player, tonumber(seconds))
	end
	-- `career gunlight [full|low|off]`: the gun light fitted (if it wasn't) and set as F would set
	-- it; no argument: what it's at. Gun.debugLight.
	d.gunlight = function(player: Player, mode: any)
		local G = Game and Game.Gun
		if not G or typeof(G.debugLight) ~= "function" then
			return "no Gun"
		end
		return G.debugLight(player, mode)
	end
end

return Arms
