-- ModuleScript → Server.Nights.Night2.Safe
-- The foreman's safe: an optional side-puzzle in the boarded office (the blindlings' nest is in
-- there too, so dialling it in is a gamble). A squat iron safe with a combination dial
-- (Game.Combo, three digits, new every round). Scratched inside the bezel: THE CHECKS THAT NEVER
-- CAME BACK, meaning the brass lamp checks of the men left below.
--   • Some rounds the lamp-man chalked them under the LAMP CHECKS board at the landing:
--     "NOT RETURNED  4 · 1 · 7".
--   • Other rounds the chalk only says "ASK BROTHER AMOS", and the numbers are in his prayer
--     list on the chapel's front pew (the chapel key is in the office: a longer trail).
-- Inside: a spare battery, a little money and the foreman's pay book (the story behind it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local Motion = require(script.Parent.Parent.Parent.Motion)
local Props = require(script.Parent.Props)

local Safe = {}

local O = Shared.Layout.Origin
local function L(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

local GROUP = "Night2"
local IRON = Color3.fromRGB(44, 54, 48)
local IRON_DARK = Color3.fromRGB(30, 36, 32)
local BRASS = Color3.fromRGB(160, 128, 66)
local BRASS_DARK = Color3.fromRGB(112, 88, 46)
local WOOD = Color3.fromRGB(78, 58, 38)
local PAPER = Color3.fromRGB(196, 186, 152)
local OPEN_ANGLE = -1.75 -- the door swings out to the viewer's left

local Game
local lock = nil
local container = nil
local door: Motion.Hinge? = nil
local chalk: TextLabel? = nil
local prayer: BasePart? = nil
local prayerText = ""
local clueWhere = "?"

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?)
	return Props.part(parent, {
		Name = name,
		Size = size,
		CFrame = cf,
		Color = color,
		Material = mat or Enum.Material.Metal,
	})
end

local function cylinder(parent: Instance, name: string, d: number, len: number, cf: CFrame, color: Color3)
	local p = part(parent, name, Vector3.new(len, d, d), cf, color)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function clearAt(cf: CFrame, size: Vector3): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace.Terrain }
	return #workspace:GetPartBoundsInBox(cf, size, params) == 0
end

