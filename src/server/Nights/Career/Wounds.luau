-- ModuleScript → Server.Nights.Career.Wounds
-- Bullet wounds (docs/CAREER.md phase 2b, "K: wounds"): what a police or a guard's round does to a
-- survivor. Shooters roll `hitChance`, then call `shot` on a hit (Career/Cops and P's Guards).
--   Armor: plates left tonight (player attr CareerArmor, set from the saved CareerArmorLevel at a
--   heist's start) stop a round each: a dull thunk, a short flash at the screen's edge, no harm.
--   First round through → Wounded (CareerWounded): health down to WOUNDED of max, and it doesn't
--   come back while wounded (held under where it was: no natural regeneration).
--   Second → Downed (CareerDowned): health held at 1, a slow crawl, no items, out of any seat
--   (attr Ragdoll does the blocking: Items, Hotbar, Carry, FreeCar, hiding), BLEED seconds to
--   live (CareerBleedAt = the server time it ends). Alone (nobody else in the heist alive and on
--   their feet) that's it at once; the last one standing going down takes the downed with them.
--   A round into someone already down finishes them. Death goes through Round's lives as any
--   death, with DeathCause.
--   In a car (CAR_TAKES_BULLETS; 2026-12-14, the owner: "when you're in a car, you take no damage
--   from gun shots, instead your car will take the damage for you and just lose a bit of hp"): a
--   round at anyone seated in one, the driver or a passenger, is the car's. CAR_BULLET_HP comes
--   off it as wear and they take nothing: no plate spent, no wound, a clank off the bodywork. Out
--   of hp its engine's done (FreeCar's wreck: it rolls to a stop and never starts again; rounds
--   don't blow it), and a car with nothing left to give shields nobody: from then on, as once
--   they're out of it, a round is theirs. The scooter's no car: its rider is shot as anyone on foot.
--   Since 2026-12-17 (Shared.Vehicles' ONLY_ATTACKS: "it should only take damage if a player
--   purposely hits it") the round takes nothing off the car, which stops it all the same: a car
--   is never worn out by the police's fire, so it shields whoever's sat in it for as long as no
--   player has blown it. (Off: CAR_BULLET_HP a round, as above.)
--   Revive: a teammate with a medkit holds E REVIVE_HOLD s on the downed body ("Patch up"; the
--   prompt's Needs = CareerMedkit, so without one it says so at once). One medkit
--   (Game.CareerGear.spend(p, "Medkit")): back up, still wounded, REVIVED of max health.
--   Self-use: the hotbar medkit (CareerMedkit) while wounded and on your feet: SELF_TIME s
--   standing still (CareerPatching = the server time it's done) clears the wound, full health.
--   Down yourself with a medkit on you (DOWN_SELF_MEDKIT): H, or the USE MEDKIT button, patches
--   you up in DOWN_SELF_TIME s (selfDown), and alone you bleed instead of ending at once.
-- Wounds and downs clear on death, at respawn and at the heist's end; the plates are a heist's
-- budget and clear at its end.
--
-- Works from a plain require (P's Guards: Residents' kit.part("Wounds")); Game.CareerWounds is the
-- same table once init has run (Career/Cops runs it if init.luau doesn't load Wounds itself).
--   Wounds.hitChance(from, player, shooter?) -> number   shooter "Police" | "Swat" | "Guard"
--   Wounds.roll(from, player, shooter?) -> boolean
--   Wounds.shot(player, from?, cause?) -> string   "Armor" | "Shrugged" | "Wounded" | "Downed" | "Dead" | "None" | "Car" | "Bar" | "Dodged"
--     ("Shrugged": on the nitrogen, Shared.Tonic.Shrug of the rounds that land do nothing. "Car":
--     the car they're sat in took it. "Bar": a tester's big health bar took it, TEST_BAR_ROUNDS.
--     "Dodged": they were mid dodge roll, Config.DodgeRoll: nothing at all, no plate spent.)
--   Wounds.cut(player, from?) -> boolean   a blade (cultists): no plate; true if it wounded them
--   Wounds.heal(player, frac?)              every wound and down off (Monsters' cell: no death)
--   Wounds.isDowned(player) · Wounds.isWounded(player)
--   Wounds.init(Game, out?, ctx?) · start() · clear() / stop() · onPlayerDied · onPlayerRespawned
--   Wounds.debug(d)                career wound | down [test] | armor <n> | shoot [n] | selfkit [key | click]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: a round off the health bar)

local Server = script.Parent.Parent.Parent
local Dodge = require(Server.Dodge) -- (the dodge roll: a round or a blade at someone rolling does nothing)

local Wounds = {}

-- Tunables ---------------------------------------------------------------------------------------------

-- In a car the car takes the round, not whoever's sat in it (the header). false: as it was till
-- 2026-12-14, a round reaches the seated body exactly as it does on foot.
local CAR_TAKES_BULLETS = true
-- Hp off the car a round (of Wrecks' 100): what a player's AK round takes off one (its Damage 1 ×
-- Vehicles.Wreck.GunMult), so a whole car is 25 rounds landed, about 80 fired at it.
local CAR_BULLET_HP = 4
-- A tester's big health bar takes rounds (2026-12-15, the owner: "when i said 95 hearts, I THOUGHT
-- THAT WAS THE HP BRO, like how many bullets and whatever damage you take ... give us a hugge
-- healthbar so i dont die instantly"). A round was never health here: the first one through
-- wounds, the second downs, whatever the body's MaxHealth, so Config.TestHealth's 2000 on its own
-- stops no more rounds than a body's 100 does (two), and with the hundred lives gone (Shared.
-- Economy's LIVES_MODE_CAP) a tester alone on Easy would be out after six.
-- true: on a body that carries the tester's bar (Game.CareerGear.testHealth: Config.TestHealth
-- on, a tester, no town brawl) a round that gets through, past the car, the nitrogen and the
-- plates as ever, costs TEST_ROUND health and does nothing else while the body has more than
-- that left: no wound, no down, and the health grows back as any health does. With TEST_ROUND or
-- less left the round is a round again: wounded, then down. Wounds.shot answers "Bar" for one the
-- bar took. Nobody else's rounds change: a regular player's body is two rounds, as it was.
-- `false`: a round is the same for everyone, as it was: a tester's bar stops none.
local TEST_BAR_ROUNDS = true
-- Health a round costs a tester's bar: half a body's 100, which two rounds put down. Config.
-- TestHealth's 2000 is forty of them: thirty-nine come off the bar, the next one wounds and the
-- one after that downs (seen: `night career shoot 60` from a full bar).
local TEST_ROUND = 50
-- The endgame perks (Shared.CareerPerks, 2026-12-18, the owner: "armor or hp perks that can scale
-- to a crazy amount given enough money, so that eventually you can be almost invincible"). A
-- round was never health (the note above), so more health alone stopped no more rounds. With
-- any level of its Health or its Armor a body's bar takes rounds as a tester's does: a round
-- that gets through, past the car, the nitrogen and the plates as ever, costs its Armor.Round
-- health × the share Armor leaves (Perks.taken) and does nothing else while the body has more
-- than that left; with that or less left it's a round again: wounded, then down. Wounds.shot
-- answers "Bar" for it. Armor's share comes off a tester's TEST_ROUND the same way. Nobody
-- without the perks changes: two rounds, as it was. Never in a town brawl (Perks.level is 0
-- there, and a brawl's rounds don't come through here). The switch is Perks.ENDGAME_PERKS.
-- A wound heals when you're let be (2026-12-16, the owner: "it'd be nice if player health slowly
-- regenerated if they're not in combat", "the player hp bar is separate and slowly recovers when
-- not in combat, perks can upgrade its recovery speed"). true: WOUND_REST seconds after the last
-- round that reached them (one a plate stopped counts) and the last health they lost, the hold
-- comes off a wounded player's health: it climbs as any health does (the body's own 1% of max a
-- second, and the Recovery upgrade's on top: Career/Body, which reads the player attribute
-- CareerHealing, set here while it climbs), and back at full the wound's gone (CareerWounded off:
-- the next round through is a first one again). Harmed before then, the hold's back where the
-- health stands. The medkit is still the quick way. The downed don't heal: they bleed, as ever.
-- `false`: a wound holds the health where it was until a medkit, as it was.
local WOUND_HEALS = true
-- Your own medkit while you bleed out (2026-12-18, the owner: "the medkit should be able to be
-- self-usable when you're bleeding out, as well as being able to help your friend whose
-- bleeding out"). true: down with a medkit on you, the request { career = "SelfMedkit" } (the
-- client's H key and its USE MEDKIT button, client Career/Wounds: the down state locks the
-- hotbar, so it doesn't go through it) patches you up in DOWN_SELF_TIME seconds, crawling or
-- not: one medkit, and you're up as a mate's patch-up leaves you (wounded, REVIVED of max
-- health). A round in that time still finishes you. And down with nobody else on their feet
-- isn't the end at once while you carry one: you bleed, with the time to use it. `false`:
-- down, only a mate's medkit gets you up, and alone it's over at once, as it was.
local DOWN_SELF_MEDKIT = true
local DOWN_SELF_TIME = 3
local WOUND_REST = 10 -- seconds let be before a wound starts to heal
local BASE: { [string]: number } = { Police = 0.30, Swat = 0.36, Guard = 0.30 } -- a round's chance to land
local CLOSE_RANGE = 15
local CLOSE_MULT = 1.3
local CLOSE_CAP = 0.45
local FAR_RANGE = 70
local FAR_MULT = 0.6
local SPRINT_MULT = 0.7 -- (no discount in a car: you're not safe in there)
local SMOKE_MULT = 0.2 -- (C, phase 2d) shooter or target in smoke, or smoke between them
local WOUNDED = 0.35 -- of max health, the first round through
local REVIVED = 0.5 -- of max health, patched up by a teammate
local BLEED = 40 -- seconds down before it's over
local REVIVE_HOLD = 5
local REVIVE_REACH = 8
local SELF_TIME = 3
local SELF_STILL = 1.5 -- studs you may drift while patching yourself up
local QUIET = Color3.fromRGB(226, 220, 208)

-- The card when a round (or the wait) ends it, by DeathCause.
local CARDS: { [string]: string } = {
	["Shot by the police"] = "The police opened fire.",
	["Shot by a guard"] = "Security got you.",
	["Bled out"] = "Nobody came in time.",
}

-- State ----------------------------------------------------------------------------------------------

type Down = { cause: string, bleedAt: number, prompt: ProximityPrompt?, test: boolean }

local Game: any = nil
local inited = false
local looping = false
local downed: { [Player]: Down } = {}
local caps: { [Player]: number } = {} -- wounded: health never climbs past this
local harmAt: { [Player]: number } = {} -- os.clock() of the last harm that reached them (WOUND_HEALS)
local patching: { [Player]: boolean } = {}

local function G(): any
	if not Game then
		-- (Required before init, from another part: the server's own modules will do.)
		local g: any = {}
		pcall(function()
			g.Survivors = require(Server.Survivors)
		end)
		pcall(function()
			g.Items = require(Server.Items)
		end)
		pcall(function()
			g.FreeCar = require(Server.Vehicles.FreeCar)
		end)
		Game = g
	end
	return Game
end

local function humanoid(p: Player): Humanoid?
	local c = p.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function notify(p: Player, text: string)
	Net.Event:FireClient(p, "Notify", text, QUIET)
end

local function alivePlayers(): { Player }
	local g = G()
	if g.Survivors then
		return g.Survivors.alivePlayers()
	end
	local out = {}
	for _, p in Players:GetPlayers() do
		local h = humanoid(p)
		if p:GetAttribute("Status") == "Alive" and h and h.Health > 0 then
			table.insert(out, p)
		end
	end
	return out
end

-- Everyone in the heist still alive and on their feet (but `except`).
local function standing(except: Player?): number
	local n = 0
	for _, p in alivePlayers() do
		if p ~= except and not p:GetAttribute("CareerDowned") then
			n += 1
		end
	end
	return n
end

local function lowerFirst(s: string): string
	return string.lower(string.sub(s, 1, 1)) .. string.sub(s, 2)
end

-- Clearing ---------------------------------------------------------------------------------------------

local function clearDown(p: Player)
	local d = downed[p]
	downed[p] = nil
	if d and d.prompt then
		d.prompt:Destroy()
	end
	if p:GetAttribute("CareerDowned") then
		p:SetAttribute("CareerDowned", nil)
		p:SetAttribute("Ragdoll", false)
	end
	p:SetAttribute("CareerBleedAt", nil)
end

local function clearWounds(p: Player)
	clearDown(p)
	caps[p] = nil
	harmAt[p] = nil
	patching[p] = nil
	p:SetAttribute("CareerWounded", nil)
	p:SetAttribute("CareerHealing", nil)
	p:SetAttribute("CareerPatching", nil)
end

-- Dying ------------------------------------------------------------------------------------------------

local function die(p: Player, cause: string)
	local h = humanoid(p)
	clearWounds(p)
	if not h or h.Health <= 0 then
		return
	end
	p:SetAttribute("DeathCause", cause)
	local card = CARDS[cause]
	if card then
		Net.Event:FireClient(p, "Card", if cause == "Bled out" then "BLED OUT" else "SHOT", card, 3)
	end
	Net.Event:FireAllClients(
		"Feed",
		p.DisplayName .. (if cause == "Bled out" then " bled out." else " was " .. lowerFirst(cause) .. ".")
	)
	h.Health = 0
	-- (Seen 2026-12-15, once in two tries on a tester's bar: a body under full health has the
	-- character's own regeneration ticking, once a second, and a tick before the death was seen
	-- lifted the 0 again. The card had come up, no heart came off, and they stood there shot and
	-- alive with their health growing back. Career/Cops' arrest met the same tick on 2026-12-14
	-- and holds its 0; so does this, till the death is taken.)
	local body = p.Character
	task.spawn(function()
		for _ = 1, 30 do
			task.wait()
			if not h.Parent or p.Character ~= body or p:GetAttribute("Status") ~= "Alive" then
				return
			end
			h.Health = 0
		end
	end)
end

-- DOWN_SELF_MEDKIT: a medkit on them to use on themselves.
local function hasKit(p: Player): boolean
	local gear = G().CareerGear
	return DOWN_SELF_MEDKIT and gear ~= nil and (gear.count(p, "Medkit") or 0) > 0
end

-- Nobody left on their feet: the downed don't get up.
local function lastStanding()
	if next(downed) == nil or standing(nil) > 0 then
		return
	end
	for p, d in table.clone(downed) do
		-- (DOWN_SELF_MEDKIT: with a medkit on them they have their own way up: they bleed.)
		if not d.test and not hasKit(p) then
			die(p, d.cause)
		end
	end
end

-- Wounded and downed -----------------------------------------------------------------------------------

local function wound(p: Player, h: Humanoid, frac: number)
	local cap = math.max(1, math.min(h.Health, h.MaxHealth * frac))
	h.Health = cap
	caps[p] = cap
	harmAt[p] = os.clock()
	p:SetAttribute("CareerWounded", true)
	p:SetAttribute("CareerHealing", nil)
end

local revive: (Player, Player) -> ()

local function down(p: Player, h: Humanoid, cause: string, test: boolean)
	local g = G()
	-- Out of any seat first (a car leaving would drag the body).
	local car = g.FreeCar and g.FreeCar.carOf and g.FreeCar.carOf(p)
	if car then
		pcall(car.eject, p)
	end
	if h.SeatPart then
		local w = h.SeatPart:FindFirstChild("SeatWeld")
		if w then
			w:Destroy()
		end
		h.Sit = false
	end
	if g.Items and g.Items.equip then
		pcall(g.Items.equip, p, "Flashlight")
	end
	patching[p] = nil
	p:SetAttribute("CareerPatching", nil)
	p:SetAttribute("CareerWounded", true)
	p:SetAttribute("CareerDowned", true)
	p:SetAttribute("Ragdoll", true) -- (no items, no hold, no hiding, no cars)
	p:SetAttribute("CareerBleedAt", serverNow() + BLEED)
	caps[p] = nil
	h.Health = 1
	local d: Down = { cause = cause, bleedAt = serverNow() + BLEED, prompt = nil, test = test }
	downed[p] = d
	local root = rootOf(p)
	if root then
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "CareerPatchUp"
		pr.ActionText = "Patch up"
		pr.ObjectText = p.DisplayName
		pr.HoldDuration = REVIVE_HOLD
		pr.MaxActivationDistance = REVIVE_REACH - 1
		pr.RequiresLineOfSight = false
		pr.Style = Enum.ProximityPromptStyle.Default
		pr:SetAttribute("Needs", "CareerMedkit") -- (client/Needs: none on you, it says so at once)
		pr:SetAttribute("CareerDowned", p.UserId) -- (their own screen hides it: client Career/Wounds)
		pr.Triggered:Connect(function(by: Player)
			revive(p, by)
		end)
		pr.Parent = root
		d.prompt = pr
	end
	Net.Event:FireAllClients("Sfx", "CareerThud", if root then root.Position else Vector3.zero, {
		Volume = 0.7,
		PlaybackSpeed = 0.7,
	})
	if not test then
		lastStanding()
	end
end

revive = function(p: Player, by: Player)
	local d = downed[p]
	if not d or by == p or not by.Parent then
		return
	end
	local hb, hp = humanoid(by), humanoid(p)
	local rb, rp = rootOf(by), rootOf(p)
	if
		not hb
		or not hp
		or not rb
		or not rp
		or hb.Health <= 0
		or hp.Health <= 0
		or by:GetAttribute("Status") ~= "Alive"
		or by:GetAttribute("CareerDowned")
		or (rb.Position - rp.Position).Magnitude > REVIVE_REACH + 2
	then
		return
	end
	local gear = G().CareerGear
	if not gear or not gear.spend(by, "Medkit") then
		notify(by, "You need a MEDKIT.")
		return
	end
	clearDown(p)
	wound(p, hp, REVIVED)
	hp.Health = math.max(hp.Health, hp.MaxHealth * REVIVED)
	caps[p] = hp.Health
	Net.Event:FireAllClients("Sfx", "CareerBagZip", rp.Position, { Volume = 0.6, PlaybackSpeed = 1.1 })
	notify(p, "Patched up. One more and you're down.")
	notify(by, "Patched up.")
end

-- DOWN_SELF_MEDKIT: your own medkit while you're down. Returns what it did (the debug hook).
local function selfDown(p: Player): string
	local h = humanoid(p)
	if not DOWN_SELF_MEDKIT then
		return "refused: DOWN_SELF_MEDKIT is off"
	elseif not downed[p] or not h or h.Health <= 0 or p:GetAttribute("Status") ~= "Alive" then
		return "refused: not down"
	elseif patching[p] then
		return "already patching"
	end
	local gear = G().CareerGear
	if not gear or (gear.count(p, "Medkit") or 0) <= 0 then
		notify(p, "You need a MEDKIT.")
		return "refused: no medkit"
	end
	patching[p] = true
	local body = p.Character
	p:SetAttribute("CareerPatching", serverNow() + DOWN_SELF_TIME)
	local r = rootOf(p)
	Net.Event:FireAllClients("Sfx", "CareerBagZip", if r then r.Position else Vector3.zero, { Volume = 0.5 })
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < DOWN_SELF_TIME do
			task.wait(0.1)
			local hh = humanoid(p)
			if not patching[p] or not downed[p] or p.Character ~= body or not hh or hh.Health <= 0 then
				-- (finished off, or up by a mate's hand meanwhile: nothing's spent)
				patching[p] = nil
				if p.Parent then
					p:SetAttribute("CareerPatching", nil)
				end
				return
			end
		end
		patching[p] = nil
		p:SetAttribute("CareerPatching", nil)
		local hh = humanoid(p)
		if not downed[p] or not hh or hh.Health <= 0 or not gear.spend(p, "Medkit") then
			return
		end
		clearDown(p)
		wound(p, hh, REVIVED)
		hh.Health = math.max(hh.Health, hh.MaxHealth * REVIVED)
		caps[p] = hh.Health
		local rr = rootOf(p)
		Net.Event:FireAllClients("Sfx", "CareerBagZip", if rr then rr.Position else Vector3.zero, {
			Volume = 0.6,
			PlaybackSpeed = 1.1,
		})
		notify(p, "Patched up. One more and you're down.")
	end)
	return "patching: up in " .. DOWN_SELF_TIME .. " s"
end

-- The hotbar medkit on yourself: SELF_TIME s standing still.
local function selfUse(p: Player)
	if downed[p] then
		selfDown(p) -- (DOWN_SELF_MEDKIT: should the click ever reach here while they're down)
		return
	end
	local h, r = humanoid(p), rootOf(p)
	if not h or not r or h.Health <= 0 or patching[p] or p:GetAttribute("CareerDowned") then
		return
	end
	if not p:GetAttribute("CareerWounded") and h.Health >= h.MaxHealth - 0.5 then
		notify(p, "You're not hurt.")
		return
	end
	local gear = G().CareerGear
	if not gear or (gear.count(p, "Medkit") or 0) <= 0 then
		notify(p, "You need a MEDKIT.")
		return
	end
	patching[p] = true
	local from = r.Position
	p:SetAttribute("CareerPatching", serverNow() + SELF_TIME)
	Net.Event:FireAllClients("Sfx", "CareerBagZip", from, { Volume = 0.5 })
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < SELF_TIME do
			task.wait(0.1)
			local rr = rootOf(p)
			local hh = humanoid(p)
			if
				not patching[p]
				or not rr
				or not hh
				or hh.Health <= 0
				or p:GetAttribute("CareerDowned")
				or (rr.Position - from).Magnitude > SELF_STILL
				or (G().Items and G().Items.equipped(p) ~= "CareerMedkit")
			then
				if patching[p] then
					notify(p, "Hold still.")
				end
				patching[p] = nil
				p:SetAttribute("CareerPatching", nil)
				return
			end
		end
		patching[p] = nil
		p:SetAttribute("CareerPatching", nil)
		local hh = humanoid(p)
		if not hh or hh.Health <= 0 or not gear.spend(p, "Medkit") then
			return
		end
		caps[p] = nil
		p:SetAttribute("CareerWounded", nil)
		hh.Health = hh.MaxHealth
		notify(p, "Patched up.")
	end)
end

-- The loop: wounds don't heal, the downed bleed, nobody left standing ends it ----------------------------

local function tick()
	local clock = os.clock()
	for p, cap in caps do
		local h = humanoid(p)
		if not p.Parent or not h or h.Health <= 0 or not p:GetAttribute("CareerWounded") then
			caps[p] = nil
			harmAt[p] = nil
			if p.Parent and p:GetAttribute("CareerHealing") then
				p:SetAttribute("CareerHealing", nil)
			end
			continue
		end
		if h.Health < cap - 0.01 then
			harmAt[p] = clock -- (health lost, whatever took it: not let be)
		end
		if WOUND_HEALS and clock - (harmAt[p] or clock) >= WOUND_REST then
			-- (Let be: the hold follows the health up, and at full the wound's gone.)
			if h.Health >= h.MaxHealth - 0.01 then
				caps[p] = nil
				harmAt[p] = nil
				p:SetAttribute("CareerWounded", nil)
				p:SetAttribute("CareerHealing", nil)
			else
				caps[p] = h.Health
				if p:GetAttribute("CareerHealing") ~= true then
					p:SetAttribute("CareerHealing", true)
				end
			end
			continue
		end
		if p:GetAttribute("CareerHealing") then
			p:SetAttribute("CareerHealing", nil)
		end
		if h.Health > cap + 0.01 then
			h.Health = cap -- (no natural regeneration while wounded and not yet let be)
		else
			caps[p] = h.Health
		end
	end
	local t = serverNow()
	for p, d in downed do
		local h = humanoid(p)
		if not p.Parent or not h or h.Health <= 0 or p:GetAttribute("Status") ~= "Alive" then
			clearWounds(p)
			continue
		end
		if h.Health > 1 then
			h.Health = 1
		end
		if p:GetAttribute("Ragdoll") ~= true then
			p:SetAttribute("Ragdoll", true) -- (a knock-down's end clears it: still down)
		end
		if h.SeatPart then
			local car = G().FreeCar and G().FreeCar.carOf(p)
			if car then
				pcall(car.eject, p)
			end
		end
		if t >= d.bleedAt then
			die(p, "Bled out")
		end
	end
	lastStanding()
end

local function ensureLoop()
	if looping then
		return
	end
	looping = true
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		if next(caps) == nil and next(downed) == nil then
			return
		end
		local ok, err = pcall(tick)
		if not ok then
			warn("[Wounds]", err)
		end
	end)
end

-- (C, phase 2d) Smoke in the way: either end in a cloud, or the line between through one. Grenades
-- is looked up late (a plain require of Wounds mustn't pull it in at load).
local smokeMod: any = nil
local function smokeBetween(a: Vector3, b: Vector3, pass: boolean?): boolean
	if smokeMod == nil then
		local mod = script.Parent:FindFirstChild("Grenades")
		local ok, m = pcall(function()
			return if mod then require(mod) :: any else false
		end)
		smokeMod = if ok and typeof(m) == "table" then m else false
	end
	if not smokeMod or typeof(smokeMod.smokeBetween) ~= "function" then
		return false
	end
	local ok, res = pcall(smokeMod.smokeBetween, a, b, pass)
	return ok and res == true
end

-- Public -------------------------------------------------------------------------------------------------

-- `ownSmoke` (2026-12-14, Career/CopTiers' POLICE_NO_SELF_HARM): the shooter's an officer, whose
-- aim an officer's own smoke can doesn't spoil (Grenades.smokeBetween's `pass`).
function Wounds.hitChance(from: Vector3, player: Player, shooter: string?, ownSmoke: boolean?): number
	local r = rootOf(player)
	if not r then
		return 0
	end
	local p = BASE[shooter or "Police"] or BASE.Police
	local d = (r.Position - from).Magnitude
	if d <= CLOSE_RANGE then
		p = math.min(p * CLOSE_MULT, CLOSE_CAP)
	elseif d > FAR_RANGE then
		p *= FAR_MULT
	end
	local h = humanoid(player)
	if player:GetAttribute("Sprinting") and not (h and h.SeatPart) then
		p *= SPRINT_MULT
	end
	if smokeBetween(from, r.Position, ownSmoke) then
		p *= SMOKE_MULT -- (a smoke bomb's cloud: Career/Grenades)
	end
	return p
end

function Wounds.roll(from: Vector3, player: Player, shooter: string?): boolean
	return math.random() < Wounds.hitChance(from, player, shooter)
end

-- A round at someone sat in a car (FreeCar's riders: the driver and the passengers; the scooter's
-- no FreeCar). True if the car took it: one with hp left to give, CAR_BULLET_HP off it as wear
-- (FreeCar's hurt, a crash's kind: at nothing its engine's done, and it never goes up of it).
local function carTook(player: Player): boolean
	local fc = G().FreeCar
	local car = fc and fc.carOf and fc.carOf(player)
	if not car then
		return false
	end
	local ok, at = pcall(function(): Vector3?
		local left = car.hp()
		if typeof(left) ~= "number" or left <= 0 or car.isWrecked() then
			return nil -- (it doesn't wear, or it's a dead one: nothing to take it with)
		end
		-- (Wear, not a weapon's hit. 2026-12-17, Shared.Vehicles' ONLY_ATTACKS: "it should only take
		-- damage if a player purposely hits it", so FreeCar takes nothing off for it and the car
		-- stops the round all the same, for as long as it has any hp: a round at a rider never
		-- wears it out.)
		car.damage(CAR_BULLET_HP, false, nil, "a round at someone sat in it")
		return car.position()
	end)
	if not ok or typeof(at) ~= "Vector3" then
		return false
	end
	Net.Event:FireAllClients("Sfx", "CareerClank", at, {
		Volume = 0.55,
		PlaybackSpeed = 1.5 + math.random() * 0.4,
		RollOffMaxDistance = 90,
	})
	return true
end

-- A round landed (the shooter's own roll and sightline): armor, then a wound, then down. In a car,
-- the car's (carTook).
function Wounds.shot(player: Player, from: Vector3?, cause: string?): string
	local h = humanoid(player)
	if
		not h
		or h.Health <= 0
		or player:GetAttribute("Status") ~= "Alive"
		or player:GetAttribute("Hidden")
		or player:GetAttribute("InCutscene")
	then
		return "None"
	end
	if Dodge.refuse(player, "Round") then
		return "Dodged" -- (mid dodge roll, server/Dodge: it went by)
	end
	if CAR_TAKES_BULLETS and carTook(player) then
		return "Car"
	end
	ensureLoop()
	if caps[player] then
		harmAt[player] = os.clock() -- (a round at the wounded, a plate's or the nitrogen's too: not let be)
	end
	local why = cause or "Shot"
	local root = rootOf(player)
	local at = from or (if root then root.Position else Vector3.zero)
	if downed[player] or player:GetAttribute("CareerDowned") then
		die(player, why)
		return "Dead"
	end
	-- The nitrogen (Shared.Tonic, Career/Handling): Shrug of the rounds that land do nothing,
	-- before a plate's spent. The plate's dull thunk and grey flash, a touch lighter.
	if Shared.tonicActive(player) and math.random() < (Shared.Tonic.Shrug or 0) then
		Net.Event:FireAllClients("Sfx", "CareerThud", if root then root.Position else at, {
			Volume = 0.6,
			PlaybackSpeed = 0.62,
			RollOffMaxDistance = 50,
		})
		Net.Event:FireClient(player, "CareerWounds", "plate", at)
		return "Shrugged"
	end
	local plates = player:GetAttribute("CareerArmor")
	if typeof(plates) == "number" and plates > 0 then
		player:SetAttribute("CareerArmor", plates - 1)
		Net.Event:FireAllClients("Sfx", "CareerThud", if root then root.Position else at, {
			Volume = 0.8,
			PlaybackSpeed = 0.55,
			RollOffMaxDistance = 60,
		})
		Net.Event:FireClient(player, "CareerWounds", "plate", at)
		return "Armor"
	end
	Net.Event:FireClient(player, "Bitten", at, 30)
	local testRound = Perks.taken(player, TEST_ROUND) -- (Armor's share off it; TEST_ROUND with none)
	if TEST_BAR_ROUNDS and h.Health > testRound then
		-- (A tester's big bar, Config.TestHealth: the round comes off it and that's all it does.)
		local gear = G().CareerGear
		if gear and gear.testHealth and gear.testHealth(player) then
			h.Health -= testRound
			return "Bar"
		end
	end
	if Perks.bar(player) then
		-- (The endgame perks, above: the round comes off the bar while there's more than it costs.)
		local cost = Perks.taken(player, Perks.Rows.Armor.Round)
		if h.Health > cost then
			h.Health -= cost
			return "Bar"
		end
	end
	if not player:GetAttribute("CareerWounded") then
		wound(player, h, WOUNDED)
		Net.Event:FireClient(player, "CareerWounds", "wounded", at)
		return "Wounded"
	end
	down(player, h, why, false)
	return if h.Health > 0 then "Downed" else "Dead"
end

-- A blade, not a round (Career's cultists): no plate stops it. A first cut wounds as a round would
-- (true); already wounded or down it does nothing and returns false: the caller decides what the
-- second cut does (the cultists take you away, no death: Monsters).
function Wounds.cut(player: Player, from: Vector3?): boolean
	local h = humanoid(player)
	if h and h.Health > 0 and Dodge.refuse(player, "Blade") then
		return true -- (mid dodge roll, server/Dodge: the cut's made and missed, and it isn't the second one)
	end
	if not h or h.Health <= 0 or player:GetAttribute("CareerWounded") or downed[player] then
		return false
	end
	ensureLoop()
	local root = rootOf(player)
	local at = from or (if root then root.Position else Vector3.zero)
	Net.Event:FireClient(player, "Bitten", at, 30)
	wound(player, h, WOUNDED)
	Net.Event:FireClient(player, "CareerWounds", "wounded", at)
	return true
end

-- Every wound and down off them, health back to `frac` of max (default: as it is): taken away
-- rather than killed (Monsters' cell), or any scripted rescue.
function Wounds.heal(player: Player, frac: number?)
	clearWounds(player)
	local h = humanoid(player)
	if h and h.Health > 0 and frac then
		h.Health = math.max(h.Health, h.MaxHealth * frac)
	end
end

function Wounds.isDowned(player: Player): boolean
	return downed[player] ~= nil
end

function Wounds.isWounded(player: Player): boolean
	return player:GetAttribute("CareerWounded") == true
end

-- A heist's start: tonight's plates from the saved armor level, nobody hurt.
function Wounds.start()
	for _, p in Players:GetPlayers() do
		clearWounds(p)
		local level = tonumber(p:GetAttribute("CareerArmorLevel")) or 0
		p:SetAttribute("CareerArmor", if level > 0 then math.floor(level) else nil)
	end
end

function Wounds.clear()
	for _, p in Players:GetPlayers() do
		clearWounds(p)
		p:SetAttribute("CareerArmor", nil)
	end
	table.clear(downed)
	table.clear(caps)
	table.clear(patching)
end
Wounds.stop = Wounds.clear

function Wounds.onPlayerDied(player: Player)
	clearWounds(player)
end

function Wounds.onPlayerRespawned(player: Player)
	clearWounds(player)
end

-- The client's own medkit while down (DOWN_SELF_MEDKIT): { career = "SelfMedkit" }.
function Wounds.onRequest(player: Player, value: { [string]: any }): boolean
	if value.career ~= "SelfMedkit" then
		return false
	end
	selfDown(player)
	return true
end

function Wounds.debug(d: { [string]: any })
	-- `career selfkit [key | click]`: your own medkit while you're down (DOWN_SELF_MEDKIT). No
	-- word: the request, as the client's. `key` / `click`: the H key and the USE MEDKIT button
	-- on their own screen (client Career/Wounds). Then where they stand 3.6 s on.
	d.selfkit = function(player: Player, arg: any): string
		local gear = G().CareerGear
		local function stand(): string
			local h = humanoid(player)
			return string.format(
				"%s · health %.0f / %.0f · medkits %d · wounded %s",
				if downed[player] then "down" else "not down",
				if h then h.Health else 0,
				if h then h.MaxHealth else 0,
				if gear then gear.count(player, "Medkit") or 0 else 0,
				tostring(player:GetAttribute("CareerWounded") == true)
			)
		end
		local before = stand()
		local how = string.lower(tostring(arg or ""))
		local answer: string
		if how == "key" or how == "click" then
			Net.Event:FireClient(player, "HotbarKey", "selfkit-" .. how)
			answer = "the client's " .. how
		else
			answer = selfDown(player)
		end
		task.wait(DOWN_SELF_TIME + 0.6)
		return string.format("%s || before: %s || after: %s", answer, before, stand())
	end
	d.wound = function(player: Player): string
		local h = humanoid(player)
		if not h then
			return "no character"
		end
		ensureLoop()
		wound(player, h, WOUNDED)
		return string.format("wounded: health %.0f", h.Health)
	end
	d.down = function(player: Player, arg: any): string
		local h = humanoid(player)
		if not h then
			return "no character"
		end
		ensureLoop()
		local test = string.lower(tostring(arg or "")) == "test"
		down(player, h, "Shot", test)
		return if test then "down (test: alone doesn't end it)" else "down"
	end
	d.armor = function(player: Player, arg: any): string
		local n = math.clamp(math.floor(tonumber(arg) or 1), 0, 9)
		player:SetAttribute("CareerArmor", if n > 0 then n else nil)
		return "plates: " .. n
	end
	-- `career shoot [n]`: n rounds (1) land on you as a guard's would (Wounds.shot, no roll), from
	-- 30 studs in front of you: what each did, and your health and your car's hp after.
	d.shoot = function(player: Player, arg: any): string
		local n = math.clamp(math.floor(tonumber(arg) or 1), 1, 200)
		local root = rootOf(player)
		local from = if root then root.Position + root.CFrame.LookVector * 30 else nil
		local did: { [string]: number } = {}
		for _ = 1, n do
			local what = Wounds.shot(player, from, "Shot by a guard")
			did[what] = (did[what] or 0) + 1
		end
		local list = {}
		for what, count in did do
			table.insert(list, what .. " ×" .. count)
		end
		table.sort(list)
		local h = humanoid(player)
		local fc = G().FreeCar
		local car = fc and fc.carOf and fc.carOf(player)
		local hp = if car then car.hp() else nil
		return string.format(
			"%d rounds: %s · health %.0f / %.0f · %s",
			n,
			table.concat(list, ", "),
			if h then h.Health else 0,
			if h then h.MaxHealth else 0,
			if not car
				then "on foot"
				elseif hp then string.format(
					"car hp %.0f%%%s",
					hp * 100,
					if car.isWrecked() then ", engine dead" else ""
				)
				else "in a car that doesn't wear"
		)
	end
end

function Wounds.init(game_: any, _out: any?, _ctx: any?)
	if game_ ~= nil then
		Game = game_
		Game.CareerWounds = Wounds
	end
	if inited then
		return
	end
	inited = true
	ensureLoop()
	local g = G()
	if g.Items and g.Items.registerUse then
		g.Items.registerUse("CareerMedkit", selfUse)
	end
	if g.Items and g.Items.registerProp and g.Items.prop then
		-- A dark-red pouch with a pale cross, held in the fist.
		g.Items.registerProp("CareerMedkit", function(character: Model, hand: BasePart, isR6: boolean)
			local grip = if isR6 then CFrame.new(0, -1.05, -0.1) else CFrame.new(0, -0.35, -0.1)
			local _, piece = g.Items.prop(character, "CareerMedkit", hand, grip)
			piece(
				"Pouch",
				Vector3.new(0.95, 0.62, 0.34),
				CFrame.new(),
				Color3.fromRGB(122, 34, 32),
				Enum.Material.Fabric
			)
			piece(
				"CrossA",
				Vector3.new(0.4, 0.12, 0.02),
				CFrame.new(0, 0, -0.18),
				Color3.fromRGB(222, 216, 204),
				Enum.Material.Fabric
			)
			piece(
				"CrossB",
				Vector3.new(0.12, 0.4, 0.02),
				CFrame.new(0, 0, -0.18),
				Color3.fromRGB(222, 216, 204),
				Enum.Material.Fabric
			)
			piece(
				"Strap",
				Vector3.new(1.0, 0.1, 0.36),
				CFrame.new(0, 0.33, 0),
				Color3.fromRGB(30, 28, 28),
				Enum.Material.Fabric
			)
		end)
	end
	local function watch(p: Player)
		p.CharacterAdded:Connect(function()
			clearWounds(p) -- (a new body: nothing carried over)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		downed[p] = nil
		caps[p] = nil
		patching[p] = nil
	end)
end

return Wounds
