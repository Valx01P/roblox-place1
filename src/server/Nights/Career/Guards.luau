-- ModuleScript → Server.Nights.Career.Guards
-- Security guards (docs/CAREER.md "P"): a rich home's 1–2, a shop's 3, the jeweller's 4, the
-- mansion's 7, one for each of the building's house.guardRoutes loops (a loop round the grounds
-- when the map gives none) and more by the kind of place: its gun, how many and how tough are
-- one row of SITES below (SITE_KIT). server/Bystanders bodies (scripted: this file moves them) dressed as armed private
-- security: a light grey-blue long-sleeved uniform shirt with SECURITY printed on the chest, back
-- and shoulders, a badge, dark trousers, a navy cap, a duty belt, a radio, a torch, and a pistol
-- (Career/Armed: the players' model, a size up): holstered on the right hip, up in both hands and
-- aimed while he fights (or shoots at a creep); his rounds start at its muzzle.
-- They never go past the building's house.leash, and stand nowhere half in a wall (kit.roomy).
--   Patrol: they walk their loop, stopping to look about at each point.
--   They guard the property, not the street (the lead, 2026-12-13: "they're protecting the
--   property if i get on it, not getting aggroed just because im near them"; Residents' kit.notice,
--   the one witness rule): on it is in the building or on its plot (kit.onPlot), and whoever's
--   off it, on the road or the next lot, however near, is nobody he shouts at, calls in or
--   fights, unless he sees them at a crime. It's by sight alone.
--   Something odd (a camera saw you; one of the few loud sounds on the property: glass, a shot,
--   a blast, an alarm, an axe on a door; a glimpse of you on it, too far off to be sure): "What
--   was that?" (once a while: kit.maySay), they go and look, then search there a while, then back
--   to the loop.
--   Seeing you plainly on the property: "Help!", the pistol comes out and they shoot (2026-12-14,
--   SHOOT_ON_SIGHT: "security guards should try and shoot you once they realize you're on the
--   property, on sight"), and they call it in as they fight (2026-12-15, CALL.On: "they should be
--   trying to call the cops while engaging you in fire"): CALL.After seconds into the fight one of
--   them keys his radio (its static, the mic on his shoulder lit red), still shooting, and
--   CALL.Time seconds on the call's through (Cops.dispatch(house, "guard")) unless you put him
--   down first; then it's a partner's to make, from the start. (Till SHOOT_ON_SIGHT they only
--   came over and kept you in sight, and shot at the armed and the violent: the next paragraph.)
--   They fight whoever they see on the property with a weapon out close to them (a gun within
--   ARMED_GUN, a bat or an axe within ARMED_MELEE) or at violence there (a shot, a blast, a
--   blow), and whoever they see attack anyone of theirs (a guard, a resident), or who attacks
--   them: the pistol comes out and they shoot, hitscan like the police (K's Wounds: about a 30%
--   hit, you survive one), at players in cars too. They chase only as far as the leash, then
--   shoot from its edge. A partner taken down out of their sight they know nothing of.
--   A round takes its gun's own damage off him (TOUGH: about five of the pistol's anywhere or
--   three to the head, ten of the AK-47's; before it, TWO_ROUNDS: two rounds of any gun, or one
--   to the head). The body stays all night. The bat takes two blows: the first
--   knocks him over (STAGGER_TIME), a second within 25 s knocks him out cold for KO_TIME, limp
--   where he fell (the axe, a car or a hard throw does it at once; zip ties hold him for good).
--   Up again he's after whoever did it. He sees you within SIGHT (kit.sightRange), plainly
--   within kit.PLAIN of that, whoever he's fighting within FIGHT_SIGHT; on another floor only by
--   a true line (a stairwell, a balcony), and not as far (kit.FLOOR_SIGHT).
-- No text over anyone's head: voices only (the clients' text-to-speech), and the radio's static.
-- Knocked over, out cold, tied or dead he makes no sound (RADIO_CUT): his radio and his voice
-- stop on every client there and then, and a call he hadn't finished was never made.
--
--   Guards.init(Game, out) · Guards.start(out?) (heist start) · Guards.clear() / stop()
--   Guards.alert(house, pos, player?, why?) -> number   send a building's guards to look (Cameras)
--   Guards.attacked(house, by?, pos?)                   someone attacked the place: hostile to them
--   Guards.has(house) -> boolean                        any guard there still on his feet
--   Guards.view(player) -> string?                      the nearest guard, and what he makes of them
--   Guards.debug(d)                                     night debug: guards [spawn|hostile|calm|aim|holster|
--                                                       ko|list|shoot <gun> [head] [n]|rule tough/cut on/off|rule site [kind]|radio|
--                                                       arm <gun>|fire [sure] [n]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: a round at someone mid-roll goes by)

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)
local HpBar = require(Server.HpBar)
local Residents = require(script.Parent.Residents)
local Armed = require(script.Parent.Armed)
local Police = require(script.Parent.Police) -- (the plated outfit a lab's guards wear: SITES' armor)
local kit = Residents.kit

local Guards = {}

-- Tunables ---------------------------------------------------------------------------------------------

