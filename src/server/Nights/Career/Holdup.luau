-- ModuleScript → Server.Nights.Career.Holdup
-- Holding up a shop's cashier, for Career/Residents (its helper, as HomeGuns is: not one of
-- Career/init's parts). 2026-12-18, the owner: "in the gas station or fast food place, if you
-- pull a gun on the cashier, or any projectile weapon, you can rob press e or something to rob
-- them and they'll give you money from the register, alternatively, you can just shoot them and
-- go thru the register yourself haha, they wont call police obv once you rob them, until you
-- leave the store and they know it's safe to do so".
--   Who            The staff of a shop that's open at night (Residents' STAFF: the gas station's
--                  clerk, the burger place's cashier and its drive-thru worker), on their feet:
--                  not knocked over, out cold, tied or dead.
--   The gun        Anything Shared.CareerHoldup.ranged says: a gun of any kind, a grenade, a
--                  plasma grenade or a molotov in your hand (not the bat, the axe or a rock).
--   Pulling it     Within NEAR studs of one of them, in their sight (glass is looked through:
--                  the drive-thru window counts): their hands go up, with a word, and so do
--                  those of everyone else at work in that building. A call they were making is
--                  dropped. You're one of that shop's robbers from then on.
--   The register   While their hands are up, whoever holds such a weapon sees a prompt on them
--                  (tag Shared.CareerHoldup.PROMPT_TAG; client Career/People shows it to nobody
--                  else): hold G for HOLD seconds, "Rob the register" (G, the
--                  game's key for a second prompt: E there is the register's "Take" and "Tie
--                  up"; a touch screen shows it to tap). They hand over the
--                  register nearest them (the `Till` loot of that shop within TILL_REACH): into
--                  your bag as the game takes loot; a full bag, into your hands. Then it's
--                  empty, and they say so if asked again.
--   The police     Nobody there phones while any robber is still in the shop (inside the
--                  building, or within STAY studs of one of the staff: at the window), armed or
--                  not, robbed or not. Once every robber has gone, been downed or left the job
--                  and CALL_AFTER seconds have passed, it's a crime done there (Residents'
--                  `crime`: violent, so that shop is done with you) and they do as anyone who's
--                  seen one: the cry, a corner, and the first of them dials (Residents' own
--                  call: DIAL_TIME to stop it, then the police come as for any 911). Back in
--                  with a gun out before it's through: hands up again, the call dropped.
--   Otherwise      Knocked out, tied or dead they give nothing and call nobody; the register
--                  is there to take as ever.
-- Shared.CareerHoldup.ROB_CASHIER = false: none of this: a calm clerk takes no notice of a gun.
--
--   Holdup.bind(kit, hooks)      Residents' kit and its own `staff`, `hold`, `alarm`, `peopleOf`
--   Holdup.step(r, t) -> boolean that person's tick: true while their hands are up for this
--   Holdup.tick(t)               once a Residents tick: who's still there, the prompts, the call
--   Holdup.clear()               a new job
--   Holdup.debug(d)              night career rob [aim|take|leave]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage.Shared.CareerHoldup)

local Holdup = {}

Holdup.ON = Shared.ROB_CASHIER

-- Tunables ---------------------------------------------------------------------------------------------

local NEAR = 10 -- studs from a cashier a gun has to be to count as pulled on them
local STAY = 16 -- a robber this near one of the staff is still there, in the building or not
local CALL_AFTER = 4 -- seconds after the last robber's gone before anyone moves
local TILL_REACH = 14 -- how far from the one robbed the register they hand over may be
local PROMPT_REACH = 11
local AGAIN = 6 -- seconds between a cashier's words

local HANDS_UP = {
	"Okay, okay! Don't shoot!",
	"Whoa! Take it easy!",
	"Please! Don't shoot!",
	"Take whatever you want!",
}
local GIVEN = { "That's all of it, I swear!", "Here! Take it! That's everything!", "There. That's the lot. Just go!" }
local EMPTY = { "There's nothing left! It's empty!", "You've got it all already!" }

type Hold = {
	house: any,
	robbers: { [Player]: boolean },
	held: { [any]: boolean }, -- (the staff with their hands up for it)
	last: Player, -- the last to pull a gun there
	lastAt: Vector3, -- where a robber was last seen there
	leftAt: number?, -- when the last of them was gone
	took: number, -- what's been handed over
	since: number,
}

