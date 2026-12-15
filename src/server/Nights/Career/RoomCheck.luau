-- ModuleScript → Server.Nights.Career.RoomCheck
-- Studio helpers only: no rule of the game lives here. What a door does to a body beside it, and
-- how much room the town's buildings have inside (the owner, 2026-12-15: "and yeah, maybe you can
-- make indoor rooms a big bigger so im not always pushed by inside doors when i open them").
--
--   career shove                 the nearest door, from both its sides in turn: stands you `GAP` from
--                                the shut leaf, across from its middle, opens it as your own E would
--                                (Search.door's state.use), then shuts it; says how far each moved you
--   career shove "<house>:<n>"   the n-th door of that house (`career shove list` has them)
--   career shove "hold:<house>:<n>:+1|-1"   opens it from that side and leaves it open, you beside it
--   career shove safe            the nearest shut safe, torched open with you in its door's arc
--   career shove off | on        Motion.NO_SHOVE for this session (off: every hinge the old way)
--   career rooms [<house id or kind>]   every building (or those): each room wall to wall, and at
--                                each side of each door the room there, the floor clear of
--                                furniture in front of it, and the share of that the leaf's swing
--                                takes. TIGHT marks what ROOMS calls tight.
--   career rooms tight           only the TIGHT lines
--
-- Measured with rays in the built town, so it reads whatever the builders made: a wall is what a
-- ray HIGH over the floor meets (over every door's head and every piece but the tallest), clear
-- floor what one LOW over it does. Loose things (a body, a chair knocked over) are looked through.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Motion = require(script.Parent.Parent.Parent.Motion)

local RoomCheck = {}

local GAP = 1.6 -- studs from the leaf's face to your middle (`career shove`)
local LOW, HIGH = 1.5, 8.7 -- over the floor: clear floor, and wall to wall
local REACH = 80
local ROOMS = { room = 7, hall = 5, share = 0.5 } -- tight: a room narrower than `room`, a hall or landing than `hall`, a swing over `share` of the clear floor
local HALLS = { "hall", "corridor", "landing", "walkway", "passage", "lobby", "stair" }

local out: any = nil
local ctx: any = nil
local hook: any = nil

local function rootOf(player: Player): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function bodyOf(inst: Instance): boolean
	local m = inst:FindFirstAncestorOfClass("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then
			return true
		end
		m = m:FindFirstAncestorOfClass("Model")
	end
	return false
end

-- How far a ray goes before something that stands still (anchored, solid, nobody's body), and what.
local function reach(from: Vector3, dir: Vector3, skip: { Instance }): (number, string?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local list = table.clone(skip)
	for _ = 1, 16 do
		params.FilterDescendantsInstances = list
		local hit = workspace:Raycast(from, dir, params)
		if not hit then
			return dir.Magnitude, nil
		end
		local inst = hit.Instance
		if inst.Anchored and not bodyOf(inst) then
			return hit.Distance, inst.Name
		end
		table.insert(list, inst)
	end
	return dir.Magnitude, nil
end

-- The house's inside box holding `p` (the lowest floor at or under it): its floor and ceiling
-- heights (world Y).
local function boxAt(house: any, p: Vector3): (number?, number?)
	local floorY: number?, top: number? = nil, nil
	for _, box in house.inside or {} do
		if typeof(box) == "Instance" and box:IsA("BasePart") then
			local l = box.CFrame:PointToObjectSpace(p)
			local h = box.Size / 2
			local y0 = box.Position.Y - h.Y
			if
				math.abs(l.X) <= h.X + 0.3
				and math.abs(l.Z) <= h.Z + 0.3
				and p.Y >= y0 - 0.4
				and p.Y <= y0 + h.Y * 2 + 0.2
				and (floorY == nil or y0 > floorY)
			then
				floorY, top = y0, y0 + h.Y * 2
			end
		end
	end
	return floorY, top
end

local function skipList(house: any): { Instance }
	local list: { Instance } = {}
	for _, d in house.doors or {} do
		if typeof(d) == "Instance" then
			table.insert(list, d)
		end
	end
	local root = ctx and ctx.root
	if typeof(root) == "Instance" then
		for _, name in { "CareerLoot", "Heist" } do
			local f = root:FindFirstChild(name)
			if f then
				table.insert(list, f)
			end
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- Through `p` along `dir` and back along it: wall to wall (HIGH over the floor), and the floor
-- clear of furniture (LOW over it, and never past the walls: a ray down there goes on through an
-- archway into the next room).
local function across(p: Vector3, dir: Vector3, floorY: number, top: number?, skip: { Instance }): (number, number)
	local hi = math.min(HIGH, (if top then top - floorY else HIGH + 1) - 0.9)
	local wall, clear = 0, 0
	for _, s in { 1, -1 } do
		local w = reach(Vector3.new(p.X, floorY + hi, p.Z), dir * s * REACH, skip)
		local c = reach(Vector3.new(p.X, floorY + LOW, p.Z), dir * s * REACH, skip)
		wall += w
		clear += math.min(c, w)
	end
	return wall, clear
end

-- The room through `p`, along the house's own axes: wall to wall across and deep.
local function spanAt(house: any, p: Vector3, floorY: number, top: number?, skip: { Instance }): (number, number)
	local frame: CFrame = if typeof(house.frame) == "CFrame" then house.frame else CFrame.new()
	local w = across(p, flat(frame.RightVector).Unit, floorY, top, skip)
	local d = across(p, flat(frame.LookVector).Unit, floorY, top, skip)
	return w, d
end

local function isHall(name: string): boolean
	local n = string.lower(name)
	for _, word in HALLS do
		if string.find(n, word, 1, true) then
			return true
		end
	end
	return false
end

local function doorOf(house: any, i: number): (Instance?, any, BasePart?)
	local model = (house.doors or {})[i]
	local state = (house.doorStates or {})[i]
	if typeof(model) ~= "Instance" or typeof(state) ~= "table" then
		return nil, nil, nil
	end
	local leaf = state.part
	if typeof(leaf) ~= "Instance" or not leaf:IsA("BasePart") or not leaf:IsDescendantOf(workspace) then
		return nil, nil, nil
	end
	return model, state, leaf
end

-- A shut leaf: its middle, the way it faces (flat, unit), the way it runs, its width, its foot.
local function leafGeom(leaf: BasePart): (Vector3, Vector3, Vector3, number, number)
	local cf, size = leaf.CFrame, leaf.Size
	local thinX = size.X < size.Z
	local n = flat(if thinX then cf.RightVector else cf.LookVector).Unit
	local t = flat(if thinX then cf.LookVector else cf.RightVector).Unit
	return cf.Position, n, t, math.max(size.X, size.Z), cf.Position.Y - size.Y / 2
end

local function houses(filter: string?): { any }
	local list = {}
	local f = filter and string.lower(filter)
	for _, h in (out and out.Houses) or {} do
		if typeof(h) == "table" then
			local id, kind = string.lower(tostring(h.id)), string.lower(tostring(h.kind))
			if not f or f == "" or f == "tight" or f == "all" or string.find(id, f, 1, true) or kind == f then
				table.insert(list, h)
			end
		end
	end
	return list
end

-- Rooms ----------------------------------------------------------------------------------------------

local function measure(filter: string?): { string }
	local rows: { string } = {}
	local onlyTight = filter ~= nil and string.lower(filter) == "tight"
	local list = houses(filter)
	-- Every door shut first (an open leaf stands in the room it's measured in), put back after.
	local opened = {}
	for _, h in list do
		for i in h.doors or {} do
			local _, state = doorOf(h, i)
			if state and state.open == true and typeof(state.set) == "function" and state.prompt.Enabled then
				state.set(false)
				table.insert(opened, state)
			end
		end
	end
	if #opened > 0 then
		task.wait(2.3)
	end
	for _, h in list do
		local skip = skipList(h)
		local head = string.format("%s [%s] %s", tostring(h.id), tostring(h.kind), tostring(h.name or ""))
		local lines: { string } = {}
		for _, room in h.rooms or {} do
			local seed: CFrame? = (room.people or {})[1] or (room.loot or {})[1] or (room.big or {})[1]
			if typeof(seed) == "CFrame" then
				local floorY, top = boxAt(h, seed.Position)
				if floorY then
					local w, d = spanAt(h, seed.Position, floorY, top, skip)
					local least = math.min(w, d)
					local hall = isHall(tostring(room.name))
					local tight = least < (if hall then ROOMS.hall else ROOMS.room)
					if tight or not onlyTight then
						table.insert(
							lines,
							string.format(
								"  room %-22s fl %d  %5.1f x %5.1f%s",
								tostring(room.name),
								tonumber(room.floor) or 0,
								w,
								d,
								if tight then "  TIGHT" else ""
							)
						)
					end
				end
			end
		end
		for i in h.doors or {} do
			local model, state, leaf = doorOf(h, i)
			if model and leaf and state.prompt.Enabled then
				local c, n, t, wide, foot = leafGeom(leaf)
				local parts = {}
				local anyTight = false
				for _, s in { 1, -1 } do
					local at = c + n * s * 2
					local floorY, top = boxAt(h, Vector3.new(at.X, foot + 3, at.Z))
					if not floorY then
						table.insert(parts, "out")
						continue
					end
					-- The room on this side, wall to wall; its floor clear in front of the leaf (the
					-- nearest thing ahead of its middle and its two ends) and across it, two studs out.
					local w, d = spanAt(h, at, floorY, top, skip)
					local hi = math.min(HIGH, (if top then top - floorY else HIGH + 1) - 0.9)
					local ahead, what = math.huge, nil
					for _, k in { -0.4, 0, 0.4 } do
						local from = c + t * (wide * k) + n * s * 0.5
						local over = from + n * s * 1.5 -- (clear of the wall over the door's head)
						local far = 1.5 + reach(Vector3.new(over.X, floorY + hi, over.Z), n * s * REACH, skip)
						local near, name = reach(Vector3.new(from.X, floorY + LOW, from.Z), n * s * REACH, skip)
						if 0.5 + math.min(near, far) < ahead then
							ahead, what = 0.5 + math.min(near, far), if near < far then name else nil
						end
					end
					local _, wideClear = across(at, t, floorY, top, skip)
					local share = (math.pi / 4 * wide * wide) / math.max(ahead * wideClear, 0.01)
					local tight = share > ROOMS.share or math.min(w, d) < ROOMS.hall
					anyTight = anyTight or tight
					table.insert(
						parts,
						string.format(
							"room %.1f x %.1f, clear %.1f ahead%s x %.1f across, swing %.0f%%%s",
							w,
							d,
							ahead,
							if what then " (to " .. what .. ")" else "",
							wideClear,
							share * 100,
							if tight then " TIGHT" else ""
						)
					)
				end
				if anyTight or not onlyTight then
					table.insert(
						lines,
						string.format(
							"  door %d %-8s %-14s %.1f wide%s | %s | %s",
							i,
							tostring(model:GetAttribute("Kind") or model.Name),
							tostring(state.prompt.ObjectText),
							wide,
							if state.locked then " locked" else "",
							parts[1],
							parts[2]
						)
					)
				end
			end
		end
		if #lines > 0 then
			table.insert(rows, head)
			for _, l in lines do
				table.insert(rows, l)
			end
		end
	end
	for _, state in opened do
		state.set(true)
	end
	return rows
end

-- Shove ------------------------------------------------------------------------------------------------

-- How far `root` is moved over `seconds` from where it stands now: at the end, and at the most.
local function watch(root: BasePart, seconds: number): (number, number)
	local from = root.Position
	local peak = 0
	local t0 = os.clock()
	while os.clock() - t0 < seconds do
		RunService.Heartbeat:Wait()
		peak = math.max(peak, flat(root.Position - from).Magnitude)
	end
	return flat(root.Position - from).Magnitude, peak
end

local function standAt(player: Player, spot: Vector3, lookAt: Vector3, floorY: number): BasePart?
	local c = player.Character
	local root = rootOf(player)
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not root or not hum then
		return nil
	end
	local up = if hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight + root.Size.Y / 2 else 3
	local at = Vector3.new(spot.X, floorY + up + 0.1, spot.Z)
	c:PivotTo(CFrame.lookAt(at, Vector3.new(lookAt.X, at.Y, lookAt.Z)))
	root.AssemblyLinearVelocity = Vector3.zero
	task.wait(0.7)
	return root
end

local function shoveDoor(player: Player, h: any, i: number): { string }
	local model, state, leaf = doorOf(h, i)
	if not model or not leaf or typeof(state.use) ~= "function" then
		return { "no such door" }
	end
	if not state.prompt.Enabled then
		return { "that door's broken" }
	end
	local rows = {
		string.format(
			"%s [%s] door %d %s %s · NO_SHOVE %s",
			tostring(h.id),
			tostring(h.kind),
			i,
			tostring(model:GetAttribute("Kind") or model.Name),
			tostring(state.prompt.ObjectText),
			tostring(Motion.NO_SHOVE)
		),
	}
	state.unlock()
	if state.open then
		state.set(false)
		task.wait(2.3)
	end
	local c, n, _, _, foot = leafGeom(leaf)
	for _, s in { 1, -1 } do
		local floorY = boxAt(h, c + n * s * GAP + Vector3.new(0, 3 - leaf.Size.Y / 2, 0)) or foot
		local root = standAt(player, c + n * s * (GAP + math.min(leaf.Size.X, leaf.Size.Z) / 2), c, floorY)
		if not root then
			return { "no character" }
		end
		local before = root.Position
		state.use(player)
		local openEnd, openPeak = watch(root, 1.9)
		local opened = state.open == true
		local side = state.side
		local ghost = leaf.CanCollide == false
		state.use(player)
		local shutEnd, shutPeak = watch(root, 1.9)
		table.insert(
			rows,
			string.format(
				"  side %+d (%s): opened %s, swung %s, moved %.2f (most %.2f); shut again: moved %.2f (most %.2f)%s%s",
				s,
				if boxAt(h, before) then "inside" else "outside",
				tostring(opened),
				if side == -1 then "the other way" else "as built",
				openEnd,
				openPeak,
				shutEnd,
				shutPeak,
				if ghost then " · leaf still a ghost 1.9 s after opening" else "",
				if state.open then " · DID NOT SHUT" else ""
			)
		)
		if state.open then
			state.set(false)
			task.wait(2.3)
		end
	end
	return rows
end

-- Opens it from side `s` and leaves it open with you standing there (for a look, a picture): which
-- way it went, how far you were moved, and whether the leaf's solid again by 2.6 s.
local function holdDoor(player: Player, h: any, i: number, s: number): { string }
	local model, state, leaf = doorOf(h, i)
	if not model or not leaf or typeof(state.use) ~= "function" then
		return { "no such door" }
	end
	state.unlock()
	if state.open then
		state.set(false)
		task.wait(2.3)
	end
	local c, n, _, _, foot = leafGeom(leaf)
	local floorY = boxAt(h, c + n * s * GAP + Vector3.new(0, 3 - leaf.Size.Y / 2, 0)) or foot
	local root = standAt(player, c + n * s * (GAP + math.min(leaf.Size.X, leaf.Size.Z) / 2), c, floorY)
	if not root then
		return { "no character" }
	end
	state.use(player)
	local moved, most = watch(root, 2.6)
	return {
		string.format(
			"%s door %d from side %+d: opened %s, swung %s, moved %.2f (most %.2f), leaf %s at 2.6 s",
			tostring(h.id),
			i,
			s,
			tostring(state.open == true),
			if state.side == -1 then "the other way" else "as built",
			moved,
			most,
			if leaf.CanCollide then "solid" else "still a ghost"
		),
		string.format("leaf %.1f, %.1f, %.1f", leaf.Position.X, leaf.Position.Y, leaf.Position.Z),
		string.format("you %.1f, %.1f, %.1f", root.Position.X, root.Position.Y, root.Position.Z),
		string.format("shut it was at %.1f, %.1f, %.1f facing %.2f, 0, %.2f", c.X, c.Y, c.Z, n.X, n.Z),
	}
end

local function nearestDoor(player: Player): (any, number?)
	local root = rootOf(player)
	local best, bestI, bestD = nil, nil, math.huge
	for _, h in houses(nil) do
		for i in h.doors or {} do
			local _, _, leaf = doorOf(h, i)
			if leaf and root then
				local d = (leaf.Position - root.Position).Magnitude
				if d < bestD then
					best, bestI, bestD = h, i, d
				end
			end
		end
	end
	return best, bestI
end

local function shoveSafe(player: Player): { string }
	local root = rootOf(player)
	local best: Model?, bestD = nil, math.huge
	for _, h in houses(nil) do
		for _, m in h.safes or {} do
			if typeof(m) == "Instance" and m:IsA("Model") and m:GetAttribute("Opened") == nil and root then
				local d = (m:GetPivot().Position - root.Position).Magnitude
				if d < bestD then
					best, bestD = m, d
				end
			end
		end
	end
	local door = best and best:FindFirstChild("Door", true)
	local body = best and (best.PrimaryPart or best:FindFirstChild("Body", true))
	if not best or not door or not door:IsA("PVInstance") or not body or not body:IsA("BasePart") then
		return { "no shut safe with a door" }
	end
	if typeof(hook) ~= "table" or typeof(hook.safe) ~= "function" then
		return { "no `career safe` (Career/Tools)" }
	end
	-- In the door's arc: straight out from its middle, half its width off.
	local dp = door:GetPivot().Position
	local front = flat(dp - body.Position)
	front = if front.Magnitude > 0.05 then front.Unit else flat(body.CFrame.LookVector).Unit
	local size: Vector3
	if door:IsA("Model") then
		local _, sz = door:GetBoundingBox()
		size = sz
	else
		size = (door :: BasePart).Size
	end
	local wide = math.max(size.X, size.Z)
	local floorY = body.Position.Y - body.Size.Y / 2
	for _, h in houses(nil) do
		if table.find(h.safes or {}, best) then
			floorY = boxAt(h, dp) or floorY
		end
	end
	local r = standAt(player, dp + front * (wide / 2 + 0.6), dp, floorY)
	if not r then
		return { "no character" }
	end
	local said = hook.safe(player, "open")
	local moved, most = watch(r, 2.2)
	return {
		string.format(
			"safe %s (door %.1f wide) · NO_SHOVE %s · %s · moved %.2f (most %.2f)",
			tostring(best:GetAttribute("HouseId")),
			wide,
			tostring(Motion.NO_SHOVE),
			tostring(said),
			moved,
			most
		),
	}
end

function RoomCheck.init(_game: any, out_: any, ctx_: any)
	out = out_
	ctx = ctx_
end

function RoomCheck.debug(d: { [string]: any })
	hook = d
	d.rooms = function(_player: Player, arg: any): any
		if not out or not out.Houses then
			return "no town"
		end
		return measure(if arg ~= nil then tostring(arg) else nil)
	end
	d.shove = function(player: Player, arg: any): any
		if not out or not out.Houses then
			return "no town"
		end
		local what = string.lower(tostring(arg or ""))
		if what == "off" or what == "on" then
			Motion.NO_SHOVE = what == "on"
			return "Motion.NO_SHOVE = " .. tostring(Motion.NO_SHOVE)
		elseif what == "list" then
			local rows = {}
			for _, h in houses(nil) do
				local names = {}
				for i in h.doors or {} do
					local model, state = doorOf(h, i)
					if model then
						table.insert(
							names,
							string.format(
								"%d %s %s%s",
								i,
								tostring(model:GetAttribute("Kind") or model.Name),
								tostring(state.prompt.ObjectText),
								if state.open then " (open)" else ""
							)
						)
					end
				end
				table.insert(
					rows,
					string.format("%s [%s]: %s", tostring(h.id), tostring(h.kind), table.concat(names, " · "))
				)
			end
			return rows
		elseif what == "safe" then
			return shoveSafe(player)
		end
		local hid, hn, hs = string.match(tostring(arg or ""), "^hold:(.-):(%d+):([+-]%d)$")
		if hid then
			local from = tonumber(hs) or 1
			for _, h in houses(nil) do
				if tostring(h.id) == hid then
					return holdDoor(player, h, tonumber(hn) or 1, if from < 0 then -1 else 1)
				end
			end
			return "no house " .. hid
		end
		local id, n = string.match(tostring(arg or ""), "^(.-):(%d+)$")
		if id and n then
			for _, h in houses(nil) do
				if tostring(h.id) == id then
					return shoveDoor(player, h, tonumber(n) :: number)
				end
			end
			return "no house " .. id
		end
		local h, i = nearestDoor(player)
		if not h or not i then
			return "no door"
		end
		return shoveDoor(player, h, i)
	end
end

return RoomCheck
