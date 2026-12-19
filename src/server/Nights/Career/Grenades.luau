-- ModuleScript → Server.Nights.Career.Grenades
-- Grenades (docs/CAREER.md, phase 2, part C): the hotbar's CareerGrenade, a consumable bought on
-- the board (A's gear "Grenade": player attr CareerCount_Grenade, spent one a throw).
--   • Aim: hold click (R2) with it out; client Career/Throw draws the arc and the ring where it
--     lands, from the same Shared Grenades numbers this uses. Release: "Drive" { career =
--     "Grenade", start, look } (start: where it leaves, near your head; look: the camera's).
--     A plain click with no aim (Items' use, the fallback) throws it along your look.
--   • The throw: a server ball, olive drab, bouncing (CareerClank) and rolling; Fuse seconds
--     after it leaves, it goes off. Fast enough to go through a window (Handling.sweepPanes).
--   • The blast (Grenades.explode): no Explosion instance (nothing's joints break, nothing's
--     pushed by the engine; its stock sound is arcade), a CareerBlast for the clients' fireball,
--     smoke, shake and boom, and:
--       creatures and the teacher (killable in Career): up to 8 at the middle, falling off to 0
--         at Radius (14), less through a wall;
--       people (residents, guests, guards, police): dead within 7 (a wall between counts the
--         distance 1.6 times over), knocked flat within 14;
--       players: up to 70% of their max health within 12 (less through a wall, a third in a car;
--         it only kills someone already hurt), thrown flat
--         ("Knocked flat by the blast."); "Caught in a blast" if it kills. A blast that's a
--         player's (`by`) does this to them alone, never to another player (server/Harm's
--         NO_FRIENDLY_FIRE; off, to every player in reach as it did);
--       windows within 16 break (outward from the blast); safes within 6 of a rich home or the
--         mansion are blown open (Career/Tools.blowSafe). Boards don't care, unless the wall
--         they're on goes (below).
--       the building (opts.demolish, GRENADES_DEMOLISH below; 2026-12-14): what a player throws
--         or fires tears at the house it goes off in or against, Career/Demolish's way.
--       Noise "Explosion" (320), and Cops.alert where it went off.
--   Grenades.onExplode(fn(pos, by, info)) hears each one. info.weapon: it's something a player
--   threw or fired going off, not a thing going up (a car, a pump, a helicopter); info.struck:
--   the car a thrown grenade knocked against on its way (2026-12-17, Shared.Vehicles'
--   ONLY_ATTACKS: a blast hurts a car only when it was aimed at it. Career/Wrecks.)
--   opts.car: the blast is a car going up, which never kills a player (Shared.Vehicles'
--   BLAST_NEVER_KILLS; in a town brawl, its own switch).
--   2026-12-14, the police's own (Career/CopTiers): Grenades.toss(from, vel, opts) throws one that
--   is nobody's (a grenade, or opts.kind "SmokeBomb"), opts.blast(at) in place of the blast when
--   it goes off; Grenades.explode's opts.police, opts.share and opts.edge; Grenades.thrown() is every one in
--   the air or rolling (attrs Kind, and Blows: the os.clock() a grenade goes off).
--   • Phase 2d: the smoke bomb (CareerSmokeBomb, gear "SmokeBomb"), thrown the same way ("Drive"
--     { career = "Grenade", kind = "SmokeBomb", start, look }): a grey can that goes off where it
--     first lands, with a hiss, and a cloud of SmokeRadius (18) for SmokeTime (25 s): it swells
--     over SMOKE_GROW s and thins out over the last SMOKE_FADE. Each cloud is an invisible
--     anchored part tagged "CareerSmoke" (attrs Radius, Time, Start = server time) that client
--     Throw builds the cloud on (late joiners too). Grenades.inSmoke(pos) and
--     Grenades.smokeBetween(a, b) say where it is: Career/Wounds' aim (×0.2) and Cameras' sight
--     use them. It hides you from eyes only, never from ears.
--   • Phase 2e: the molotov (CareerMolotov, gear "Molotov"), thrown the same way (kind =
--     "Molotov"): a bottle with a burning rag that breaks on the first thing it strikes, or on
--     the glass in its way (the pane goes with it). Career/Arms.molotov lights the fire there.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: what Armor leaves of this)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: a blast does nothing to someone mid-roll)
local Harm = require(script.Parent.Parent.Parent.Harm) -- (whose blast lands on a player: friendly fire)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles) -- (Wreck: a car's blast never kills, what's aimed at a car)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a wearer's clones throw one too)
local Handling = require(script.Parent.Handling)
local Storage = require(script.Parent.Storage)

local Grenades = {}

