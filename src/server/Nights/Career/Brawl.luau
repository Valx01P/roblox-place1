-- ModuleScript → Server.Nights.Career.Brawl
-- The town brawl (Shared.Nights.Career's PVP; 2026-12-14, the owner: "also it'd be funny to add a
-- pvp mode, where players can just fight each other on the town map", then "in pvp mode, each
-- player will have access to all the weapons and stuff, each with infinite ammo" and "i also dont
-- want a reload for the guns"). The second card on the truck's board. Career/Session starts it as
-- it starts any job (GameState attr CareerBrawl is true from the fade out to the fade home) and
-- leaves out the parts in Shared.Brawl.Skip, so the town is the town as built with nobody in it.
-- This part is the fight: who's in it, their health, the score, where they come back, the loan.
-- Only listed in Career's PARTS while PVP is on: off, nothing requires it and Game.Brawl is nil.
--
--   • Fighters: everyone in the session (Nights.participants), enrolled at the start (and whoever
--     turns up later). Each has Shared.Brawl.Health, in their own Humanoid (MaxHealth is held to
--     it; their Conditioning is back at base: Upgrades.apply). Nobody dies of a brawl's blows: at
--     under 1 health you fall (below), so Round and Wounds never hear of it. Something else
--     killing you outright (onPlayerDied) is a fall all the same, and Round.revive stands you up.
--   • A hit: Brawl.hurt(victim, amount, by?, weapon?), the one way in. Every weapon's line calls it
--     through shot / hit / splash / blast / melee / ram / hazard with its number from Shared.Brawl
--     .Hit or .Blast. A hit from a fallen fighter doesn't land; nothing lands on a fallen or a
--     protected one; and nothing of a fighter's own lands on them (2026-12-16, the owner: "in
--     brawl mode your attacks shouldnt kill you": server/Harm's BRAWL_SPARES_OWN, asked in
--     Brawl.hurt; off, your own blast takes your health as a rival's would).
--   • A fall: limp where you are for Down seconds (Items.ragdoll, kind "Brawl": the client says
--     nothing), a death for you and a kill for whoever did it (nobody, when it was a drop, or
--     your own blast with BRAWL_SPARES_OWN off). Then back on your feet at a spawn point, full
--     health, protected for Shield seconds or until you attack (a gun fired, a swing, a blast
--     or fire of yours landing).
--   • Spawn points (scout): the town's road nodes, the middle of each long stretch of road, and
--     each house's curb and front, kept only on open ground: something to stand on at that height,
--     nothing over it, nothing solid in the way, outside every house's rooms, Apart studs from the
--     next. You come back at one no rival within Sight studs can see, the furthest from all of
--     them (one of the three best, at random); if every point is seen, the furthest.
--   • The loan: every gun (Config.Gear), every tool brought and every pack, vial and bottle at
--     its cap, less Shared.Brawl.Leave, for as long as you're a fighter. Data.hold first (a save
--     meanwhile writes the kit as it was), every attribute it touches kept, and all of them put
--     back exactly at the end (Data.release after). The player attribute Shared.Brawl.Attr is what
--     makes the guns bottomless (Config.endless) and the counts stay (Shared.spend).
--   • The score: player attributes BrawlKills and BrawlDeaths (BrawlBackAt: the server time you're
--     back, while you're down; BrawlSafe: protected), GameState BrawlTarget. Client Career/Brawl
--     draws the board. A fighter's body carries the HpBar tag and attribute (client HealthBars).
--   • The end: a fighter at the count (ctx.brawlOver: Session's truck home), or 7 AM (a day
--     brawl's 7 PM: the same hour of the job's clock).
--     Brawl.verdict is the fade's line. clear() takes everything above off again.
--   • The count (the owner: "also in the brawl mode, you should be able to choose best of how
--     many wins"): a free-for-all on kills, so what's chosen is the kills it goes to, one of
--     Shared.Brawl.Targets (Kills to begin with). The host's alone to pick, on the card before
--     the start (client Career/Session; "Drive" { career = "BrawlTarget", n }, and the number
--     that comes with the start itself: Brawl.choose). Anything off the list is Kills. Kept here
--     for the session, saved nowhere. GameState BrawlTarget is the count, for the card and the
--     scoreboard; BrawlHost the UserId of whoever may change it (the party's host, Round.host;
--     with them gone, the first of the session).
--   • The time of day (Shared's BRAWL_DAY; 2026-12-16, the owner: "also in brawl mode, players
--     should be able to fight in night or day time, right now it's night by default"): the
--     host's other pick on the card, Night or Day (Shared.Brawl.Times; "Drive" { career =
--     "BrawlTime", time }, and the one that comes with the start: Brawl.chooseTime), by the
--     count's rules; anything else is Night. GameState BrawlTime is the pick, for the card;
--     BrawlDay is true while a day brawl runs (set at its start, under the fade out, and gone at
--     its clear, under the fade home): the clients' sky, grade and clock go by it (client
--     Career/Session and Career/World). Here, `daylight` puts the town's lamps out and back.
--     With Shared's BRAWL_WEATHER the pick has more in it (Noon, Dusk): any of them but Night is
--     a day's pick, `picked` says which, and the lamps stay lit for one whose row keeps them, or
--     under a weather dark enough to bring them on (Shared.BrawlWeather's lampsOut: Dusk; a
--     thunderstorm, a hurricane). The weather itself is server Career/BrawlWeather's.
--   • What a brawl passes over elsewhere, each by one line that asks Game.Brawl or reads GameState's
--     CareerBrawl: a blow that knocks a crew member flat (Items' victimInFront, Tools' playerInFront,
--     Packs, Scooter) and the pranks (Trolls.use), the police (Cops.dispatch / alert / alarm), a
--     reload (server and client Gun.reload), gear put down (Storage) and the store (Session), a
--     fall's own harm (Body), and the hurt thought (client Monologue).
--
-- A playtest has one player, so there's a stand-in (Studio only, `night career brawl standin`): a
-- block figure that is a fighter in every table here. It takes each weapon through the same lines
-- a rival's body does (Gun.cast finds it as a "Player": Gun's `owner`), falls, scores for whoever
-- felled it and comes back. It never moves or attacks by itself (`brawl hurt` is its blow).
--
--   • Practice (Config.TestBrawlTargets; 2026-12-17, the owner: "since im testing now with no
--     friends, can you make it so i can enter brawl mode still so i can see the weapons and test
--     it out", "just make it a testing flag"): while a brawl has one player in it and they're a
--     tester, Shared.Brawl.Practice.Count of those stand-ins are out for them as targets
--     ("Target 1"...). Stood on their rings in front of the player once they've arrived; back
--     Practice.Down seconds after a fall, unprotected, where they stood (near the player, when
--     that's further than Practice.Keep from them); moved near the player when left further than
--     Practice.Far behind. Their falls count, but the count ends nothing while they're out. A
--     second player ends it (the targets go, the scores start again); alone again, it's back.
--
-- Studio: `night career brawl <cmd> [arg]`: see Brawl.debug at the foot.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a clone's share of a blow, its swing)
local HpBar = require(ServerScriptService.Server.HpBar)
local Dodge = require(ServerScriptService.Server.Dodge) -- (the dodge roll: no blow lands on a fighter mid-roll)
local Harm = require(ServerScriptService.Server.Harm) -- (a fighter's own blast: nothing to them)
local Weather = require(ReplicatedStorage.Shared.BrawlWeather) -- (which times of day and weathers put the lamps out)

local Brawl = {}

-- What stands in the fight and isn't a fighter (a turret: Career/Turrets sets this at its init;
-- nil without it, BRAWL_TURRETS off): is(x) the thing a model is, list(by) every one that isn't
-- `by`'s as Brawl.rivals lists a fighter, hurt(thing, amount, by, weapon), fires(weapon) whether
-- that's one's own fire, own(owner) the models of `owner`'s.
Brawl.things = nil :: any

local B: any = Shared.Brawl or {} -- (nil with PVP off: this module isn't loaded then)
local HIT: { [string]: number } = B.Hit or {}
local BLAST: { [string]: any } = B.Blast or {}
local STAND_IN_TAG = "BrawlStandIn"
local RIVAL_ATTR = "BrawlRival" -- (on a stand-in's model: server/Gun's `owner` reads it)
local BODY_SLACK = 1.5 -- studs: a body's middle may be this far past a splash's rim

type Fighter = {
	key: Instance, -- the Player, or a stand-in's Model
	player: Player?,
	model: Model?, -- a stand-in's
	name: string,
	kills: number,
	deaths: number,
	down: boolean,
	shield: number, -- os.clock() the protection ends (0: none)
	field: ForceField?,
	serial: number, -- (a fall's: its rise is that fall's only)
	kit: { [string]: { any } }?, -- the loan: every attribute it changed, as it was
	fireAt: number, -- os.clock() a rival's fire last burned them
	frozen: boolean?,
	stood: CFrame?, -- (a stand-in's: where it stood before it fell)
	practice: boolean?, -- (a stand-in that's one of practice's targets)
	slot: number?, -- (...and which: its ring, 1 the nearest)
}

local gs = Net.gameState()
local Game: any = nil
local ctx: any = nil
local map: any = nil
local on = false
local over = false
local fighters: { [Instance]: Fighter } = {}
local spots: { CFrame } = {}
local usedAt: { [number]: number } = {}
local ticking: RBXScriptConnection? = nil
local rng = Random.new()
local goal: number = B.Kills or 10 -- the kills this match goes to (the count: `choose`)
local day = false -- the host's other pick: this session's brawls are by day (`chooseTime`)
local picked = "Night" -- ...and which of B.Times that is (Shared's BRAWL_WEATHER: Noon and Dusk are a day's too)
local sunny = false -- this match is by day (`day` as it stood at its start; GameState BrawlDay)
local hooked = false
-- Practice (the header): its numbers, whether its targets are out, whether the fighters have been
-- stood in the town yet (Brawl.arrive: nothing's put out at base camp), when its line is due and
-- whether it's been said, when it next looks, and Studio's own switch for a session.
local PRACTICE: any = B.Practice
local practising = false
local arrived = false
local readyAt = 0 -- (os.clock() the targets may be stood: Practice.Settle after the arrival)
local sayAt = 0
local said = false
local told = false -- (...and the notice sent: only with PRACTICE.OnBoard off, the board has it)
local lookAt = 0
local practiceOn = true

-- Helpers --------------------------------------------------------------------------------------------

local function sibling(name: string): any
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function find(x: any): Fighter?
	if typeof(x) == "table" then
		return if fighters[x.key] == x then x else nil -- (a fighter already: the part's own calls)
	elseif typeof(x) ~= "Instance" then
		return nil
	end
	local f = fighters[x]
	if f then
		return f
	elseif x:IsA("Model") then
		local p = Players:GetPlayerFromCharacter(x)
		return if p then fighters[p] else nil
	end
	return nil
end

local function body(f: Fighter): Model?
	if f.model then
		return f.model
	end
	return if f.player then f.player.Character else nil
end

local function humOf(f: Fighter): Humanoid?
	local c = body(f)
	return if c then c:FindFirstChildOfClass("Humanoid") else nil
end

local function rootOf(f: Fighter): BasePart?
	local c = body(f)
	local r = if c then c:FindFirstChild("HumanoidRootPart") else nil
	return if r and r:IsA("BasePart") then r else nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Every fighter's body: what a line of sight or a blast's wall check looks past.
local function bodies(): { Instance }
	local list: { Instance } = {}
	for _, f in fighters do
		local c = body(f)
		if c then
			table.insert(list, c)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character and not fighters[p] then
			table.insert(list, p.Character)
		end
	end
	return list
end

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.IgnoreWater = true

-- Something solid between `a` and `b` (the world: not a fighter's body, not a creature).
local function walled(a: Vector3, b: Vector3): boolean
	local d = b - a
	if d.Magnitude < 0.5 then
		return false
	end
	local skip = bodies()
	for _, name in { "Minions", "Flames" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(skip, folder)
		end
	end
	wallParams.FilterDescendantsInstances = skip
	local r = workspace:Raycast(a, d * 0.95, wallParams)
	return r ~= nil
end

local function publish(f: Fighter)
	local k = f.key
	if not k.Parent then
		return
	end
	k:SetAttribute("BrawlKills", f.kills)
	k:SetAttribute("BrawlDeaths", f.deaths)
end

local function bar(f: Fighter)
	local c, h = body(f), humOf(f)
	if c and h then
		HpBar.set(c, if f.down then 0 else h.Health, h.MaxHealth)
	end
end

-- Protected (a ForceField nobody sees: what doesn't come through Brawl.hurt can't touch them
-- either), or not.
local function protect(f: Fighter, yes: boolean)
	local c = body(f)
	if yes then
		if c and not (f.field and f.field.Parent == c) then
			if f.field then
				f.field:Destroy()
			end
			local field = Instance.new("ForceField")
			field.Name = "BrawlField"
			field.Visible = false
			field.Parent = c
			f.field = field
		end
	else
		if f.field then
			f.field:Destroy()
			f.field = nil
		end
		f.shield = 0
	end
	if f.key.Parent then
		f.key:SetAttribute("BrawlSafe", if yes and not f.down then true else nil)
	end
end

-- Full health, the brawl's own.
local function heal(f: Fighter)
	local h = humOf(f)
	if h and h.Health > 0 then
		if h.MaxHealth ~= B.Health then
			h.MaxHealth = B.Health
		end
		h.Health = B.Health
	end
	bar(f)
end

-- The loan -------------------------------------------------------------------------------------------

-- Everything a fighter is handed, each attribute it touches kept as it was first (`kit`).
local function lend(f: Fighter)
	local p = f.player
	if not p or f.kit then
		return
	end
	pcall(Game.Data.hold, p)
	local kit: { [string]: { any } } = {}
	f.kit = kit
	local function keep(attr: string)
		if kit[attr] == nil then
			kit[attr] = { p:GetAttribute(attr) }
		end
	end
	local function set(attr: string, value: any)
		keep(attr)
		if p:GetAttribute(attr) ~= value then
			p:SetAttribute(attr, value)
		end
	end
	-- (Kept, not handed out: the pocket, each belt, cell and magazine, the trolls. None of them
	-- runs down in a brawl, and whatever does is put back.)
	keep(Config.AmmoAttr)
	for _, troll in Config.Shop do
		keep(Config.trollAttr(troll.Id))
	end
	for _, gun in Config.Gear do
		if gun.AmmoAttr then
			keep(gun.AmmoAttr)
		end
		keep(Config.magAttr(gun))
		keep("Lent_" .. gun.Id)
		keep("Test_" .. gun.Id)
		set(Config.gearAttr(gun.Id), true)
		set(Shared.kitAttr(gun.Id), nil) -- (brought)
		set(Shared.outAttr(gun.Id), nil) -- (not lying on some floor)
	end
	for _, g in Shared.Gear do
		local left = B.Leave and B.Leave[g.id] == true
		if g.kind == "consumable" then
			set(Shared.countAttr(g.id), if left then nil else (g.cap or g.pack or 1))
		elseif g.kind == "basic" then
			set(Shared.lostAttr(g.id), nil)
			set(Shared.kitAttr(g.id), nil)
			set(Shared.outAttr(g.id), nil)
		elseif g.kind == "tool" then
			if left then
				set(Shared.kitAttr(g.id), false) -- (at base, theirs or not)
			else
				set(Shared.toolAttr(g.id), true)
				set(Shared.kitAttr(g.id), true)
				set(Shared.outAttr(g.id), nil)
			end
		elseif not left then
			set(Shared.toolAttr(g.id), true) -- (an ability: the lockpick)
		end
	end
	p:SetAttribute(B.Attr, true)
end

-- ...and all of it back exactly as it was.
local function unlend(f: Fighter)
	local p = f.player
	local kit = f.kit
	f.kit = nil
	if not p or not kit then
		return
	end
	if p.Parent then
		p:SetAttribute(B.Attr, nil)
		for attr, was in kit do
			if p:GetAttribute(attr) ~= was[1] then
				p:SetAttribute(attr, was[1])
			end
		end
		-- (Something lent still in their hands: Items.equip puts away what isn't theirs.)
		pcall(Game.Items.equip, p, Game.Items.equipped(p))
	end
	pcall(Game.Data.release, p)
end

-- Spawn points ---------------------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = false
local boxParams = OverlapParams.new()
boxParams.FilterType = Enum.RaycastFilterType.Exclude
boxParams.RespectCanCollide = true

local function inBox(box: BasePart, p: Vector3): boolean
	local l = box.CFrame:PointToObjectSpace(p)
	local h = box.Size / 2
	return math.abs(l.X) <= h.X + 1 and math.abs(l.Z) <= h.Z + 1 and l.Y >= -h.Y - 2 and l.Y <= h.Y + 1
end

local function indoors(p: Vector3): boolean
	for _, house in (map and map.Houses) or {} do
		for _, box in house.inside or {} do
			if typeof(box) == "Instance" and box:IsA("BasePart") and box.Parent and inBox(box, p) then
				return true
			end
		end
	end
	return false
end

-- Somewhere to stand at `p` (a point on the ground, give or take): where your middle would be, or
-- nil when it's no place for it (no ground at that height, water, a slope, a roof or a branch
-- over it, something solid in the way, a room).
local function standAt(p: Vector3): Vector3?
	local skip = bodies()
	groundParams.FilterDescendantsInstances = skip
	local r = workspace:Raycast(p + Vector3.new(0, 60, 0), Vector3.new(0, -90, 0), groundParams)
	if not r or r.Material == Enum.Material.Water or r.Normal.Y < 0.9 or math.abs(r.Position.Y - p.Y) > 2.5 then
		return nil
	end
	local at = r.Position + Vector3.new(0, 3, 0)
	if indoors(at) then
		return nil
	end
	boxParams.FilterDescendantsInstances = skip
	for _, part in
		workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, 0.4, 0)), Vector3.new(5, 5.6, 5), boxParams)
	do
		if part ~= workspace.Terrain then
			return nil
		end
	end
	return at
end

-- The town's open ground, Apart studs between any two (docs: the header).
local function scout(out: any): { CFrame }
	local list: { CFrame } = {}
	local road = if type(out) == "table" and type(out.Road) == "table" then out.Road else {}
	local nodes: { Vector3 } = if type(road.nodes) == "table" then road.nodes else {}
	local middle, n = Vector3.zero, 0
	for _, node in nodes do
		if typeof(node) == "Vector3" then
			middle += node
			n += 1
		end
	end
	middle = if n > 0 then middle / n else Vector3.zero
	local lo, hi = nil, nil
	if type(out) == "table" and type(out.Bounds) == "table" then
		lo, hi = out.Bounds.min, out.Bounds.max
	end
	local function add(p: any)
		if typeof(p) == "CFrame" then
			p = p.Position
		end
		if typeof(p) ~= "Vector3" then
			return
		end
		if typeof(lo) == "Vector3" and typeof(hi) == "Vector3" then
			if p.X < lo.X + 20 or p.X > hi.X - 20 or p.Z < lo.Z + 20 or p.Z > hi.Z - 20 then
				return
			end
		end
		for _, cf in list do
			if (cf.Position - p).Magnitude < B.Apart then
				return
			end
		end
		local at = standAt(p)
		if at then
			local to = flat(middle - at)
			table.insert(list, CFrame.lookAt(at, at + (if to.Magnitude > 1 then to.Unit else Vector3.zAxis)))
		end
	end
	for _, node in nodes do
		add(node)
	end
	for _, link in if type(road.links) == "table" then road.links else {} do
		local a, b = nodes[link[1]], nodes[link[2]]
		if typeof(a) == "Vector3" and typeof(b) == "Vector3" and (a - b).Magnitude > B.Apart * 2 then
			add((a + b) / 2)
		end
	end
	for _, house in if type(out) == "table" and type(out.Houses) == "table" then out.Houses else {} do
		add(house.curb)
		add(house.front)
	end
	if #list == 0 and type(out) == "table" and type(out.Arrive) == "table" then
		for _, cf in out.Arrive do
			table.insert(list, cf)
		end
	end
	return list
end

-- Where every fighter on their feet is, but `f`.
local function others(f: Fighter?): { Vector3 }
	local list = {}
	for _, o in fighters do
		if o ~= f and not o.down then
			local r = rootOf(o)
			if r then
				table.insert(list, r.Position)
			end
		end
	end
	-- (...and where a rival's turrets hang, Career/Turrets: nobody stands up in their sights.)
	for _, t in if Brawl.things then Brawl.things.list(f) else {} do
		table.insert(list, t.root.Position)
	end
	return list
end

-- The spot for `f` to stand up at: its index and frame. `taken`: where others are about to be.
local function spotFor(f: Fighter?, taken: { Vector3 }?): (number?, CFrame?)
	if #spots == 0 then
		return nil, nil
	end
	local rivals = others(f)
	for _, p in taken or {} do
		table.insert(rivals, p)
	end
	local now = os.clock()
	local open: { { i: number, d: number } } = {}
	local seen: { { i: number, d: number } } = {}
	for i, cf in spots do
		local at = cf.Position
		local d, watched = math.huge, false
		for _, p in rivals do
			local gap = (p - at).Magnitude
			d = math.min(d, gap)
			if gap <= B.Sight and not walled(p + Vector3.new(0, 1.5, 0), at + Vector3.new(0, 1.5, 0)) then
				watched = true
			end
		end
		if now - (usedAt[i] or -100) < B.Down then
			d = math.min(d, 1) -- (somebody just stood up here)
		end
		table.insert(if watched then seen else open, { i = i, d = d })
	end
	local pool = if #open > 0 then open else seen
	table.sort(pool, function(a, b)
		return a.d > b.d
	end)
	-- (One of the three furthest, or any at all when there's nobody to be far from.)
	local top = if #rivals == 0 then #pool else math.min(3, #pool)
	local pick = pool[rng:NextInteger(1, top)]
	usedAt[pick.i] = now
	return pick.i, spots[pick.i]
end

-- The fight ------------------------------------------------------------------------------------------

local rise: (f: Fighter, serial: number) -> ()
local practiceBack: (f: Fighter) -> CFrame? -- (where one of practice's targets stands up: below)

-- `f` falls: `by` (if anyone, and not themself) gets the kill. (`wait`: Career/BrawlNuke's, through
-- fellAll: if the kill wins the match, the truck goes home that many seconds on, not at once.)
local function fall(f: Fighter, by: Fighter?, wait: number?)
	if f.down then
		return
	end
	f.down = true
	f.deaths += 1
	f.serial += 1
	local serial = f.serial
	if by and by ~= f then
		by.kills += 1
		publish(by)
	end
	publish(f)
	protect(f, true)
	local lies: number = if f.practice and PRACTICE then PRACTICE.Down else B.Down
	if f.key.Parent then
		f.key:SetAttribute("BrawlBackAt", workspace:GetServerTimeNow() + lies)
	end
	bar(f)
	local h = humOf(f)
	local p = f.player
	if p then
		-- Off whatever they were on or flying, then limp.
		for _, name in { "Packs", "Scooter", "Oxygen", "BrawlRides" } do
			local part = sibling(name)
			if part and typeof(part.onPlayerDied) == "function" then
				pcall(part.onPlayerDied, p)
			end
		end
		if h and h.Health > 0 then
			h.Health = 1
			h.Sit = false
			local limp = Game.Items.ragdoll(p, Vector3.new(0, 4, 0), B.Down, "", "Brawl")
			if not limp then
				f.frozen = true
				pcall(Game.Survivors.freeze, p, true) -- (couldn't go limp: held where they are)
			end
		end
	elseif f.model then
		-- (A stand-in: on its back.)
		if h then
			h.Health = 1
		end
		local cf = f.model:GetPivot()
		f.stood = cf
		f.model:PivotTo(
			CFrame.new(cf.Position - Vector3.new(0, 2.4, 0)) * cf.Rotation * CFrame.Angles(math.rad(90), 0, 0)
		)
	end
	-- (Practice: the count ends nothing while the targets are out. 7 AM does, or the menu.)
	if by and by ~= f and by.kills >= goal and not over and not practising then
		over = true
		if ctx and typeof(ctx.brawlOver) == "function" then
			if wait and wait > 0 then
				task.delay(wait, ctx.brawlOver)
			else
				task.defer(ctx.brawlOver)
			end
		end
		return
	end
	task.delay(lies + 0.15, rise, f, serial)
end

rise = function(f: Fighter, serial: number)
	if not on or over or fighters[f.key] ~= f or f.serial ~= serial or not f.down then
		return
	end
	local cf: CFrame? = nil
	if f.practice then
		cf = practiceBack(f) -- (a target: where it stood, or near whoever it's out for)
	else
		local _, at = spotFor(f)
		cf = at
	end
	local p = f.player
	if p then
		if not p.Parent then
			return
		end
		if f.frozen then
			f.frozen = nil
			pcall(Game.Survivors.freeze, p, false)
		end
		if not Game.Survivors.isAlive(p) then
			-- (Killed outright by something that isn't the brawl's: a fresh body.)
			local to = cf or (p.Character and p.Character:GetPivot()) or CFrame.new()
			local ok, back = pcall(Game.Round.revive, p, to, p:GetAttribute("LivesMax"))
			if not ok or not back or not on or fighters[p] ~= f or f.serial ~= serial then
				return
			end
		elseif cf and p.Character then
			p.Character:PivotTo(cf)
		end
	elseif f.model then
		f.model:PivotTo(cf or f.stood or f.model:GetPivot())
	end
	f.down = false
	f.shield = if f.practice then 0 else os.clock() + B.Shield
	if f.key.Parent then
		f.key:SetAttribute("BrawlBackAt", nil)
	end
	protect(f, not f.practice) -- (a target's there to be hit: nothing protects it)
	heal(f)
end

-- The one way in: `amount` off `victim`'s health, `by`'s doing. True if it landed.
function Brawl.hurt(victim: any, amount: number, by: any?, weapon: string?): boolean
	amount = Clones.scaled(amount, victim, weapon) -- (a clone ring's clone did it: its Share of it)
	local f = find(victim)
	local things = Brawl.things
	local thing = if things and not f then things.is(victim) else nil -- (a turret, Career/Turrets)
	if not on or over or not (f or thing) or not (amount > 0) then
		return false
	end
	local a = if by then find(by) else nil
	if f and a == f and Harm.spares(f.key, f.key) then
		return false -- (their own doing, server/Harm's BRAWL_SPARES_OWN: nothing to them)
	end
	-- (A turret's own fire lands whatever's become of whoever dropped it, and isn't them attacking.)
	local fired = things ~= nil and things.fires(weapon)
	if a and a.down and not fired then
		return false -- (nothing a fallen fighter does lands)
	end
	if a and a ~= f and a.shield > 0 and not fired then
		protect(a, false) -- (you attacked: your own protection's over)
	end
	if not f then
		return things.hurt(thing, amount, by, weapon) -- (its own health: Career/Turrets keeps it)
	end
	if f.down or f.shield > 0 then
		return false
	end
	-- (Mid dodge roll, server/Dodge: nothing lands. But a fall, Brawl.hazard's: a roll doesn't
	-- cancel one.)
	if weapon ~= "Fall" and f.player and Dodge.refuse(f.player, "Brawl " .. (weapon or "blow")) then
		return false
	end
	local h = humOf(f)
	if not h or h.Health <= 0 then
		return false
	end
	local left = h.Health - amount
	if left < 1 then
		fall(f, a)
	else
		h.Health = left
		bar(f)
	end
	return true
end
local hurt = Brawl.hurt

-- Career/BrawlNuke (Shared.BrawlNuke, 2026-12-17, the owner: "it kills everyone"): every fighter
-- on their feet falls at once, `by`'s doing, wherever they are and whatever protects them (the
-- seconds after a fall, a dodge, its being their own). Not through hurt, which spares all three.
-- The others first, a kill of `by`'s each (and the match theirs at the count, as for any kill,
-- though the truck waits `wait` seconds so the blast that won it is seen); then `by`, a death and
-- nobody's kill. `by` nil or gone from the brawl: nobody's kills. Returns who fell, in that order.
function Brawl.fellAll(by: any?, wait: number?): { { key: Instance, name: string, practice: boolean } }
	local fell = {}
	if not on or over then
		return fell
	end
	local a = if by then find(by) else nil
	local list: { Fighter } = {}
	for _, f in fighters do
		if f ~= a and not f.down then
			table.insert(list, f)
		end
	end
	table.sort(list, function(x: Fighter, y: Fighter)
		return x.name < y.name
	end)
	if a and not a.down then
		table.insert(list, a)
	end
	for _, f in list do
		fall(f, a, wait)
		table.insert(fell, { key = f.key, name = f.name, practice = f.practice == true })
	end
	return fell
end

function Brawl.on(): boolean
	return on
end

-- On, and not won yet (Career/Turrets: the turrets go as the last kill lands).
function Brawl.live(): boolean
	return on and not over
end

-- `player` attacked (server/Gun.use: a gun fired): the protection they came back with is over.
function Brawl.attacked(player: Player)
	local f = fighters[player]
	if on and f and f.shield > 0 and not f.down then
		protect(f, false)
	end
end

-- server/Gun.cast: is `inst` (something a shot was told to pass through) a rival of `shooter`'s
-- on their feet? Then it's in the way after all.
function Brawl.solid(inst: Instance, shooter: Player): boolean
	if not on then
		return false
	end
	local f = find(inst)
	return f ~= nil and not f.down and f ~= fighters[shooter]
end

-- server/Gun.resolve: a round of `gun`'s landed on a player (`hit`: Gun.cast's, or a hit made for
-- one: its `who` a Player, a body or a stand-in). `headshot` is Gun's own test. What the round
-- reads as to the clients.
function Brawl.shot(by: Player, hit: any, gun: any, headshot: (Model, BasePart, Vector3) -> boolean): string
	local f = find(hit.who)
	local c = if f then body(f) else nil
	-- (A turret, Career/Turrets: a round's share off it as off a body; it has no head.)
	local thing = not f and Brawl.things ~= nil and Brawl.things.is(hit.who) ~= nil
	if (f and c and f ~= fighters[by]) or thing then
		local amount = HIT[gun.Id] or (tonumber(gun.Damage) or 1) * 10
		if c and typeof(hit.part) == "Instance" and hit.part.Parent and headshot(c, hit.part, hit.position) then
			amount *= B.Head
		end
		-- (What a shot breaks into, Shared's ARSENAL_SPLIT: a fragment's row is its parent's with
		-- its Share of the hit. The Tesla gun's one bolt for a click, TESLA_TAP: B.Tap of a
		-- discharge's.)
		if gun.Fragment then
			amount *= tonumber(gun.Share) or 1
		end
		if gun.Quick then
			amount *= B.Tap or 0.5
		end
		hurt(f or hit.who, math.max(1, math.floor(amount + 0.5)), by, gun.Id)
	end
	return "Body"
end

-- Every fighter on their feet but `by`: { who (what to hand Brawl.hit), model, root }. Empty with
-- no brawl on.
function Brawl.rivals(by: any?): { { who: Instance, model: Model, root: BasePart } }
	local list = {}
	if not on then
		return list
	end
	local a = if by then find(by) else nil
	for _, f in fighters do
		if f ~= a and not f.down then
			local c, r = body(f), rootOf(f)
			if c and r then
				table.insert(list, { who = f.key, model = c, root = r })
			end
		end
	end
	-- (...and every turret that isn't theirs, Career/Turrets: fire, a burst and a swing reach it.)
	for _, t in if Brawl.things then Brawl.things.list(a or by) else {} do
		table.insert(list, t)
	end
	return list
end

-- `weapon`'s share (Shared.Brawl.Hit, × scale) off `who`. A rival's fire burns at most once a tick.
function Brawl.hit(by: any?, who: any, weapon: string, scale: number?): boolean
	local f = find(who)
	local amount = HIT[weapon]
	if not f and amount and Brawl.things and Brawl.things.is(who) then
		return hurt(who, amount * (scale or 1), by, weapon) -- (a turret, Career/Turrets)
	end
	if not f or not amount then
		return false
	end
	if weapon == "Fire" then
		local t = os.clock()
		if t - f.fireAt < 0.24 then
			return false
		end
		f.fireAt = t
	end
	return hurt(f, amount * (scale or 1), by, weapon)
end

-- Something of `by`'s burst at `at`: `weapon`'s share off every rival within `radius` (down to
-- its "<weapon>Rim" at the rim, when it has one), not through a wall. True when a brawl's on.
function Brawl.splash(by: any?, weapon: string, at: Vector3, radius: number, share: number?): boolean
	if not on then
		return false
	end
	local a = if by then find(by) else nil
	if a and a.shield > 0 then
		protect(a, false)
	end
	-- (`share`: a fragment's, Shared's ARSENAL_SPLIT: a shard's burst is that much of a bolt's.)
	local full = (HIT[weapon] or 0) * (share or 1)
	local rim = (HIT[weapon .. "Rim"] or HIT[weapon] or 0) * (share or 1)
	for _, r in Brawl.rivals(by) do
		local d = (r.root.Position - at).Magnitude
		if d <= radius + BODY_SLACK and not (d > 2.5 and walled(at, r.root.Position)) then
			local k = math.clamp(d / math.max(radius, 0.1), 0, 1)
			hurt(r.who, math.floor(full + (rim - full) * k + 0.5), by, weapon)
		end
	end
	return true
end

-- Career/Grenades.explode: a blast at `pos`, `radius` studs to its edge for a player (opts.brawl:
-- which of Shared.Brawl.Blast's it is; a grenade's with none). True when a brawl's on: the blast
-- is the brawl's to count, and Grenades leaves the players to it.
function Brawl.blast(by: any?, pos: Vector3, radius: number, opts: { [string]: any }?): boolean
	if not on then
		return false
	end
	local key = if opts and typeof(opts.brawl) == "string" then opts.brawl else "Grenade"
	local row = BLAST[key] or BLAST.Other or { 100, 0 }
	local core = BLAST.Core or 3
	local a = if by then find(by) else nil
	if a and a.shield > 0 then
		protect(a, false)
	end
	for _, f in fighters do
		local r = rootOf(f)
		if f.down or not r or (key == "Fireball" and f == a) then
			continue
		end
		local d = (r.Position - pos).Magnitude
		if d > radius then
			continue
		end
		local k = math.clamp((d - core) / math.max(radius - core, 0.1), 0, 1)
		local amount = row[1] + (row[2] - row[1]) * k
		if d > core and walled(pos, r.Position) then
			amount *= BLAST.Wall or 0.4
		end
		amount = math.floor(amount + 0.5)
		-- (opts.nokill, Career/Grenades: a car going up with Shared.Vehicles' Wreck.NoKillBrawl on.
		-- Down to a fighter's last health and no further: it never fells them.)
		if opts and opts.nokill == true then
			local h = humOf(f)
			amount = if h then math.min(amount, math.floor(h.Health) - 1) else 0
		end
		hurt(f, amount, by, key)
	end
	-- (And every turret that isn't theirs, Career/Turrets: the same shares, the same wall.)
	for _, t in if Brawl.things then Brawl.things.list(a or by) else {} do
		local d = (t.root.Position - pos).Magnitude
		if d <= radius then
			local k = math.clamp((d - core) / math.max(radius - core, 0.1), 0, 1)
			local wall = if d > core and walled(pos, t.root.Position) then BLAST.Wall or 0.4 else 1
			hurt(t.who, math.floor((row[1] + (row[2] - row[1]) * k) * wall + 0.5), by, key)
		end
	end
	return true
end

-- A swing of `weapon` (the bat, bare hands, the axe) from `root` along `look` (flat): the nearest
-- rival in front within `range`, with nothing solid between, takes it. True if there was one (the
-- swing's spent on them, protected or not).
function Brawl.melee(by: Player, weapon: string, root: BasePart, look: Vector3, range: number): boolean
	if not on then
		return false
	end
	local a = fighters[by]
	if not a or a.down then
		return true -- (a fallen fighter's swing: nothing)
	end
	if a.shield > 0 then
		protect(a, false)
	end
	Clones.swing(by, weapon, root, look, range) -- (a clone ring's clones swing too, each from its place)
	local best, bestD = nil, range
	for _, r in Brawl.rivals(by) do
		local off = r.root.Position - root.Position
		local f = flat(off)
		local facing = if f.Magnitude > 0.1 then look:Dot(f.Unit) else 1
		if off.Magnitude < bestD and facing > 0.35 then
			best, bestD = r, off.Magnitude
		end
	end
	if not best then
		return false
	end
	local head = by.Character and by.Character:FindFirstChild("Head")
	local eye = if head and head:IsA("BasePart") then head.Position else root.Position + Vector3.new(0, 1.5, 0)
	if walled(eye, best.root.Position) then
		return false
	end
	Net.Event:FireAllClients(
		"Sfx",
		"Slap",
		best.root.Position,
		{ Volume = 0.7, PlaybackSpeed = if weapon == "Punch" then 1.05 else 0.6, RollOffMaxDistance = 70 }
	)
	Brawl.hit(by, best.who, weapon)
	return true
end

-- A pack or a scooter into `victim`. True if it counted.
function Brawl.ram(by: Player, victim: any, weapon: string): boolean
	return Brawl.hit(by, victim, weapon)
end

-- Career/Body: `player` fell far enough to be hurt `hp` on a job. In a brawl it comes off the
-- brawl's health and nothing else hears of it. True when it was the brawl's to take.
function Brawl.hazard(player: Player, hp: number): boolean
	local f = fighters[player]
	if not on or not f then
		return false
	end
	hurt(f, hp * (HIT.Fall or 1), nil, "Fall")
	return true
end

-- Who's in it --------------------------------------------------------------------------------------

local function enroll(p: Player): Fighter
	local f: Fighter = {
		key = p,
		player = p,
		name = p.DisplayName,
		kills = 0,
		deaths = 0,
		down = false,
		shield = 0,
		serial = 0,
		fireAt = 0,
	}
	fighters[p] = f
	lend(f)
	heal(f)
	publish(f)
	return f
end

local function drop(f: Fighter)
	fighters[f.key] = nil
	protect(f, false)
	unlend(f)
	local c = body(f)
	if c then
		CollectionService:RemoveTag(c, "HpBar")
		c:SetAttribute("HpBar", nil)
	end
	if f.model then
		f.model:Destroy()
	elseif f.player and f.player.Parent then
		local p = f.player
		if f.frozen then
			pcall(Game.Survivors.freeze, p, false)
		end
		for _, attr in { "BrawlKills", "BrawlDeaths", "BrawlBackAt", "BrawlSafe" } do
			p:SetAttribute(attr, nil)
		end
	end
end

-- Stand-ins and practice -----------------------------------------------------------------------------

-- The stand-in rival (the header): a block figure, anchored, with a Humanoid for its health.
local function buildStandIn(cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "BrawlStandIn"
	local function piece(name: string, size: Vector3, off: Vector3, color: Color3, seen: boolean): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false -- (walked through, and no wall to a weapon's own wall check: as a body isn't)
		p.CanTouch = false
		p.Transparency = if seen then 0 else 1
		p.CFrame = cf * CFrame.new(off)
		p.Parent = m
		return p
	end
	local shirt, skin, legs = Color3.fromRGB(214, 120, 44), Color3.fromRGB(196, 170, 140), Color3.fromRGB(52, 56, 64)
	local root = piece("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, shirt, false)
	piece("Chest", Vector3.new(2, 2, 1), Vector3.zero, shirt, true) -- (a "Torso" the Humanoid would make solid)
	piece("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0), skin, true)
	piece("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), shirt, true)
	piece("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), shirt, true)
	piece("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), legs, true)
	piece("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), legs, true)
	m.PrimaryPart = root
	local h = Instance.new("Humanoid")
	h.EvaluateStateMachine = false -- (or it makes the limbs solid again, whatever they say)
	h.RequiresNeck = false
	h.BreakJointsOnDeath = false
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	h.MaxHealth = B.Health
	h.Health = B.Health
	h.Parent = m
	m:SetAttribute(RIVAL_ATTR, true)
	CollectionService:AddTag(m, STAND_IN_TAG)
	m.Parent = workspace
	return m
end

local function standIns(): { Fighter }
	local list = {}
	for _, f in fighters do
		if f.model then
			table.insert(list, f)
		end
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	return list
end

-- A stand-in at `cf`, a fighter in every table (the header). `slot`: one of practice's targets.
local function standIn(cf: CFrame, name: string, slot: number?): Fighter
	local model = buildStandIn(cf)
	local f: Fighter = {
		key = model,
		model = model,
		name = name,
		kills = 0,
		deaths = 0,
		down = false,
		shield = 0,
		serial = 0,
		fireAt = 0,
		practice = if slot then true else nil,
		slot = slot,
	}
	fighters[model] = f
	model:SetAttribute("BrawlName", f.name)
	publish(f)
	bar(f)
	return f
end

-- A tester, as Shared.Config's testing switches mean it: anyone in Studio, the game's owner on a
-- live server.
local function tester(p: Player): boolean
	return RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and p.UserId == game.CreatorId)
end

-- Whoever practice is for: the one player in the brawl, if there's one only, they're a tester and
-- the flag's on (Config.TestBrawlTargets; `practiceOn`: Studio's own switch for a session).
local function alone(): Fighter?
	if Config.TestBrawlTargets ~= true or not PRACTICE or not practiceOn or not on or over or not arrived then
		return nil
	end
	if os.clock() < readyAt then
		return nil -- (just stood in the town: their body hasn't turned to where they're looking yet)
	end
	local one: Fighter? = nil
	for _, f in fighters do
		if f.player then
			if one then
				return nil
			end
			one = f
		end
	end
	return if one and one.player and tester(one.player) then one else nil
end

local function targets(): { Fighter }
	local list = {}
	for _, f in fighters do
		if f.practice then
			table.insert(list, f)
		end
	end
	table.sort(list, function(a, b)
		return (a.slot or 0) < (b.slot or 0)
	end)
	return list
end

-- Degrees a target's place is turned off where it's wanted, in the order they're tried.
local TURNS = { 0, 25, -25, 50, -50, 80, -80, 115, -115, 150, -150, 180 }

-- Open ground for target `slot` by `who`: on its ring in front of them (the second and third
-- fanned to either side), turned round the ring till there's somewhere to stand, the first of
-- those they can see; with nowhere on the ring, the nearest of the brawl's own spots. `taken`:
-- where the other targets are.
local function near(who: Fighter, slot: number, taken: { Vector3 }): CFrame?
	local root = rootOf(who)
	if not root then
		return nil
	end
	local from = root.Position
	local look = flat(root.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local rings: { number } = PRACTICE.Rings
	local dist = rings[(slot - 1) % #rings + 1]
	local fan = if slot % 3 == 2 then PRACTICE.Fan elseif slot % 3 == 0 then -PRACTICE.Fan else 0
	-- (The ground's height at `p`: the nearest spot's, which is 3 over it. They may be on a roof,
	-- or flying, so their own height says nothing.)
	local function ground(p: Vector3): number
		local best, gap = from.Y - 3, math.huge
		for _, cf in spots do
			local d = flat(cf.Position - p).Magnitude
			if d < gap then
				best, gap = cf.Position.Y - 3, d
			end
		end
		return best
	end
	local function free(at: Vector3): boolean
		for _, p in taken do
			if (p - at).Magnitude < PRACTICE.Apart then
				return false
			end
		end
		return true
	end
	local eye = from + Vector3.new(0, 1.5, 0)
	local unseen: Vector3? = nil
	for _, turn in TURNS do
		local dir = CFrame.Angles(0, math.rad(fan + turn), 0):VectorToWorldSpace(look)
		local p = from + dir * dist
		local at = standAt(Vector3.new(p.X, ground(p), p.Z))
		if at and free(at) then
			if not walled(eye, at + Vector3.new(0, 1.5, 0)) then
				return CFrame.lookAt(at, Vector3.new(from.X, at.Y, from.Z))
			end
			unseen = unseen or at
		end
	end
	if unseen then
		return CFrame.lookAt(unseen, Vector3.new(from.X, unseen.Y, from.Z))
	end
	local best: CFrame?, gap = nil, math.huge
	for _, cf in spots do
		local d = flat(cf.Position - from).Magnitude
		if d >= rings[1] / 2 and d < gap and free(cf.Position) then
			best, gap = cf, d
		end
	end
	if best then
		local to = flat(from - best.Position)
		return if to.Magnitude > 1 then CFrame.lookAt(best.Position, best.Position + to.Unit) else best
	end
	return nil
end

-- Where the other targets are (but `f`), for `near`.
local function elsewhere(f: Fighter?): { Vector3 }
	local list = {}
	for _, o in targets() do
		local r = rootOf(o)
		if o ~= f and r then
			table.insert(list, if o.down and o.stood then o.stood.Position else r.Position)
		end
	end
	return list
end

-- A fallen target's place to stand up: where it stood, or near whoever it's out for when that's
-- further than Practice.Keep from them (they've moved on).
practiceBack = function(f: Fighter): CFrame?
	local who = alone()
	local root = if who then rootOf(who) else nil
	if not who or not root or not f.stood then
		return f.stood
	end
	if flat(f.stood.Position - root.Position).Magnitude <= PRACTICE.Keep then
		return f.stood
	end
	return near(who, f.slot or 1, elsewhere(f)) or f.stood
end

-- What the goal's line says while the targets are out (Session's, at a brawl's start; nil: its own).
function Brawl.goalLine(): string?
	if not practising then
		return nil
	end
	return string.format(
		"Town brawl on your own: targets to shoot at, till %s or the menu (P)",
		if sunny then "7 PM" else "7 AM"
	)
end

-- step's: the targets out while there's one player in it, gone when there isn't (the header).
local function practice(now: number)
	if not PRACTICE then
		return
	end
	local who = alone()
	if not who then
		for _, f in targets() do
			drop(f)
		end
		if practising then
			practising, said, told = false, false, false
			gs:SetAttribute("BrawlPractice", nil)
			local n = 0
			for _, f in fighters do
				n += if f.player then 1 else 0
			end
			if n >= 2 and on and not over then
				-- (Somebody to fight: the match starts here, at nothing each.)
				for _, f in fighters do
					f.kills, f.deaths = 0, 0
					publish(f)
				end
				Game.Nights.notify(nil, "Somebody to fight. The targets are gone and the score starts again.")
				Game.Nights.setGoal(
					string.format("Town brawl: first to %d, or %s", goal, if sunny then "7 PM" else "7 AM")
				)
			end
		end
		return
	end
	if not practising then
		practising = true
		lookAt = 0
		Game.Nights.setGoal(Brawl.goalLine() or "")
		-- (The board's last lines, client Career/Brawl: how many are out. PRACTICE.OnBoard.)
		gs:SetAttribute("BrawlPractice", PRACTICE.Count)
	end
	if not said and now >= sayAt and who.player then
		said = true
	end
	if PRACTICE.OnBoard ~= true and said and not told and who.player then
		told = true
		Game.Nights.notify(
			who.player,
			string.format(
				"Nobody else is in this brawl, so targets are out to shoot at. It runs till %s, or end it from the menu (P).",
				if sunny then "7 PM" else "7 AM"
			)
		)
	end
	if now < lookAt then
		return
	end
	lookAt = now + 1
	-- (All of them out...)
	local have: { [number]: Fighter } = {}
	for _, f in targets() do
		have[f.slot or 0] = f
	end
	for slot = 1, PRACTICE.Count do
		if not have[slot] then
			local cf = near(who, slot, elsewhere(nil))
			if cf then
				have[slot] = standIn(cf, "Target " .. slot, slot)
			end
		end
	end
	-- (...and none left behind.)
	local root = rootOf(who)
	for _, f in have do
		local r = rootOf(f)
		if root and r and f.model and not f.down and flat(r.Position - root.Position).Magnitude > PRACTICE.Far then
			local cf = near(who, f.slot or 1, elsewhere(f))
			if cf then
				f.model:PivotTo(cf)
			end
		end
	end
end

local acc = 0
local function step(dt: number)
	acc += dt
	if acc < 0.2 then
		return
	end
	acc = 0
	if not on then
		return
	end
	local now = os.clock()
	for _, p in Game.Nights.participants() do
		if not fighters[p] and Game.Survivors.isAlive(p) and not over then
			-- (Somebody the start didn't have: in, and out at a point of their own.)
			local f = enroll(p)
			local _, cf = spotFor(f)
			if cf and p.Character then
				p.Character:PivotTo(cf)
			end
		end
	end
	for key, f in fighters do
		if not key.Parent then
			drop(f) -- (they left; a save on the way out wrote the kit as it was: Data.hold)
			continue
		end
		local h = humOf(f)
		if h and h.Health > 0 and h.MaxHealth ~= B.Health then
			h.MaxHealth = B.Health -- (a fresh body: Career/Body puts its Conditioning on)
			h.Health = math.min(h.Health, B.Health)
		end
		if not f.down then
			if f.shield > 0 and now >= f.shield then
				protect(f, false)
			end
			bar(f)
		end
	end
	practice(now)
end

-- The count ------------------------------------------------------------------------------------------

-- Whose it is to pick: the party's host while they're here, else the first of the session.
local function host(): Player?
	local id = Game and Game.Round and Game.Round.host
	local p = if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
	if p then
		return p
	end
	local ok, list = pcall(function()
		return Game.Nights.participants()
	end)
	return if ok and typeof(list) == "table" then list[1] else nil
end

local function tell()
	local h = host()
	gs:SetAttribute("BrawlTarget", goal)
	gs:SetAttribute("BrawlHost", if h then h.UserId else 0)
	gs:SetAttribute("BrawlTime", if not B.Times then nil elseif day then picked else "Night")
end
Brawl.host = host -- (server Career/BrawlWeather: the weather is theirs to pick too)

-- The host's pick: `n` if the card offers it, Shared.Brawl.Kills if it doesn't. False (and
-- nothing changed) when it isn't theirs to make, a match is on, or there's nothing to pick.
function Brawl.choose(player: Player, n: any): boolean
	if on or not B.Targets or host() ~= player then
		tell()
		return false
	end
	goal = if typeof(n) == "number" and table.find(B.Targets, n) then n else B.Kills
	tell()
	return true
end

-- The time of day ------------------------------------------------------------------------------------
-- (Shared's BRAWL_DAY. With it off B.Times is nil: `day` stays false and nothing below runs.)

-- The host's other pick: by day if `t` is "Day" and the card offers it, by night for anything
-- else. False (and nothing changed) by `choose`'s rules: it isn't theirs to make, there's nothing
-- to pick, or a match is on (or on its way out there: GameState CareerBrawl).
-- (Shared's BRAWL_WEATHER: any of B.Times but Night is a day's pick, and `picked` is which.)
function Brawl.chooseTime(player: Player, t: any): boolean
	if on or gs:GetAttribute("CareerBrawl") == true or not B.Times or host() ~= player then
		tell()
		return false
	end
	picked = if typeof(t) == "string" and t ~= "Night" and table.find(B.Times, t) then t else "Night"
	day = picked ~= "Night"
	tell()
	return true
end

-- By day: this match, while one's on; the host's pick for the next, otherwise.
function Brawl.day(): boolean
	return if on then sunny else day
end

-- A lamp's glass that isn't the part its Light is on: a street lamp's and a park lamp's ("Lens"),
-- a house's flood ("FloodLens"), its string of bulbs ("Bulb": one Light for the five), the globe
-- on a gate's pier ("PierLamp"), a shop's sign and the gas station's price board ("LightBox").
local LENSES = { Lens = true, FloodLens = true, Bulb = true, PierLamp = true, LightBox = true }
local UNLIT = Color3.fromRGB(196, 194, 186) -- a lamp's glass with nothing on behind it, in the sun
local NOT_TOWN = { BaseCamp = true, Heist = true, CareerLoot = true } -- (under the root: Career/init's SKIP_COUNT)
-- What `daylight` put out, as it was: { a Light, its Enabled } or { a part, its Material, its Color }.
local dimmed: { { any } } = {}

-- A day brawl's town: every lamp out of doors is out (the street lamps and the park's, porch
-- lamps, floods, the shops' wall packs and posts, a gate's, the fountain's), and the glass that
-- glowed for it is plain glass. Not a fire's (tag FlameLight), and not a room's own
-- (RoomLights.owned: a building's rooms are lit or dark as its kind has them, and their switches
-- work). `false`: every one of them exactly as it was. Run at a day brawl's start and at every
-- clear, and Brawl is the last of Career's PARTS: Demolish, Ram and RoomLights have put their own
-- back first (a lamp knocked down in a day brawl was saved by them as it stood, out), so what's
-- put back here is the last word.
local function daylight(yes: boolean)
	for _, was in dimmed do
		local inst = was[1]
		if inst:IsA("Light") then
			inst.Enabled = was[2]
		else
			inst.Material, inst.Color = was[2], was[3]
		end
	end
	table.clear(dimmed)
	local root = ctx and ctx.root
	if not yes or typeof(root) ~= "Instance" then
		return
	end
	local rooms = sibling("RoomLights")
	local owned: { [Instance]: boolean } = if rooms and typeof(rooms.owned) == "function" then rooms.owned() else {}
	local function dull(p: Instance?)
		if p and p:IsA("BasePart") and p.Material == Enum.Material.Neon and not owned[p] then
			table.insert(dimmed, { p, p.Material, p.Color })
			p.Material = Enum.Material.SmoothPlastic
			p.Color = p.Color:Lerp(UNLIT, 0.75)
		end
	end
	for _, child in root:GetChildren() do
		if NOT_TOWN[child.Name] then
			continue
		end
		for _, d in child:GetDescendants() do
			if d:IsA("Light") then
				if d.Enabled and not owned[d] and not CollectionService:HasTag(d, "FlameLight") then
					table.insert(dimmed, { d, true })
					d.Enabled = false
					dull(d.Parent)
				end
			elseif LENSES[d.Name] then
				dull(d)
			end
		end
	end
end

-- Studio (server Career/BrawlWeather's `weather force`): the time of day changed with a match
-- under way, so each one can be looked at without a restart. The pick, this match's sun and the
-- lamps all follow, as a start with that pick would have left them. Returns the time it is now.
function Brawl.forceTime(t: any): string
	picked = if typeof(t) == "string" and t ~= "Night" and B.Times and table.find(B.Times, t) then t else "Night"
	day = picked ~= "Night"
	if on then
		sunny = day
		gs:SetAttribute("BrawlDay", if sunny then true else nil)
		daylight(sunny and Weather.lampsOut(picked, gs:GetAttribute(Weather.Pick)))
	end
	tell()
	return picked
end

-- The part's hooks ----------------------------------------------------------------------------------

function Brawl.init(game_: any, out_: any?, context: any?)
	Game = game_
	ctx = context
	map = out_
	Game.Brawl = Brawl -- (every weapon's line asks here; nil with PVP off)
	tell()
	if not hooked then
		hooked = true
		-- (Whose the count is to change follows who's here.)
		Players.PlayerAdded:Connect(function()
			task.delay(1, tell)
		end)
		Players.PlayerRemoving:Connect(function()
			task.delay(1, tell)
		end)
	end
end

-- A job's start. Session has set GameState's CareerBrawl if it's this one.
function Brawl.start(out: any?)
	Brawl.clear()
	if gs:GetAttribute("CareerBrawl") ~= true then
		return
	end
	if out then
		map = out
	end
	on, over = true, false
	sunny = day and B.Times ~= nil
	if sunny then
		gs:SetAttribute("BrawlDay", true)
		-- (Lit all the same for a day's pick that keeps its lamps, Dusk, and under a storm.)
		daylight(Weather.lampsOut(picked, gs:GetAttribute(Weather.Pick)))
	end
	table.clear(usedAt)
	spots = scout(map)
	tell()
	pcall(Game.Monster.despawn) -- (the teacher, stood out there waiting for a job: not tonight)
	for _, p in Game.Nights.participants() do
		if Game.Survivors.isAlive(p) then
			enroll(p)
		end
	end
	acc = 0
	ticking = RunService.Heartbeat:Connect(step)
end

-- Session, at a brawl's start: where each of `list` (its participants, in its order) stands
-- first: apart, each as far as can be from those placed before.
function Brawl.arrive(list: { Player }): { CFrame }?
	if on then
		arrived = true -- (practice: from here the fighters are in the town, not at base camp)
		readyAt = os.clock() + (if PRACTICE then PRACTICE.Settle else 0)
		sayAt = os.clock() + (if PRACTICE then PRACTICE.Say else 0)
	end
	if not on or #spots == 0 then
		return nil
	end
	local frames: { CFrame } = {}
	local taken: { Vector3 } = {}
	for i in list do
		local _, cf = spotFor(nil, taken)
		frames[i] = cf or spots[(i - 1) % #spots + 1]
		table.insert(taken, frames[i].Position)
	end
	for _, f in fighters do
		f.shield = os.clock() + B.Shield + 3 -- (the fade's still up: protected till it's well off)
		protect(f, true)
	end
	return frames
end

-- The fighters, the best first: most kills, then fewest deaths.
local function ranked(): { Fighter }
	local list = {}
	for _, f in fighters do
		table.insert(list, f)
	end
	table.sort(list, function(a, b)
		if a.kills ~= b.kills then
			return a.kills > b.kills
		elseif a.deaths ~= b.deaths then
			return a.deaths < b.deaths
		end
		return a.name < b.name
	end)
	return list
end

-- The fade home's line: who won it and by how much (Session puts the title over it).
function Brawl.verdict(why: string?): string
	local list = {}
	for _, f in ranked() do
		if not f.practice then -- (practice's targets aren't in it)
			table.insert(list, f)
		end
	end
	local first, second = list[1], list[2]
	local lead = if why ~= "dawn" then "" elseif sunny then "7:00 PM. " else "7:00 AM. "
	local function kills(n: number): string
		return string.format("%d %s", n, if n == 1 then "kill" else "kills")
	end
	if not first then
		return lead .. "Nobody was in it."
	elseif not second then
		return string.format("%s%s: %s.", lead, first.name, kills(first.kills))
	elseif first.kills == second.kills then
		if first.kills == 0 then
			return lead .. "Nobody landed a thing."
		end
		return string.format("%sA draw: %s and %s, %s each.", lead, first.name, second.name, kills(first.kills))
	end
	return string.format("%s%s wins, %s to %s's %d.", lead, first.name, kills(first.kills), second.name, second.kills)
end

-- 7 AM, a session's end, a town about to be torn down (twice is fine): nobody's a fighter, every
-- loan is back, nothing of it is left on anyone.
function Brawl.clear()
	if ticking then
		ticking:Disconnect()
		ticking = nil
	end
	on, over = false, false
	sunny = false
	practising, arrived, said, told = false, false, false, false
	gs:SetAttribute("BrawlPractice", nil)
	daylight(false)
	gs:SetAttribute("BrawlDay", nil)
	local list = {}
	for _, f in fighters do
		table.insert(list, f)
	end
	for _, f in list do
		drop(f)
	end
	table.clear(fighters)
	table.clear(spots)
end

function Brawl.stop()
	Brawl.clear()
end

function Brawl.reset(_difficulty: any?)
	Brawl.clear()
	goal = B.Kills -- (a new session: the count it starts at)
	day, picked = false, "Night" -- (...and by night)
	tell()
end

-- A "Drive" request with a `career` field (Career's onRequest): an arrow on the card.
function Brawl.onRequest(player: Player, value: { [string]: any }): boolean
	if value.career == "BrawlTarget" then
		Brawl.choose(player, value.n)
		return true
	elseif value.career == "BrawlTime" then
		Brawl.chooseTime(player, value.time)
		return true
	end
	return false
end

-- Killed outright (something that isn't the brawl's): a fall like any other, nobody's kill.
function Brawl.onPlayerDied(player: Player, _pos: any?)
	local f = fighters[player]
	if on and f and not f.down then
		fall(f, nil)
	end
end

function Brawl.onPlayerRespawned(player: Player)
	local f = fighters[player]
	if on and f then
		if f.field and not f.field.Parent then
			f.field = nil
		end
		if f.down or f.shield > 0 then
			protect(f, true)
		end
		bar(f)
	end
end

-- Studio ---------------------------------------------------------------------------------------------

local function round(v: Vector3): string
	return string.format("%.0f, %.0f, %.0f", v.X, v.Y, v.Z)
end

local function describe(f: Fighter, from: Vector3?): { [string]: any }
	local h, r = humOf(f), rootOf(f)
	return {
		Name = f.name,
		Kills = f.kills,
		Deaths = f.deaths,
		Down = f.down,
		Safe = f.shield > 0,
		SafeFor = if f.shield > 0 then math.max(0, math.floor((f.shield - os.clock()) * 10 + 0.5) / 10) else 0,
		Health = if h then math.floor(h.Health * 10 + 0.5) / 10 else nil,
		MaxHealth = if h then h.MaxHealth else nil,
		At = if r then round(r.Position) else nil,
		Away = if r and from then math.floor((r.Position - from).Magnitude + 0.5) else nil,
		HpBar = (function()
			local c = body(f)
			return if c then c:GetAttribute("HpBar") else nil
		end)(),
		Tagged = (function()
			local c = body(f)
			return c ~= nil and CollectionService:HasTag(c, "HpBar")
		end)(),
	}
end

-- `night career brawl <cmd> [arg]` (Studio):
--   start                 the brawl now, from base (Session's `phase brawl`)
--   end                   the truck home now (as a fighter reaching the target does)
--   state                 on, the target, every fighter (score, health, where, protected), the spots
--   spots                 every spawn point: where, and how far from you
--   practice [on|off]    practice's targets (Config.TestBrawlTargets): how it stands, and off or
--                         on for this session (off: a test that wants the town empty)
--   standin [near|far|off]  a stand-in rival 14 studs in front of you (near, the default), at a
--                         spawn point (far), or all of them gone (off)
--   face [head]           turn to the nearest stand-in; returns the look to its middle (or head)
--   use <Item> [head]     <Item> into your hands and one click of it at the nearest stand-in, by
--                         the game's own Items.use (a gun's shot, a swing, a throw)
--   hit <Weapon>          Shared.Brawl.Hit's <Weapon> off the nearest stand-in, as yours
--   blast <Key> [studs]   Grenades.explode as <Key> (Shared.Brawl.Blast's) `studs` from the nearest
--                         stand-in (0: on it), yours
--   hurt <n>              `n` off your own health, the nearest stand-in's doing (it has no weapon)
--   score <n>             your kills set to n
--   target [n]            the count: as the host's arrow on the card would ask for `n` (Brawl.choose),
--                         then the count as it stands and whose it is to change
--   time [night|day|...]  the time of day (any of Shared.Brawl.Times): as the host's arrow on the card would ask for it
--                         (Brawl.chooseTime), then the pick as it stands, whether this match is by
--                         day, and how many lamps and lenses `daylight` has out
--   press <less|more|night|day|start>  the card's own arrows and its button, pressed on your client
--                         (client Career/Session's boardKeys: the request goes out as a click's does)
--   kit                   the loan: how many attributes it holds for you, what a save would write
--                         now (Data.record) and the kit on you
function Brawl.debug(d: { [string]: any })
	if not RunService:IsStudio() then
		return
	end
	d.brawl = function(player: Player, arg: any): any
		local words = string.split(tostring(arg or "state"), " ")
		local cmd, a, b = string.lower(words[1] or ""), words[2], words[3]
		local me = fighters[player]
		local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local from = if myRoot then myRoot.Position else nil
		local function nearest(): Fighter?
			local best, bestD = nil, math.huge
			for _, f in standIns() do
				local r = rootOf(f)
				local gap = if r and from then (r.Position - from).Magnitude else math.huge
				if r and gap <= bestD then
					best, bestD = f, gap
				end
			end
			return best
		end
		if cmd == "start" then
			return d.career(player, "phase", "brawl")
		elseif cmd == "end" then
			if ctx and typeof(ctx.brawlOver) == "function" then
				ctx.brawlOver()
			end
			return "brawl over"
		elseif cmd == "state" then
			local list = {}
			for _, f in ranked() do
				table.insert(list, describe(f, from))
			end
			return {
				On = on,
				Over = over,
				Target = goal,
				Time = gs:GetAttribute("BrawlTime"),
				Day = sunny,
				Host = gs:GetAttribute("BrawlHost"),
				Spots = #spots,
				Fighters = list,
				Flag = gs:GetAttribute("CareerBrawl"),
				Phase = gs:GetAttribute("CareerPhase"),
				Clock = gs:GetAttribute("CareerClock"),
			}
		elseif cmd == "spots" then
			local list = {}
			for i, cf in spots do
				list[i] = string.format(
					"%s · %s",
					round(cf.Position),
					if from then string.format("%.0f away", (cf.Position - from).Magnitude) else "?"
				)
			end
			return list
		elseif cmd == "practice" then
			-- (Config.TestBrawlTargets: Studio's own switch for this session, and how it stands.)
			if a == "on" or a == "off" then
				practiceOn = a == "on"
				lookAt = 0
			end
			local list = {}
			for _, f in targets() do
				local r = rootOf(f)
				table.insert(
					list,
					string.format(
						"%s %s%s, %d falls",
						f.name,
						if r and from then string.format("%.0f away", flat(r.Position - from).Magnitude) else "nowhere",
						if f.down then " (down)" else "",
						f.deaths
					)
				)
			end
			return string.format(
				"practice: the flag %s · this session %s · %s · you're %s · the count %s · %d targets%s",
				tostring(Config.TestBrawlTargets == true),
				if practiceOn then "on" else "off",
				if not on then "no brawl on" elseif arrived then "the fighters are in the town" else "not arrived yet",
				if tester(player) then "a tester" else "no tester",
				if practising then "ends nothing" else string.format("ends it at %d", goal),
				#list,
				if #list > 0 then ": " .. table.concat(list, " | ") else ""
			)
		elseif cmd == "standin" then
			if not on then
				return "standin: no brawl on"
			end
			if a == "off" then
				local n = 0
				for _, f in standIns() do
					drop(f)
					n += 1
				end
				return string.format("standin: %d gone", n)
			end
			local cf: CFrame? = nil
			if a == "far" or not myRoot then
				local _, at = spotFor(nil)
				cf = at
			else
				local look = flat(myRoot.CFrame.LookVector)
				look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
				local dist = tonumber(b) or 14
				local p = myRoot.Position + look * dist
				cf = CFrame.lookAt(p, p - look)
			end
			if not cf then
				return "standin: nowhere to put one"
			end
			local f = standIn(cf, "Stand-in " .. (#standIns() + 1))
			return describe(f, from)
		elseif cmd == "face" or cmd == "use" then
			local target = nearest()
			local c = player.Character
			local head = c and c:FindFirstChild("Head") :: BasePart?
			local tc = target and body(target)
			if not target or not tc or not c or not head or not myRoot then
				return cmd .. ": no stand-in (or no body)"
			end
			local wantHead = (if cmd == "face" then a else b) == "head"
			local part = (if wantHead then tc:FindFirstChild("Head") else tc:FindFirstChild("Chest")) :: BasePart?
			if not part then
				return cmd .. ": the stand-in has no such part"
			end
			local aim = flat(part.Position - myRoot.Position)
			if aim.Magnitude > 0.1 then
				c:PivotTo(CFrame.lookAt(myRoot.Position, myRoot.Position + aim.Unit))
			end
			local look = (part.Position - head.Position).Unit
			if cmd == "face" then
				return { Look = tostring(look), Away = math.floor((part.Position - head.Position).Magnitude * 10) / 10 }
			end
			local item = tostring(a or "")
			local hBefore = humOf(target)
			local before = if hBefore then hBefore.Health else 0
			Game.Items.equip(player, item)
			if Game.Items.equipped(player) ~= item then
				return "use: " .. item .. " isn't on you (in your hands: " .. Game.Items.equipped(player) .. ")"
			end
			Game.Items.use(player, look, head.Position)
			return {
				Used = item,
				Away = math.floor((part.Position - head.Position).Magnitude * 10) / 10,
				Before = before,
				After = if hBefore then hBefore.Health else nil, -- (a round's at once; a swing or a throw lands later)
			}
		elseif cmd == "hit" then
			local target = nearest()
			if not target or not a then
				return "hit: needs a stand-in and a weapon"
			end
			local h = humOf(target)
			local before = if h then h.Health else 0
			local landed = Brawl.hit(player, target.key, a)
			return { Weapon = a, Share = HIT[a], Landed = landed, Before = before, After = if h then h.Health else nil }
		elseif cmd == "blast" then
			local target = nearest()
			local r = target and rootOf(target)
			local G = sibling("Grenades")
			if not target or not r or not G or not a then
				return "blast: needs a stand-in and a key"
			end
			local away = tonumber(b) or 0
			local side = if myRoot then flat(myRoot.Position - r.Position) else Vector3.xAxis
			side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
			local at = r.Position + side * away
			local h = humOf(target)
			local before = if h then h.Health else 0
			local opts: { [string]: any } = { brawl = a }
			if a == "RocketLauncher" then
				opts.scale = 1.25
			elseif a == "PlasmaGrenade" then
				opts.scale = 2
			elseif a == "PlasmaBomb" then
				opts.scale, opts.share, opts.edge = 26 / 12, 1.2, 0.15
			elseif a == "Fireball" then
				opts.scale = Shared.Oxygen.Blast
			end
			G.explode(at, player, opts)
			return { Key = a, Studs = away, Before = before, After = if h then h.Health else nil }
		elseif cmd == "hurt" then
			local n = tonumber(a) or 10
			if not me then
				return "hurt: you're not in a brawl"
			end
			local h = humOf(me)
			local before = if h then h.Health else 0
			local by = nearest()
			local landed = hurt(me, n, if by then by.key else nil, "debug")
			return { Took = n, Landed = landed, Before = before, After = if h then h.Health else nil, Down = me.down }
		elseif cmd == "score" then
			if not me then
				return "score: you're not in a brawl"
			end
			me.kills = math.max(0, math.floor(tonumber(a) or 0))
			publish(me)
			return "kills " .. me.kills
		elseif cmd == "target" then
			local took = if a ~= nil then Brawl.choose(player, tonumber(a)) else nil
			return string.format(
				"target %d · host %s%s",
				goal,
				tostring(gs:GetAttribute("BrawlHost")),
				if took == nil then "" elseif took then " · taken" else " · refused"
			)
		elseif cmd == "time" then
			local want = "Night"
			for _, name in B.Times or {} do
				if a ~= nil and string.lower(name) == string.lower(a) then
					want = name -- (any of the card's: Shared's BRAWL_WEATHER has more than the two)
				end
			end
			local took = if a ~= nil then Brawl.chooseTime(player, want) else nil
			return string.format(
				"time %s · this match by day: %s · %d lamps and lenses out · host %s%s",
				if day then picked else "Night",
				tostring(sunny),
				#dimmed,
				tostring(gs:GetAttribute("BrawlHost")),
				if took == nil then "" elseif took then " · taken" else " · refused"
			)
		elseif cmd == "press" then
			Net.Event:FireClient(player, "CareerJobsKey", a)
			return "press " .. tostring(a)
		elseif cmd == "kit" then
			local held = 0
			for _ in (me and me.kit) or {} do
				held += 1
			end
			local rec = Game.Data.record(player)
			local owned, tools, counts = {}, {}, {}
			for id in rec.Gear do
				table.insert(owned, id)
			end
			for id in rec.Career.Tools do
				table.insert(tools, id)
			end
			for id, n in rec.Career.Counts do
				table.insert(counts, id .. "=" .. n)
			end
			table.sort(owned)
			table.sort(tools)
			table.sort(counts)
			local hands = {}
			for _, item in Config.ItemOrder do
				if Game.Items.has(player, item) then
					table.insert(hands, item)
				end
			end
			return {
				Brawl = player:GetAttribute(B.Attr),
				Held = held,
				SaveGear = table.concat(owned, ","),
				SaveTools = table.concat(tools, ","),
				SaveCounts = table.concat(counts, ","),
				SaveAmmo = rec.Ammo,
				Hotbar = #hands,
				Items = table.concat(hands, ","),
			}
		end
		return "brawl start|end|state|spots|practice [on|off]|standin [near|far|off]|face|use <Item> [head]|hit <Weapon>|blast <Key> [studs]|hurt <n>|score <n>|target [n]|time [night|day]|press <key>|kit"
	end
end

return Brawl