-- Gun hits. 2026-12-13 a person took one bullet; 2026-12-15, the owner: "security guards die in
-- like a bullet, make it like two bullets, unless it's a headshot". Two rounds anywhere, or one
-- to the head (server/Gun says which: Bystanders.shot's `head`). Out cold or tied, one still does
-- it. TWO_ROUNDS = false: one, wherever it lands.
local TWO_ROUNDS = true
-- Tougher (2026-12-18, the owner: "make security guards tougher, they should be able to take
-- more hits from a bullet"). A guard has TOUGH_HP health and a round takes its gun's own number
-- off it (Shared.Config's Guns: Damage, or HeadDamage to the head; a shotgun's row is a pellet's,
-- and each pellet that lands is a round here). With the pistol's 2 and 4 that is five rounds
-- anywhere or three to the head; the AK-47's 1 and 2, ten or five. What reaches him this way
-- with no such number (fire, a blast, a bolt) takes half of him a time, which is what it took
-- before. Out cold or tied, one round still does it; the bat, the axe and a rock are as they
-- were. A round that doesn't kill stops him a moment and thuds (once in FLINCH_GAP seconds: an
-- AK's stream doesn't hold him still). TOUGH = false: two rounds, or one to the head (TWO_ROUNDS).
local TOUGH = true
local TOUGH_HP = 10
local FLINCH_GAP = 1.2
local KO_TIME = 15 -- (knocked out: as a resident's)
local STAGGER_TIME = 2 -- a first bat blow knocks him over this long (a second within 25 s: out)
local WALK = 7
local HURRY = 12
local CHASE = 14.5 -- (a sprint is 20)
local SIGHT = 24 -- (about four bodies end to end: kit.sightRange's light, crouch and dark on top)
local FIGHT_SIGHT = 34 -- whoever he's fighting, he keeps in sight this far
local WITNESS = 30 -- a partner knocked down or shot within this, in sight, is seen
local FOV = 0.1 -- (dot with his facing: about 84 degrees either side)
local FOV_ALERT = -0.35 -- (on edge: most of the way round)
local CLOSE = 9 -- this close he notices you whichever way he faces
local RADIO_AFTER = 4
-- On sight (2026-12-14, the owner: "i changed my mind, security guards should try and shoot you
-- once they realize you're on the property, on sight"): whoever he sees plainly on the property
-- he fights, armed or not, and he still radios it in RADIO_AFTER seconds on. A glimpse is still
-- a look first. false: the day before (the pistol only for a weapon out close to him or
-- violence; anyone else on the property he kept in sight and called in).
local SHOOT_ON_SIGHT = true
local RADIO_GAP = 60
-- The call, made as he fights (2026-12-15, the owner: "it seems like security guards arent calling
-- the cops, they should be trying to call the cops while engaging you in fire"). It was RADIO_AFTER
-- seconds with you in his sight, all at once and with nothing to show for it while the pistol was
-- up; guards went down before that, so no call was ever made. Now the fight itself starts it
-- (After), it takes Time on the radio, you can hear and see it (the static, louder; his shoulder
-- mic lit), and dropping him cuts it off. One guard of a building calls at a time.
-- On = false: the day before (RADIO_AFTER in sight, then at once).
local CALL = { On = true, After = 0.8, Time = 2.6, Lit = Color3.fromRGB(255, 60, 40) }
-- The radio goes quiet with him (2026-12-18, the owner: "i hear they have like some radio
-- chatter, when they're knocked out or dead or zip tied, that radio chatter should instantly
-- end"). The radio's sound is a long recording of voices and static that each client plays
-- whole from his head, so it ran on over a body. Now the moment a guard is knocked over, out
-- cold, tied or dead the clients are told to stop what is playing from him (client
-- Career/People's "hush": the radio's sound and his voice), he carries GuardQuiet while it
-- lasts so nothing new starts there, and he says nothing and keys nothing until he's up. A
-- call he was in the middle of is cut off and doesn't count (no police sent for it, and a
-- partner who makes it starts from the beginning); one already through stays through.
-- RADIO_CUT = false: as it was (the sound plays to its end; the call's rule is CALL's own).
local RADIO_CUT = true
local ARMED_GUN = 30
local ARMED_MELEE = 10
local FIRE_RANGE = 90
local FIRE_GAP = { 1.0, 1.45 }
local DAMAGE = 10 -- (only without K's Wounds)
local LOSE = 6
local SEARCH_TIME = 10
local PAUSE = { 2, 5 }
local TORCH_SHADOWS = true -- (his torch stops at walls: see where it is built)
local THROWN_KO = 40 -- studs/s: a rock this fast to the head puts him down
local GROUP = "CareerGuards"
-- The holstered pistol's turn (Career/Armed's grip frame: barrel -Z, top +Y): barrel down, the top of
-- the slide to the front, the grip out the back of the holster.
local HOLSTER_TURN = CFrame.Angles(-math.pi / 2, 0, 0)
-- Security by the kind of place (2026-12-18, the owner: "toughen up their security more, for the
-- jewelery store they should have aks, the bank should also have guys with aks, obviously these
-- shouldn't be easy marks"; "the mansion house ... should have at least 4 security guards around
-- the perimeter, maybe one or two inside the house, and they have aks"; "a two story science lab
-- ... the security have like energy weapons, the laser rifle, plasma caster, and they have super
-- strong armor"). One row a kind, looked up by the building's `kind` (a shop's is its variant:
-- TechShop, JewelryStore, Boutique), then its `variant`. The order wanted: a house, the shops,
-- the jeweller's, the mansion and the bank, the lab.
--   gun     what they carry (Career/Armed's kinds; its way of firing is GUNS' row below). A list:
--           one each in turn.
--   count   guards at the least. The map gives one a patrol loop (house.guardRoutes); short of
--           `count`, the rest walk loops again from another point, the highest first (a floor
--           indoors stands above the ground outside: the extra men are inside). Never fewer than
--           the map's loops. nil: as the map gives.
--   health  × TOUGH_HP (10: five pistol rounds, ten of the AK-47's).
--   armor   the police's plated outfit of that kind on them (Career/Police.dress: "Super",
--           "Elite", "Prism") in place of the shirt and cap.
-- A kind with no row: the pistol, the map's loops, health × 1.
-- SITE_KIT = false: every guard as before it: the pistol, one a loop, TOUGH_HP.
local SITE_KIT = true
-- `aggro` (AGGRO_EYES; 2026-12-18, the owner: "once you've engaged the security for the new
-- buildings, they should have way better vision to see you and shoot you at a distance, like
-- once they are aggroed"): the studs a guard of that place sees someone his site is after, or
-- whoever he's fighting, whatever the light and however they crouch (a true line and the way he
-- faces still count, and a floor between still shortens it), and the least he'll fire across.
-- Before they're after you they see as any guard (SIGHT). AGGRO_EYES = false: FIGHT_SIGHT and
-- FIRE_RANGE for every guard, as it was.
local AGGRO_EYES = true
-- The prison's own (2026-12-18, the owner: "the guards are much more aware here and see better
-- since its a prison ... the prison is very visible to guards, like a real one, so a guard on
-- the first floor with good aim could in theory shoot you on the third floor"; Neighborhood/
-- Prison, Career/Jail). All four are nil for every other kind, which is then exactly as it was:
--   sight   the studs a guard there sees someone he isn't after yet (SIGHT for everyone else).
--   post    a guard whose round is one point (a tower, the control booth) holds it: he never
--           walks further than this from it, whatever he's seen. `postSight`: his `sight`.
--   open    a floor between him and you doesn't shorten how far he sees: the block is one hall
--           open from the ground to the roof, and only a true line decides.
--   jail    its prisoners are its own business: Career/Jail's `calm` says who is left alone (a
--           prisoner in a cell or walking where prisoners may) and who is shot on sight.
type SiteRow = {
	gun: string | { string },
	count: number?,
	health: number,
	armor: string?,
	aggro: number?,
	sight: number?,
	post: number?,
	postSight: number?,
	open: boolean?,
	jail: boolean?,
}
local SITES: { [string]: SiteRow } = {
	Rich = { gun = "Pistol", health = 1 }, -- 1–2 (the map's)
	TechShop = { gun = "Pistol", count = 3, health = 1.5 }, -- (2 before)
	Boutique = { gun = "Pistol", count = 3, health = 1.5 }, -- (2 before)
	JewelryStore = { gun = "Rifle", count = 4, health = 2 }, -- (2 before) AK-47s
	Mansion = { gun = "Rifle", count = 7, health = 3 }, -- (6 before) five on the grounds, two in the hall
	Bank = { gun = "Rifle", count = 8, health = 3, aggro = 100 },
	Dealership = { gun = "Pistol", count = 2, health = 1.5 }, -- (the night watchmen of Neighborhood/Dealership)
	Hotel = { gun = "Pistol", count = 3, health = 1.5 }, -- (hotel security, Neighborhood/Hotel)
	Casino = { gun = "Rifle", count = 10, health = 3, aggro = 100 }, -- (Neighborhood/Casino: seven routes, the rest walk them again)
	Lab = { gun = { "LaserRifle", "Caster" }, count = 6, health = 6, armor = "Prism", aggro = 120 },
	-- (AK-47s; as many as the map has rounds and posts, one each: Neighborhood/Prison)
	Prison = {
		gun = "Rifle",
		health = 3,
		aggro = 150,
		sight = 60,
		post = 3,
		postSight = 110,
		open = true,
		jail = true,
	},
}
-- How each gun fires. gap: seconds between pulls of the trigger. shot: what the clients draw and
-- play it as (client Career/Cops' SHOT; nil: the pistol's, client Career/People).
--   "round"  one aimed round a pull, a guard's chance (Wounds.hitChance "Guard": 0.30 standing):
--            the first through wounds, the next puts you down (Career/Wounds).
--   "burst"  `burst` rounds a pull, `each` seconds apart, each rolling `share` of that chance
--            (three at 0.7: about one burst in two lands). Only one round of a burst can land,
--            and after any burst's round has landed on someone none can for HIT_GRACE seconds,
--            whoever fires it (the police's rule, Career/CopTiers): one burst wounds, it never
--            wounds and downs, and nobody goes from whole to dead in one.
--   "fan"    the plasma caster (the police's, Career/Prism: its bolts and bursts are that file's
--            own, Prism.launch and Prism.splash): the chamber flares `tell` seconds, then `bolts`
--            green bolts fanned `spread` degrees apart fly at `speed` to where you stood, each
--            bursting for `share` of your max health at its middle, less out to `splash` studs
--            (all three at their middles: 21 of 100). Seen coming, and stepped out of.
local HIT_GRACE = 0.5
local GUNS: { [string]: any } = {
	Pistol = { kind = "round", gap = { 1.0, 1.45 } },
	Rifle = { kind = "burst", gap = { 1.3, 1.8 }, burst = 3, each = 0.11, share = 0.7, shot = "AK" },
	LaserRifle = { kind = "burst", gap = { 1.2, 1.6 }, burst = 3, each = 0.11, share = 0.7, shot = "LaserRifle" },
	Caster = {
		kind = "fan",
		gap = { 3.2, 4.7 },
		shot = "LaserRifle", -- (at a creep: a bolt of light)
		reach = 65,
		tell = 0.35,
		bolts = 3,
		spread = 11,
		speed = 55,
		life = 1.6,
		touch = 2.5,
		splash = 6,
		share = 0.07,
	},
}
-- A long gun put away: across the chest, muzzle down to the left hip (Career/CopTiers' own two:
-- on a shirt, and across a front plate).
local SLING_SHIRT =
	CFrame.fromMatrix(Vector3.new(0.48, -0.36, -0.7), Vector3.new(0, 0, -1), Vector3.new(0.643, 0.766, 0))
local SLING_PLATE =
	CFrame.fromMatrix(Vector3.new(0.5, -0.55, -1.12), Vector3.new(0, 0, -1), Vector3.new(0.643, 0.766, 0))
local COUNTS: { [string]: { number } } = {
	TechShop = { 2, 2 },
	JewelryStore = { 2, 2 },
	Boutique = { 2, 2 },
	Rich = { 1, 2 },
	Mansion = { 5, 6 },
}

-- Everyone in a building (not the police, not a monster) has two lines and only these: seen
-- you plainly, "Help!"; a glimpse of you or a loud noise, "What was that?". Each once, then not
-- again from him for Residents' LINE_COOLDOWN (kit.maySay; "Help!" at once from one who's been
-- knocked down and is up again). The radio call is its static, the fight and the search are silent.
local HEY = { "Help!" }
local WHAT = { "What was that?" }

-- Private security, not a shadow: a light grey-blue uniform shirt with long sleeves, navy patches
-- and cap, dark trousers, a black duty belt.
local SHIRT = Color3.fromRGB(178, 194, 212)
local SHIRT_SEAM = Color3.fromRGB(150, 166, 188) -- (the placket, the pocket flaps)
local NAVY = Color3.fromRGB(28, 34, 54)
local TROUSERS = Color3.fromRGB(36, 40, 50)
local BLACK = Color3.fromRGB(16, 16, 18)
local SILVER = Color3.fromRGB(178, 180, 186)
local LETTERS = Color3.fromRGB(236, 238, 242)

-- Natural skin: peach through light to dark brown.
local SKINS = {
	Color3.fromRGB(202, 128, 104),
	Color3.fromRGB(176, 110, 82),
	Color3.fromRGB(140, 90, 62),
	Color3.fromRGB(108, 68, 44),
}
local FACES = { 144075659, 7074764 }
local HAIR: { number | false } = { 4637254498, false } -- (short hair under the cap, or none)

local function looks(): { any }
	local out = {}
	for i, skin in SKINS do
		local hair = HAIR[(i - 1) % #HAIR + 1]
		table.insert(out, {
			face = FACES[(i - 1) % #FACES + 1],
			hair = if hair then hair else nil,
			skin = skin,
			torso = SHIRT,
			sleeves = SHIRT,
			legs = TROUSERS,
		})
	end
	return out
end
local LOOKS = looks()

-- State ----------------------------------------------------------------------------------------------

type Site = {
	house: any,
	leash: { center: Vector3, radius: number }?,
	guards: { any },
	hostile: { [Player]: boolean },
	radioedAt: number,
	caller: any?, -- (the guard on the radio right now: CALL)
}

type Guard = {
	site: Site,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	head: BasePart?,
	walker: any,
	route: { Vector3 },
	ri: number,
	state: string, -- Patrol | Pause | Investigate | Search | Return | Watch | Fight | Down | Out | Tied | Dead
	hp: number,
	max: number, -- (the health he started with: TOUGH)
	tough: boolean, -- (spawned under TOUGH: a round is its gun's damage)
	flinchAt: number, -- (when a round last stopped him a moment)
	target: Player?,
	lastSeenAt: number,
	lastSeenPos: Vector3?,
	watch: number,
	goal: Vector3?,
	pauseUntil: number,
	searchUntil: number,
	nextTurn: number,
	nextShot: number,
	nextLine: number,
	holdUntil: number,
	radioUntil: number,
	fightAt: number, -- (when the fight he's in began: CALL)
	callAt: number?, -- (on the radio: when the call's through)
	mic: BasePart?, -- (his shoulder mic: lit while he's on it)
	bonkedBy: Player?,
	drawn: boolean, -- (the pistol out: Career/Armed holds it up)
	seen: Player?, -- (whoever he can plainly see that's his business: `sees`' "help")
	seenPos: Vector3?,
	seenD: number,
	glimpse: Vector3?, -- (where someone too far off to be sure of is, with nobody plainly seen)
	nextGlance: number, -- (the next time a glimpse sends him to look)
	voice: { [string]: any },
	gun: string, -- (Career/Armed's kind: SITES)
	spec: any, -- (GUNS' row for it)
	armor: string?,
	shots: number, -- (for `career guards list`)
	hits: number,
	last: string?,
	sureUntil: number, -- (career guards fire sure: his rounds land, the burst's rule aside)
	hold: { center: Vector3, radius: number }?, -- (SITES' `post`: the spot he never leaves)
}

local Game: any = nil
local started = false
local map: any = nil
local sites: { Site } = {}
local byModel: { [Model]: Guard } = {}
local token = 0
local spawnedAt = -100
local rng = Random.new()
local landedAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- (HIT_GRACE)

local flat = kit.flat

local asKind: string? = nil -- (career guards rule site <kind>: every building's row is that kind's)
local function rowOf(house: any): SiteRow?
	if not SITE_KIT then
		return nil
	end
	return SITES[asKind or tostring(house.kind)] or SITES[tostring(house.variant)]
end

-- The gun a round came from: one fired from something that isn't in their hands (server/Gun's
-- `mounted`: the stolen helicopter's pods), else what `by` holds. nil: no gun (fire, a blast).
local asGun: any = nil -- (career guards shoot: the gun its rounds are)
local function gunOf(by: Player?): any?
	if asGun then
		return asGun
	end
	local mounted = Game and Game.Gun and Game.Gun.mounted
	if type(mounted) == "table" then
		return mounted
	end
	local equipped = Game and Game.Items and Game.Items.equipped
	if by and typeof(equipped) == "function" then
		local ok, id = pcall(equipped, by)
		if ok then
			return Config.Guns[tostring(id)]
		end
	end
	return nil
end

-- What a round takes off a guard with `max` health (TOUGH).
local function roundDamage(max: number, by: Player?, head: boolean): number
	local gun = gunOf(by)
	local d = if gun then (if head then gun.HeadDamage or gun.Damage else gun.Damage) else nil
	if type(d) ~= "number" or d <= 0 then
		return max / 2 -- (not a gun's round: half of him, as it was)
	end
	return d
end

local function siteOf(house: any): Site?
	if house == nil then
		return nil
	end
	for _, s in sites do
		if s.house == house or (type(house) == "string" and s.house.id == house) then
			return s
		end
	end
	return nil
end

-- Dressing up -----------------------------------------------------------------------------------------

local function bit(
	model: Model,
	onto: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part?
	local base = model:FindFirstChild(onto) :: BasePart?
	if not base then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = "Dress"
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.Color = color
	p.Material = material or Enum.Material.Fabric
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = base.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = base
	w.Part1 = p
	w.Parent = p
	p.Parent = base
	return p
end

-- Printed on a patch's face (lit like the cloth: no glow, nothing floating).
local function letters(part: Part?, face: Enum.NormalId, text: string)
	if not part then
		return
	end
	local g = Instance.new("SurfaceGui")
	g.Name = "Print"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 220
	g.LightInfluence = 1
	g.MaxDistance = 90
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(0.92, 0.8)
	l.Position = UDim2.fromScale(0.04, 0.1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBlack
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = LETTERS
	l.Parent = g
	g.Parent = part
end

local function uniform(m: Model, long: boolean?)
	-- A navy cap, a silver badge, SECURITY on the chest, the back and both shoulders, navy
	-- epaulettes, black shoes, a duty belt (buckle, pouches, radio) with the pistol holstered on the
	-- right hip, a radio mic on the left shoulder, and a torch shining where he looks.
	local head = m:FindFirstChild("Head") :: BasePart?
	local ut = m:FindFirstChild("UpperTorso") :: BasePart?
	local lt = m:FindFirstChild("LowerTorso") :: BasePart?
	if head then
		local hs = head.Size
		local d = math.max(hs.X, hs.Z) + 0.06
		local ninety = CFrame.Angles(0, 0, math.rad(90))
		bit(
			m,
			"Head",
			Vector3.new(0.34, d, d),
			CFrame.new(0, hs.Y / 2 - 0.08, 0.02) * ninety,
			NAVY,
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
		bit(
			m,
			"Head",
			Vector3.new(0.08, d * 0.8, d * 0.8),
			CFrame.new(0, hs.Y / 2 + 0.12, 0.02) * ninety,
			NAVY,
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
		bit(
			m,
			"Head",
			Vector3.new(hs.X * 0.85, 0.06, 0.52),
			CFrame.new(0, hs.Y / 2 - 0.22, -(hs.Z / 2 + 0.2)) * CFrame.Angles(math.rad(-8), 0, 0),
			NAVY
		)
	end
	if ut then
		local s = ut.Size
		local front, back = -(s.Z / 2 + 0.02), s.Z / 2 + 0.02
		bit(m, "UpperTorso", Vector3.new(0.06, s.Y * 0.9, 0.03), CFrame.new(0, -0.02, -(s.Z / 2 + 0.005)), SHIRT_SEAM)
		for _, side in { -1, 1 } do
			bit(m, "UpperTorso", Vector3.new(0.5, 0.07, 0.04), CFrame.new(side * 0.45, 0.2, front), SHIRT_SEAM) -- pocket flap
			bit(
				m,
				"UpperTorso",
				Vector3.new(0.5, 0.05, s.Z * 0.92),
				CFrame.new(side * (s.X / 2 - 0.28), s.Y / 2 + 0.02, 0),
				NAVY
			) -- epaulette
		end
		bit(m, "UpperTorso", Vector3.new(0.24, 0.3, 0.05), CFrame.new(-0.45, 0.42, front), SILVER, Enum.Material.Metal)
		letters(
			bit(m, "UpperTorso", Vector3.new(0.66, 0.2, 0.05), CFrame.new(0.45, 0.46, front), NAVY),
			Enum.NormalId.Front,
			"SECURITY"
		)
		letters(
			bit(m, "UpperTorso", Vector3.new(1.5, 0.36, 0.05), CFrame.new(0, 0.42, back), NAVY),
			Enum.NormalId.Back,
			"SECURITY"
		)
		-- The radio's mic on the left shoulder (his left hand goes to it: the "radio" pose).
		local mic = bit(
			m,
			"UpperTorso",
			Vector3.new(0.2, 0.3, 0.12),
			CFrame.new(-0.6, 0.48, -(s.Z / 2 + 0.07)),
			BLACK,
			Enum.Material.SmoothPlastic
		)
		if mic then
			mic.Name = "RadioMic" -- (lit while he's on it in a fight: CALL)
		end
	end
	for _, arm in { "LeftUpperArm", "RightUpperArm" } do
		local a = m:FindFirstChild(arm) :: BasePart?
		if a then
			local side = if arm == "LeftUpperArm" then -1 else 1
			letters(
				bit(m, arm, Vector3.new(0.05, 0.36, 0.44), CFrame.new(side * (a.Size.X / 2 + 0.02), 0.18, 0), NAVY),
				if side < 0 then Enum.NormalId.Left else Enum.NormalId.Right,
				"SECURITY"
			)
		end
	end
	for _, foot in { "LeftFoot", "RightFoot" } do
		local f = m:FindFirstChild(foot)
		if f and f:IsA("BasePart") then
			f.Color = BLACK -- (shoes)
		end
	end
	if lt then
		local s = lt.Size
		local plastic = Enum.Material.SmoothPlastic
		bit(m, "LowerTorso", Vector3.new(s.X + 0.1, 0.3, s.Z + 0.1), CFrame.new(0, 0.06, 0), BLACK, plastic)
		bit(
			m,
			"LowerTorso",
			Vector3.new(0.3, 0.2, 0.04),
			CFrame.new(0, 0.06, -(s.Z / 2 + 0.07)),
			SILVER,
			Enum.Material.Metal
		)
		bit(m, "LowerTorso", Vector3.new(0.3, 0.3, 0.14), CFrame.new(-0.45, -0.06, -(s.Z / 2 + 0.1)), BLACK, plastic) -- magazines
		bit(m, "LowerTorso", Vector3.new(0.3, 0.24, 0.16), CFrame.new(-0.5, -0.02, s.Z / 2 + 0.1), BLACK, plastic) -- cuffs
		bit(
			m,
			"LowerTorso",
			Vector3.new(0.24, 0.38, 0.14),
			CFrame.new(-(s.X / 2 - 0.12), -0.12, s.Z / 2 + 0.1),
			BLACK,
			plastic
		) -- radio
		-- The holster at the right hip (the pistol goes in it barrel down: spawnGuard, HOLSTER_TURN).
		-- (A long gun is slung across the chest: no holster.)
		local holster = if long
			then nil
			else bit(
				m,
				"LowerTorso",
				Vector3.new(0.3, 0.72, 0.5),
				CFrame.new(s.X / 2 + 0.06, -0.2, 0),
				BLACK,
				plastic
			)
		if holster then
			holster.Name = "Holster"
		end
	end
	if head then
		local torch = Instance.new("SpotLight")
		torch.Name = "Torch"
		torch.Face = Enum.NormalId.Front
		torch.Range = 40
		torch.Angle = 32
		torch.Brightness = 1.6
		torch.Color = Color3.fromRGB(255, 244, 222)
		-- 2026-12-14, the owner: "sometimes i see security guard flash light going thru walls". A
		-- light without shadows stops at nothing: tried with a still copy of a guard, a wall 9
		-- studs ahead of him and a screen 8 studs behind it, the beam's disc was on both. With
		-- shadows it is on the wall alone, and his own head and cap don't block it (the light
		-- starts at the head's middle). TORCH_SHADOWS = false: through walls, as it was.
		torch.Shadows = TORCH_SHADOWS
		torch.Parent = head
	end
end

-- Plated (SITES' armor): the police's plated outfit of that kind (Career/Police: helmet, plate
-- carrier, pauldrons, leg plates, a torch), with SECURITY on the pack and a radio mic on the
-- collar. No shirt, cap or holster under it.
local function plated(kind: string): (Model) -> ()
	local dress = Police.dress(kind, 1)
	return function(m: Model)
		dress(m)
		letters(
			bit(m, "UpperTorso", Vector3.new(1.4, 0.34, 0.05), CFrame.new(0, 0.5, 1.61), NAVY),
			Enum.NormalId.Back,
			"SECURITY"
		)
		local mic = bit(
			m,
			"UpperTorso",
			Vector3.new(0.2, 0.3, 0.12),
			CFrame.new(-0.7, 0.66, -0.84),
			BLACK,
			Enum.Material.SmoothPlastic
		)
		if mic then
			mic.Name = "RadioMic"
		end
	end
end

-- His gun on him, put away: the pistol in the holster, a long gun slung (SITES' gun).
local function arm(g: Guard, gun: string)
	local model = g.model
	local ok
	if gun == "Pistol" then
		local lt = model:FindFirstChild("LowerTorso")
		local half = if lt and lt:IsA("BasePart") then lt.Size.X / 2 else 1
		ok = Armed.equip(model, "Pistol", { part = "LowerTorso", at = CFrame.new(half, 0.3, 0.42) * HOLSTER_TURN })
	else
		ok = Armed.equip(model, gun, { part = "UpperTorso", at = if g.armor then SLING_PLATE else SLING_SHIRT })
		if ok and gun == "LaserRifle" then
			local lasers = kit.part("Lasers")
			if lasers and type(lasers.tint) == "function" then
				pcall(lasers.tint, model) -- (its lit parts the police laser's red)
			end
		end
	end
	g.gun = gun
	g.spec = GUNS[gun] or GUNS.Pistol
	g.drawn = false
	model:SetAttribute("GuardGun", gun)
end

-- The pistol out (up in both hands, Career/Armed) or away (in the holster). Down, it stays as he
-- fell; pose puts it right once he's up.
local function draw(g: Guard, on: boolean)
	g.drawn = on
	Armed.aim(g.model, on)
end

local function pose(g: Guard, t: number)
	if g.state == "Out" or g.state == "Down" or g.state == "Dead" or g.state == "Tied" then
		return
	end
	kit.pose(g.model, { radio = t < g.radioUntil and not g.drawn })
	Armed.aim(g.model, g.drawn) -- (up again after a fall: as it should be)
end

-- His pistol up and aimed at `at`, and where the round starts: its muzzle, or in front of his
-- face when the muzzle's through a wall from his eyes (he's up against one).
local function muzzle(g: Guard, at: Vector3): Vector3
	if not g.drawn then
		draw(g, true)
	end
	Armed.aim(g.model, true, at)
	local eye = (g.head or g.root).Position
	local tip = Armed.muzzle(g.model)
	if tip and kit.clearLine(eye, tip, { g.model }) then
		return tip
	end
	return eye + g.root.CFrame.LookVector * 0.8
end

-- Voice ------------------------------------------------------------------------------------------------

-- Down, out, tied or dead: no voice, no radio (RADIO_CUT).
local function mute(g: Guard): boolean
	local s = g.state
	return RADIO_CUT and (s == "Down" or s == "Out" or s == "Tied" or s == "Dead")
end

-- What's playing from him stops on every client, and nothing more starts while he's so.
local function hush(g: Guard)
	if RADIO_CUT and g.model.Parent then
		g.model:SetAttribute("GuardQuiet", true)
		Net.Event:FireAllClients("CareerPeople", "hush", g.model)
	end
end

local function unhush(g: Guard)
	if g.model:GetAttribute("GuardQuiet") then
		g.model:SetAttribute("GuardQuiet", nil)
	end
end

local function line(g: Guard, list: { string }, t: number, gap: number?)
	if mute(g) then
		return
	end
	-- (Each line once, then not again from him for a while, whatever sets him off: kit.maySay.)
	if t < g.nextLine or not kit.maySay(g, if list == WHAT then "what" else "help", g.site.house, t) then
		return
	end
	g.nextLine = t + (gap or 6)
	kit.say(g.head or g.root, list[rng:NextInteger(1, #list)], g.voice)
end

-- Shooting ----------------------------------------------------------------------------------------

-- (Only without K's Wounds: plain damage, as the police did before.)
local function hurt(player: Player, from: Vector3)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or player:GetAttribute("Hidden") or player:GetAttribute("InCutscene") then
		return
	end
	if Dodge.refuse(player, "Round") then
		return -- (mid dodge roll, server/Dodge)
	end
	if h.Health <= DAMAGE then
		Net.Event:FireClient(player, "Card", "SHOT", "Security got you.", 3)
		Net.Event:FireAllClients("Feed", player.DisplayName .. " was shot by a security guard.")
		player:SetAttribute("DeathCause", "Shot by a guard")
	end
	Net.Event:FireClient(player, "Bitten", from, DAMAGE)
	h:TakeDamage(DAMAGE)
end

-- The chance a shot from `from` lands (K's Wounds.hitChance, else the same sums).
local function hitChance(from: Vector3, player: Player, aim: Vector3): number
	local wounds = kit.part("Wounds")
	if wounds and type(wounds.hitChance) == "function" then
		local ok, p = pcall(wounds.hitChance, from, player, "Guard")
		if ok and type(p) == "number" then
			return p
		end
	end
	local d = (aim - from).Magnitude
	local p = 0.3
	if d < 15 then
		p = math.min(p * 1.3, 0.45)
	elseif d > 70 then
		p *= 0.6
	end
	if player:GetAttribute("Sprinting") then
		p *= 0.7
	end
	return p
end

local fireParams = RaycastParams.new()
fireParams.FilterType = Enum.RaycastFilterType.Exclude
fireParams.IgnoreWater = true

-- A round of his drawn and heard: his gun's own (GUNS' shot: client Career/Cops), else the pistol's.
local function report(g: Guard, from: Vector3, to: Vector3, hit: boolean)
	local as = g.spec.shot
	if as then
		Net.Event:FireAllClients("CareerCops", "shot", from, to, hit, as)
	else
		Net.Event:FireAllClients("CareerPeople", "shot", from, to, hit)
	end
end

-- One round at `target`. `w`: a burst's row (its share of the chance, HIT_GRACE); `dry`: it can't
-- land (a round of the burst already has); `soft`: no noise of its own (one a burst). True when
-- it landed on them.
local function fire(g: Guard, target: Player, w: any?, dry: boolean?, soft: boolean?): boolean
	local r = kit.rootOf(target)
	if not r or g.state == "Dead" or not g.model.Parent or target:GetAttribute("CareerDowned") then
		return false -- (never at the downed: like the police, he leaves them be)
	end
	local aim = r.Position + Vector3.new(0, 0.8, 0)
	local from = muzzle(g, aim)
	local car = kit.vehicleOf(target)
	local extra: { Instance } = { g.model }
	if car then
		table.insert(extra, car) -- (in a car you're not safe: they aim at the seated body)
	end
	local seen = kit.clearLine(from, aim, extra)
	local now = os.clock()
	local hit = seen
		and not dry
		and (now < g.sureUntil or rng:NextNumber() < hitChance(from, target, aim) * (if w then w.share or 1 else 1))
	if hit and w and now - (landedAt[target] or -10) < HIT_GRACE then
		hit = false -- (a burst's round landed on them a moment ago: not another yet)
	end
	g.shots += 1
	local to = aim
	if not hit then
		-- (A miss goes past: somewhere near them, into whatever's behind.)
		local dist = (aim - from).Magnitude
		local spread = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.4, 1), rng:NextNumber(-1, 1))
			* (2 + dist * 0.06)
		local dir = (aim + spread - from).Unit
		fireParams.FilterDescendantsInstances = kit.blockers({ g.model })
		local ray = workspace:Raycast(from, dir * FIRE_RANGE * 1.3, fireParams)
		to = if ray then ray.Position else from + dir * FIRE_RANGE * 1.3
	end
	report(g, from, to, hit)
	if Game and Game.Noise and not soft then
		Game.Noise.emit(from, 220, "Gunshot", nil)
	end
	local what = "missed"
	if hit then
		what = "landed"
		local wounds = kit.part("Wounds")
		if wounds and type(wounds.shot) == "function" then
			local ok, res = pcall(wounds.shot, target, from, "Shot by a guard")
			if not ok then
				warn("[Guards] Wounds.shot:", res)
				hurt(target, from)
			else
				what = tostring(res)
			end
		else
			hurt(target, from)
		end
		if what ~= "Dodged" and what ~= "None" then
			landedAt[target] = now
			g.hits += 1
		else
			hit = false
		end
	end
	g.last = string.format("%s at %.0f studs: %s", g.gun, (aim - from).Magnitude, what)
	return hit
end

-- Still after `target`, on his feet.
local function fighting(g: Guard, target: Player): boolean
	return g.state == "Fight" and g.target == target and g.model.Parent ~= nil
end

-- A burst: `burst` rounds, `each` apart; once one has landed the rest go by.
local function volley(g: Guard, target: Player, w: any, forced: boolean?)
	task.spawn(function()
		local landed = false
		for i = 1, w.burst do
			if not forced and not fighting(g, target) then
				return
			end
			if g.state == "Dead" or g.state == "Out" or g.state == "Down" or g.state == "Tied" then
				return
			end
			local r = kit.rootOf(target)
			if r then
				kit.face(g.root, r.Position)
			end
			if fire(g, target, w, landed, i > 1) then
				landed = true
			end
			if i < w.burst then
				task.wait(w.each)
			end
		end
	end)
end

-- The plasma caster: the tell, then its fan of bolts (Career/Prism's own, in the air and bursting).
local function fan(g: Guard, target: Player, w: any, forced: boolean?)
	local prism = kit.part("Prism")
	if not prism or type(prism.launch) ~= "function" or type(prism.splash) ~= "function" then
		fire(g, target) -- (no such file: a plain round)
		return
	end
	local r0 = kit.rootOf(target)
	if not r0 then
		return
	end
	muzzle(g, r0.Position)
	Net.Event:FireAllClients("CareerEnergy", "flare", g.model, w.tell, "plasma")
	task.delay(w.tell, function()
		if not forced and not fighting(g, target) then
			return
		end
		local r = kit.rootOf(target)
		if not r or not g.model.Parent or Bystanders.isDown(g.model) or target:GetAttribute("CareerDowned") then
			return
		end
		local aim = r.Position
		kit.face(g.root, aim)
		local from = muzzle(g, aim)
		local off = aim - from
		local dir = if off.Magnitude > 0.5 then off.Unit else g.root.CFrame.LookVector
		if Game and Game.Noise then
			Game.Noise.emit(from, 220, "Gunshot", nil)
		end
		g.shots += w.bolts
		g.last = string.format("%s at %.0f studs: %d bolts", g.gun, off.Magnitude, w.bolts)
		for i = 1, w.bolts do
			local yaw = math.rad((i - (w.bolts + 1) / 2) * w.spread + rng:NextNumber(-2, 2))
			local ok, err = pcall(prism.launch, from, CFrame.Angles(0, yaw, 0):VectorToWorldSpace(dir) * w.speed, {
				life = w.life,
				touch = w.touch,
				look = "plasma",
				onEnd = function(pos: Vector3, met: Player?)
					if met then
						g.hits += 1
					end
					prism.splash(pos, w.splash, w.share, "plasma")
				end,
			})
			if not ok then
				warn("[Guards] the caster:", err)
				return
			end
		end
	end)
end

-- A pull of his trigger at `target`, his gun's own way (GUNS).
local function trigger(g: Guard, target: Player, t: number, forced: boolean?)
	local w = g.spec
	g.nextShot = t + rng:NextNumber(w.gap[1], w.gap[2])
	if w.kind == "burst" then
		g.holdUntil = math.max(g.holdUntil, t + (w.burst - 1) * w.each + 0.1) -- (he stands to fire it)
		volley(g, target, w, forced)
	elseif w.kind == "fan" then
		g.holdUntil = math.max(g.holdUntil, t + w.tell + 0.1)
		g.nextShot += w.tell
		fan(g, target, w, forced)
	else
		fire(g, target)
	end
end

-- States ------------------------------------------------------------------------------------------

-- His shoulder mic, lit while he's on the radio in a fight.
local function micLit(g: Guard, on: boolean)
	local mic = g.mic
	if mic and mic.Parent then
		mic.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		mic.Color = if on then CALL.Lit else BLACK
	end
end

-- Off the radio with the call not through (he's down, dead, tied, or the fight's over).
local function hangUp(g: Guard)
	if g.callAt then
		g.callAt = nil
		g.radioUntil = 0
		micLit(g, false)
	end
	if g.site.caller == g then
		g.site.caller = nil
	end
end

local function setState(g: Guard, s: string)
	if s ~= "Fight" then
		hangUp(g)
	end
	g.state = s
	g.model:SetAttribute("GuardState", s)
end

local function nearestPoint(g: Guard): number
	local best, bestD = 1, math.huge
	for i, p in g.route do
		local d = (p - g.root.Position).Magnitude
		if d < bestD then
			best, bestD = i, d
		end
	end
	return best
end

local function backToRoute(g: Guard)
	draw(g, false)
	g.target = nil
	g.watch = 0
	g.ri = nearestPoint(g)
	setState(g, "Return")
end

-- A spot to walk to and stand on: the floor under `p`, eased off any wall (kit.roomy), else `p`.
local function standAt(p: Vector3): Vector3
	local floor = kit.floorAt(p + Vector3.new(0, 0.5, 0), 7)
	return if floor then kit.roomy(floor) or floor else p
end

local function investigate(g: Guard, pos: Vector3, t: number)
	local s = g.state
	if s == "Fight" or s == "Watch" or s == "Out" or s == "Down" or s == "Tied" or s == "Dead" then
		return
	end
	-- (The question once, then not for a while, from him or his partners: kit.maySay. He goes to
	-- look every time.)
	line(g, WHAT, t, 5)
	g.goal = standAt(kit.clampLeash(g.hold or g.site.leash, pos, 2))
	g.searchUntil = t + SEARCH_TIME + 12 -- (the walk there, then a look round)
	setState(g, "Investigate")
end

local function fight(g: Guard, p: Player, t: number)
	if g.state ~= "Fight" then
		setState(g, "Fight")
		g.fightAt = t
		draw(g, true)
		g.nextShot = math.max(g.nextShot, t + rng:NextNumber(0.5, 0.9)) -- (the draw)
	end
	g.target = p
end

local function makeHostile(site: Site, p: Player?, at: Vector3?)
	if not p then
		return
	end
	site.hostile[p] = true
	local t = os.clock()
	for _, other in site.guards do
		if other.state ~= "Fight" and at then
			investigate(other, at, t)
		end
	end
end

local function radio(g: Guard, t: number)
	if mute(g) then
		return
	end
	local site = g.site
	site.radioedAt = t
	g.radioUntil = t + 2.6
	kit.sfx("CareerDispatch", g.head or g.root, {
		Volume = 0.5,
		PlaybackSpeed = 1.05,
		RollOffMinDistance = 4,
		RollOffMaxDistance = 45,
	})
	kit.dispatch(site.house, "guard", g.target)
end

-- In a fight (CALL): After seconds in, he's on the radio, still shooting; Time on, the call's
-- through. One of a building's guards at a time, and not again for RADIO_GAP.
local function callStep(g: Guard, t: number)
	local site = g.site
	if g.callAt then
		if t >= g.callAt then
			g.callAt = nil
			micLit(g, false)
			site.caller = nil
			site.radioedAt = t
			kit.dispatch(site.house, "guard", g.target)
		end
		return
	end
	local c = site.caller
	if c and c ~= g then
		if c.callAt and c.state == "Fight" then
			return -- (a partner's on it)
		end
		site.caller = nil
	end
	if t - site.radioedAt <= RADIO_GAP or t - g.fightAt < CALL.After then
		return
	end
	site.caller = g
	g.callAt = t + CALL.Time
	g.radioUntil = g.callAt
	micLit(g, true)
	kit.sfx("CareerDispatch", g.head or g.root, {
		Volume = 0.9,
		PlaybackSpeed = 1.05,
		RollOffMinDistance = 6,
		RollOffMaxDistance = 70,
	})
end

-- Out cold (a second bat blow, the axe, a car, a hard throw): limp where he fell, KO_TIME.
local function knockedOut(g: Guard)
	setState(g, "Out")
	hush(g)
	draw(g, false)
	g.radioUntil = 0
	g.watch = 0
	kit.halt(g.walker)
	kit.pose(g.model, {})
end

-- A first bat blow: knocked over a moment (STAGGER_TIME); up again he's after whoever did it, and
-- one more blow soon puts him out (Bystanders' `stagger`).
local function staggered(g: Guard)
	setState(g, "Down")
	hush(g)
	draw(g, false)
	g.radioUntil = 0
	g.watch = 0
	kit.halt(g.walker)
	kit.pose(g.model, {})
end

local function die(g: Guard)
	if g.state == "Dead" then
		return
	end
	setState(g, "Dead")
	hush(g)
	draw(g, false)
	kit.pose(g.model, {})
	byModel[g.model] = nil
end

-- Whether guard `o`, on his feet, has the spot `at` in view within `reach` (a floor between:
-- nearer, and only by a true line: kit.sightLine).
local function inView(o: Guard, at: Vector3, reach: number): boolean
	if o.state == "Dead" or o.state == "Out" or o.state == "Down" or o.state == "Tied" then
		return false
	end
	local eye = (o.head or o.root).Position
	local row = rowOf(o.site.house)
	local across = not (row and row.open) and kit.floorsApart(o.site.house, eye, at) -- (SITES' `open`)
	if (eye - at).Magnitude >= (if across then reach * kit.FLOOR_SIGHT else reach) then
		return false
	end
	return kit.sightLine(eye, at + Vector3.new(0, 1, 0), across, { o.model })
end

-- His partners who saw that are after whoever did it, and so is the site from then on. With
-- nobody watching, nobody knows (the lead, 2026-12-13: "npcs can hear when i knock another one
-- out ... this detection mechanic should be solely on sight").
local function witness(g: Guard, by: Player?)
	local at = g.root.Position
	local site = g.site
	local t = os.clock()
	for _, o in site.guards do
		if o == g or not inView(o, at, WITNESS) then
			continue
		end
		if by then
			site.hostile[by] = true
			local pr = kit.rootOf(by)
			if pr and kit.clearLine((o.head or o.root).Position, pr.Position, { o.model }) then
				fight(o, by, t)
				o.lastSeenAt = t
				o.lastSeenPos = pr.Position
				continue
			end
		end
		investigate(o, at, t)
	end
end

-- Seeing you ----------------------------------------------------------------------------------------

-- AGGRO_EYES: how far he sees `p` now that his site's after them (or he's fighting them); nil: as any guard.
local function keenOf(g: Guard, p: Player, hostile: boolean): number?
	if not AGGRO_EYES or not (hostile or (g.state == "Fight" and g.target == p)) then
		return nil
	end
	local row = rowOf(g.site.house)
	return row and row.aggro
end

-- What he makes of `p`, if he can see them: "help" (his business and plain to see: kit.notice,
-- as the property's guard; whoever the site's after, as far as he sees them), "what" (a glimpse:
-- he goes to look) or nil (out of sight, or nobody's business: off the property, going by).
local function sees(g: Guard, p: Player, pr: BasePart, hostile: boolean): string?
	local at = pr.Position
	local eye = (g.head or g.root).Position
	local off = at - eye
	local d = off.Magnitude
	local base = if g.state == "Fight" and g.target == p then FIGHT_SIGHT else SIGHT
	local row = rowOf(g.site.house)
	if row and row.sight then -- (SITES' `sight`: the prison's guards see further, the towers' further still)
		base = math.max(base, if g.hold and row.postSight then row.postSight else row.sight)
	end
	local keen = keenOf(g, p, hostile) -- (AGGRO_EYES: his place's `aggro`, once they're after you)
	if keen then
		base = keen
	end
	if d > (if keen then base else base * 1.5) then
		return nil -- (kit.sightRange's most: the rest is for someone who might be seen)
	end
	-- (A floor between them: not as far, only the way he faces, and only by a true line.)
	local across = not (row and row.open) and kit.floorsApart(g.site.house, eye, at) -- (SITES' `open`)
	if across then
		base *= kit.FLOOR_SIGHT
	end
	local range = if keen then base else kit.sightRange(p, at, base)
	if d > range then
		return nil
	end
	if d > CLOSE or across then
		local s = g.state
		local fov = if s == "Fight" or s == "Watch" or s == "Search" or s == "Investigate" then FOV_ALERT else FOV
		local look = flat(g.root.CFrame.LookVector)
		local to = flat(off)
		if look.Magnitude > 0.01 and to.Magnitude > 0.01 and look.Unit:Dot(to.Unit) < fov then
			return nil
		end
	end
	-- (Whoever he's watching or after already he knows as far as he can see them.)
	local what: string? = nil
	if hostile then
		what = "help"
	else
		-- (SITES' `jail`: a prisoner where prisoners may be is nobody's business, one anywhere
		-- else or with something in his hand is shot on sight. nil: not a prisoner, the usual.)
		local jail = if row and row.jail then kit.part("Jail") else nil
		local calm: boolean? = nil
		if jail and type(jail.calm) == "function" then
			calm = jail.calm(g.site.house, p, at)
		end
		if calm == true then
			return nil
		elseif calm == false then
			what = "help"
		else
			what = kit.notice(p, at, g.site.house, d <= range * kit.PLAIN or g.target == p, true)
		end
	end
	if not what then
		return nil
	end
	local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
	local car = kit.vehicleOf(p)
	local extra: { Instance } = { g.model }
	if car then
		table.insert(extra, car)
	end
	return if kit.sightLine(eye, if head then head.Position else at, across, extra) then what else nil
end

-- Who he can see that matters: anyone he's after first, else the nearest one who's his business
-- (kit.notice: on the property, or at a crime; never someone going by on the road or in a car,
-- the lead's "when im driving my car ... it shouldnt be suspicious"); and, with nobody plainly
-- seen, where the nearest glimpse of one is.
local function perceive(g: Guard)
	local site = g.site
	local best, bestD, bestPos, bestHostile = nil, math.huge, nil, false
	local glimpse, glimpseD = nil, math.huge
	for _, p in kit.survivors() do
		local pr = kit.rootOf(p)
		if
			not pr
			or p:GetAttribute("Hidden")
			or p:GetAttribute("InCutscene")
			or p:GetAttribute("Status") ~= "Alive"
			or p:GetAttribute("CareerDowned")
		then
			continue
		end
		local hostile = site.hostile[p] == true
		local what = sees(g, p, pr, hostile)
		if not what then
			continue
		end
		local d = (pr.Position - g.root.Position).Magnitude
		if what == "help" then
			if (hostile and not bestHostile) or (hostile == bestHostile and d < bestD) then
				best, bestD, bestPos, bestHostile = p, d, pr.Position, hostile
			end
		elseif d < glimpseD then
			glimpse, glimpseD = pr.Position, d
		end
	end
	g.seen, g.seenPos, g.seenD = best, bestPos, bestD
	g.glimpse = if best then nil else glimpse
end

-- Summoned creeps (server Career/SpellBook: Minions.summoned) ------------------------------------
-- A guard who sees one of the spell book's creeps (in front of him within CREEP_SIGHT, or any way
-- he faces within CREEP_NEAR) draws and shoots at it: ahead of anything but someone he's already
-- fighting, unless it's close. A round that lands is CREEP_DAMAGE off it from nobody
-- (Minions.damage: killed, it leaves a body). It never makes anyone hostile. CREEP_HOLSTER seconds
-- with none in sight and nobody to fight, he puts the gun away.
local CREEP_SIGHT = 60
local CREEP_NEAR = 12
local CREEP_DAMAGE = 1 -- (three rounds, as a bat's three blows)
local CREEP_HIT = 0.45
local CREEP_HOLSTER = 3
type CreepWatch = { model: Model?, scan: number, seenAt: number, drew: boolean }
local creepWatch: { [any]: CreepWatch } = setmetatable({}, { __mode = "k" }) :: any

local function creepInSight(g: Guard): Model?
	local minions = Game and Game.Minions
	if not minions or typeof(minions.summoned) ~= "function" then
		return nil
	end
	local eye = (g.head or g.root).Position
	local look = flat(g.root.CFrame.LookVector)
	local s = g.state
	local fov = if s == "Fight" or s == "Watch" or s == "Search" or s == "Investigate" then FOV_ALERT else FOV
	local best, bestD = nil, CREEP_SIGHT
	for model, r in minions.summoned() do
		local off = r.Position - g.root.Position
		local d = off.Magnitude
		if d >= bestD then
			continue
		end
		local f = flat(off)
		if d > CREEP_NEAR and f.Magnitude > 0.5 and look.Magnitude > 0.1 and look.Unit:Dot(f.Unit) < fov then
			continue
		end
		if kit.clearLine(eye, r.Position, { g.model }) then
			best, bestD = model, d
		end
	end
	return best
end

local function fireAtCreep(g: Guard, model: Model)
	local r = model.PrimaryPart
	if not r or g.state == "Dead" or not g.model.Parent or not model.Parent then
		return
	end
	local aim = r.Position + Vector3.new(0, 0.5, 0)
	local from = muzzle(g, aim)
	local hit = kit.clearLine(from, aim, { g.model }) and rng:NextNumber() < CREEP_HIT
	local to = aim
	if not hit then
		local dist = (aim - from).Magnitude
		local spread = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.6, 0.6), rng:NextNumber(-1, 1))
			* (1.5 + dist * 0.05)
		local dir = (aim + spread - from).Unit
		fireParams.FilterDescendantsInstances = kit.blockers({ g.model })
		local ray = workspace:Raycast(from, dir * FIRE_RANGE * 1.3, fireParams)
		to = if ray then ray.Position else from + dir * FIRE_RANGE * 1.3
	end
	report(g, from, to, hit)
	if Game and Game.Noise then
		Game.Noise.emit(from, 220, "Gunshot", nil)
	end
	if hit then
		pcall(Game.Minions.damage, model, from, CREEP_DAMAGE, nil, { source = "Guard", attacker = g.model })
	end
end

-- True if he spent this tick on a creep.
local function creepFight(g: Guard, t: number): boolean
	local w = creepWatch[g]
	if not w then
		w = { model = nil, scan = 0, seenAt = -99, drew = false }
		creepWatch[g] = w
	end
	if t >= w.scan then
		w.scan = t + 0.3
		w.model = creepInSight(g)
	end
	local model = w.model
	local r = model and model.Parent and model.PrimaryPart
	if not model or not r then
		if w.drew and g.state ~= "Fight" and t - w.seenAt > CREEP_HOLSTER then
			w.drew = false
			draw(g, false)
		end
		return false
	end
	local d = (r.Position - g.root.Position).Magnitude
	if d > CREEP_NEAR and g.state == "Fight" and g.seen ~= nil and g.seen == g.target then
		return false
	end
	w.seenAt = t
	if not g.drawn then
		draw(g, true)
		g.nextShot = math.max(g.nextShot, t + rng:NextNumber(0.5, 0.9)) -- (the draw)
	end
	w.drew = true
	kit.halt(g.walker)
	kit.face(g.root, r.Position)
	if t >= g.nextShot and d <= FIRE_RANGE then
		g.nextShot = t + rng:NextNumber(FIRE_GAP[1], FIRE_GAP[2])
		fireAtCreep(g, model)
	end
	return true
end

-- The tick ----------------------------------------------------------------------------------------

local function guardTick(g: Guard, t: number, dt: number, look: boolean)
	local st = g.state
	if st == "Dead" then
		return
	end
	if not g.model.Parent or Bystanders.isDead(g.model) then
		die(g)
		return
	end
	if st == "Tied" then
		Armed.aim(g.model, false) -- (up and sat down tied: the pistol back in its holster)
		return
	end
	if Bystanders.isDown(g.model) then
		if Bystanders.isStaggered(g.model) then
			if st ~= "Down" then
				staggered(g)
			end
		elseif st ~= "Out" then
			knockedOut(g)
		end
		return
	end
	local site = g.site
	if st == "Out" or st == "Down" then
		-- Up again: after whoever put him down ("Help!" is his to shout at once: kit.cameRound).
		unhush(g)
		kit.cameRound(g)
		local by = g.bonkedBy
		g.bonkedBy = nil
		local pr = by and kit.rootOf(by)
		if by and pr then
			site.hostile[by] = true
			g.lastSeenAt = t
			g.lastSeenPos = pr.Position
			fight(g, by, t)
		else
			g.searchUntil = t + SEARCH_TIME
			setState(g, "Search")
		end
		st = g.state
	end
	if t < g.holdUntil then
		kit.halt(g.walker) -- (a round in him: it stops him a moment)
		return
	end
	if look then
		perceive(g)
	end
	local seen = g.seen
	if seen and g.seenPos then
		g.lastSeenAt = t
		g.lastSeenPos = g.seenPos
		line(g, HEY, t, 5) -- (whatever he does about it, a fight too: nobody sees you and says nothing)
		if site.hostile[seen] then
			fight(g, seen, t)
		elseif st ~= "Fight" then
			local a = kit.armed(seen)
			local d = g.seenD
			local _, violent = kit.criminal(seen)
			-- (On his property, with a weapon out close to him or at violence: the pistol. Off it,
			-- whatever he's seen them do, he keeps them in sight and calls it in.)
			if
				kit.onPlot(site.house, g.seenPos)
				and (
					SHOOT_ON_SIGHT
					or violent
					or (a == "gun" and d <= ARMED_GUN)
					or ((a == "axe" or a == "bat") and d <= ARMED_MELEE)
				)
			then
				makeHostile(site, seen, g.seenPos)
				fight(g, seen, t)
			elseif st ~= "Watch" then
				setState(g, "Watch")
				g.target = seen
				line(g, HEY, t, 5)
			else
				g.target = seen
				line(g, HEY, t, 5) -- (again, for as long as he's watching you)
			end
		end
		st = g.state
	elseif g.glimpse and t >= g.nextGlance then
		-- (Someone on the property too far off to be sure of: the question, and he goes to look.
		-- Near enough to see them plainly, it's the above.)
		g.nextGlance = t + 1.5
		investigate(g, g.glimpse, t)
		st = g.state
	end
	-- Out past the grounds somehow (knocked flying, pushed): straight back.
	local l = g.hold or site.leash -- (SITES' `post`: a tower's guard stays in his tower)
	if l and flat(g.root.Position - l.center).Magnitude > l.radius + 4 and st ~= "Return" and st ~= "Fight" then
		backToRoute(g)
		st = g.state
	end
	if creepFight(g, t) then
		return -- (the spell book's creeps: see Summoned creeps)
	end
	if st == "Fight" then
		local target = g.target
		local tr = target and kit.rootOf(target)
		if not target or not tr or target:GetAttribute("Status") ~= "Alive" then
			backToRoute(g)
			return
		end
		if SHOOT_ON_SIGHT and CALL.On then
			callStep(g, t) -- (the call, as he fights: seen or for the moment not)
		end
		if seen == target then
			kit.face(g.root, tr.Position)
			local d = (tr.Position - g.root.Position).Magnitude
			if d > 16 then
				kit.walk(g.walker, kit.clampLeash(l, tr.Position, 2), CHASE, t)
			elseif d < 7 then
				kit.halt(g.walker)
			end
			if t >= g.nextShot and d <= math.max(g.spec.reach or FIRE_RANGE, keenOf(g, target, true) or 0) then
				trigger(g, target, t)
			end
			if SHOOT_ON_SIGHT and not CALL.On then
				-- (He calls it in as he did when he only watched: the static, the dispatch.)
				g.watch += dt
				if g.watch >= RADIO_AFTER and t - site.radioedAt > RADIO_GAP then
					radio(g, t)
				end
			end
		elseif t - g.lastSeenAt > LOSE then
			-- Lost: a look round where you were, gun still out.
			g.goal = if g.lastSeenPos then standAt(kit.clampLeash(l, g.lastSeenPos, 2)) else nil
			g.searchUntil = t + SEARCH_TIME
			setState(g, "Search")
		elseif g.lastSeenPos then
			kit.walk(g.walker, kit.clampLeash(l, g.lastSeenPos, 2), CHASE, t)
		end
	elseif st == "Watch" then
		local target = g.target
		local tr = target and kit.rootOf(target)
		if seen == target and tr then
			kit.face(g.root, tr.Position)
			local d = (tr.Position - g.root.Position).Magnitude
			if d > 8 then
				kit.walk(g.walker, kit.clampLeash(l, tr.Position, 2), WALK + 2, t)
			else
				kit.halt(g.walker)
			end
			g.watch += dt
			if g.watch >= RADIO_AFTER and t - site.radioedAt > RADIO_GAP then
				radio(g, t)
			end
		else
			g.watch = math.max(0, g.watch - dt * 0.5)
			if t - g.lastSeenAt > LOSE then
				g.goal = if g.lastSeenPos then standAt(kit.clampLeash(l, g.lastSeenPos, 2)) else nil
				g.searchUntil = t + SEARCH_TIME
				setState(g, "Search")
			elseif g.lastSeenPos then
				kit.walk(g.walker, kit.clampLeash(l, g.lastSeenPos, 2), WALK + 3, t)
			end
		end
	elseif st == "Investigate" or st == "Search" then
		local goal = g.goal
		if st == "Investigate" and goal then
			if kit.walk(g.walker, goal, HURRY, t) or g.walker.stuck >= 3 then
				g.goal = nil
				g.searchUntil = math.min(g.searchUntil, t + SEARCH_TIME)
				setState(g, "Search")
			end
		elseif st == "Search" and goal and (goal - g.root.Position).Magnitude > 4 and g.walker.stuck < 3 then
			kit.walk(g.walker, goal, HURRY, t)
		else
			g.goal = nil
			kit.halt(g.walker)
			if t >= g.nextTurn then
				g.nextTurn = t + rng:NextNumber(1.2, 2.2)
				local a = rng:NextNumber(-2.2, 2.2)
				g.root.CFrame = g.root.CFrame * CFrame.Angles(0, a, 0)
			end
		end
		if t >= g.searchUntil then
			backToRoute(g)
		end
	elseif st == "Patrol" or st == "Return" then
		local goal = g.route[g.ri]
		if not goal then
			setState(g, "Pause")
			g.pauseUntil = t + 5
		elseif kit.walk(g.walker, goal, WALK, t) or g.walker.stuck >= 3 then
			g.ri = g.ri % #g.route + 1
			g.pauseUntil = t + rng:NextNumber(PAUSE[1], PAUSE[2])
			g.nextTurn = t + 1
			setState(g, "Pause")
		end
	elseif st == "Pause" then
		if t >= g.nextTurn then
			g.nextTurn = t + rng:NextNumber(1.5, 3)
			g.root.CFrame = g.root.CFrame * CFrame.Angles(0, rng:NextNumber(-1.4, 1.4), 0)
		end
		if t >= g.pauseUntil then
			setState(g, "Patrol")
		end
	end
	pose(g, t)
end

-- Spawning ---------------------------------------------------------------------------------------------

local function toVec(v: any): Vector3?
	if typeof(v) == "Vector3" then
		return v
	elseif typeof(v) == "CFrame" then
		return v.Position
	end
	return nil
end

-- (No loop from the map: one round the grounds, on the ground, starting at `phase`.)
local function ringRoute(site: Site, k: number, phase: number): { Vector3 }
	local out: { Vector3 } = {}
	local l = site.leash
	if not l then
		return out
	end
	local radius = l.radius * (0.5 + 0.12 * (k % 3))
	for i = 0, 5 do
		local a = phase + i / 6 * math.pi * 2
		local p = l.center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		local floor = kit.floorAt(Vector3.new(p.X, l.center.Y + 4, p.Z), 14)
		if floor then
			table.insert(out, kit.roomy(floor) or floor)
		end
	end
	return out
end

local function routesOf(site: Site): { { Vector3 } }
	local house = site.house
	local out: { { Vector3 } } = {}
	for _, loop in (if type(house.guardRoutes) == "table" then house.guardRoutes else {}) :: { any } do
		if type(loop) == "table" then
			local pts: { Vector3 } = {}
			for _, v in loop do
				local p = toVec(v)
				if p then
					table.insert(pts, standAt(p)) -- (off the walls: no patrolling half in one)
				end
			end
			if #pts > 0 then
				table.insert(out, pts)
			end
		end
	end
	local row = rowOf(house)
	if #out > 0 then
		-- (SITES' count: the men over the map's loops walk loops again, the highest first.)
		local at: { [any]: number } = {}
		for i, loop in out do
			at[loop] = i
		end
		local loops = table.clone(out)
		table.sort(loops, function(a, b)
			local ya, yb = math.round(a[1].Y), math.round(b[1].Y)
			if ya ~= yb then
				return ya > yb
			end
			return at[a] < at[b]
		end)
		local k = 0
		while row and row.count and #out < row.count do
			k += 1
			table.insert(out, loops[(k - 1) % #loops + 1])
		end
		return out
	end
	local range = if row and row.count then { row.count, row.count } else COUNTS[house.kind or ""]
	if not range then
		return out
	end
	local n = rng:NextInteger(range[1], range[2])
	for k = 1, n do
		local loop = ringRoute(site, k, k * 1.7)
		if #loop > 0 then
			table.insert(out, loop)
		end
	end
	return out
end

local function spawnGuard(site: Site, route: { Vector3 }, ri: number, mine: number, nth: number?)
	local row = rowOf(site.house)
	local guns = if row then row.gun else "Pistol"
	local gun: string = if type(guns) == "table" then guns[((nth or 1) - 1) % #guns + 1] else guns
	local armor = if row then row.armor else nil
	local looksOf = if armor then Police.looks(armor) else LOOKS
	local at = route[ri]
	local nextAt = route[ri % #route + 1]
	local cf = if (nextAt - at).Magnitude > 0.5
		then CFrame.lookAt(at, Vector3.new(nextAt.X, at.Y, nextAt.Z))
		else CFrame.new(at)
	local g: Guard? = nil
	local model = Bystanders.spawn(cf, {
		group = GROUP,
		name = "a security guard",
		parent = kit.folder(),
		look = looksOf[rng:NextInteger(1, #looksOf)],
		pose = "stand",
		scripted = true,
		speed = WALK,
		downTime = KO_TIME,
		stagger = STAGGER_TIME,
		dress = if armor
			then plated(armor)
			else function(m: Model)
				uniform(m, gun ~= "Pistol")
			end,
		lines = {},
		-- A round in him (server/Gun through Bystanders' onShot; the flamethrower, a bolt and a
		-- blast come the same way): its gun's damage off his health (TOUGH; else TWO_ROUNDS).
		onShot = function(by: Player?, from: Vector3, impulse: Vector3?, head: boolean?): boolean
			local me = g
			if not me or me.state == "Dead" then
				return true
			end
			local t = os.clock()
			if me.tough then
				me.hp -= roundDamage(me.max, by, head == true)
				if me.state == "Out" or me.state == "Tied" then
					me.hp = 0
				end
			else
				me.hp -= 1
				if me.state == "Out" or me.state == "Tied" or (TWO_ROUNDS and head == true) then
					me.hp = 0
				end
			end
			me.hp = math.max(me.hp, 0)
			HpBar.set(me.model, me.hp, me.max) -- (the bar over him: client HealthBars)
			kit.crime(by, "shot a guard", true, me.site.house) -- (whoever sees them next has seen who did it)
			if by and me.hp > 0 then
				-- (Shot and still alive: he knows who, and so does the site. Killed, only whoever
				-- saw it does: `witness`.)
				makeHostile(me.site, by, from)
				local pr = kit.rootOf(by)
				if me.state ~= "Out" and me.state ~= "Down" and me.state ~= "Tied" and pr then
					me.lastSeenAt = t
					me.lastSeenPos = pr.Position
					fight(me, by, t)
				end
			end
			if me.hp <= 0 then
				die(me)
				Bystanders.kill(me.model, from, by, impulse)
				if by then
					Net.Event:FireAllClients("Feed", by.DisplayName .. " shot a security guard.")
				end
				witness(me, by)
			elseif not me.tough or t - me.flinchAt >= FLINCH_GAP then
				me.flinchAt = t
				me.holdUntil = t + 0.35
				kit.sfx("PropBump", me.root.Position, { Volume = 0.5, PlaybackSpeed = 0.7 })
			end
			return true
		end,
		-- The bat: a first blow knocks him over (STAGGER_TIME), a second within 25 s knocks him out
		-- cold for KO_TIME; the axe, a car, a hard throw: out at once. Up again, he's after whoever
		-- did it.
		onBonk = function(by: Player?, _count: number, out: boolean)
			local me = g
			if not me or me.state == "Dead" then
				return
			end
			kit.crime(by, "hit a guard", true, me.site.house)
			if me.state ~= "Tied" then
				me.bonkedBy = by
				if out then
					knockedOut(me)
				else
					staggered(me)
				end
			end
			witness(me, by)
		end,
	})
	if not model then
		return
	end
	if mine ~= token then
		model:Destroy() -- (cleared while his clothes loaded)
		return
	end
	local max = if TOUGH then TOUGH_HP * (if row then row.health else 1) elseif TWO_ROUNDS then 2 else 1
	local me: Guard = {
		site = site,
		model = model,
		humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = model:FindFirstChild("HumanoidRootPart") :: BasePart,
		head = model:FindFirstChild("Head") :: BasePart?,
		walker = kit.walker(model),
		route = route,
		ri = ri % #route + 1,
		state = "Patrol",
		hp = max,
		max = max,
		tough = TOUGH,
		flinchAt = -100,
		target = nil,
		lastSeenAt = -100,
		lastSeenPos = nil,
		watch = 0,
		goal = nil,
		pauseUntil = 0,
		searchUntil = 0,
		nextTurn = 0,
		nextShot = 0,
		nextLine = 0,
		holdUntil = 0,
		radioUntil = 0,
		fightAt = 0,
		callAt = nil,
		mic = model:FindFirstChild("RadioMic", true) :: BasePart?,
		bonkedBy = nil,
		drawn = false,
		seen = nil,
		seenPos = nil,
		seenD = math.huge,
		glimpse = nil,
		nextGlance = 0,
		-- (A low voice each, a little different.)
		voice = { Voice = "1", Pitch = rng:NextNumber(0.78, 0.9), Speed = rng:NextNumber(1.0, 1.1), Volume = 1.8 },
		gun = gun,
		spec = GUNS[gun] or GUNS.Pistol,
		armor = armor,
		shots = 0,
		hits = 0,
		last = nil,
		sureUntil = 0,
		hold = if row and row.post and #route == 1 then { center = route[1], radius = row.post } else nil,
	}
	-- His gun, put away: the pistol in the holster, a long one slung (Career/Armed).
	arm(me, gun)
	g = me
	byModel[model] = me
	model:SetAttribute("Role", "guard")
	model:SetAttribute("Guard", site.house.id)
	model:SetAttribute("GuardState", "Patrol")
	table.insert(site.guards, me)
	kit.onThrownHit(model, function(speed: number, by: Player?, part: BasePart)
		if me.state == "Dead" or me.state == "Out" or me.state == "Down" or me.state == "Tied" then
			return
		end
		if by then
			kit.crime(by, "threw something at a guard", true, me.site.house)
			makeHostile(site, by, part.Position) -- (it hit him: he knows who)
		end
		if speed >= THROWN_KO then
			Bystanders.bonk(model, part.Position, by, part.AssemblyLinearVelocity * 0.4)
		else
			investigate(me, part.Position, os.clock())
		end
	end)
	kit.tieable(model, {
		canTie = function(): boolean
			return me.state == "Out"
		end,
		onTied = function()
			setState(me, "Tied")
			hush(me)
			draw(me, false)
			kit.halt(me.walker)
		end,
		-- The tie's given (Career/ZipTies' LAST): he's up, he knows who did it, and he calls it in
		-- (tied, he couldn't). He looks about where he is, pistol out; on sight of them it's a fight.
		onFreed = function(by: Player?)
			if me.state ~= "Tied" then
				return
			end
			local t = os.clock()
			unhush(me)
			kit.cameRound(me)
			if by then
				site.hostile[by] = true
			end
			me.target = by
			me.goal = nil
			me.searchUntil = t + SEARCH_TIME
			setState(me, "Search")
			draw(me, true)
			if t - site.radioedAt > RADIO_GAP then
				radio(me, t)
			end
		end,
	})
end

function Guards.start(out: any?)
	if out then
		map = out
	end
	if os.clock() - spawnedAt < 2 and #sites > 0 then
		return -- (called twice for one heist start)
	end
	Guards.clear()
	spawnedAt = os.clock()
	token += 1
	local mine = token
	for _, house in (map and map.Houses) or {} do
		if house.kind == "Police" then
			continue -- (the station's officers are the police's: K)
		end
		local site: Site = {
			house = house,
			leash = kit.leashOf(house),
			guards = {},
			hostile = {},
			radioedAt = -math.huge,
			caller = nil,
		}
		local routes = routesOf(site)
		if #routes == 0 then
			continue
		end
		table.insert(sites, site)
		-- (Two on one loop start at different points of it.)
		local first: { [any]: number } = {}
		local on: { [any]: number } = {}
		for nth, route in routes do
			first[route] = first[route] or rng:NextInteger(1, #route)
			local k = on[route] or 0
			on[route] = k + 1
			local ri = (first[route] - 1 + k * math.max(1, #route // 2)) % #route + 1
			task.spawn(spawnGuard, site, route, ri, mine, nth)
		end
	end
end

function Guards.clear()
	token += 1
	table.clear(sites)
	table.clear(byModel)
	Bystanders.clear(GROUP)
end

function Guards.stop()
	Guards.clear()
end

-- A life gone (shot down, arrested, taken): no site holds a grudge against the new face, and
-- whoever was on them goes back to their rounds (no guards waiting at the truck).
function Guards.onPlayerDied(player: Player)
	for _, site in sites do
		site.hostile[player] = nil
		for _, g in site.guards do
			if g.bonkedBy == player then
				g.bonkedBy = nil -- (he wakes to search, not to hunt the new face)
			end
			if g.seen == player then
				-- (what he saw of them a tick ago isn't them now: Career/Jail's arrest leaves them
				-- standing on the property, and a stale sighting would be shot at)
				g.seen, g.seenPos = nil, nil
			end
			if g.target == player then
				local st = g.state
				if st == "Out" or st == "Down" or st == "Tied" or st == "Dead" then
					g.target = nil -- (down stays down: no rounds for a guard on the floor)
				else
					backToRoute(g)
				end
			end
		end
	end
end
Guards.onPlayerRespawned = Guards.onPlayerDied

-- Public -------------------------------------------------------------------------------------------------

-- Sends a building's guards (the ones not already on someone) to look at `pos`. Cameras call it;
-- `player` is who was seen, if anyone. Returns how many went.
function Guards.alert(house: any, pos: Vector3, player: Player?, _why: string?): number
	local site = siteOf(house)
	if not site then
		return 0
	end
	local t = os.clock()
	local n = 0
	for _, g in site.guards do
		local s = g.state
		if s == "Patrol" or s == "Pause" or s == "Return" or s == "Search" or s == "Investigate" then
			investigate(g, pos, t)
			if player then
				g.lastSeenPos = pos
			end
			n += 1
		elseif s == "Watch" or s == "Fight" then
			n += 1
		end
	end
	return n
end

-- Someone attacked the place (broke a camera, hurt someone): hostile to them from now on.
function Guards.attacked(house: any, by: Player?, pos: Vector3?)
	local site = siteOf(house)
	if site then
		makeHostile(site, by, pos)
		if not by and pos then
			Guards.alert(site.house, pos, nil, "attack")
		end
	end
end

-- Any guard there still on his feet.
function Guards.has(house: any): boolean
	local site = siteOf(house)
	if not site then
		return false
	end
	for _, g in site.guards do
		if g.state ~= "Dead" and g.state ~= "Out" and g.state ~= "Tied" then
			return true
		end
	end
	return false
end

function Guards.describe(): string
	local lines = {}
	for _, site in sites do
		local s = {}
		for _, g in site.guards do
			table.insert(
				s,
				string.format("%s hp%g/%g%s", g.state, g.hp, g.max, if g.target then " → " .. g.target.Name else "")
			)
		end
		local h = {}
		for p in site.hostile do
			table.insert(h, p.Name)
		end
		table.insert(
			lines,
			string.format(
				"%s %s: %s%s",
				tostring(site.house.id),
				tostring(site.house.kind),
				if #s > 0 then table.concat(s, ", ") else "(loading)",
				if #h > 0 then " · hostile to " .. table.concat(h, ", ") else ""
			)
		)
	end
	return if #lines > 0 then table.concat(lines, " · ") else "no guards"
end

-- Night debug: `career guards` lists them by building, `list` one by one; `shoot <gun> [head] [n]`
-- has the nearest take that gun's rounds; `arm <gun>` and `fire [sure] [n]` give the nearest a gun
-- and have him fire it at you; `rule tough on|off`; `spawn` brings them in now; `hostile` sets the nearest
-- building's guards on you; `calm` calls them off; `aim` has every guard on his feet (not
-- fighting) hold his pistol up (a look at it, nobody shot), `holster` puts it away again.
function Guards.debug(d: { [string]: any })
	d.guards = function(player: Player?, arg: any): string
		local a = string.lower(tostring(arg or ""))
		if a == "spawn" then
			spawnedAt = -100
			Guards.start()
			return "guards spawning at " .. tostring(#sites) .. " buildings"
		end
		if (a == "hostile" or a == "calm") and player then
			local r = kit.rootOf(player) or (player.Character and player.Character.PrimaryPart)
			local best, bestD = nil, math.huge
			for _, site in sites do
				local c = if site.leash then site.leash.center else nil
				local dd = if r and c then (c - r.Position).Magnitude else 0
				if dd < bestD then
					best, bestD = site, dd
				end
			end
			if not best then
				return "no guards"
			end
			if a == "hostile" then
				makeHostile(best, player, r and r.Position)
			else
				table.clear(best.hostile)
				for _, g in best.guards do
					if g.state == "Fight" or g.state == "Watch" or g.state == "Search" then
						backToRoute(g)
					end
				end
			end
			return a .. ": " .. tostring(best.house.id)
		end
		if a == "aim" or a == "holster" then
			local n = 0
			for _, site in sites do
				for _, g in site.guards do
					local st = g.state
					if st ~= "Dead" and st ~= "Out" and st ~= "Down" and st ~= "Tied" and st ~= "Fight" then
						draw(g, a == "aim")
						n += 1
					end
				end
			end
			return string.format("%d guards' pistols %s", n, if a == "aim" then "up" else "away")
		end
		if a == "list" then
			-- (every guard: his site's kind, his health and state, and how far off)
			local r = player and kit.rootOf(player)
			local rows = {}
			for _, site in sites do
				for _, g in site.guards do
					table.insert(
						rows,
						string.format(
							"%s %s: %s%s, hp %g/%g, %s%s, %d fired %d landed%s",
							tostring(site.house.kind),
							tostring(site.house.id),
							g.gun,
							if g.armor then " plated" else "",
							g.hp,
							g.max,
							g.state,
							if r then string.format(", %.0f studs", (g.root.Position - r.Position).Magnitude) else "",
							g.shots,
							g.hits,
							if g.last then " (" .. g.last .. ")" else ""
						)
					)
				end
			end
			return if #rows > 0 then table.concat(rows, " | ") else "no guards"
		end
		if string.sub(a, 1, 4) == "rule" then
			-- (rule tough on|off: for this session, the guards spawned from now: `guards spawn`;
			-- rule cut on|off: RADIO_CUT for this session; rule site [kind]: below)
			if string.find(a, "tough", 1, true) then
				TOUGH = string.find(a, "off", 1, true) == nil
			elseif string.find(a, "cut", 1, true) then
				RADIO_CUT = string.find(a, "off", 1, true) == nil
			elseif string.find(a, "site", 1, true) then
				-- (rule site <kind>: every building's guards are that kind's from the next
				-- `guards spawn`, to see a kind this town doesn't have: Bank, Lab; rule site: its own)
				local kind = string.split(tostring(arg), " ")[3]
				asKind = if kind and SITES[kind] then kind else nil
				return "every site's guards as: " .. tostring(asKind or "its own kind") .. " (guards spawn)"
			end
			return string.format(
				"tough %s (guards spawned from now: guards spawn) · radio cut %s",
				tostring(TOUGH),
				tostring(RADIO_CUT)
			)
		end
		if string.sub(a, 1, 5) == "shoot" and player then
			-- (shoot <gun> [head] [n]: the nearest guard alive takes n rounds of that gun from
			-- you, or as many as kill him, through the same door as server/Gun's: Bystanders.shot)
			local words = string.split(tostring(arg), " ")
			-- (held: no gun named: whatever you hold, found as a real round's gun is)
			local held = words[2] == "held"
			local gun = if held then gunOf(player) else Config.Guns[words[2] or "Pistol"]
			if not gun then
				return if held
					then "you hold no gun (a round with no gun takes half his health)"
					else "no such gun: " .. tostring(words[2]) .. " (Pistol, Rifle, ..., or held)"
			end
			local head = string.find(a, "head", 1, true) ~= nil
			local n = tonumber(words[#words])
			local r = kit.rootOf(player) or (player.Character and player.Character.PrimaryPart)
			local best, bestD = nil, math.huge
			for _, site in sites do
				for _, g in site.guards do
					local dd = if r and g.root then (g.root.Position - r.Position).Magnitude else math.huge
					if g.state ~= "Dead" and dd < bestD then
						best, bestD = g, dd
					end
				end
			end
			if not best or not r then
				return "no guards"
			end
			local was, st = best.hp, best.state
			local rounds = 0
			while best.state ~= "Dead" and rounds < (n or 500) do
				rounds += 1
				asGun = if held then nil else gun
				Bystanders.shot(best.model, r.Position, player, nil, head)
				asGun = nil
			end
			return string.format(
				"%s guard %s (hp %g/%g, %s, %.0f studs): %d %s%s of the %s: %s, hp %g",
				tostring(best.site.house.kind),
				tostring(best.site.house.id),
				was,
				best.max,
				st,
				bestD,
				rounds,
				if (gun.Pellets or 1) > 1 then "pellets" else "rounds",
				if head then " to the head" else "",
				tostring(gun.Id),
				if best.state == "Dead" then "killed him" else "alive, " .. best.state,
				best.hp
			)
		end
		if (string.sub(a, 1, 3) == "arm" or string.sub(a, 1, 4) == "fire") and player then
			-- (arm <gun>: the nearest guard on his feet carries that gun from now (GUNS: Pistol,
			-- Rifle, LaserRifle, Caster). fire [sure] [n]: he pulls his trigger at you n times, now,
			-- whatever he's doing, with his gun's own rolls; sure: every round that may land does.)
			local r = kit.rootOf(player) or (player.Character and player.Character.PrimaryPart)
			local best, bestD = nil, math.huge
			for _, site in sites do
				for _, g in site.guards do
					local dd = if r and g.root then (g.root.Position - r.Position).Magnitude else math.huge
					local st = g.state
					if st ~= "Dead" and st ~= "Out" and st ~= "Down" and st ~= "Tied" and dd < bestD then
						best, bestD = g, dd
					end
				end
			end
			if not best or not r then
				return "no guard on his feet"
			end
			local words = string.split(tostring(arg), " ")
			if string.sub(a, 1, 3) == "arm" then
				local gun = words[2] or "Pistol"
				if not GUNS[gun] then
					return "no such gun: " .. gun .. " (Pistol, Rifle, LaserRifle, Caster)"
				end
				Armed.aim(best.model, false)
				arm(best, gun)
				return string.format(
					"%s guard %s, %.0f studs: %s",
					tostring(best.site.house.kind),
					tostring(best.site.house.id),
					bestD,
					gun
				)
			end
			local n = tonumber(words[#words]) or 1
			local sure = string.find(a, "sure", 1, true) ~= nil
			local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local before = if h then h.Health else 0
			local w = best.spec
			local each = if w.kind == "burst"
				then (w.burst - 1) * w.each + HIT_GRACE + 0.1
				elseif w.kind == "fan" then w.tell + w.life + 0.3
				else 0.2
			kit.face(best.root, r.Position)
			for _ = 1, n do
				best.sureUntil = if sure then os.clock() + each else 0
				trigger(best, player, os.clock(), true)
				task.wait(each)
			end
			best.sureUntil = 0
			local after = if h then h.Health else 0
			return string.format(
				"%s guard %s, %.0f studs, %s ×%d%s: your health %.0f → %.0f of %.0f (%s%s) · his tally %d fired %d landed · last: %s",
				tostring(best.site.house.kind),
				tostring(best.site.house.id),
				bestD,
				best.gun,
				n,
				if sure then " sure" else "",
				before,
				after,
				if h then h.MaxHealth else 0,
				if player:GetAttribute("CareerDowned")
					then "down"
					elseif player:GetAttribute("CareerWounded") then "wounded"
					else "not wounded",
				if h and h.Health <= 0 then ", dead" else "",
				best.shots,
				best.hits,
				tostring(best.last)
			)
		end
		if a == "radio" and player then
			-- (the nearest guard on his feet keys his radio now, as a call in a fight starts: the
			-- sound from his head and "What was that?" with it. For testing RADIO_CUT.)
			local r = kit.rootOf(player) or (player.Character and player.Character.PrimaryPart)
			local best, bestD = nil, math.huge
			for _, site in sites do
				for _, g in site.guards do
					local dd = if r and g.root then (g.root.Position - r.Position).Magnitude else math.huge
					if not mute(g) and g.state ~= "Dead" and dd < bestD then
						best, bestD = g, dd
					end
				end
			end
			if not best then
				return "no guard on his feet"
			end
			kit.sfx("CareerDispatch", best.head or best.root, {
				Volume = 0.9,
				PlaybackSpeed = 1.05,
				RollOffMinDistance = 6,
				RollOffMaxDistance = 70,
			})
			kit.say(best.head or best.root, WHAT[1], best.voice)
			return string.format(
				"%s guard %s, %s, %.0f studs: radio keyed",
				tostring(best.site.house.kind),
				tostring(best.site.house.id),
				best.state,
				bestD
			)
		end
		if a == "ko" and player then
			-- (the nearest guard takes a bat blow from `player`: the first knocks him over, a second
			-- within 25 s knocks him out; the reply is his state)
			local r = kit.rootOf(player) or (player.Character and player.Character.PrimaryPart)
			local best, bestD = nil, math.huge
			for _, site in sites do
				for _, g in site.guards do
					local dd = if r and g.root then (g.root.Position - r.Position).Magnitude else math.huge
					if g.state ~= "Dead" and dd < bestD then
						best, bestD = g, dd
					end
				end
			end
			if not best then
				return "no guards"
			end
			local hit = Bystanders.bonk(best.model, best.root.Position + best.root.CFrame.LookVector * 2, player)
			return string.format(
				"%s %.0f studs: %s · %s · after %s",
				if hit then "knocked down" else "already down",
				bestD,
				best.state,
				tostring(best.target and "a target" or "no target"),
				tostring(best.bonkedBy and "the bonker" or "nobody")
			)
		end
		return Guards.describe()
	end
end

-- A noise on the property (kit.onTheirs: on its plot, or made by someone standing on it): one of
-- the few sounds nobody could miss (kit.LOUD: glass, a shot, a blast, an alarm, an axe on a
-- door, a crash) brings them to look. No sound makes anyone an enemy: that takes seeing who did
-- it (guardTick), and what's off the property is somebody else's.
-- (A shot or a blast anywhere in the leash, which runs over the road, made whoever fired it the
-- site's enemy unseen; any noise of 25 studs' reach there, a sprint or a torch on a safe too,
-- brought them over. The lead, 2026-12-13: "this detection mechanic should be solely on sight,
-- maybe smashing a window can alert".)
local function heard(pos: Vector3, _radius: number, kind: string, source: Player?)
	if not kit.LOUD[kind] then
		return
	end
	local t = os.clock()
	for _, site in sites do
		if kit.onTheirs(site.house, pos, source) then
			for _, g in site.guards do
				investigate(g, pos, t)
			end
		end
	end
end

-- Residents' `career witness`: the nearest guard, and what he makes of `player` right now.
function Guards.view(player: Player): string?
	local pr = kit.rootOf(player)
	if not pr then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, site in sites do
		for _, g in site.guards do
			local dd = if g.root and g.root.Parent then (g.root.Position - pr.Position).Magnitude else math.huge
			if g.state ~= "Dead" and dd < bestD then
				best, bestD = g, dd
			end
		end
	end
	if not best then
		return "guard: none"
	end
	local site = best.site
	local hostile = site.hostile[player] == true
	return string.format(
		"guard: of %s, %s, %.0f studs · a floor between: %s · the site is after you: %s · sees you as: %s · may say %s",
		tostring(site.house.id),
		best.state,
		bestD,
		tostring(kit.floorsApart(site.house, (best.head or best.root).Position, pr.Position)),
		tostring(hostile),
		sees(best, player, pr, hostile) or "nothing",
		kit.lineText(best)
	)
end

-- Residents' `career lines`: every guard alive within `reach` of `pos`, and how long till he may
-- say each of his two lines again.
function Guards.lines(pos: Vector3, reach: number): { { d: number, text: string } }
	local rows = {}
	for _, site in sites do
		for _, g in site.guards do
			local dd = if g.root and g.root.Parent then (g.root.Position - pos).Magnitude else math.huge
			if g.state ~= "Dead" and dd <= reach then
				table.insert(rows, {
					d = dd,
					text = string.format(
						"guard of %s, %s, %.0f studs · %s",
						tostring(site.house.id),
						g.state,
						dd,
						kit.lineText(g)
					),
				})
			end
		end
	end
	return rows
end

function Guards.init(a: any, b: any?)
	if b ~= nil then
		Game, map = a, b
	elseif type(a) == "table" and a.Houses ~= nil then
		map = a
	else
		Game = a
	end
	Bystanders.preload(LOOKS)
	if started then
		return
	end
	started = true
	if Game and Game.Noise then
		Game.Noise.listen(function(pos: Vector3, radius: number, kind: string, source: Player?)
			if #sites > 0 then
				heard(pos, radius, kind, source)
			end
		end)
	end
	-- Someone hurt a resident there (or on the property) where a guard could see it: the guards
	-- are after them. Out of every guard's sight, none of them knows.
	Residents.onAttacked(function(house: any, by: Player?, model: Model)
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local at = root.Position
		for _, site in sites do
			if site.house ~= house and not kit.onPlot(site.house, at) then
				continue
			end
			for _, g in site.guards do
				if inView(g, at, WITNESS) then
					makeHostile(site, by, at)
					break
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		for _, site in sites do
			site.hostile[p] = nil
		end
	end)
	local acc = 0
	local look = false
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 or #sites == 0 then
			return
		end
		local step = acc
		acc = 0
		look = not look
		local t = os.clock()
		for _, site in sites do
			for _, g in site.guards do
				local ok, err = pcall(guardTick, g, t, step, look)
				if not ok then
					warn("[Guards]", err)
				end
			end
		end
	end)
end

return Guards
