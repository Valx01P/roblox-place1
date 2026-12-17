-- ModuleScript → Server.Nights.Career.LootAudit
-- Studio only: what each place in the town holds, by the tables and as it lies (2026-12-15, the
-- owner: "i need an audit to make sure the loot makes sense"). Nothing here runs unless the debug
-- hook calls it (Career/Loot's `loot` helper), and nothing here draws dice or moves anything.
--
--   night career loot "audit"            every place: its kind and tier, its loot spots, what the
--                                        tables expect there (pieces, dollars), what lies there now
--                                        (pieces, dollars), its safes and what they'd spill; then
--                                        the same summed by kind of place
--   night career loot "audit <id>"       one place (a house id, "GasStation", "Mansion", "Field"
--                                        ...; or a kind of place: the first there), room by room: the spots,
--                                        the expected dollars, the likeliest kinds with their
--                                        share and mean value, and what lies in the room now
--   night career loot "audit kinds <kind of place>"   every kind that can turn up in that kind of
--                                        place, with the pieces and dollars expected of it over
--                                        the whole town, and how many lie there now
--
--   night career loot "audit tune <kind of place> <x>"   (the switch on) × the chance of every
--                                        unruled spot in that kind of place, for the audit and the
--                                        next heist: a look at a number before it goes in
--                                        Career/LootPlaces. Gone at the next start.
--
-- "Expected" is the sum over a place's loot spots of (the chance the spot's filled) × (each
-- kind's share of the pick) × (its base value × the place's tier × the mean of the roll's
-- spread): Loot.spotsOf is the very list Loot.spawnHeist draws from, so it follows the switch
-- (Shared.Nights.Career's LootRealistic) by itself. "L": the heavy pieces (size L) among them.

local CollectionService = game:GetService("CollectionService")

local Audit = {}

local SPREAD = 1.025 -- (the mean of Loot's rollValue spread, 0.85 to 1.2)
local NEAR = 2.5 -- studs: a piece this near a room's loot spot lies in that room

local function round(n: number): number
	return math.floor(n + 0.5)
end

-- A kind's mean value in a building of `tier`.
local function mean(kind: any, tier: number): number
	return kind.value * (if kind.flat then 1 else tier) * SPREAD
end

-- What a room's spots are expected to hold: its spots (Loot.spotsOf; `only`: those standing on
-- that), the pieces expected, and each kind's expected pieces by its index in the catalogue.
local function roomOdds(Loot: any, house: any, room: any, only: string?): ({ any }, number, { [number]: number })
	local spots = {}
	local exp: { [number]: number } = {}
	local n = 0
	for _, s in Loot.spotsOf(house, room) do
		if only == nil or (s.on or "") == only then
			table.insert(spots, s)
			if s.total > 0 then
				for i, w in s.weights do
					if w > 0 then
						local p = s.fill * w / s.total
						exp[i] = (exp[i] or 0) + p
						n += p
					end
				end
			end
		end
	end
	return spots, n, exp
end

-- The heist's loot models (not dropped gear), by house id.
local function lying(): { [string]: { Model } }
	local by: { [string]: { Model } } = {}
	for _, m in CollectionService:GetTagged("CareerLoot") do
		local f = m.Parent
		if m:IsA("Model") and f and f.Name == "Heist" and m:GetAttribute("GearId") == nil then
			local id = tostring(m:GetAttribute("House") or "?")
			by[id] = by[id] or {}
			table.insert(by[id], m)
		end
	end
	return by
end

local function safesOf(id: string): number
	local n = 0
	for _, s in CollectionService:GetTagged("CareerSafe") do
		if s:IsDescendantOf(workspace) and tostring(s:GetAttribute("HouseId")) == id then
			n += 1
		end
	end
	return n
end

-- What one safe spills: (pieces, dollars), as Career/Tools' spill.
local function safeSpill(Loot: any, place: string, tier: number): (number, number)
	local n = math.clamp(2 + math.floor(tier / 2), 2, 5)
	local w, t = Loot.premiumOdds("safe", place)
	local v = 0
	if t > 0 then
		for i, k in Loot.CATALOGUE do
			if w[i] > 0 then
				v += w[i] / t * mean(k, tier)
			end
		end
	end
	return n, n * v
end

type Row = {
	id: string,
	kind: string,
	tier: number,
	spots: number,
	expN: number,
	expV: number,
	expL: number,
	liveN: number,
	liveV: number,
	liveL: number,
	safes: number,
	safeV: number,
}

local function rowOf(Loot: any, house: any, live: { Model }?): Row
	local place = if typeof(house.kind) == "string" then house.kind else "Home"
	local tier = Loot.tierOf(house)
	local row: Row = {
		id = tostring(house.id),
		kind = place,
		tier = tier,
		spots = 0,
		expN = 0,
		expV = 0,
		expL = 0,
		liveN = 0,
		liveV = 0,
		liveL = 0,
		safes = 0,
		safeV = 0,
	}
	for _, room in house.rooms or {} do
		local spots, pcs, exp = roomOdds(Loot, house, room)
		row.spots += #spots
		row.expN += pcs
		for i, p in exp do
			local k = Loot.CATALOGUE[i]
			row.expV += p * mean(k, tier)
			if k.size == "L" then
				row.expL += p
			end
		end
	end
	for _, m in live or {} do
		row.liveN += 1
		row.liveV += tonumber(m:GetAttribute("Value")) or 0
		if m:GetAttribute("Size") == "L" then
			row.liveL += 1
		end
	end
	row.safes = safesOf(row.id)
	if row.safes > 0 then
		local _, v = safeSpill(Loot, place, tier)
		row.safeV = row.safes * v
	end
	return row
end

local function line(r: Row): string
	return string.format(
		"%-14s %-12s x%-4s spots %3d | expected %5.1f pcs (L %4.1f) $%6d | lying %3d pcs (L %d) $%6d | safes %d ($%d)",
		r.id,
		r.kind,
		tostring(r.tier),
		r.spots,
		r.expN,
		r.expL,
		round(r.expV),
		r.liveN,
		r.liveL,
		round(r.liveV),
		r.safes,
		round(r.safeV)
	)
end

local function summary(Loot: any, houses: { any }): { string }
	local live = lying()
	local rows: { string } = {}
	local byKind: {
		[string]: {
			n: number,
			spots: number,
			expN: number,
			expV: number,
			expL: number,
			liveN: number,
			liveV: number,
			liveL: number,
			safes: number,
			safeV: number,
		},
	} =
		{}
	local order: { string } = {}
	local all = { expV = 0, liveV = 0, liveN = 0, safeV = 0 }
	for _, house in houses do
		local r = rowOf(Loot, house, live[tostring(house.id)])
		table.insert(rows, line(r))
		local g = byKind[r.kind]
		if not g then
			g = {
				n = 0,
				spots = 0,
				expN = 0,
				expV = 0,
				expL = 0,
				liveN = 0,
				liveV = 0,
				liveL = 0,
				safes = 0,
				safeV = 0,
			}
			byKind[r.kind] = g
			table.insert(order, r.kind)
		end
		g.n += 1
		g.spots += r.spots
		g.expN += r.expN
		g.expV += r.expV
		g.expL += r.expL
		g.liveN += r.liveN
		g.liveV += r.liveV
		g.liveL += r.liveL
		g.safes += r.safes
		g.safeV += r.safeV
		all.expV += r.expV
		all.liveV += r.liveV
		all.liveN += r.liveN
		all.safeV += r.safeV
	end
	table.sort(order)
	table.insert(rows, "-- by kind of place (totals; each = the mean of one) --")
	for _, kind in order do
		local g = byKind[kind]
		table.insert(
			rows,
			string.format(
				"%-12s %2d places | spots %3d | expected %5.1f pcs (L %4.1f) $%6d (each $%d) | lying %3d pcs (L %d) $%6d (each $%d) | safes %d ($%d)",
				kind,
				g.n,
				g.spots,
				g.expN,
				g.expL,
				round(g.expV),
				round(g.expV / g.n),
				g.liveN,
				g.liveL,
				round(g.liveV),
				round(g.liveV / g.n),
				g.safes,
				round(g.safeV)
			)
		)
	end
	table.insert(
		rows,
		string.format(
			"town: expected $%d, lying %d pcs $%d, in safes about $%d",
			round(all.expV),
			all.liveN,
			round(all.liveV),
			round(all.safeV)
		)
	)
	return rows
end

-- The kinds some spots are filled from, likeliest first: "Id(S) 31% $12". `exp`: each kind's
-- expected pieces, `n`: their sum.
local function shares(Loot: any, exp: { [number]: number }, n: number, tier: number, most: number): string
	local list = {}
	for i, p in exp do
		table.insert(list, { k = Loot.CATALOGUE[i], p = p / n })
	end
	table.sort(list, function(a, b)
		if a.p ~= b.p then
			return a.p > b.p
		end
		return a.k.id < b.k.id
	end)
	local out = {}
	local rest, restN = 0, 0
	for i, e in list do
		if i <= most then
			table.insert(out, string.format("%s(%s) %.1f%% $%d", e.k.id, e.k.size, e.p * 100, round(mean(e.k, tier))))
		else
			rest += e.p
			restN += 1
		end
	end
	if restN > 0 then
		table.insert(out, string.format("+%d more %.1f%%", restN, rest * 100))
	end
	return table.concat(out, ", ")
end

local function detail(Loot: any, house: any): { string }
	local tier = Loot.tierOf(house)
	local live = lying()[tostring(house.id)] or {}
	local rows = { line(rowOf(Loot, house, live)) }
	-- (each piece to the room whose spot it lies nearest, if one's near)
	local inRoom: { [number]: { [string]: number } } = {}
	local roomV: { [number]: number } = {}
	local stray: { [string]: number } = {}
	local spotsBy: { [number]: { any } } = {}
	for ri, room in house.rooms or {} do
		spotsBy[ri] = Loot.spotsOf(house, room)
	end
	for _, m in live do
		local at = m:GetPivot().Position
		local best, bestD = nil, NEAR
		for ri in house.rooms or {} do
			for _, sp in spotsBy[ri] do
				local d = (sp.cf.Position - at).Magnitude
				if d < bestD then
					best, bestD = ri, d
				end
			end
		end
		local name = string.format("%s $%d", tostring(m:GetAttribute("LootId")), tonumber(m:GetAttribute("Value")) or 0)
		if best then
			inRoom[best] = inRoom[best] or {}
			inRoom[best][name] = (inRoom[best][name] or 0) + 1
			roomV[best] = (roomV[best] or 0) + (tonumber(m:GetAttribute("Value")) or 0)
		else
			stray[name] = (stray[name] or 0) + 1
		end
	end
	local function listed(t: { [string]: number }?): string
		local names = {}
		for name, n in t or {} do
			table.insert(names, if n > 1 then string.format("%s ×%d", name, n) else name)
		end
		table.sort(names)
		return if #names > 0 then table.concat(names, ", ") else "nothing"
	end
	for ri, room in house.rooms or {} do
		local all = spotsBy[ri]
		if #all > 0 then
			-- (what the room's spots stand on, in their order: with the switch off, one group)
			local ons: { string } = {}
			for _, sp in all do
				local on = sp.on or ""
				if not table.find(ons, on) then
					table.insert(ons, on)
				end
			end
			local _, _, roomExp = roomOdds(Loot, house, room)
			local roomDollars = 0
			for i, p in roomExp do
				roomDollars += p * mean(Loot.CATALOGUE[i], tier)
			end
			table.insert(
				rows,
				string.format(
					'"%s" floor %s: %d spots, expected $%d',
					tostring(room.name),
					tostring(room.floor),
					#all,
					round(roomDollars)
				)
			)
			for _, on in ons do
				local spots, pcs, exp = roomOdds(Loot, house, room, on)
				local v, fill = 0, 0
				for i, p in exp do
					v += p * mean(Loot.CATALOGUE[i], tier)
				end
				for _, sp in spots do
					fill += sp.fill
				end
				table.insert(
					rows,
					string.format(
						"   %s%d spots, fill %.0f%%, expected $%d | %s",
						if on ~= "" then "on " .. on .. ": " else "",
						#spots,
						fill / #spots * 100,
						round(v),
						if pcs > 0 then shares(Loot, exp, pcs, tier, 14) else "nothing in the tables"
					)
				)
			end
			table.insert(rows, string.format("   lying ($%d): %s", round(roomV[ri] or 0), listed(inRoom[ri])))
		end
	end
	if next(stray) then
		table.insert(rows, "elsewhere (a safe's, a spill): " .. listed(stray))
	end
	return rows
end

-- Every kind that can turn up in a kind of place: expected pieces and dollars over the town's
-- places of that kind, and how many lie there now.
local function kinds(Loot: any, houses: { any }, place: string): { string }
	local live = lying()
	local expN: { [string]: number } = {}
	local expV: { [string]: number } = {}
	local liveN: { [string]: number } = {}
	local places = 0
	for _, house in houses do
		local kind = if typeof(house.kind) == "string" then house.kind else "Home"
		if kind == place then
			places += 1
			local tier = Loot.tierOf(house)
			for _, room in house.rooms or {} do
				local _, _, exp = roomOdds(Loot, house, room)
				for i, p in exp do
					local k = Loot.CATALOGUE[i]
					expN[k.id] = (expN[k.id] or 0) + p
					expV[k.id] = (expV[k.id] or 0) + p * mean(k, tier)
				end
			end
			for _, m in live[tostring(house.id)] or {} do
				local id = tostring(m:GetAttribute("LootId"))
				liveN[id] = (liveN[id] or 0) + 1
			end
		end
	end
	local ids = {}
	for id in expN do
		table.insert(ids, id)
	end
	for id in liveN do
		if expN[id] == nil then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return (expN[a] or 0) > (expN[b] or 0)
	end)
	local rows = { string.format("%s: %d places", place, places) }
	for _, id in ids do
		local k = Loot.kind(id)
		table.insert(
			rows,
			string.format(
				"%-16s %s base $%-4d expected %6.2f pcs $%6d | lying %d",
				id,
				if k then k.size else "?",
				if k then k.value else 0,
				expN[id] or 0,
				round(expV[id] or 0),
				liveN[id] or 0
			)
		)
	end
	return rows
end

-- `arg`: what follows "audit" ("" | "<id or kind>" | "kinds <kind>").
function Audit.run(Loot: any, out: any, arg: string?): any
	if not (typeof(out) == "table" and typeof(out.Houses) == "table") then
		return "no town yet (start a heist first)"
	end
	local houses = Loot.places(out) -- (the houses, then the field: Neighborhood/Field's FIELD_LOOT)
	local what = string.match(arg or "", "^%s*(.-)%s*$") or ""
	if what == "" then
		return summary(Loot, houses)
	end
	local place = string.match(what, "^kinds%s+(%S+)")
	if place then
		return kinds(Loot, houses, place)
	end
	local tuned, x = string.match(what, "^tune%s+(%S+)%s+(%S+)")
	if tuned then
		local Places = require(script.Parent.LootPlaces)
		if not Places.ON then
			return "the switch is off (Shared.Nights.Career's LOOT_REALISTIC)"
		end
		Places.TUNE[tuned] = tonumber(x)
		return string.format("tune %s = %s", tuned, tostring(Places.TUNE[tuned]))
	end
	for _, house in houses do
		if tostring(house.id) == what then
			return detail(Loot, house)
		end
	end
	for _, house in houses do
		if house.kind == what then
			return detail(Loot, house)
		end
	end
	return "no place with the id or kind " .. what
end

return Audit