-- The safe: on a plinth against the office's west wall, door to the room.
local function buildSafe(parent: Instance): (BasePart?, BasePart?)
	local W, H, D = 2.6, 3.0, 2.2
	local facing = Vector3.xAxis
	local base: CFrame? = nil
	for _, dz in { 0, -2, 2, -4, 4, -6 } do
		local from = L(-26, 3.5, -31 + dz)
		local wall = Props.cast(from, Vector3.new(-12, 0, 0))
		if wall then
			local g = Props.floor(Vector3.new(wall.Position.X + D / 2 + 0.35, from.Y, from.Z), 3)
			if g then
				local cf = CFrame.lookAt(g, g + facing)
				if clearAt(cf * CFrame.new(0, H / 2 + 0.45, 0), Vector3.new(W + 0.3, H, D + 0.6)) then
					base = cf
					break
				end
			end
		end
	end
	if not base then
		warn("[Night2.Safe] no room for the foreman's safe")
		return nil, nil
	end
	local m = Instance.new("Model")
	m.Name = "ForemanSafe"
	m.Parent = parent
	part(m, "Plinth", Vector3.new(W + 0.2, 0.3, D + 0.2), base * CFrame.new(0, 0.15, 0), IRON_DARK)
	local body = part(m, "Body", Vector3.new(W, H, D), base * CFrame.new(0, 0.3 + H / 2, 0), IRON)
	body.Material = Enum.Material.CorrodedMetal
	-- Rivets round the front, a brass plate on top.
	for _, x in { -W / 2 + 0.15, W / 2 - 0.15 } do
		for k = 0, 4 do
			local y = 0.45 + k * (H - 0.3) / 4
			local r = part(m, "Rivet", Vector3.new(0.12, 0.12, 0.06), base * CFrame.new(x, y, -D / 2 - 0.02), IRON_DARK)
			r.Shape = Enum.PartType.Ball
		end
	end
	local plate = part(m, "Plate", Vector3.new(1.5, 0.04, 0.5), base * CFrame.new(0, 0.3 + H + 0.02, -0.2), BRASS)
	Props.label(plate, "PAYROLL", {
		Face = Enum.NormalId.Top,
		Font = Enum.Font.Fondamento,
		TextColor3 = Color3.fromRGB(60, 44, 20),
	})

	-- The door, its dial and handle, hinged on the viewer's left (the safe's +X side).
	local dw, dh = W - 0.5, H - 0.6
	local dy = 0.3 + H / 2
	local dz = -D / 2 - 0.08
	local doorModel = Instance.new("Model")
	doorModel.Name = "Door"
	doorModel.Parent = m
	local slab = part(doorModel, "DoorSlab", Vector3.new(dw, dh, 0.16), base * CFrame.new(0, dy, dz), IRON)
	slab.Material = Enum.Material.CorrodedMetal
	doorModel.PrimaryPart = slab
	local face = base * CFrame.new(0, dy, dz - 0.08)
	local spin = CFrame.Angles(0, math.rad(90), 0)
	cylinder(doorModel, "Bezel", 0.95, 0.06, face * CFrame.new(-0.1, 0.4, -0.02) * spin, BRASS_DARK)
	local dial = cylinder(doorModel, "Dial", 0.72, 0.14, face * CFrame.new(-0.1, 0.4, -0.08) * spin, BRASS)
	part(doorModel, "DialMark", Vector3.new(0.05, 0.16, 0.04), face * CFrame.new(-0.1, 0.72, -0.07), BRASS_DARK)
	cylinder(doorModel, "Knob", 0.26, 0.2, face * CFrame.new(-0.1, 0.4, -0.22) * spin, BRASS_DARK)
	part(doorModel, "Handle", Vector3.new(0.9, 0.12, 0.12), face * CFrame.new(-0.1, -0.45, -0.28), BRASS)
	for _, x in { -0.5, 0.3 } do
		part(doorModel, "Standoff", Vector3.new(0.1, 0.1, 0.24), face * CFrame.new(x, -0.45, -0.13), BRASS_DARK)
	end
	local name =
		part(doorModel, "NamePlate", Vector3.new(1.3, 0.36, 0.03), face * CFrame.new(-0.1, -0.95, -0.01), BRASS)
	Props.label(name, "C. HALE · FOREMAN", { Font = Enum.Font.Fondamento, TextColor3 = Color3.fromRGB(56, 40, 18) })
	for _, y in { dh / 2 - 0.35, -dh / 2 + 0.35 } do
		local pin = part(
			m,
			"Hinge",
			Vector3.new(0.5, 0.16, 0.16),
			base * CFrame.new(dw / 2 + 0.06, dy + y, dz) * CFrame.Angles(0, 0, math.rad(90)),
			IRON_DARK
		)
		pin.Shape = Enum.PartType.Cylinder
	end
	-- (A dark inside, so an open door doesn't show solid iron.)
	local inside =
		part(m, "Inside", Vector3.new(dw - 0.1, dh - 0.1, 0.05), base * CFrame.new(0, dy, -D / 2 + 0.01), IRON_DARK)
	inside.Material = Enum.Material.SmoothPlastic
	inside.Color = Color3.fromRGB(14, 14, 12)
	door = Motion.hinge(doorModel, base * CFrame.new(dw / 2 + 0.06, dy, dz))
	return body, dial
end

-- The lamp-check board on the landing's north wall, by the lamp-room shelves: rows of brass
-- checks on hooks, a few hooks bare, and the lamp-man's chalk underneath.
local function buildBoard(parent: Instance): boolean
	local size = Vector3.new(4.6, 3.7, 0.15)
	-- Chalk on the rock (Props.writing) can't be found by a spatial query: keep clear of it by hand.
	local writing = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Writing" and (d.Position - L(-220, 5, -18)).Magnitude < 40 then
			table.insert(writing, d)
		end
	end
	local function chalkNear(p: Vector3): boolean
		for _, w in writing do
			if math.abs(w.Position.X - p.X) < w.Size.X / 2 + size.X / 2 + 0.3 and math.abs(w.Position.Z - p.Z) < 3 then
				return true
			end
		end
		return false
	end
	-- Left of the lamp-man's locker, else farther along that wall.
	for _, x in { -236.5, -203.5, -237.5 } do
		local from = L(x, 6, -15)
		local hit = Props.cast(from, Vector3.new(0, 0, -14))
		if hit and math.abs(hit.Normal.Y) < 0.6 and not chalkNear(hit.Position) then
			local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit
			local at = hit.Position + n * (size.Z / 2 + 0.25)
			local cf = CFrame.lookAt(at, at + n)
			if clearAt(cf, size + Vector3.new(0, 0, 0.3)) then
				local m = Instance.new("Model")
				m.Name = "LampCheckBoard"
				m.Parent = parent
				part(m, "Board", size, cf, WOOD, Enum.Material.WoodPlanks)
				local header = part(
					m,
					"Header",
					Vector3.new(4.2, 0.5, 0.03),
					cf * CFrame.new(0, size.Y / 2 - 0.35, -size.Z / 2 - 0.02),
					Color3.fromRGB(56, 42, 28),
					Enum.Material.Wood
				)
				Props.label(
					header,
					"LAMP CHECKS",
					{ Font = Enum.Font.Fondamento, TextColor3 = Color3.fromRGB(196, 170, 110) }
				)
				local rng = Random.new(1904)
				for row = 0, 2 do
					for col = 0, 7 do
						local hx = -1.75 + col * 0.5
						local hy = 0.95 - row * 0.64
						local peg = cf * CFrame.new(hx, hy, -size.Z / 2 - 0.07)
						part(m, "Hook", Vector3.new(0.06, 0.06, 0.14), peg, IRON_DARK)
						if rng:NextNumber() > 0.16 then
							cylinder(
								m,
								"Check",
								0.3,
								0.04,
								peg
									* CFrame.new(0, -0.17, -0.02)
									* CFrame.Angles(0, math.rad(90), math.rad(rng:NextNumber(-8, 8))),
								BRASS:Lerp(BRASS_DARK, rng:NextNumber())
							)
						end
					end
				end
				-- The lamp-man's slate along the bottom (on the board, so the rock never eats it).
				local slate = part(
					m,
					"Slate",
					Vector3.new(4.3, 0.95, 0.04),
					cf * CFrame.new(0, -size.Y / 2 + 0.6, -size.Z / 2 - 0.02),
					Color3.fromRGB(34, 36, 38),
					Enum.Material.Slate
				)
				local gui = Props.label(slate, "NOT RETURNED", {
					Font = Enum.Font.PermanentMarker,
					TextColor3 = Color3.fromRGB(214, 212, 198),
					TextTransparency = 0.1,
				})
				chalk = gui:FindFirstChildWhichIsA("TextLabel")
				return true
			end
		end
	end
	warn("[Night2.Safe] no wall for the lamp-check board")
	return false
end

-- Brother Amos's prayer list, left on the chapel's front pew.
local function buildPrayer(parent: Instance)
	-- (On the pew's seat: Props.cast sees only rock, so this one sees parts too.)
	local at: Vector3? = nil
	for _, x in { 162.2, 158.8 } do
		local hit = workspace:Raycast(L(x, 12, 123), Vector3.new(0, -14, 0))
		if hit and hit.Instance ~= workspace.Terrain and hit.Position.Y > L(0, 3, 0).Y then
			at = hit.Position
			break
		end
	end
	if not at then
		at = Props.floor(L(162.2, 6, 125.4), 4) or L(162.2, 2, 125.4)
	end
	assert(at, "prayer list spot")
	local p = Props.part(parent, {
		Name = "PrayerList",
		Size = Vector3.new(0.9, 0.04, 1.2),
		CFrame = CFrame.new(at + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0.35, 0),
		Color = PAPER,
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = "Read"
	pr.ObjectText = "A prayer list"
	pr.HoldDuration = 0
	pr.MaxActivationDistance = 6
	pr.RequiresLineOfSight = false
	pr.Parent = p
	pr.Triggered:Connect(function(player)
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if h and h.Health > 0 then
			Game.Nights.notify(player, 'A shaky prayer list: "' .. prayerText .. '"', PAPER)
		end
	end)
	prayer = p
end

function Safe.build(game_, parent: Instance)
	Game = game_
	if not Game.Combo then
		return
	end
	local body, dial = buildSafe(parent)
	if not body or not dial then
		return
	end
	buildBoard(parent)
	buildPrayer(parent)
	container = Game.Search.container(body, { group = GROUP, label = "Foreman's safe", time = 2.2, noise = 16 })
	lock = Game.Combo.lock(dial, {
		group = GROUP,
		label = "Foreman's safe",
		digits = 3,
		hint = "Scratched on the bezel: THE CHECKS THAT NEVER CAME BACK.",
		right = "The tumblers drop. Something heavy shifts inside.",
		wrong = "The handle won't turn. The bolts clank.",
		onOpen = function(player: Player?)
			if door then
				door.to(OPEN_ANGLE, 1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			end
			Net.Event:FireAllClients("Sfx", "DoorCreak", body.Position, { Volume = 0.7, PlaybackSpeed = 0.55 })
			if container and not container.searched then
				container.prompt.Enabled = true
			end
			if player then
				Game.Nights.notify(player, "The bolts draw back. The heavy door swings open.", PAPER)
				Game.Nights.feed(player.DisplayName .. " cracked the foreman's safe.")
			end
		end,
	})
end

-- Round start (after Search.reset): a new combination, chalked or prayed for somewhere.
function Safe.reset(rng: Random)
	if not lock or not container then
		return
	end
	if door then
		door.set(0)
	end
	Game.Combo.reset(GROUP)
	local pool = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 }
	local d = {}
	for _ = 1, 3 do
		table.insert(d, tostring(table.remove(pool, rng:NextInteger(1, #pool))))
	end
	local code = table.concat(d)
	lock.set(code)
	local inChapel = prayer ~= nil and rng:NextNumber() < 0.45
	if chalk then
		chalk.Text = if inChapel
			then "NOT RETURNED\nASK BROTHER AMOS"
			else string.format("NOT RETURNED\n%s · %s · %s", d[1], d[2], d[3])
	end
	prayerText = if inChapel
		then string.format(
			"Lord, keep the men whose lamps never came up. No. %s. No. %s. No. %s. Keep them, since the company won't.",
			d[1],
			d[2],
			d[3]
		)
		else "Lord, keep the fourteen warm down there, since the company won't."
	clueWhere = if inChapel then "chapel prayer list" elseif chalk then "lamp board" else "nowhere (no board!)"
	container.prompt.Enabled = false
	Game.Search.fillAmong({ container }, {
		{
			battery = 40,
			text = "Inside: an empty cash box, a battery and the foreman's pay book.",
			fn = function(player: Player)
				Game.Round.reward(player, 6, "The foreman's safe")
				task.delay(1.6, function()
					Game.Nights.notify(
						player,
						'Pay book, last entry: "3rd Oct. Paid in full for sealing No. 9. '
							.. "Hung every check back on the board for the inspector's count. "
							.. 'Three I never found."',
						PAPER
					)
				end)
			end,
		},
	}, rng)
	if game:GetService("RunService"):IsStudio() then
		print(string.format("[Night2.Safe] code %s (%s)", code, clueWhere))
	end
end

function Safe.debug(): string
	if not lock then
		return "no safe"
	end
	return string.format("code %s · clue: %s · open=%s", lock.code, clueWhere, tostring(lock.open))
end

function Safe.open(player: Player?)
	if lock then
		Game.Combo.force(lock, player)
	end
end

return Safe