local kit: any = nil
local hooks: any = nil
local holds: { [any]: Hold } = {} -- by house
local prompts: { [any]: ProximityPrompt } = {} -- by person
local saidAt: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
local lastCall = "none yet" -- (the debug word's: the last call made for a holdup)

function Holdup.bind(kit_: any, hooks_: any)
	kit = kit_
	hooks = hooks_
end

local function say(r: any, list: { string }, t: number, force: boolean?)
	if not force and t - (saidAt[r] or -math.huge) < AGAIN then
		return
	end
	saidAt[r] = t
	r.nextLine = t + 3 -- (Residents' own "Help!" waits its turn)
	kit.say(r.head or r.root, list[math.random(#list)], r.voice)
end

local function alive(p: Player): boolean
	local g = kit.game()
	return p.Parent ~= nil and g ~= nil and g.Survivors ~= nil and g.Survivors.isAlive(p)
end

local function rangedIn(p: Player): boolean
	return Shared.ranged(p:GetAttribute("Equipped"))
end

-- Whoever has a gun on `r`: the nearest, within NEAR and in their sight.
local function aimer(r: any): Player?
	local eye = (r.head or r.root).Position
	local best, bestD = nil, NEAR
	for _, p in kit.survivors() do
		if rangedIn(p) and not p:GetAttribute("CareerDowned") then
			local pr = kit.rootOf(p)
			local d = pr and (pr.Position - r.root.Position).Magnitude
			if pr and d and d <= bestD and kit.clearLine(eye, pr.Position + Vector3.new(0, 1.5, 0)) then
				best, bestD = p, d
			end
		end
	end
	return best
end

-- The register `r` would hand over: that shop's nearest `Till` still lying there.
local function tillFor(house: any, at: Vector3): Model?
	local best, bestD = nil, TILL_REACH
	for _, m in CollectionService:GetTagged("CareerLoot") do
		if
			m:IsA("Model")
			and m:GetAttribute("LootId") == "Till"
			and m:GetAttribute("House") == house.id
			and not m:GetAttribute("HeldBy")
			and m.Parent
		then
			local d = (m:GetPivot().Position - at).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

-- `player` has held the prompt on `r`: the register's money, handed over. Returns what happened, in words.
local function rob(r: any, player: Player): string
	local house = r.home.house
	local h = holds[house]
	local t = os.clock()
	if not h or not h.held[r] or r.state ~= "Frozen" then
		return "their hands aren't up"
	end
	if not alive(player) or not rangedIn(player) then
		return "no gun in your hand"
	end
	local pr = kit.rootOf(player)
	if not pr or (pr.Position - r.root.Position).Magnitude > PROMPT_REACH + 4 then
		return "too far from them"
	end
	h.robbers[player] = true
	h.last = player
	local till = tillFor(house, r.root.Position)
	if not till then
		say(r, EMPTY, t, true)
		return "the register's empty"
	end
	local value = tonumber(till:GetAttribute("Value")) or 0
	local Loot = kit.part("Loot")
	local how = Loot and Loot.handOver and Loot.handOver(player, till)
	if not how then
		return "not handed over (your hands are full, or it's too heavy)"
	end
	h.took += value
	say(r, GIVEN, t, true)
	return string.format("handed over: the register, $%d, into your %s", value, how)
end

local function unprompt(r: any)
	local p = prompts[r]
	if p then
		prompts[r] = nil
		p:Destroy()
	end
end

local function prompt(r: any)
	if prompts[r] and prompts[r].Parent then
		return
	end
	local at = r.model:FindFirstChild("UpperTorso") or r.root
	local p = Instance.new("ProximityPrompt")
	p.Name = "RobPrompt"
	p.ActionText = "Rob the register"
	p.ObjectText = "Cashier"
	-- (G, the game's key for a second prompt: E on that spot is the register's own "Take" and,
	-- with zip ties, "Tie up")
	p.KeyboardKeyCode = Enum.KeyCode.G
	p.GamepadKeyCode = Enum.KeyCode.ButtonY
	p.HoldDuration = Shared.HOLD
	p.MaxActivationDistance = PROMPT_REACH
	p.RequiresLineOfSight = false
	p.Enabled = false -- (each client turns its own on, with a gun in its hand: Career/People)
	p:SetAttribute("DriveUp", true) -- (from the wheel too, at a drive-thru window: client Reach)
	p.Parent = at
	CollectionService:AddTag(p, Shared.PROMPT_TAG)
	p.Triggered:Connect(function(player)
		local ok, err = pcall(rob, r, player)
		if not ok then
			warn("[Career/Holdup] rob:", err)
		end
	end)
	prompts[r] = p
end

local function awake(r: any): boolean
	return r.model.Parent ~= nil and r.state ~= "Dead" and r.state ~= "Out" and r.state ~= "Down" and r.state ~= "Tied"
end

-- That person's tick (Residents, before anything else of theirs once they're on their feet):
-- true while their hands are up for a holdup.
function Holdup.step(r: any, t: number): boolean
	if not Holdup.ON or not hooks or not hooks.staff(r) or r.state == "Armed" then
		return false
	end
	local house = r.home.house
	local h = holds[house]
	local by = aimer(r)
	if by then
		if not h then
			local pr = kit.rootOf(by)
			h = {
				house = house,
				robbers = {},
				held = {},
				last = by,
				lastAt = if pr then pr.Position else r.root.Position,
				leftAt = nil,
				took = 0,
				since = t,
			}
			holds[house] = h
		end
		h.robbers[by] = true
		h.last = by
	end
	if not h then
		return false
	end
	-- (Everyone at work in the building: the one it's pulled on, and whoever's in there with them.)
	if not h.held[r] and not by and not kit.inHouse(house, r.root.Position) then
		return false
	end
	if not h.held[r] or r.state ~= "Frozen" then
		h.held[r] = true
		hooks.hold(r, h.last, t)
		say(r, HANDS_UP, t, by ~= nil)
		prompt(r)
	end
	r.frozenUntil = t + 5
	local face = by or h.last
	local pr = alive(face) and kit.rootOf(face)
	if pr and (pr.Position - r.root.Position).Magnitude < 40 then
		kit.face(r.root, pr.Position)
	end
	return true
end

-- Is `p` still at that shop: in the building, or right by one of its staff.
local function there(h: Hold, p: Player): Vector3?
	if not alive(p) or p:GetAttribute("CareerDowned") then
		return nil
	end
	local pr = kit.rootOf(p)
	if not pr then
		return nil
	end
	if kit.inHouse(h.house, pr.Position) then
		return pr.Position
	end
	for r in h.held do
		if awake(r) and (pr.Position - r.root.Position).Magnitude <= STAY then
			return pr.Position
		end
	end
	return nil
end

-- They've gone: it's a crime done there, and the staff do as anyone who's seen one.
local function release(h: Hold, staff: { any })
	holds[h.house] = nil
	local p = if h.last.Parent then h.last else nil
	if p then
		kit.crime(p, "held up " .. tostring(h.house.name or "a shop"), true, h.house)
	end
	for i, r in staff do
		unprompt(r)
		hooks.alarm(r, p, h.lastAt, i == 1)
	end
	lastCall = string.format(
		"%s: the robbers gone %.1f s, %d of the staff to their corners, %s dialling (%s) · $%d handed over",
		tostring(h.house.name),
		os.clock() - (h.leftAt or os.clock()),
		#staff,
		if staff[1] and staff[1].dialing then staff[1].model.Name else "nobody",
		if p then p.Name else "nobody left to name",
		h.took
	)
end

function Holdup.tick(t: number)
	if not kit then
		return
	end
	for r in prompts do
		local h = holds[r.home.house]
		if not h or not h.held[r] or not awake(r) or r.state ~= "Frozen" then
			unprompt(r)
		end
	end
	for house, h in holds do
		local staff = {}
		for r in h.held do
			if awake(r) and r.state == "Frozen" then
				table.insert(staff, r)
			else
				h.held[r] = nil -- (knocked out, tied, dead: no more of it from them)
			end
		end
		if #staff == 0 then
			holds[house] = nil -- (nobody left to phone anyone)
			continue
		end
		local present = false
		for p in h.robbers do
			local at = there(h, p)
			if at then
				present = true
				h.lastAt = at
			elseif not p.Parent then
				h.robbers[p] = nil
			end
		end
		if present then
			h.leftAt = nil
		else
			h.leftAt = h.leftAt or t
			if t - h.leftAt >= CALL_AFTER then
				release(h, staff)
			end
		end
	end
end

function Holdup.clear()
	for r in prompts do
		unprompt(r)
	end
	table.clear(holds)
	lastCall = "none yet"
end

-- Studio --------------------------------------------------------------------------------------------

local function nearestStaff(player: Player): any?
	local pr = kit.rootOf(player)
	local map = kit.map()
	local best, bestD = nil, math.huge
	for _, house in (map and map.Houses) or {} do
		for _, r in hooks.peopleOf(house) do
			if hooks.staff(r) and awake(r) and pr then
				local d = (r.root.Position - pr.Position).Magnitude
				if d < bestD then
					best, bestD = r, d
				end
			end
		end
	end
	return best
end

function Holdup.debug(d: { [string]: any })
	-- `night career rob`: every holdup going on: whose hands are up, the robbers and whether
	--   each is still there, the registers left, when the call's made; and the last call made.
	-- `night career rob aim [gun]`: you, stood in front of the nearest shop's nearest member of
	--   staff with the pistol out (or `gun`, any id you have).
	-- `night career rob take`: the prompt's own answer, on the nearest of them.
	-- `night career rob leave`: you, 45 studs out of the shop's front door (the gun still out).
	-- `night career rob holster`: the flashlight in your hand instead.
	d.rob = function(player: Player, arg: any): string
		if not Holdup.ON then
			return "ROB_CASHIER is off"
		end
		if not kit or not hooks then
			return "not bound"
		end
		local what, more = string.match(tostring(arg or ""), "^(%S*)%s*(%S*)")
		what = string.lower(what or "")
		local g = kit.game()
		local pr = kit.rootOf(player)
		if what == "aim" then
			local r = nearestStaff(player)
			if not r or not pr then
				return "no shop staff on their feet in this town"
			end
			local gun = if more ~= "" then more else "Pistol"
			g.Items.equip(player, gun)
			-- (in front of them, the way they're stood: the customers' side of a counter)
			local look = r.spot.LookVector * Vector3.new(1, 0, 1)
			local a0 = if look.Magnitude > 0.1 then math.atan2(look.Z, look.X) else 0
			local eye = (r.head or r.root).Position
			local at = r.root.Position + Vector3.new(math.cos(a0), 0, math.sin(a0)) * 6
			for i = 0, 7 do -- (the first way round from there they can see you from)
				local a = a0 + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * math.pi / 4
				local p = r.root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 6
				if kit.clearLine(eye, p + Vector3.new(0, 1.5, 0)) and kit.floorAt(p + Vector3.new(0, 2, 0), 8) then
					at = p
					break
				end
			end
			pr.AssemblyLinearVelocity = Vector3.zero
			pr.CFrame = CFrame.lookAt(at, Vector3.new(r.root.Position.X, at.Y, r.root.Position.Z))
			return string.format(
				"in front of %s (%s) of %s, %.1f studs off, with %s out (ranged: %s)",
				r.model.Name,
				r.state,
				tostring(r.home.house.name),
				(at - r.root.Position).Magnitude,
				tostring(player:GetAttribute("Equipped")),
				tostring(rangedIn(player))
			)
		elseif what == "take" then
			local r = nearestStaff(player)
			if not r then
				return "no shop staff on their feet"
			end
			local function bag(): string
				local Storage = kit.part("Storage")
				local n, sum = 0, 0
				for _, e in (Storage and Storage.bagOf(player)) or {} do
					n += 1
					sum += tonumber(e.value) or 0
				end
				return string.format("%d things, $%d", n, sum)
			end
			local before = bag()
			local res = rob(r, player)
			return string.format("%s · bag %s → %s", res, before, bag())
		elseif what == "leave" then
			local r = nearestStaff(player)
			local house = r and r.home.house
			local f = house and house.front
			if not pr or typeof(f) ~= "CFrame" then
				return "no shop, or it has no front"
			end
			local out = f.Position - f.LookVector * 45
			pr.AssemblyLinearVelocity = Vector3.zero
			pr.CFrame = CFrame.lookAt(out + Vector3.new(0, 3, 0), f.Position + Vector3.new(0, 3, 0))
			return string.format(
				"%.0f studs from %s's door · inside: %s",
				(out - f.Position).Magnitude,
				tostring(house.name),
				tostring(kit.inHouse(house, pr.Position))
			)
		elseif what == "holster" then
			g.Items.equip(player, "Flashlight")
			return "in your hand: " .. tostring(player:GetAttribute("Equipped"))
		end
		local rows = {}
		local t = os.clock()
		for _, h in holds do
			local up, who = {}, {}
			for r in h.held do
				table.insert(up, string.format("%s %s", r.model.Name, r.state))
			end
			for p in h.robbers do
				table.insert(who, string.format("%s %s", p.Name, if there(h, p) then "there" else "gone"))
			end
			local tills = 0
			for _, m in CollectionService:GetTagged("CareerLoot") do
				if m:GetAttribute("LootId") == "Till" and m:GetAttribute("House") == h.house.id then
					tills += 1
				end
			end
			table.insert(
				rows,
				string.format(
					"%s: hands up: %s · robbers: %s · registers left %d, $%d handed over · %s",
					tostring(h.house.name),
					table.concat(up, ", "),
					table.concat(who, ", "),
					tills,
					h.took,
					if h.leftAt
						then string.format("they move in %.1f s", math.max(0, CALL_AFTER - (t - h.leftAt)))
						else "no call while a robber's there"
				)
			)
		end
		local r = nearestStaff(player)
		return string.format(
			"%s · last call: %s · nearest staff: %s",
			if #rows > 0 then table.concat(rows, " | ") else "no holdup going on",
			lastCall,
			if r
				then string.format(
					"%s %s%s",
					r.model.Name,
					r.state,
					if r.dialing then string.format(" (dialling, %.1f s to go)", r.callAt - t) else ""
				)
				else "none on their feet"
		)
	end
end

return Holdup