local ITEM = "CareerGrenade"
local GEAR = "Grenade"
local G = Shared.Grenades or { Speed = 85, Loft = 12, Forward = 1.6, Fuse = 2.5, Radius = 14 }
-- What's thrown: the hotbar item, the gear it spends, the line when there's none.
local KINDS = {
	Grenade = { item = ITEM, gear = GEAR, none = "No grenades left." },
	SmokeBomb = { item = "CareerSmokeBomb", gear = "SmokeBomb", none = "No smoke bombs left." },
	-- (Phase 2e: the molotov. It breaks where it first strikes, or on the glass it meets, and
	-- Career/Arms lights the fire: Arms.molotov.)
	Molotov = { item = "CareerMolotov", gear = "Molotov", none = "No molotovs left." },
}
local MOLOTOV_ARM = 0.08 -- (not in your hand: it breaks on the first knock after this)
local MOLOTOV_KNOCK = 8 -- studs/s of change in a frame: it struck something
local BOTTLE_GLASS = Color3.fromRGB(96, 112, 74) -- (old green glass)
local BOTTLE_RAG = Color3.fromRGB(150, 132, 104)
local SMOKE_TAG = "CareerSmoke"
local SMOKE_RADIUS = G.SmokeRadius or 18
local SMOKE_TIME = G.SmokeTime or 25
local SMOKE_GROW = 3 -- seconds to its full size
local SMOKE_FADE = 5 -- the last seconds, thinning out
local SMOKE_ARM = 0.3 -- (it can't go off in the hand: the first bounce after this)
local SMOKE_FLIGHT = 4 -- seconds: in the air this long (off a roof...), it goes off anyway
local GREY = Color3.fromRGB(92, 96, 98)
local RADIUS = G.Radius or 14 -- creatures' falloff, people knocked flat
-- 2026-12-14, the owner: "also the grenades should explode houses and stuff like furniture". A
-- blast from something a player throws or fires (opts.demolish: the hand grenade here, and
-- Career/Arsenal's plasma grenade, rocket and plasma bomb) tears at the building it goes off in
-- or against, Career/Demolish's way: walls to pieces, furniture flung, doors off their hinges,
-- boards off with the wall they're on, what's left hanging coming down, and all of it back in the
-- morning. WRECK.radius studs round a hand grenade and WRECK.parts parts at the most; a wider
-- blast (opts.scale) that many times more of both, up to a fireball's (WRECK.reach, WRECK.most).
-- Everyone's together tear WRECK.rate parts a second loose and WRECK.burst at once at the most
-- (Career/Oxygen's own numbers for its fireballs: Demolish keeps 500 in the air), and a blast
-- with less than WRECK.least left of that tears nothing.
-- Not a car, a pump or a helicopter going up: those are as they were (the fireball and the pump
-- tear at buildings their own way). The police's own: POLICE_DEMOLISH below.
-- false: a blast breaks glass and safes and leaves the building standing, as it did.
local GRENADES_DEMOLISH = true
-- 2026-12-14, the owner, offered the same for the police's grenades: "great idea, high level cops
-- can blow up your hiding spots haha". A blast of the police's own (opts.police, all of them
-- Career/CopTiers.blast: a tier 3 grenadier's grenade, tier 4's plasma grenade, tier 5's grenade
-- thrown back, rocket and plasma bomb) tears at the building it goes off in too, the same share
-- for its width as a player's, out of a budget of the police's own (WRECK.police parts a second
-- and at once: they throw many, and theirs never eats into the players'). Not their helicopter
-- coming down (Career/Helicopter passes demolish = false: a thing going up, as a car is).
-- false: the police's blasts leave buildings standing, as they did. (Needs GRENADES_DEMOLISH.)
local POLICE_DEMOLISH = true
local WRECK = { radius = 10, parts = 70, reach = 20, most = 110, rate = 240, burst = 180, least = 8, police = 120 }
local KILL_RADIUS = RADIUS / 2 -- people dead
local PLAYER_RADIUS = 12
local BLAST_GRACE = 1.5 -- s after a blast caught you (or a car threw you) that the next can't: one
-- crash's chain of cars going up is one hit (player attr BlastAt, server time)
local PLAYER_SHARE = 0.7 -- of a player's max health, at the middle: a blast flings you and takes most
-- of it, but never kills anyone who wasn't already hurt (the rest only falls off with distance)
local CREATURE_DAMAGE = 8
local WINDOW_RADIUS = 16
local SAFE_RADIUS = 6
local NOISE = 320
local COOLDOWN = 0.8
local START_SLACK = 4 -- how far from your head the client's start may be (more as you go faster)
local CARRY = 1 -- × your own velocity it leaves your hand with (client Career/Throw's arc: the same)
local OLIVE = Color3.fromRGB(78, 84, 52)

local Game: any = nil
local root: Instance? = nil
local gs = Net.gameState()
local live: { [BasePart]: boolean } = {}
type Cloud = { pos: Vector3, t0: number, radius: number, time: number, part: BasePart, can: BasePart?, own: boolean? }
local clouds: { Cloud } = {}
-- (Grenades.spareOfficers: where a blast in the next half second leaves officers be.)
local sparedAt: { { pos: Vector3, r: number, t: number } } = {}
local lastThrow: { [Player]: number } = {}
local lastSaid: { [Player]: number } = {}
-- (info: { weapon: boolean, struck: Model? }, Grenades.explode's last lines.)
local explodeFns: { (Vector3, Player?, { [string]: any }?) -> () } = {}
local inited = false
local STRUCK_REACH = 1.5 -- studs from a car's body: a thrown grenade that knocks this near one struck it

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function sfx(name: string, at: Vector3 | Instance, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function headOf(player: Player): BasePart?
	local c = player.Character
	return c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")) :: BasePart?
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Out from the blast along the ground (right over or under it: any way at all).
local function awayFlat(v: Vector3): Vector3
	local f = flat(v)
	if f.Magnitude > 0.1 then
		return f.Unit
	end
	local a = math.random() * math.pi * 2
	return Vector3.new(math.cos(a), 0, math.sin(a))
end

-- Anything solid between the blast and `pos` (a wall; not the people, the loot or a pane).
local function occluded(from: Vector3, pos: Vector3, ignore: { Instance }): boolean
	local d = pos - from
	if d.Magnitude < 0.5 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(from, d * 0.92, params)
	if not hit then
		return false
	end
	-- (a person or a creature in the way is no wall)
	local model = hit.Instance:FindFirstAncestorWhichIsA("Model")
	return not (model and model:FindFirstChildOfClass("Humanoid"))
end

local function ignoreList(extra: { Instance }?): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local m = workspace:FindFirstChild("Minions")
	if m then
		table.insert(list, m)
	end
	for _, x in extra or {} do
		table.insert(list, x)
	end
	return list
end

-- The building a blast goes off in or against (GRENADES_DEMOLISH): torn at, Career/Demolish's way,
-- `k` times a hand grenade's share of it. Returns the parts that came loose. `police`: out of the
-- police's own budget (POLICE_DEMOLISH), not the players'.
local budgets = {
	players = { left = WRECK.burst, at = os.clock(), rate = WRECK.rate, burst = WRECK.burst },
	police = { left = WRECK.police, at = os.clock(), rate = WRECK.police, burst = WRECK.police },
}
local function wreck(pos: Vector3, by: Player?, k: number, police: boolean?): number
	local b = if police then budgets.police else budgets.players
	local t = os.clock()
	b.left = math.min(b.burst, b.left + (t - b.at) * b.rate)
	b.at = t
	local cap = math.min(WRECK.parts * k, WRECK.most, math.floor(b.left))
	local Demolish = sibling("Demolish")
	if cap < WRECK.least or not Demolish or typeof(Demolish.blast) ~= "function" then
		return 0
	end
	local ok, n = pcall(Demolish.blast, pos, by, { radius = math.min(WRECK.radius * k, WRECK.reach), cap = cap })
	if not ok then
		warn("[Grenades] the demolition failed:", n)
		return 0
	end
	n = if typeof(n) == "number" then n else 0
	b.left -= n
	return n
end

-- The blast -----------------------------------------------------------------------------------------

-- opts.scale: a bigger blast (a car going up: every radius × scale, creatures hit × scale too).
-- opts.spare: players it leaves alone (a wreck's riders: the car's own blast already threw them).
-- opts.police (2026-12-14, Career/CopTiers.blast; the owner: "they dont deal any damage to each
-- other, their weapons dont hurt each other"): one of the police's own. It's a blast to players,
-- creatures, glass and (POLICE_DEMOLISH) the building, and to nobody and nothing else: no officer or any other person is killed
-- or knocked down by it, the police aren't called to it, no safe is blown, and nothing that hears
-- a blast to be hurt by it (a car, a pump: onExplode) is told, so no car goes up beside them.
-- opts.demolish (GRENADES_DEMOLISH above): it tears at the building there too. false: not even
-- as one of the police's (POLICE_DEMOLISH).
-- opts.car (2026-12-17, Shared.Vehicles' BLAST_NEVER_KILLS; the owner: "the explosion wont kill
-- them"): the blast is a car going up (Career/Wrecks: a car, an old car, a burnt police car;
-- Career/BrawlGarage's). With Wreck.NoKill on it throws a player and takes their health as it
-- did, all but the last of it: nobody dies of it. In a town brawl only with Wreck.NoKillBrawl.
-- opts.weapon, opts.struck: what the listeners are told (the last lines here).
function Grenades.explode(pos: Vector3, by: Player?, opts: { [string]: any }?)
	local police = opts ~= nil and opts.police == true
	local WR = Vehicles.Wreck
	local carBlast = opts ~= nil and opts.car == true
	local noKill = carBlast and WR.NoKill == true
	if carBlast and WR.NoKillBrawl and opts then
		opts = table.clone(opts)
		opts.nokill = true -- (Career/Brawl.blast: down to a fighter's last health and no further)
	end
	-- (opts.share: of a player's max health at the middle, when not PLAYER_SHARE: the police's own.)
	local shareMax = if opts and typeof(opts.share) == "number" then opts.share else PLAYER_SHARE
	-- (opts.edge: of a player's max health still taken at its rim, where every other blast takes
	-- nothing: Career/Launchers' plasma bomb. None given: the sum below is as it always was.)
	local shareEdge = if opts and typeof(opts.edge) == "number" then opts.edge else 0
	local k = if opts and typeof(opts.scale) == "number" then math.max(0.2, opts.scale) else 1
	local radius, killR, playerR = RADIUS * k, KILL_RADIUS * k, PLAYER_RADIUS * k
	local windowR, safeR, creatureDmg = WINDOW_RADIUS * k, SAFE_RADIUS * k, CREATURE_DAMAGE * k
	Net.Event:FireAllClients("CareerBlast", pos, radius)
	if Game and Game.Noise then
		Game.Noise.emit(pos, NOISE, "Explosion", by)
	end
	local Cops = (Game and Game.Cops) or sibling("Cops")
	if Cops and typeof(Cops.alert) == "function" and not police then
		task.spawn(pcall, Cops.alert, pos, by)
	end
	-- (Grenades.spareOfficers: a police car going up is no blast to the officers outside it.)
	local officersSpared = false
	for i = #sparedAt, 1, -1 do
		local s = sparedAt[i]
		if os.clock() - s.t > 0.5 then
			table.remove(sparedAt, i)
		elseif (pos - s.pos).Magnitude <= s.r then
			officersSpared = true
		end
	end
	local ignore = ignoreList()
	-- Creatures (and whatever else takes a minion's blows).
	local hurt: { [Model]: boolean } = {}
	local folder = workspace:FindFirstChild("Minions")
	if folder and Game and Game.Minions then
		for _, m in folder:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Minion") and m:GetAttribute("MinionState") ~= "Dead" then
				local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
				if r and r:IsA("BasePart") then
					local d = (r.Position - pos).Magnitude
					if d <= radius then
						local amount = creatureDmg * (1 - d / radius)
						if occluded(pos, r.Position, ignore) then
							amount *= 0.4
						end
						hurt[m] = true
						pcall(
							Game.Minions.damage,
							m,
							pos,
							math.max(1, math.floor(amount + 0.5)),
							by,
							{ source = "Grenade" }
						)
					end
				end
			end
		end
	end
	-- The teacher (Career: killable; elsewhere Monster.damage does nothing).
	local M = Game and Game.Monster
	if M and typeof(M.models) == "function" and typeof(M.damage) == "function" then
		for _, m in M.models() do
			local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
			if not hurt[m] and r and r:IsA("BasePart") then
				local d = (r.Position - pos).Magnitude
				if d <= radius then
					local amount = creatureDmg * (1 - d / radius)
					if occluded(pos, r.Position, ignore) then
						amount *= 0.4
					end
					pcall(M.damage, m, math.max(1, math.floor(amount + 0.5)), by, "Grenade", pos)
				end
			end
		end
	end
	-- People: dead close, flat further out.
	local B = Game and Game.Bystanders
	if B and not police then
		for model, r in B.shootable() do
			local d = (r.Position - pos).Magnitude
			if d <= radius and not (officersSpared and model:GetAttribute("Officer")) then
				local eff = if occluded(pos, r.Position, ignore) then d * 1.6 else d
				local away = awayFlat(r.Position - pos)
				local push = away * (44 * (1 - d / (radius + 2))) + Vector3.new(0, 30, 0)
				if eff <= killR then
					-- (through the night's own onShot first: police count their wounds there)
					for _ = 1, 12 do
						if B.isDead(model) or not B.shot(model, pos, by, push) then
							break
						end
					end
					if not B.isDead(model) then
						B.kill(model, pos, by, push)
					end
				elseif eff <= radius and not B.isDown(model) then
					B.bonk(model, pos, by, push)
				end
			end
		end
	end
	-- Players. (A town brawl, Career/Brawl: the blast is the brawl's to count, by its own table.)
	local Items = Game and Game.Items
	local Br = Game and Game.Brawl
	local fight = Br ~= nil and Br.blast(by, pos, playerR, opts)
	for _, p in if fight then {} else Players:GetPlayers() do
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local last = p:GetAttribute("BlastAt")
		-- (...or server/Harm's: with friendly fire off a blast that's a player's is nothing to any
		-- other player. The one whose it is, `by`, takes it as ever.)
		local spared = (opts and typeof(opts.spare) == "table" and table.find(opts.spare, p) ~= nil)
			or (typeof(last) == "number" and workspace:GetServerTimeNow() - last < BLAST_GRACE)
			or Harm.spares(by, p)
		if
			h
			and r
			and h.Health > 0
			and not spared
			and p:GetAttribute("Status") == "Alive"
			and not p:GetAttribute("Hidden")
		then
			local d = (r.Position - pos).Magnitude
			-- (Mid dodge roll, server/Dodge: the blast does nothing to them.)
			if d <= playerR and not Dodge.refuse(p, "Blast") then
				local amount = shareMax * h.MaxHealth * (1 - d / playerR)
				if shareEdge > 0 then
					amount += shareEdge * h.MaxHealth * (d / playerR)
				end
				if occluded(pos, r.Position, ignore) then
					amount *= 0.4
				end
				if h.SeatPart then
					amount *= 0.35
				end
				-- (Shared.CareerPerks: Health's extra isn't counted in the share, and Armor's comes off.)
				amount = math.floor(Perks.takenOfMax(p, amount) + 0.5)
				-- (A car going up, Wreck.NoKill: thrown as far as ever, by what it would have taken,
				-- and all but the last of their health at the most.)
				local full = amount
				if noKill then
					amount = math.min(amount, math.floor(h.Health) - 1)
				end
				if full >= 1 then
					if amount >= h.Health then
						p:SetAttribute("DeathCause", "Caught in a blast")
					end
					-- (Thrown by the share of you it took, as if out of 100: Conditioning's extra
					-- health doesn't throw you further, or longer.)
					local share = math.min(full / h.MaxHealth, shareMax) * 100
					if amount >= 1 then
						h:TakeDamage(amount)
					end
					p:SetAttribute("BlastAt", workspace:GetServerTimeNow())
					if h.Health > 0 and not h.SeatPart and Items and share >= 8 then
						local away = awayFlat(r.Position - pos)
						local fling = math.min(math.sqrt(k), 1.5) -- (a car going up throws you further)
						Items.ragdoll(
							p,
							(away * (40 + share * 0.6) + Vector3.new(0, 34, 0)) * fling,
							1.4 + share / 40,
							"the blast",
							"Car"
						)
					end
				end
			end
		end
	end
	-- Glass, outward (the first few with their own crash; the rest go with it).
	local n = 0
	for _, pane in Handling.panesNear(pos, windowR) do
		local out = pane.Position - pos
		out = if out.Magnitude > 0.1 then out.Unit else Vector3.yAxis
		n += 1
		Handling.breakWindow(pane, by, out * 40, { quiet = n > 3 })
	end
	-- The building (GRENADES_DEMOLISH; the police's own too: POLICE_DEMOLISH).
	if
		GRENADES_DEMOLISH
		and opts
		and (opts.demolish == true or (POLICE_DEMOLISH and police and opts.demolish ~= false))
	then
		local torn = wreck(pos, by, k, police)
		if opts.report then
			opts.report.Loosened = torn -- (the debug's)
		end
	end
	if police then
		return
	end
	-- Safes close by (only the rich homes' and the mansion's give).
	local Tools = sibling("Tools")
	if Tools and typeof(Tools.safesNear) == "function" then
		for _, safe in Tools.safesNear(pos, safeR) do
			pcall(Tools.blowSafe, safe, by, pos)
		end
	end
	-- What hears a blast to be hurt by it (a car, a pump) is told whose kind it was. A weapon:
	-- something a player threw or fired going off, which names its row in a town brawl
	-- (opts.brawl: the arsenal's, the fireball, the strike) or tears at the building it's in
	-- (opts.demolish: the hand grenade); a car, a pump or a helicopter going up names neither.
	-- opts.weapon says so outright, either way. `struck`: the car a thrown one knocked against.
	local weapon = by ~= nil and opts ~= nil and (opts.demolish == true or opts.brawl ~= nil)
	if opts and typeof(opts.weapon) == "boolean" then
		weapon = opts.weapon
	end
	local info = { weapon = weapon and not carBlast, struck = if opts then opts.struck else nil }
	for _, fn in explodeFns do
		task.spawn(fn, pos, by, info)
	end
end

-- Smoke ------------------------------------------------------------------------------------------

-- How big a cloud is now: swelling at first, thinning (smaller) at the end; 0 when it's gone.
local function cloudRadius(c: Cloud, now: number): number
	local age = now - c.t0
	if age < 0 or age >= c.time then
		return 0
	end
	local grow = math.clamp(age / SMOKE_GROW, 0.2, 1)
	local fade = math.clamp((c.time - age) / SMOKE_FADE, 0, 1)
	return c.radius * grow * math.sqrt(fade)
end

local function endCloud(c: Cloud)
	local i = table.find(clouds, c)
	if i then
		table.remove(clouds, i)
	end
	if c.part.Parent then
		c.part:Destroy()
	end
	if c.can then
		live[c.can] = nil
		if c.can.Parent then
			c.can:Destroy()
		end
	end
end

-- The can goes off at `at`: a hiss, and the cloud.
local function smokeAt(at: Vector3, by: Player?, can: BasePart?)
	local now = os.clock()
	local center = at + Vector3.new(0, 2, 0)
	local part = Instance.new("Part")
	part.Name = "SmokeCloud"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = CFrame.new(center)
	part:SetAttribute("Radius", SMOKE_RADIUS)
	part:SetAttribute("Time", SMOKE_TIME)
	part:SetAttribute("Start", workspace:GetServerTimeNow())
	part.Parent = root or workspace
	CollectionService:AddTag(part, SMOKE_TAG)
	local c: Cloud = {
		pos = center,
		t0 = now,
		radius = SMOKE_RADIUS,
		time = SMOKE_TIME,
		part = part,
		can = can,
		own = by == nil, -- (thrown by nobody: an officer's can. Career/CopTiers' smoke)
	}
	table.insert(clouds, c)
	local key = "smoke" .. tostring(math.floor(now * 1000))
	Net.Event:FireAllClients("SfxStart", key, "CareerSmokeHiss", can or at, {
		Volume = 0.75,
		PlaybackSpeed = 0.72,
		Looped = true,
		MaxTime = 9,
		RollOffMaxDistance = 90,
	})
	if Game and Game.Noise then
		Game.Noise.emit(at, 30, "Smoke", by) -- (a hiss: heard close by)
	end
	task.delay(SMOKE_TIME, function()
		if table.find(clouds, c) then
			endCloud(c)
		end
	end)
end

-- Inside a cloud now (any of them).
Grenades.PlayerRadius = PLAYER_RADIUS -- (how far a blast reaches a player, at scale 1: for Career/CopTiers)

function Grenades.inSmoke(pos: Vector3): boolean
	if #clouds == 0 or typeof(pos) ~= "Vector3" then
		return false
	end
	local now = os.clock()
	for _, c in clouds do
		local r = cloudRadius(c, now)
		if r > 0 and (pos - c.pos).Magnitude <= r then
			return true
		end
	end
	return false
end

-- A blast at `pos`, or within `r` of it, in the next half second leaves every officer be: none
-- killed, none knocked flat (2026-12-14, Career/CopTiers' POLICE_NO_SELF_HARM: a police car going
-- up among them). Everyone and everything else takes it as ever.
function Grenades.spareOfficers(pos: Vector3, r: number)
	table.insert(sparedAt, { pos = pos, r = r, t = os.clock() })
end

-- The line from `a` to `b` goes through a cloud (or either end's in one): nobody sees along it.
-- `pass` (2026-12-14, Career/CopTiers' POLICE_NO_SELF_HARM): a cloud that's nobody's, an officer's
-- own can, isn't counted: the police's aim isn't spoiled by the police's smoke.
function Grenades.smokeBetween(a: Vector3, b: Vector3, pass: boolean?): boolean
	if #clouds == 0 or typeof(a) ~= "Vector3" or typeof(b) ~= "Vector3" then
		return false
	end
	local now = os.clock()
	local d = b - a
	local len = d.Magnitude
	for _, c in clouds do
		local r = cloudRadius(c, now)
		if r > 0 and not (pass and c.own) then
			-- (the nearest point of the segment to the cloud's middle)
			local t = if len > 0.01 then math.clamp((c.pos - a):Dot(d) / (len * len), 0, 1) else 0
			if ((a + d * t) - c.pos).Magnitude <= r then
				return true
			end
		end
	end
	return false
end

-- The throw ------------------------------------------------------------------------------------------

-- The frag grenade's look (2026-12-16, the owner: "also update the grenade model, it sucks, it's
-- too simple looking"). It was a ball with a stub and a strip. Now: the round body with its seam,
-- a yellow marking band and a dark one, a plug underneath; the fuse on top (collar, body, striker
-- cap); and, while it's in the hand, the safety lever bent over the top and down the side, the pin
-- through the fuse and its pull ring. Thrown, the pin's pulled and the lever's gone, as it would
-- be. One list of pieces for both, about the body's middle, +Y the fuse's way; `add` is the
-- hand's piece or the ball's bit. `false`: the ball, the stub and the strip, as it was.
local GRENADE_DETAIL = true
local FRAG_R = 0.325 -- the body's radius (the thrown ball's own size: 0.65 across)
local FRAG = {
	seam = Color3.fromRGB(56, 62, 38),
	mark = Color3.fromRGB(214, 176, 44),
	plug = Color3.fromRGB(42, 46, 38),
	collar = Color3.fromRGB(66, 68, 62),
	fuse = Color3.fromRGB(122, 122, 114),
	cap = Color3.fromRGB(92, 96, 86),
	lever = Color3.fromRGB(126, 130, 110),
	steel = Color3.fromRGB(196, 196, 190),
}
type Add = (
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
) -> any
local function fragLook(add: Add, held: boolean)
	local cyl = Enum.PartType.Cylinder
	local metal = Enum.Material.Metal
	local upright = CFrame.Angles(0, 0, math.rad(90)) -- (a cylinder's length along +Y)
	-- A ring round the body at height `y`, just proud of it.
	local function ring(name: string, y: number, thick: number, color: Color3)
		local low = math.abs(y) - thick / 2
		local r = math.sqrt(math.max(FRAG_R * FRAG_R - low * low, 0.01)) + 0.006
		add(name, Vector3.new(thick, r * 2, r * 2), CFrame.new(0, y, 0) * upright, color, metal, cyl)
	end
	ring("Seam", 0, 0.035, FRAG.seam)
	ring("Mark", 0.17, 0.03, FRAG.mark)
	ring("Band", -0.17, 0.03, FRAG.seam)
	add("Plug", Vector3.new(0.04, 0.2, 0.2), CFrame.new(0, -FRAG_R + 0.012, 0) * upright, FRAG.plug, metal, cyl)
	add("Collar", Vector3.new(0.08, 0.3, 0.3), CFrame.new(0, 0.33, 0) * upright, FRAG.collar, metal, cyl)
	add("Fuse", Vector3.new(0.16, 0.2, 0.2), CFrame.new(0, 0.45, 0) * upright, FRAG.fuse, metal, cyl)
	add("Striker", Vector3.new(0.26, 0.06, 0.18), CFrame.new(0, 0.56, 0), FRAG.cap, metal)
	if not held then
		return
	end
	-- The safety lever: over the top, bent down, then down the body's side.
	add("Lever", Vector3.new(0.2, 0.03, 0.13), CFrame.new(0.2, 0.585, 0), FRAG.lever, metal)
	add(
		"LeverBend",
		Vector3.new(0.19, 0.03, 0.13),
		CFrame.new(0.335, 0.5025, 0) * CFrame.Angles(0, 0, math.rad(-67)),
		FRAG.lever,
		metal
	)
	add(
		"LeverArm",
		Vector3.new(0.55, 0.03, 0.13),
		CFrame.new(0.3575, 0.15, 0) * CFrame.Angles(0, 0, math.rad(-92.65)),
		FRAG.lever,
		metal
	)
	-- The pin through the fuse, and its pull ring hanging off the end (six short rods).
	add(
		"Pin",
		Vector3.new(0.4, 0.035, 0.035),
		CFrame.new(0, 0.47, -0.06) * CFrame.Angles(0, math.rad(90), 0),
		FRAG.steel,
		metal,
		cyl
	)
	local rr = 0.11
	local centre = Vector3.new(0, 0.47 - rr, -0.26)
	for k = 0, 5 do
		local mid = math.rad(60 * k + 30)
		local at = centre + Vector3.new(math.cos(mid), math.sin(mid), 0) * (rr * math.cos(math.rad(30)))
		add(
			"Ring",
			Vector3.new(rr + 0.02, 0.028, 0.028),
			CFrame.new(at) * CFrame.Angles(0, 0, mid + math.rad(90)),
			FRAG.steel,
			metal,
			cyl
		)
	end
end

-- (`plain`: the old ball, stub and strip, which the plasma's glow is laid over.)
-- (`at`, for this and the can and the bottle below: where it starts. The ball is stood there
-- BEFORE its pieces are welded on. A WeldConstraint made off the map holds whatever gap its two
-- parts have when they reach the map, so pieces built at the origin and a ball moved afterwards
-- were welded thousands of studs apart: until 2026-12-16 every one of the three flew as its bare
-- body, the fuse, the cap, the rag left behind.)
local function grenadeModel(at: CFrame, plain: boolean?): BasePart
	local ball = Instance.new("Part")
	ball.CFrame = at
	ball.Name = "Grenade"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(0.65, 0.65, 0.65)
	ball.Color = OLIVE
	ball.Material = Enum.Material.Metal
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = true
	-- (dense and springy: it bounces off a wall and rolls, it doesn't skate)
	ball.CustomPhysicalProperties = PhysicalProperties.new(3, 0.5, 0.38, 1, 40)
	local function bit(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	)
		local q = Instance.new("Part")
		q.Name = name
		q.Size = size
		q.CFrame = ball.CFrame * offset
		q.Color = color
		q.Material = material
		q.CanCollide = false
		q.CanQuery = false
		q.CanTouch = false
		q.Massless = true
		q.CastShadow = false
		if shape then
			q.Shape = shape
		end
		local w = Instance.new("WeldConstraint")
		w.Part0 = ball
		w.Part1 = q
		w.Parent = q
		q.Parent = ball
	end
	if GRENADE_DETAIL and not plain then
		fragLook(bit, false)
		return ball
	end
	bit(
		"Fuse",
		Vector3.new(0.2, 0.22, 0.22),
		CFrame.new(0, 0.36, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(110, 110, 104),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	bit(
		"Lever",
		Vector3.new(0.08, 0.5, 0.12),
		CFrame.new(0.2, 0.18, 0) * CFrame.Angles(0, 0, math.rad(-12)),
		Color3.fromRGB(96, 98, 90),
		Enum.Material.Metal
	)
	return ball
end

-- A smoke bomb: a grey can with a cap and a pull ring, rolling where it lands.
local function canModel(at: CFrame): BasePart
	local can = Instance.new("Part")
	can.CFrame = at
	can.Name = "SmokeBomb"
	can.Shape = Enum.PartType.Cylinder
	can.Size = Vector3.new(0.9, 0.5, 0.5)
	can.Color = GREY
	can.Material = Enum.Material.Metal
	can.CanQuery = false
	can.CanTouch = false
	can.CastShadow = true
	can.CustomPhysicalProperties = PhysicalProperties.new(2.4, 0.6, 0.25, 1, 30)
	for i, x in { -0.47, 0.47 } do
		local q = Instance.new("Part")
		q.Name = if i == 1 then "Base" else "Cap"
		q.Shape = Enum.PartType.Cylinder
		q.Size = Vector3.new(0.06, 0.52, 0.52)
		q.CFrame = can.CFrame * CFrame.new(x, 0, 0)
		q.Color = if i == 1 then Color3.fromRGB(70, 72, 74) else Color3.fromRGB(150, 150, 146)
		q.Material = Enum.Material.Metal
		q.CanCollide = false
		q.CanQuery = false
		q.CanTouch = false
		q.Massless = true
		q.CastShadow = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = can
		w.Part1 = q
		w.Parent = q
		q.Parent = can
	end
	return can
end

-- A molotov: a green glass bottle, its neck stuffed with a rag that burns while it flies.
local function bottleModel(at: CFrame): BasePart
	local body = Instance.new("Part")
	body.CFrame = at
	body.Name = "Molotov"
	body.Shape = Enum.PartType.Cylinder
	body.Size = Vector3.new(0.75, 0.38, 0.38)
	body.Color = BOTTLE_GLASS
	body.Material = Enum.Material.Glass
	body.Transparency = 0.25
	body.CanQuery = false
	body.CanTouch = false
	body.CastShadow = true
	body.CustomPhysicalProperties = PhysicalProperties.new(1.4, 0.4, 0.1, 1, 1)
	local function bit(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): Part
		local q = Instance.new("Part")
		q.Name = name
		q.Size = size
		q.CFrame = body.CFrame * offset
		q.Color = color
		q.Material = material
		q.CanCollide = false
		q.CanQuery = false
		q.CanTouch = false
		q.Massless = true
		q.CastShadow = false
		if shape then
			q.Shape = shape
		end
		local w = Instance.new("WeldConstraint")
		w.Part0 = body
		w.Part1 = q
		w.Parent = q
		q.Parent = body
		return q
	end
	local neck = bit(
		"Neck",
		Vector3.new(0.32, 0.17, 0.17),
		CFrame.new(0.52, 0, 0),
		BOTTLE_GLASS,
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	neck.Transparency = 0.25
	local rag = bit(
		"Rag",
		Vector3.new(0.3, 0.13, 0.13),
		CFrame.new(0.78, 0, 0) * CFrame.Angles(0, 0, math.rad(20)),
		BOTTLE_RAG,
		Enum.Material.Fabric
	)
	local e = Instance.new("ParticleEmitter")
	e.Name = "RagFlame"
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 210, 130), Color3.fromRGB(200, 60, 20))
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new(0.45, 0.1)
	e.Transparency = NumberSequence.new(0.15, 1)
	e.Lifetime = NumberRange.new(0.18, 0.32)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 6, 0)
	e.Rate = 40
	e.Parent = rag
	local l = Instance.new("PointLight")
	l.Name = "RagLight"
	l.Color = Color3.fromRGB(255, 150, 70)
	l.Range = 10
	l.Brightness = 1.3
	l.Shadows = false
	l:SetAttribute("Base", 1.3)
	CollectionService:AddTag(l, "FlameLight")
	l.Parent = rag
	return body
end

-- The bottle breaks at `at` (it was going `vel`; `pane`: the window it went through): Arms lights
-- the fire, in the heist only.
local function breakBottle(player: Player, ball: BasePart, at: Vector3, vel: Vector3, pane: BasePart?)
	live[ball] = nil
	ball:Destroy()
	if not heist() then
		return
	end
	local Arms = sibling("Arms")
	if Arms and typeof(Arms.molotov) == "function" then
		local ok, err = pcall(Arms.molotov, at, player, vel, pane)
		if not ok then
			warn("[Career] a molotov's burst failed:", err)
		end
	end
end

-- (toss: Grenades.toss's, the police's own: nobody's (`player` nil), leaving at toss.vel, going off
-- after toss.fuse, and toss.blast(at) in place of Grenades.explode when it does.)
-- 2026-12-14, the police's plasma grenade (Career/CopTiers' PLASMA; toss.look "plasma"): the same
-- ball, lit. A green core that glows through the dark, a light on the ground under it and a tail
-- of sparks: told from a plain one at a glance, in the air and where it lies.
local PLASMA_GREEN = Color3.fromRGB(110, 255, 150)
local function plasmaLook(ball: BasePart)
	ball.Material = Enum.Material.Neon
	ball.Color = PLASMA_GREEN
	ball:SetAttribute("Look", "Plasma")
	local light = Instance.new("PointLight")
	light.Color = PLASMA_GREEN
	light.Brightness = 3
	light.Range = 14
	light.Shadows = false
	light.Parent = ball
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(PLASMA_GREEN)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.25, 0.5)
	e.Speed = NumberRange.new(0, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 40
	e.Parent = ball
end

local function throwFrom(
	player: Player?,
	start: Vector3,
	look: Vector3,
	kind: string?,
	carry: Vector3,
	toss: { [string]: any }?
): BasePart
	local smoke = kind == "SmokeBomb"
	local molotov = kind == "Molotov"
	local plasma = toss ~= nil and toss.look == "plasma" and not smoke and not molotov
	local from = CFrame.new(start) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	local ball = if smoke then canModel(from) elseif molotov then bottleModel(from) else grenadeModel(from, plasma)
	ball:SetAttribute("Thrower", if player then player.UserId else 0)
	ball:SetAttribute("Kind", kind or "Grenade")
	ball:AddTag("CareerThrown") -- (client/Trails' GUN_TRAILS: how a client finds it, for the arc it leaves)
	if plasma then
		plasmaLook(ball)
	end
	ball.Parent = root or workspace
	pcall(function()
		ball:SetNetworkOwner(nil)
	end)
	ball.AssemblyLinearVelocity = if toss and typeof(toss.vel) == "Vector3"
		then toss.vel
		else look * (G.Speed or 85) + Vector3.new(0, G.Loft or 12, 0) + carry
	ball.AssemblyAngularVelocity = Vector3.new(math.random() * 10 - 5, math.random() * 10 - 5, math.random() * 10 - 5)
	live[ball] = true
	if molotov then
		sfx("Click", start, { Volume = 0.35, PlaybackSpeed = 1.5, RollOffMaxDistance = 30 }) -- (the lighter)
	else
		sfx("CareerPin", start, { Volume = 0.45, PlaybackSpeed = 1.25, RollOffMaxDistance = 40 })
	end
	-- Bounces: a clank each, on the hard ones.
	local lastClank = 0
	local lastVel = ball.AssemblyLinearVelocity
	local prev = start
	-- (The car a player's grenade knocked against, Shared.Vehicles' ONLY_ATTACKS: it rolls on a
	-- few studs before it goes off, and its blast is still aimed at that car. Career/Wrecks.)
	local struck: Model? = nil
	local t0 = os.clock()
	local lastT = t0 -- (a bottle's last frame: its knock, below)
	local fuse = if toss and typeof(toss.fuse) == "number" then toss.fuse else G.Fuse or 2.5
	local blast = if toss and typeof(toss.blast) == "function" then toss.blast else nil
	if not smoke and not molotov then
		ball:SetAttribute("Blows", t0 + fuse) -- (the os.clock() it goes off: Grenades.thrown's readers)
	end
	local conn: RBXScriptConnection
	-- (Clones.bound: thrown by a clone ring's clone, what it does when it goes off is the clone's.)
	conn = RunService.Heartbeat:Connect(Clones.bound(function()
		if not ball.Parent then
			conn:Disconnect()
			live[ball] = nil
			return
		end
		local now = ball.Position
		local vel = ball.AssemblyLinearVelocity
		if molotov then
			-- (It breaks on the first thing it strikes: glass in its way at any speed, the pane going
			-- with it; or anything else, a knock, or come to rest; or too long in the air.)
			local t = os.clock()
			local age = t - t0
			local pane = if vel.Magnitude > 2 then Handling.sweepPanes(prev, now, vel, player) else nil
			-- (Career/Gang, 2026-12-18: less what gravity alone did since the last frame. On a server
			-- at 30 frames a second that is 6.5 studs/s, and one slow frame broke a bottle in the air.)
			local fell = Vector3.new(0, -workspace.Gravity * math.min(t - lastT, 0.25), 0)
			lastT = t
			local knock = (vel - lastVel - fell).Magnitude > MOLOTOV_KNOCK
			if pane or (age >= MOLOTOV_ARM and (knock or vel.Magnitude < 2 or age >= SMOKE_FLIGHT)) then
				conn:Disconnect()
				if not pane and knock and lastVel.Magnitude > 2 then
					-- (glanced off a pane the sweep didn't see coming: that one goes too)
					pane = Handling.sweepPanes(prev, now + lastVel.Unit * 1.5, lastVel, player)
				end
				if blast then
					-- (The police's own bottle, Grenades.toss: its thrower's fire, not Arms'.)
					live[ball] = nil
					ball:Destroy()
					local ok, err = pcall(blast, now)
					if not ok then
						warn("[Grenades] a tossed bottle's burst failed: " .. tostring(err))
					end
					return
				end
				breakBottle(player, ball, now, if lastVel.Magnitude > 1 then lastVel else vel, pane)
				return
			end
			lastVel = vel
			prev = now
			return
		end
		if toss and (now - prev).Magnitude > 0.05 then
			-- (2026-12-14: a tossed ball comes down steep, and a small ball that fast is through the
			-- terrain's skin between two physics steps and falls for ever. Its middle through
			-- something solid since the last frame, it's put back on it, with what a bounce would
			-- have left.)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = ignoreList({ ball })
			params.RespectCanCollide = true
			local hit = workspace:Raycast(prev, now - prev, params)
			if hit then
				local n = hit.Normal
				vel = (vel - 2 * vel:Dot(n) * n) * 0.3
				now = hit.Position + n * 0.4
				ball.CFrame = CFrame.new(now)
				ball.AssemblyLinearVelocity = vel
			end
		end
		if vel.Magnitude > 20 then
			Handling.sweepPanes(prev, now, vel, player)
		end
		local change = (vel - lastVel).Magnitude
		local t = os.clock()
		if change > 14 and player and not struck and not smoke then
			local Wrecks = sibling("Wrecks")
			if Wrecks and typeof(Wrecks.carBy) == "function" then
				local ok, car = pcall(Wrecks.carBy, now, STRUCK_REACH)
				struck = if ok and typeof(car) == "Instance" and car:IsA("Model") then car else nil
			end
		end
		if change > 14 and t - lastClank > 0.15 then
			lastClank = t
			sfx("CareerClank", now, {
				Volume = math.clamp(change / 70, 0.12, 0.6),
				PlaybackSpeed = 1.5 + math.random() * 0.3,
				RollOffMaxDistance = 70,
			})
			if Game and Game.Noise then
				Game.Noise.emit(now, 20, "Clank", player)
			end
		end
		lastVel = vel
		prev = now
		if smoke then
			-- (goes off on its first landing: a hard bounce, or it's come to rest)
			local age = t - t0
			if age >= SMOKE_ARM and (change > 14 or vel.Magnitude < 2 or age >= SMOKE_FLIGHT) then
				conn:Disconnect()
				if heist() then
					smokeAt(ball.Position, player, ball)
				else
					live[ball] = nil
					ball:Destroy()
				end
			end
			return
		end
		if t - t0 >= fuse then
			conn:Disconnect()
			local at = ball.Position
			live[ball] = nil
			ball:Destroy()
			if blast then
				local ok, err = pcall(blast, at)
				if not ok then
					warn("[Grenades] a tossed grenade's blast failed: " .. tostring(err))
				end
			elseif heist() then
				Grenades.explode(at, player, { demolish = true, struck = struck })
			end
		end
	end))
	return ball
end

-- 2026-12-14 (Career/CopTiers: the police's own grenades and smoke): one thrown by nobody from
-- `from`, leaving at `vel`. opts.kind: "SmokeBomb" for the can (it goes off where it first lands,
-- as a player's does); else a grenade, going off opts.fuse seconds on (default Fuse), when
-- opts.blast(at) is called in place of Grenades.explode (the thrower's own blast). opts.by: a
-- player it's thrown for, theirs in every way (career throwback). The ball.
function Grenades.toss(from: Vector3, vel: Vector3, opts: { [string]: any }?): BasePart
	local o = opts or {}
	-- (2026-12-15, Career/Squads: "Molotov" too, the bottle. It breaks on what it first strikes, and
	-- opts.blast(at) is called there in place of Arms' fire.)
	local kind = if o.kind == "SmokeBomb" or o.kind == "Molotov" then o.kind else nil
	local by = if typeof(o.by) == "Instance" and o.by:IsA("Player") then o.by else nil
	return throwFrom(
		by,
		from,
		Vector3.zAxis,
		kind,
		Vector3.zero,
		{ vel = vel, fuse = o.fuse, blast = o.blast, look = o.look } -- (look "plasma": the lit ball)
	)
end

-- Every grenade, can and bottle in the air or rolling now (the ball → true). A grenade's attrs:
-- Kind "Grenade", Thrower (a UserId; 0: nobody's), Blows (the os.clock() it goes off).
function Grenades.thrown(): { [BasePart]: boolean }
	return live
end

-- A throw, checked: on your feet in the heist, the grenade (or smoke bomb) out, one left, not in
-- a seat.
local function tryThrow(player: Player, start: any, look: any, kind: string?): boolean
	local k = KINDS[kind or "Grenade"]
	if not k or not inited then
		return false
	end
	if not heist() then
		-- (at the base camp: nothing to throw it at)
		local t = os.clock()
		if gs:GetAttribute("Mode") == "Career" and t - (lastSaid[player] or -99) >= 2.5 then
			lastSaid[player] = t
			Net.Event:FireClient(player, "Notify", "Save it for a job.", Color3.fromRGB(220, 212, 196))
		end
		return false
	end
	local Items = Game and Game.Items
	if not Items or not Items.canAct(player) or Items.equipped(player) ~= k.item then
		return false
	end
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local head = headOf(player)
	if not h or not head or h.SeatPart or player:GetAttribute("Ragdoll") or player:GetAttribute("CareerDowned") then
		return false
	end
	local t = os.clock()
	if (lastThrow[player] or 0) + COOLDOWN > t then
		return false
	end
	if typeof(look) ~= "Vector3" or look.Magnitude < 0.5 or look.Magnitude > 1.5 then
		return false
	end
	look = look.Unit
	if not Storage.hasGear(player, k.gear) or not Storage.spendGear(player, k.gear, 1) then
		Net.Event:FireClient(player, "Notify", k.none, Color3.fromRGB(220, 212, 196))
		return false
	end
	lastThrow[player] = t
	-- (It leaves your hand at your own speed too: flying, it'd drop behind you. And you're further
	-- along on your own screen than the server's copy of you, the faster you go: Oxygen's slack.)
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local vel = if r then r.AssemblyLinearVelocity else Vector3.zero
	local fallback = head.Position + look * (G.Forward or 1.6)
	local from = fallback
	if typeof(start) == "Vector3" and (start - head.Position).Magnitude <= START_SLACK + vel.Magnitude * 0.35 then
		from = start
	end
	player:SetAttribute("Swings", (player:GetAttribute("Swings") or 0) + 1)
	throwFrom(player, from, look, kind, vel * CARRY)
	Clones.again(player, k.item, from, look, function(f: Vector3, l: Vector3)
		throwFrom(player, f, l, kind, vel * CARRY)
	end, { lob = true })
	return true
end

-- API ------------------------------------------------------------------------------------------------

function Grenades.onExplode(fn: (Vector3, Player?, { [string]: any }?) -> ())
	table.insert(explodeFns, fn)
end

-- "Drive" { career = "Grenade", kind = "Grenade" | "SmokeBomb" | "Molotov", start = Vector3, look =
-- Vector3 } (client Career/Throw).
function Grenades.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "Grenade" then
		return nil
	end
	local kind = if value.kind == "SmokeBomb" or value.kind == "Molotov" then value.kind else "Grenade"
	tryThrow(player, value.start, value.look, kind)
	return true
end

function Grenades.clear()
	for _, c in table.clone(clouds) do
		endCloud(c)
	end
	table.clear(clouds)
	for ball in live do
		if ball.Parent then
			ball:Destroy()
		end
	end
	table.clear(live)
	for _, p in CollectionService:GetTagged(SMOKE_TAG) do
		p:Destroy() -- (none should be left: a stray from an error)
	end
end

function Grenades.stop()
	Grenades.clear()
end

function Grenades.start(_out: any?)
	Grenades.clear()
end

function Grenades.init(game_: any, _out: any?, ctx: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	root = if typeof(ctx) == "table" then ctx.root else nil
	if Game and Game.Items then
		-- (a click with no aim: thrown along your look)
		Game.Items.registerUse(ITEM, function(player: Player, look: Vector3)
			local head = headOf(player)
			if head then
				tryThrow(player, head.Position + look * (G.Forward or 1.6), look)
			end
		end)
		Game.Items.registerProp(ITEM, function(character: Model, hand: BasePart, isR6: boolean)
			local grip = if isR6 then CFrame.new(0, -1.0, -0.1) else CFrame.new(0, -0.35, -0.1)
			local _, piece = Game.Items.prop(character, ITEM, hand, grip)
			if GRENADE_DETAIL then
				local d = FRAG_R * 2
				piece("Body", Vector3.new(d, d, d), CFrame.new(), OLIVE, Enum.Material.Metal, Enum.PartType.Ball)
				fragLook(piece, true)
				return
			end
			piece("Body", Vector3.new(0.6, 0.6, 0.6), CFrame.new(), OLIVE, Enum.Material.Metal, Enum.PartType.Ball)
			piece(
				"Fuse",
				Vector3.new(0.2, 0.22, 0.22),
				CFrame.new(0, 0.34, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(110, 110, 104),
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
			piece(
				"Lever",
				Vector3.new(0.08, 0.5, 0.12),
				CFrame.new(0.2, 0.16, 0) * CFrame.Angles(0, 0, math.rad(-12)),
				Color3.fromRGB(96, 98, 90),
				Enum.Material.Metal
			)
			piece(
				"Ring",
				Vector3.new(0.04, 0.22, 0.22),
				CFrame.new(-0.05, 0.5, 0),
				Color3.fromRGB(176, 176, 170),
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
		end)
	end
	if Game and Game.Items then
		local SMOKE_ITEM = KINDS.SmokeBomb.item
		Game.Items.registerUse(SMOKE_ITEM, function(player: Player, look: Vector3)
			local head = headOf(player)
			if head then
				tryThrow(player, head.Position + look * (G.Forward or 1.6), look, "SmokeBomb")
			end
		end)
		Game.Items.registerProp(SMOKE_ITEM, function(character: Model, hand: BasePart, isR6: boolean)
			local grip = if isR6 then CFrame.new(0, -1.0, -0.1) else CFrame.new(0, -0.35, -0.1)
			local _, piece = Game.Items.prop(character, SMOKE_ITEM, hand, grip * Game.Items.UP)
			piece("Can", Vector3.new(0.85, 0.48, 0.48), CFrame.new(), GREY, Enum.Material.Metal, Enum.PartType.Cylinder)
			piece(
				"Cap",
				Vector3.new(0.06, 0.5, 0.5),
				CFrame.new(0.45, 0, 0),
				Color3.fromRGB(150, 150, 146),
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
			piece(
				"Ring",
				Vector3.new(0.04, 0.2, 0.2),
				CFrame.new(0.5, 0.12, 0),
				Color3.fromRGB(176, 176, 170),
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
		end)
	end
	if Game and Game.Items then
		local MOLOTOV_ITEM = KINDS.Molotov.item
		Game.Items.registerUse(MOLOTOV_ITEM, function(player: Player, look: Vector3)
			local head = headOf(player)
			if head then
				tryThrow(player, head.Position + look * (G.Forward or 1.6), look, "Molotov")
			end
		end)
		Game.Items.registerProp(MOLOTOV_ITEM, function(character: Model, hand: BasePart, isR6: boolean)
			local grip = if isR6 then CFrame.new(0, -1.0, -0.1) else CFrame.new(0, -0.35, -0.1)
			local _, piece = Game.Items.prop(character, MOLOTOV_ITEM, hand, grip * Game.Items.UP)
			local glass = piece(
				"Bottle",
				Vector3.new(0.72, 0.36, 0.36),
				CFrame.new(),
				BOTTLE_GLASS,
				Enum.Material.Glass,
				Enum.PartType.Cylinder
			)
			local neck = piece(
				"Neck",
				Vector3.new(0.3, 0.16, 0.16),
				CFrame.new(0.5, 0, 0),
				BOTTLE_GLASS,
				Enum.Material.Glass,
				Enum.PartType.Cylinder
			)
			glass.Transparency = 0.25
			neck.Transparency = 0.25
			piece(
				"Rag",
				Vector3.new(0.28, 0.12, 0.12),
				CFrame.new(0.74, 0, 0) * CFrame.Angles(0, 0, math.rad(20)),
				BOTTLE_RAG,
				Enum.Material.Fabric
			)
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		lastThrow[p] = nil
		lastSaid[p] = nil
	end)
end

-- Studio helpers: `career grenade` (three more), `career grenade boom [studs]` (one goes off 10
-- studs in front of you, or that many, yours), `career grenade throw` (one thrown the way
-- you're facing, the request's own path: for a session with no mouse to let go of), `career
-- grenade <n>`.
function Grenades.debug(d: { [string]: any })
	d.grenade = function(player: Player, what: any)
		if what == "throw" then
			local head = headOf(player)
			local c = player.Character
			local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not head or not r then
				return "no character"
			end
			local look = r.CFrame.LookVector
			return if tryThrow(player, head.Position + look * (G.Forward or 1.6), look)
				then "thrown"
				else "not thrown (it has to be in your hand, on a job)"
		end
		-- (`boom <studs>`: that far in front of you, not 10: one right against a car, one well short.)
		local far = string.match(tostring(what), "^boom%s*(%S*)$")
		if far then
			local c = player.Character
			local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not r then
				return "no character"
			end
			local at = r.Position + flat(r.CFrame.LookVector).Unit * (tonumber(far) or 10)
			local report = {}
			Grenades.explode(at, player, { demolish = true, report = report })
			return string.format("boom · %d parts of a building torn loose", report.Loosened or 0)
		end
		local n = tonumber(what) or 3
		local got = Storage.giveGear(player, GEAR, n)
		return string.format("%d grenades now", got or Storage.gearCount(player, GEAR))
	end
	-- `career smoke` (two more), `career smoke here` (a cloud 8 studs in front of you), `career
	-- smoke <n>`.
	d.smoke = function(player: Player, what: any)
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if what == "here" then
			if not r then
				return "no character"
			end
			smokeAt(r.Position + flat(r.CFrame.LookVector).Unit * 8 - Vector3.new(0, 2.5, 0), player, nil)
			return string.format("a cloud (%d live)", #clouds)
		end
		local n = tonumber(what) or 2
		Storage.giveGear(player, "SmokeBomb", n)
		return string.format("%d smoke bombs now", Storage.gearCount(player, "SmokeBomb"))
	end
	-- `career molotov` (three more), `career molotov boom [studs]` (one breaks 10 studs in front
	-- of you, or that many, yours), `career molotov <n>`.
	d.molotov = function(player: Player, what: any)
		-- (`boom <studs>`: that far in front of you, not 10.)
		local far = string.match(tostring(what), "^boom%s*(%S*)$")
		if far then
			local c = player.Character
			local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not r then
				return "no character"
			end
			local Arms = sibling("Arms")
			if not Arms or typeof(Arms.molotov) ~= "function" then
				return "no Career/Arms"
			end
			local ahead = flat(r.CFrame.LookVector).Unit
			Arms.molotov(r.Position + ahead * (tonumber(far) or 10), player, ahead * 40 - Vector3.new(0, 20, 0), nil)
			return "a molotov breaks"
		end
		local n = tonumber(what) or 3
		Storage.giveGear(player, KINDS.Molotov.gear, n)
		return string.format("%d molotovs now", Storage.gearCount(player, KINDS.Molotov.gear))
	end
end

return Grenades
