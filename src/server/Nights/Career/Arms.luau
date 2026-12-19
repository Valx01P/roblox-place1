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
--   • And on a job the building it lands on or beside loses a bite (2026-12-13; Career/Demolish,
--     opts.bite: put back at 7 AM as all it tears): what's within BITE_RADIUS of the spot comes
--     loose, BITE_PARTS parts a bolt at the most, BITE_RATE parts a second between everyone's
--     bolts and BITE_BURST at once (as the oxygen's fireballs are held to DEMOLISH_RATE). A staff
--     held on a wall has it open in a few seconds and a long burn leaves a shell; a crew of them
--     share the pace, so they don't bury the server. A bolt that ends in the open air takes nothing.
--     The bite's taken first, and the fire's lit on what still stands under the spot: never on a
--     piece that bolt has just torn loose.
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
--   `bolt [degrees]` (one bolt of the staff from your head at that pitch: where it landed, on what,
--   the parts it tore loose and what's left of the bolts' share of them), `staff [seconds]` (the
--   staff held down for you, 3 s: what each bolt tore loose of the building in front of you),
--   `rates [seconds]` (every weapon's tap / hold / server pace, and the uses the server let through:
--   Gun.rates), `gunlight [full|low|off]` (the gun light's setting, as F steps it: Gun.debugLight).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a clone's bolt lands as the clone's)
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
-- A bolt's bite out of the building where it lands (Career/Demolish, on a job). A fireball's is 20
-- studs round and 90 parts, 240 a second (Shared.Oxygen, Career/Oxygen); the staff throws five of
-- these a second.
local BITE_RADIUS = 5 -- studs round the spot
local BITE_PARTS = 6 -- parts a bolt tears loose, at the most
local BITE_RATE = 30 -- parts a second, everyone's bolts together (one staff held down takes it all)...
local BITE_BURST = 48 -- ...and at once (Demolish keeps 500 in the air at the most)
local BITE_LEAST = 2 -- (less than this left of it: this bolt tears nothing loose)
local BITE_OFF = 0.6 -- studs off what it struck, the side it came from: the pieces go in, away from it
local LOOSE_PASSES = 8 -- pieces just torn loose the fire drops past, at the most, to the floor under them

local Game: any = nil
local inited = false
local rng = Random.new()
local job = 0 -- (a job's start and end drop whatever's still in the air)
local biteLeft, biteAt = BITE_BURST, 0

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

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
-- floor at its foot): nil over nothing within 16, or onto water. `standing`: only what still
-- stands is a floor (a piece the bolt's bite has just torn loose isn't: on down past it, and the
-- spatters with it, till the next refreshGround).
local function groundUnder(at: Vector3, normal: Vector3?, standing: boolean?): Vector3?
	local start = at + (if normal then normal * 0.8 else Vector3.zero) + Vector3.new(0, 0.6, 0)
	local drop = Vector3.new(0, -16, 0)
	local r = workspace:Raycast(start, drop, groundParams)
	if standing then
		local skip = groundParams.FilterDescendantsInstances
		for _ = 1, LOOSE_PASSES do
			if not r or r.Instance.Anchored then
				break
			end
			table.insert(skip, r.Instance)
			groundParams.FilterDescendantsInstances = skip
			r = workspace:Raycast(start, drop, groundParams)
		end
	end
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

-- What's left, now, of everyone's share of parts to tear loose (BITE_RATE a second, BITE_BURST at
-- the most).
local function biteShare(): number
	local t = os.clock()
	biteLeft = math.min(BITE_BURST, biteLeft + (t - biteAt) * BITE_RATE)
	biteAt = t
	return biteLeft
end

-- The building where a bolt struck (`at`, `normal` off it) loses a bite. Returns the parts torn
-- loose: 0 off a job, away from the town's buildings, or with the share spent.
local function bite(player: Player, at: Vector3, normal: Vector3): number
	local Demolish = sibling("Demolish")
	local cap = math.min(BITE_PARTS, math.floor(biteShare()))
	if not Demolish or typeof(Demolish.blast) ~= "function" or cap < BITE_LEAST then
		return 0
	end
	local ok, n = pcall(
		Demolish.blast,
		at + normal * BITE_OFF,
		player,
		{ radius = BITE_RADIUS, cap = cap, bite = true, boards = true }
	)
	if not ok then
		warn("[Career/Arms] a fire bolt's bite failed:", n)
		return 0
	elseif typeof(n) ~= "number" then
		return 0
	end
	biteLeft -= n
	return n
end

-- The bolt arrives at `at` (`hit`: Gun.cast's, nil for open air at the end of its range). Returns
-- the parts it tore loose of the building there (the debug's).
local function land(player: Player, gun: any, at: Vector3, hit: any, look: Vector3): number
	local F = flame()
	local radius = gun.BoltRadius or 4
	refreshGround()
	if hit and hit.kind == "Car" and Game.Gun and Game.Gun.carHit then
		-- ("FireBolt": it leaves the car alight, Shared.Vehicles.Wreck.Lights.)
		Game.Gun.carHit(hit.part, gun.BoltCarDamage or 10, player, "FireBolt")
	end
	-- The building there (it struck something: not the open air): a bite of it, before the fire, so
	-- what it tears loose is no floor for it.
	local loosened = if hit then bite(player, at, hit.normal or -look) else 0
	-- The fire: under the spot, and a spatter or two round it.
	if F then
		local ground = groundUnder(at, if hit then hit.normal else nil, loosened > 0)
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
	if Game.Brawl then
		Game.Brawl.splash(player, gun.Id, at, radius) -- (a town brawl: the bolt's on a rival)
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
	return loosened
end

-- Gun.bolt: one bolt from `from` down `look` (server/Gun has checked the click). As far as the
-- staff's Range and no further than the town's edge (Shared.fireReach). Returns where it ends and
-- Gun.cast's hit there (the debug's; nil, nil with no Gun). `report` (the debug's): its Loosened
-- is what the bolt tore loose, once it's landed.
local function fly(
	player: Player,
	gun: any,
	from: Vector3,
	look: Vector3,
	inRound: boolean,
	report: { [string]: any }?
): (Vector3?, any)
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
	local landing = Clones.bound(land)
	task.delay((to - from).Magnitude / speed, function()
		if mine ~= job then
			return
		end
		local ok, res = pcall(landing, player, gun, to, hit, look)
		if not ok then
			warn("[Career] a fire bolt's landing failed:", res)
		elseif report then
			report.Loosened = res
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
	if Game.Brawl then
		Game.Brawl.splash(by, "Molotov", center, MOLOTOV_SPLASH) -- (a town brawl: the bottle's on a rival)
	end
	-- (2026-12-17, Shared.Vehicles' ONLY_ATTACKS: fire on the ground is nothing to a car now, so a
	-- bottle that breaks on one says so. Career/Wrecks.fireOn: Wreck.Molotov off the car it broke
	-- on, and it's alight, so the fire below burns it as it always did. Off: nothing here.)
	-- (A player's bottle only: one that's nobody's is no player's attack on the car.)
	local Wrecks = if by then sibling("Wrecks") else nil
	if Wrecks and typeof(Wrecks.fireOn) == "function" then
		local ok, err = pcall(Wrecks.fireOn, at, by, "Molotov")
		if not ok then
			warn("[Career/Arms] a molotov on a car failed:", err)
		end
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

-- (Gun.restock: with Shared.Economy's AMMO rounds are bought, and a job's start only makes sure of a
-- magazine in each gun; without it, or with JOB_REFILL, every belt and cell full: Gun.fillBelts.)
local function fillAll()
	local G = Game and Game.Gun
	if not G or typeof(G.fillBelts) ~= "function" then
		return
	end
	for _, p in Players:GetPlayers() do
		pcall(if typeof(G.restock) == "function" then G.restock else G.fillBelts, p)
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
	-- `career shotgun`: the pump shotgun's numbers (Shared's SHOTGUN_FOR_SALE), what you have of
	-- it, and the last shell fired in this session: where each pellet went and what it was worth.
	d.shotgun = function(player: Player)
		local gun = Config.Guns.Shotgun
		local G = Game and Game.Gun
		if not gun then
			return "no shotgun: SHOTGUN_FOR_SALE is off"
		end
		local f = gun.Falloff
		local lines = {
			string.format(
				"$%d · %d pellets a shell, %g degrees · a pellet %g (head %g) to %d studs, x%g from %d, reach %d · "
					.. "magazine %d, reload %g s, a shot every %g s (held %g) · a box %d for $%d, carries %d",
				gun.Price,
				gun.Shot,
				gun.Spread,
				gun.Damage,
				gun.HeadDamage,
				f.Near,
				f.Least,
				f.Far,
				gun.Range,
				gun.Mag,
				gun.Reload,
				gun.Cooldown,
				gun.Hold,
				gun.Box and gun.Box.Count or 0,
				gun.Box and gun.Box.Price or 0,
				gun.Cap or 0
			),
			string.format(
				"yours: %s · in hand %s · magazine %s · shells %s · in the truck %s",
				tostring(Game.Data.ownsGear(player, gun.Id)),
				tostring(player:GetAttribute("Equipped") == gun.Id),
				tostring(Config.magRounds(player, gun)),
				tostring(player:GetAttribute(gun.AmmoAttr)),
				tostring(Config.reserve(player, gun))
			),
		}
		local last = G and G.lastShell
		if last then
			local sum = 0
			for i, p in last.pellets do
				if p.what ~= "Miss" and p.what ~= "World" and not p.after then
					sum += p.damage
				end
				table.insert(
					lines,
					string.format(
						"  %d: %s%s · worth %g (head %g)",
						i,
						if p.after then "a body already down" else p.what,
						if p.studs then string.format(" at %.1f studs", p.studs) else "",
						p.damage,
						p.head
					)
				)
			end
			table.insert(
				lines,
				3,
				string.format(
					"last shell (%s, %.1f s ago): %d pellets, %g in all on what they struck",
					last.by,
					os.clock() - last.at,
					#last.pellets,
					sum
				)
			)
		else
			table.insert(lines, "no shell fired yet")
		end
		return table.concat(lines, "\n")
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
	-- Waits till it lands: on what, where, how far and how long it flew, its radius, what's burning
	-- after it (the patches it lit, the creatures alight), and the bite it took out of the building
	-- there (Loosened: parts, on a job only; Bite: its reach and cap, and everyone's share left).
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
		local report: { [string]: any } = {}
		local to, hit = fly(player, gun, from, look, player:GetAttribute("Status") == "Alive", report)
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
			Loosened = report.Loosened or 0,
			Bite = string.format(
				"%d studs round, %d parts a bolt · %d of %d left of everyone's share (%d a second)",
				BITE_RADIUS,
				BITE_PARTS,
				math.floor(biteShare()),
				BITE_BURST,
				BITE_RATE
			),
		}
	end
	-- `career staff [seconds]`: the staff held down for you (3 s; 10 at the most): a bolt every
	-- Hold seconds from your head, level, the way you face; no staff needed. Waits till the last has
	-- landed: how many flew, what each tore loose of the building in front of you and all of them
	-- together (on a job only), the share left, and how the debris stands (Demolish.stats).
	d.staff = function(player: Player, seconds: any): any
		local c = player.Character
		local head = c and c:FindFirstChild("Head")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not head or not root or not head:IsA("BasePart") or not root:IsA("BasePart") then
			return "no character"
		end
		local gun = Config.Guns.FireStaff
		local gap = math.max(gun.Hold or gun.Cooldown or 0.2, 0.05)
		local bolts = math.clamp(math.floor((tonumber(seconds) or 3) / gap + 0.5), 1, math.floor(10 / gap))
		local inRound = player:GetAttribute("Status") == "Alive"
		local reports: { { [string]: any } } = {}
		local longest = 0
		for _ = 1, bolts do
			if not head.Parent or not root.Parent then
				break
			end
			local report: { [string]: any } = {}
			local from = head.Position
			local to = fly(player, gun, from, flatUnit(root.CFrame.LookVector, Vector3.zAxis), inRound, report)
			if not to then
				return "no Gun.cast"
			end
			longest = math.max(longest, (to - from).Magnitude / math.max(gun.BoltSpeed or 150, 1))
			table.insert(reports, report)
			task.wait(gap)
		end
		task.wait(longest + 0.3)
		local total = 0
		local each: { string } = {}
		for _, report in reports do
			total += report.Loosened or 0
			table.insert(each, tostring(report.Loosened or 0))
		end
		local Demolish = sibling("Demolish")
		local inAir, settled, moved = 0, 0, 0
		if Demolish and typeof(Demolish.stats) == "function" then
			inAir, settled, moved = Demolish.stats()
		end
		return {
			Bolts = #reports,
			Over = string.format("%.1f s (one every %.2f s)", #reports * gap, gap),
			Loosened = total,
			Each = table.concat(each, " "),
			Share = string.format(
				"%d of %d left of everyone's (%d a second, %d a bolt at the most)",
				math.floor(biteShare()),
				BITE_BURST,
				BITE_RATE,
				BITE_PARTS
			),
			Debris = string.format(
				"%d parts in the air, %d pieces come down, %d moved this job",
				inAir,
				settled,
				moved
			),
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
