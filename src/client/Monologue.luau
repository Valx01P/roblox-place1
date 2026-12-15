-- ModuleScript → StarterPlayerScripts.Client.Monologue
-- The player's inner voice. Night 1's attention hints ("Your light carries out here.") showed that
-- one quiet line at the right moment teaches a system better than any tutorial, and it keeps you
-- inside the character's head. This watches your own state and, when something worth noticing
-- happens, thinks one short line through HUD.thought (the italic line at the bottom centre):
-- running loud, running out of breath, the light failing, being hurt (and the candy bar in your
-- pocket), creeping in the dark, going dark, being watched, losing whatever chased you, the first
-- sight of each kind of creature, a scream nearby, and a few places you walk into.
--
-- Rules, so it never nags:
--   • at most one line every GAP seconds, and never right on top of another thought (a new goal,
--     a body you looked over: AFTER_OTHER);
--   • every trigger speaks once a round; a few (footsteps, breath, the light, hurt) can come back,
--     rarely (their `again`), and only once whatever set them off has eased first (re-armed);
--   • only in play (GameState Phase "Playing"), alive, not in a cutscene or with the camera taken
--     (caught, a struggle), and not in the first moments of a round, after a cutscene or after
--     getting back up (QUIET_*);
--   • most stay quiet while you're hidden, in a car, running from something, or on the final run
--     (each trigger's flags say which of those it still speaks through).
-- Everything is forgotten when the round changes (any Phase change except into "Playing").
-- It only reads state (attributes, Controls, MonsterFX); it never changes how anything plays.
--
-- Studio: every line that fires prints "[Monologue] <trigger>: <text>". To see one on demand,
-- GigglesDebug:Invoke("give", "MonologueTest", "<path>") thinks a line from LINES[path] right now,
-- whatever the rules ("sprint.out", "sight.ForestCreep", "area.N1School"...; "reset" forgets this
-- round). Repeating the same value doesn't replicate, so add "#2", "#3"... to say one again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Areas = require(script.Parent.Areas) -- (where you are: each night's registered places)

local Monologue = {}

-- Lines ---------------------------------------------------------------------------------------------
-- Every word the monologue can think, by trigger. One is picked at random from a list (never the
-- same one twice running). First person, short, grounded, a little shaken; no UI words.
local LINES: { [string]: any } = {
	-- Running for a few seconds (the first time a round, then every few minutes at most): your
	-- feet carry (Config.Noise.Sprint; Night 1/2's attention meters count running most). By where
	-- you are: out in the open, inside a building, under the ground.
	sprint = {
		out = {
			"My footsteps are loud out here. Anything could hear me coming.",
			"I'm crashing along like an animal. Anything out there can hear me.",
			"Every step I run carries in this quiet.",
		},
		inside = {
			"My steps are echoing all through this place. Anything in here can hear me.",
			"Running in here is loud. Every step comes back off the walls.",
		},
		under = {
			"Every footstep rings off the rock. Down here, running is the loudest thing there is.",
			"The stone throws every step back at me. Anything down here can hear me running.",
		},
	},
	-- Stamina gone while running (with a candy bar on you: it gives your wind back too).
	breath = {
		"I can't... keep running. I need a second.",
		"My legs are burning. I can't run any more.",
		"Out of breath. I have to walk, just for a moment.",
	},
	breathSnack = {
		"I can't run any more. That candy bar might give me my wind back.",
		"Out of breath. Something sweet would put the legs back under me.",
	},
	-- The flashlight's last box (under 25%, while it's on). Nights you can wind it, nights you can't.
	lightLow = {
		wind = {
			"The light's fading. I'll have to wind it, somewhere quiet.",
			"The beam's going yellow. I need to crank it before it dies.",
		},
		batteries = {
			"The light's dying. I need batteries.",
			"Not much left in this battery. I need to find more.",
		},
	},
	-- The battery runs flat (a night's own list, by GameState Mode, wins over wind / batteries).
	lightDead = {
		wind = {
			"Dead. I'll have to wind it, and that crank is loud.",
			"The light's gone. I need to wind it, right here in the dark.",
		},
		batteries = {
			"The battery's dead. I'm in the dark until I find another.",
		},
	},
	-- Badly hurt: food helps (Config.Items.Snack heals). With one on you, the nudge is plainer.
	hurt = {
		"I'm hurt. I should eat something.",
		"I'm bleeding. I need to find something to eat, get my strength back.",
	},
	hurtSnack = {
		"That candy bar. Now's the time.",
		"I'm hurt. The candy bar in my pocket. I should eat it now.",
	},
	-- Crouch-walking with the light off, the first time a round: it's quiet (Footsteps, Survivors).
	creep = {
		"Slow and low. Quieter this way.",
		"Keep low, keep dark. I can barely hear my own steps.",
		"Crouched like this, nothing should hear me coming.",
	},
	-- Switched the light off somewhere dark, after having it on a while.
	dark = {
		"Dark. But at least nothing sees me.",
		"I can barely see. Neither can anything else.",
		"Darker. Safer, maybe.",
	},
	-- The stealth eye half open (player attribute "Seen"): something has started to notice you.
	watched = {
		"Something's looking this way. I need to get out of sight.",
		"I can feel something watching me. Find cover.",
	},
	-- A chase by the monster ended and you're still on your feet (hidden: it went past).
	lost = {
		"I think I lost it. Keep quiet. Keep moving.",
		"Nothing behind me. For now.",
	},
	lostHidden = {
		"It's gone past. Wait. Don't move yet.",
		"I can't hear it any more. Stay still a little longer.",
	},
	-- A creature's scream close by (its Alert, a keyed "SfxStart"): screams bring the others.
	scream = {
		Classmate = {
			"That scream was a child's. Anything close will have heard it.",
			"A kid screaming. Something will come to see what that was.",
		},
		other = {
			"That shriek carried. Things will come to see what it was.",
			"Something screamed. Whatever's nearby heard that too.",
		},
	},
	-- First sight of each kind of creature (workspace.Minions, attribute Minion = kind): on screen,
	-- in plain view and close enough to make out.
	sight = {
		-- Night 1
		ForestCreep = {
			"What is that? It's... smiling.",
			"Something tall between the trees. It's grinning at me.",
			"Those legs. That grin. It hasn't blinked once.",
		},
		Classmate = {
			"A child? No... that face isn't right.",
			"Is that a kid? Its head's too big. Its mouth just hangs open.",
		},
		SchoolRat = {
			"Rats. Big ones. Too big.",
			"Something scurrying. Rats, the size of cats.",
		},
		HallCreep = {
			"Something tall in the hall. It's just standing there, watching me.",
			"Its arms hang past its knees. It hasn't moved. It's watching.",
		},
		CaveCreep = {
			"Someone's out there. No... it's walking wrong.",
			"Pale. Barefoot. It's feeling its way between the trees.",
			"There's more than one. I can hear them all around.",
		},
		-- Night 4
		WoodsDog = {
			"A dog. No... its mouth is all wrong.",
			"Black dogs in the trees. They're not barking. That's worse.",
		},
		CampDog = {
			"Dogs. Guarding something. They haven't seen me yet.",
			"A dog on a chain that's snapped. Ribs showing. It's hungry.",
			"It hasn't barked. It's just watching me, head low.",
		},
		Rat = {
			"Rats in the bins. Big ones.",
			"Something under the boards. A lot of somethings.",
		},
		Gnome = {
			"A garden gnome. I'd swear it was facing the other way.",
			"Little painted faces. Every one of them turned toward me.",
		},
		Bigfoot = {
			"That's not a bear. Bears don't stand like that.",
			"Something huge in the trees. On two legs. Watching.",
		},
		-- Career (2026-12-12; 2026-12-13: each says what to do about it. The king: run. A shade:
		-- leave it be. The walker: keep your distance.)
		FleshKing = {
			"Something huge. Its skin... those are faces. All over it. I'm not staying to count them.",
			"Every face on it just turned my way. Run. Don't look back, run.",
		},
		Shade = {
			"A mask. Just a white mask, floating in the dark. Only the one. I'd leave it that way.",
			"There's someone standing there. I can only see the face. I'm not touching it.",
		},
		Skinwalker = {
			"Someone's there. He's stopped walking. He's just looking at me, and smiling.",
			"He isn't coming over. He's only watching. I shouldn't get any closer than this.",
		},
		-- Any kind without its own lines.
		default = {
			"What is that? Something's moving over there.",
			"Something's there. Something wrong.",
		},
	},
	-- ...when that first sight is of one held still in your own beam (model attribute Frozen).
	frozen = {
		Classmate = {
			"It went dead still the moment my light found it.",
			"It only stops when the light's on it.",
		},
		HallCreep = {
			"It froze in my light. It can't stand it.",
			"My light pinned it where it stands. It hates the light.",
		},
	},
	-- Walking into a place, the first time a round (client Areas names; "N1School" is Night 1's
	-- school, World.insideSchool). Only on the way in: a night that starts inside says nothing.
	area = {
		N1School = {
			"Inside. Every sound I make carries down these halls.",
			"Chalk and damp. Nobody's been in here for years.",
		},
		N4Camp = {
			"The camp. Rows of dark cabins, and not a voice anywhere.",
			"Where is everyone? A whole camp, and it's this quiet.",
			"Every window's dark. Any one of them could have someone behind it.",
		},
		N4Basement = {
			"A basement under a summer camp. What did they need it for?",
			"Concrete and damp. Down here nobody would hear a thing.",
		},
		N4Indoor = {
			"Inside. The floorboards give me away with every step.",
			"Dust on everything. Nobody's slept here in years.",
			"Inside, out of sight. But there's only one way out of a room.",
		},
		N4Road = {
			"Out on foot. The road's open; the trees aren't.",
			"Nothing but trees and the road. My light will show for a long way out here.",
		},
		N4Lake = {
			"The water's flat and black. Sound carries right across it.",
			"The lake. Every splash I make, the far shore hears.",
		},
	},
}

-- Tunables ------------------------------------------------------------------------------------------

local TICK = 0.25 -- seconds between looks at your state
local GAP = 25 -- seconds between two monologue lines, whatever they are
local AFTER_OTHER = 8 -- ...and at least this long after any other thought (a goal, a body)
local QUIET_START = 20 -- seconds of quiet once a round's play begins (its goal thought comes first)
local QUIET_CUTSCENE = 8 -- ...after a cutscene lets go of you
local QUIET_RESPAWN = 10 -- ...after getting back up

local SPRINT_FOR = 3 -- seconds of running before your footsteps line
local SPRINT_AGAIN = 240 -- ...and then at most this often
local AFTER_CHASE = 8 -- (running from something, or just after, isn't "running loud")
local BREATH_AGAIN = 300
local BREATH_REARM = 0.9 -- stamina back over this before it can come again
local LOW_LIGHT = 25 -- battery % (the HUD's "Battery low")
local LOW_LIGHT_ARM = 40 -- the battery has to have been over this first (a night may start low)
local LOW_LIGHT_AGAIN = 200
local DEAD_LIGHT_ARM = 30
local DEAD_LIGHT_AGAIN = 300
local HURT_AT = 0.45 -- health fraction
local HURT_REARM = 0.8
local HURT_AGAIN = 150
local CREEP_FOR = 2 -- seconds crouch-walking with the light off
local LIGHT_ON_FOR = 4 -- the light was on at least this long before you switched it off...
local DARK_AFTER = { 2.5, 15 } -- ...and it's been off this long (the window to say it in)
local WATCHED_AT = 0.45 -- the stealth eye this far open
local CHASE_MIN = 3 -- a chase this long, then...
local LOST_AFTER = { 4, 25 } -- ...over for this long: you lost it
local SCREAM_RANGE = 90 -- studs: a scream this close
local SCREAM_FRESH = 8 -- seconds a scream stays worth a thought
local ENTER_AFTER = { 1.5, 20 } -- seconds inside a place before its line, and the window after

-- Seeing a creature: on screen, well inside the edges, a clear line to it, for SIGHT_HOLD
-- seconds, and close enough to make out: SIGHT_NEAR in the dark, SIGHT_LIT in your beam or in
-- a lit place (big ones from farther).
local SIGHT_HOLD = 0.4
local SIGHT_NEAR = 28
local SIGHT_LIT = 60
local SIGHT_FAR: { [string]: number } = { Bigfoot = 75 }
local SIGHT_EDGE = 0.1 -- fraction of the screen at each edge that doesn't count
local BEAM_COS = math.cos(math.rad(30)) -- inside your flashlight's cone
local FROZEN_NEAR = 34 -- a "frozen in my light" first sight: this close, in your beam

-- What kind of place each client Areas name is: "out" (woods, an island, a road), "inside" (a
-- building) or "under" (a mine, a crypt). Anything else counts as out.
local PLACE_KIND: { [string]: string } = {
	N1School = "inside",
	N4Camp = "out",
	N4Indoor = "inside",
	N4Road = "out",
	N4Basement = "under",
	N4Lake = "out",
}
-- Places with their own light (switching your torch off there isn't "dark"; you can see farther).
local function placeLit(place: string, gs: Instance): boolean
	if place == "N1School" then
		return gs:GetAttribute("PowerOn") == true
	elseif place == "N4Indoor" or place == "N4Camp" then
		return gs:GetAttribute("N4Power") == true
	end
	return false
end

-- State --------------------------------------------------------------------------------------------

local player = Players.LocalPlayer
local gs = Net.gameState()
local IS_STUDIO = RunService:IsStudio()

type Deps = {
	HUD: any,
	Controls: any?,
	MonsterFX: any?,
	Scares: any?,
}

-- What a trigger sees each tick.
type Snap = {
	now: number,
	dt: number,
	hum: Humanoid,
	cam: Camera,
	night: string,
	place: string,
	where: string, -- "out" | "inside" | "under"
	lit: boolean, -- the place has its own light
	hidden: boolean,
	seated: boolean,
	chased: boolean, -- something is after you (the monster or a creature)
	monsterChase: boolean, -- the monster is
	escape: boolean, -- the final run (Stage "Escape")
	lightOn: boolean,
	holdingLight: boolean,
	battery: number,
	stamina: number,
	sprinting: boolean,
	crouching: boolean,
	moving: boolean,
	snack: boolean, -- a candy bar on you
	minions: { Model },
}

-- A trigger: `check` runs every tick (so it can keep its own timers) and returns a LINES path when
-- it has something to say, plus what to do if it's said. Flags say which awkward moments it still
-- speaks through; `again` is how soon it can speak again this round (nil: once a round). `onLife`
-- forgets its timers when you die or get back up (a chase or a light from before doesn't count).
type Trigger = {
	id: string,
	check: (Snap) -> (string?, (() -> ())?),
	onLife: (() -> ())?,
	again: number?,
	hidden: boolean?,
	chased: boolean?,
	seated: boolean?,
	escape: boolean?,
}

local deps: Deps
local triggers: { Trigger } = {}
local firedAt: { [string]: number } = {}
local lastPicked: { [string]: string } = {}
local lastSaid = -math.huge
local lastOther = -math.huge
local quietUntil = 0
local lastSprintAt = -math.huge
local lastChasedAt = -math.huge
local heardScream: { group: string, at: number }? = nil

local function lines(path: string): { string }?
	local node: any = LINES
	for part in string.gmatch(path, "[^%.]+") do
		if type(node) ~= "table" then
			return nil
		end
		node = node[part]
	end
	if type(node) == "table" and type(node[1]) == "string" then
		return node
	end
	return nil
end

-- The first of `paths` that has lines (a night's own list before the general one).
local function firstOf(paths: { string }): string?
	for _, p in paths do
		if lines(p) then
			return p
		end
	end
	return nil
end

local function pick(path: string): string?
	local list = lines(path)
	if not list then
		return nil
	end
	local choice = list[math.random(1, #list)]
	if #list > 1 and choice == lastPicked[path] then
		local i = table.find(list, choice) :: number
		choice = list[i % #list + 1]
	end
	lastPicked[path] = choice
	return choice
end

local function think(path: string, why: string): boolean
	local text = pick(path)
	if not text then
		return false
	end
	deps.HUD.thought(text)
	if IS_STUDIO then
		print(string.format("[Monologue] %s: %s", why, text))
	end
	return true
end

-- Sight --------------------------------------------------------------------------------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- Nothing solid between the camera and `to` (see-through parts: trigger boxes, glass panes,
-- invisible walls, don't count).
local function clearLine(from: Vector3, to: Vector3, model: Model): boolean
	local exclude: { Instance } = { model }
	if player.Character then
		table.insert(exclude, player.Character)
	end
	rayParams.FilterDescendantsInstances = exclude
	local dir = to - from
	for _ = 1, 4 do
		local hit = workspace:Raycast(from, dir, rayParams)
		if not hit then
			return true
		end
		local part = hit.Instance
		if part:IsDescendantOf(model) then
			return true
		end
		if part:IsA("BasePart") and not part:IsA("Terrain") and part.Transparency > 0.8 then
			rayParams:AddToFilter(part)
		else
			return false
		end
	end
	return false
end

local function onScreen(cam: Camera, p: Vector3): boolean
	local v, visible = cam:WorldToViewportPoint(p)
	if not visible or v.Z <= 0 then
		return false
	end
	local size = cam.ViewportSize
	return v.X > size.X * SIGHT_EDGE
		and v.X < size.X * (1 - SIGHT_EDGE)
		and v.Y > size.Y * SIGHT_EDGE
		and v.Y < size.Y * (1 - SIGHT_EDGE)
end

-- Can you see `m` right now? Also: is it in your own beam, this close?
local function canSee(m: Model, kind: string, s: Snap): (boolean, boolean)
	if m:GetAttribute("MinionState") == "Dead" then
		return false, false
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return false, false
	end
	local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false, false
	end
	local head = m:FindFirstChild("Head")
	local top = if head and head:IsA("BasePart") then head.Position else root.Position + Vector3.new(0, 1.5, 0)
	local from = s.cam.CFrame.Position
	local offset = top - from
	local dist = offset.Magnitude
	if dist < 0.5 then
		return false, false
	end
	local inBeam = s.lightOn and offset.Unit:Dot(s.cam.CFrame.LookVector) >= BEAM_COS
	local range = math.max(if inBeam or s.lit then SIGHT_LIT else SIGHT_NEAR, SIGHT_FAR[kind] or 0)
	if dist > range then
		return false, false
	end
	for _, p in { top, root.Position } do
		if onScreen(s.cam, p) and clearLine(from, p, m) then
			return true, inBeam and dist <= FROZEN_NEAR
		end
	end
	return false, false
end

-- Triggers -----------------------------------------------------------------------------------------
-- In priority order: when several want to speak on the same tick, the first allowed one does.

local function buildTriggers(): { Trigger }
	local list: { Trigger } = {}

	-- First sight of each kind (each kind once a round).
	do
		local seenKinds: { [string]: boolean } = {}
		local watching: { [Model]: number } = {}
		table.insert(list, {
			id = "sight",
			again = 0,
			hidden = true,
			chased = true,
			seated = true,
			escape = true,
			check = function(s: Snap)
				local still: { [Model]: number } = {}
				local found: Model?, foundKind: string?, foundFrozen = nil, nil, false
				for _, m in s.minions do
					local kind = m:GetAttribute("Minion")
					if typeof(kind) ~= "string" or seenKinds[kind] then
						continue
					end
					local visible, close = canSee(m, kind, s)
					if visible then
						local held = (watching[m] or 0) + s.dt
						still[m] = held
						if held >= SIGHT_HOLD and not found then
							found, foundKind = m, kind
							foundFrozen = close and m:GetAttribute("Frozen") == true
						end
					end
				end
				watching = still
				if not found or not foundKind then
					return nil
				end
				local kind = foundKind :: string
				local path = if foundFrozen then firstOf({ "frozen." .. kind }) else nil
				path = path or firstOf({ "sight." .. kind, "sight.default" })
				return path, function()
					seenKinds[kind] = true
					watching = {}
				end
			end,
			onLife = function()
				watching = {}
			end,
		})
	end

	-- A scream close by (heard through Monologue.onSfxStart).
	do
		local said: { [string]: boolean } = {}
		table.insert(list, {
			id = "scream",
			again = 0,
			hidden = true,
			chased = true,
			seated = true,
			check = function(s: Snap)
				local h = heardScream
				if not h or said[h.group] then
					return nil
				end
				if s.now - h.at > SCREAM_FRESH then
					heardScream = nil
					return nil
				end
				return "scream." .. h.group, function()
					said[h.group] = true
					heardScream = nil
				end
			end,
		})
	end

	-- Badly hurt.
	do
		local armed = true
		table.insert(list, {
			id = "hurt",
			again = HURT_AGAIN,
			hidden = true,
			seated = true,
			check = function(s: Snap)
				if s.hum.MaxHealth <= 0 or gs:GetAttribute("CareerBrawl") == true then
					return nil -- (a town brawl, Career/Brawl: being hurt is the game there)
				end
				local frac = s.hum.Health / s.hum.MaxHealth
				if frac >= HURT_REARM then
					armed = true
				end
				if not armed or frac > HURT_AT or s.hum.Health <= 0 then
					return nil
				end
				return if s.snack then "hurtSnack" else "hurt", function()
					armed = false
				end
			end,
		})
	end

	-- The battery runs flat (after it had some charge this round).
	do
		local armed = false
		table.insert(list, {
			id = "lightDead",
			again = DEAD_LIGHT_AGAIN,
			chased = true,
			check = function(s: Snap)
				if s.battery >= DEAD_LIGHT_ARM then
					armed = true
				end
				if not armed or s.battery > 0.5 then
					return nil
				end
				local wind = Config.getDifficulty(s.night).WindEnabled ~= false
				return firstOf({ "lightDead." .. s.night, if wind then "lightDead.wind" else "lightDead.batteries" }),
					function()
						armed = false
					end
			end,
		})
	end

	-- Out of breath.
	do
		local armed = true
		table.insert(list, {
			id = "breath",
			again = BREATH_AGAIN,
			chased = true,
			escape = true,
			check = function(s: Snap)
				if s.stamina >= BREATH_REARM then
					armed = true
				end
				if not armed or s.stamina > 0.02 or s.now - lastSprintAt > 0.8 then
					return nil
				end
				return if s.snack then "breathSnack" else "breath", function()
					armed = false
				end
			end,
		})
	end

	-- Something has started to notice you (the stealth eye half open, before any chase).
	table.insert(list, {
		id = "watched",
		check = function(s: Snap)
			local seen = tonumber(player:GetAttribute("Seen")) or 0
			if seen >= WATCHED_AT and not s.monsterChase then
				return "watched"
			end
			return nil
		end,
	})

	-- A chase by the monster ended, and you're still up.
	do
		local chaseFor = 0
		local endedAt: number? = nil
		table.insert(list, {
			id = "lost",
			hidden = true,
			seated = true,
			check = function(s: Snap)
				if s.monsterChase then
					chaseFor += s.dt
					endedAt = nil
					return nil
				end
				if chaseFor >= CHASE_MIN then
					endedAt = s.now
				end
				chaseFor = 0
				local at = endedAt
				if not at or s.chased then
					return nil
				end
				local since = s.now - at
				if since > LOST_AFTER[2] then
					endedAt = nil
					return nil
				end
				if since < LOST_AFTER[1] then
					return nil
				end
				return if s.hidden then "lostHidden" else "lost"
			end,
			onLife = function()
				chaseFor, endedAt = 0, nil -- (caught isn't "lost it")
			end,
		})
	end

	-- Walking into a place (on the way in only).
	do
		local said: { [string]: boolean } = {}
		local prev: string? = nil
		local entered: { name: string, at: number }? = nil
		table.insert(list, {
			id = "area",
			again = 0,
			check = function(s: Snap)
				if prev ~= nil and s.place ~= prev then
					entered = if s.place ~= "" then { name = s.place, at = s.now } else nil
				end
				prev = s.place
				local e = entered
				if not e or said[e.name] or s.place ~= e.name then
					return nil
				end
				local since = s.now - e.at
				if since > ENTER_AFTER[2] then
					entered = nil
					return nil
				end
				if since < ENTER_AFTER[1] then
					return nil
				end
				local path = firstOf({ "area." .. e.name })
				if not path then
					return nil
				end
				return path, function()
					said[e.name] = true
					entered = nil
				end
			end,
			onLife = function()
				prev, entered = nil, nil -- (getting back up somewhere isn't walking in)
			end,
		})
	end

	-- The light's last box.
	do
		local armed = false
		table.insert(list, {
			id = "lightLow",
			again = LOW_LIGHT_AGAIN,
			check = function(s: Snap)
				if s.battery >= LOW_LIGHT_ARM then
					armed = true
				end
				if not armed or not s.lightOn or s.battery <= 0.5 or s.battery >= LOW_LIGHT then
					return nil
				end
				local wind = Config.getDifficulty(s.night).WindEnabled ~= false
				return if wind then "lightLow.wind" else "lightLow.batteries", function()
					armed = false
				end
			end,
		})
	end

	-- Running loud (not from something: that's no time to think about it).
	do
		local runFor = 0
		table.insert(list, {
			id = "sprint",
			again = SPRINT_AGAIN,
			check = function(s: Snap)
				if s.sprinting and s.moving then
					runFor += s.dt
				else
					runFor = 0
				end
				if runFor >= SPRINT_FOR and s.now - lastChasedAt > AFTER_CHASE then
					return "sprint." .. s.where
				end
				return nil
			end,
			onLife = function()
				runFor = 0
			end,
		})
	end

	-- Switched the light off somewhere dark.
	do
		local onFor = 0
		local offAt: number? = nil
		table.insert(list, {
			id = "dark",
			check = function(s: Snap)
				if s.lightOn then
					onFor += s.dt
					offAt = nil
				else
					-- (A flat battery or a switch to another item isn't you choosing the dark.)
					if onFor >= LIGHT_ON_FOR and s.battery > 0.5 and s.holdingLight then
						offAt = s.now
					end
					onFor = 0
				end
				local at = offAt
				if not at or s.lit then
					return nil
				end
				local since = s.now - at
				if since > DARK_AFTER[2] then
					offAt = nil
					return nil
				end
				return if since >= DARK_AFTER[1] then "dark" else nil
			end,
			onLife = function()
				onFor, offAt = 0, nil
			end,
		})
	end

	-- Creeping in the dark.
	do
		local creptFor = 0
		table.insert(list, {
			id = "creep",
			check = function(s: Snap)
				if s.crouching and s.moving and not s.lightOn then
					creptFor += s.dt
				else
					creptFor = 0
				end
				return if creptFor >= CREEP_FOR then "creep" else nil
			end,
			onLife = function()
				creptFor = 0
			end,
		})
	end

	return list
end

-- The tick -----------------------------------------------------------------------------------------

local function newRound()
	triggers = buildTriggers()
	firedAt = {}
	lastSaid = -math.huge
	heardScream = nil
end

local function newLife()
	for _, t in triggers do
		if t.onLife then
			t.onLife()
		end
	end
end

local function seatedInVehicle(hum: Humanoid): boolean
	return hum.SeatPart ~= nil or player:GetAttribute("Riding") ~= nil
end

local function minionList(): { Model }
	local out: { Model } = {}
	local folder = workspace:FindFirstChild("Minions")
	if folder then
		for _, m in folder:GetChildren() do
			-- (Not the spell book's: on our side, nothing to think twice about. Server Minions.summon.)
			if m:IsA("Model") and m:GetAttribute("Summoned") == nil then
				table.insert(out, m)
			end
		end
	end
	return out
end

-- (The "N1School" and "N4..." places in the tables above were the horror game's: its school
-- was found here by World.insideSchool until 2026-12-13. No area registers those names now.)
local function placeAt(p: Vector3): string
	local area = Areas.at(p)
	return if area then area.name else ""
end

local function snapshot(dt: number, now: number): Snap?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	if not hum or not root or not root:IsA("BasePart") or not cam then
		return nil
	end
	local Controls = deps.Controls
	local MonsterFX = deps.MonsterFX
	local night = tostring(gs:GetAttribute("Mode") or "")
	local place = placeAt(root.Position + Vector3.new(0, 2, 0))
	local minions = minionList()
	local minionChase = false
	for _, m in minions do
		if m:GetAttribute("MinionState") == "Chase" and m:GetAttribute("TargetId") == player.UserId then
			minionChase = true
			break
		end
	end
	local monsterChase = MonsterFX ~= nil and MonsterFX.chasingMe() == true
	local chased = monsterChase or minionChase
	if chased then
		lastChasedAt = now
	end
	local sprinting = if Controls and Controls.isSprinting
		then Controls.isSprinting() == true
		else player:GetAttribute("Sprinting") == true
	if sprinting then
		lastSprintAt = now
	end
	local crouching = if Controls and Controls.isCrouching
		then Controls.isCrouching() == true
		else player:GetAttribute("Crouching") == true
	return {
		now = now,
		dt = dt,
		hum = hum,
		cam = cam,
		night = night,
		place = place,
		where = PLACE_KIND[place] or "out",
		lit = placeLit(place, gs),
		hidden = player:GetAttribute("Hidden") == true or player:GetAttribute("Crawling") ~= nil,
		seated = seatedInVehicle(hum),
		chased = chased,
		monsterChase = monsterChase,
		escape = gs:GetAttribute("Stage") == "Escape",
		lightOn = player:GetAttribute("FlashlightOn") == true,
		holdingLight = Config.lightSource(player), -- (the flashlight, or a gun with the gun light)
		battery = tonumber(player:GetAttribute("Battery")) or 0,
		stamina = if Controls and typeof(Controls.stamina) == "number" then Controls.stamina else 1,
		sprinting = sprinting,
		crouching = crouching,
		moving = hum.MoveDirection.Magnitude > 0.1,
		snack = Config.itemCount(player, "Snack") > 0,
		minions = minions,
	}
end

-- May anything be said right now?
local function open(now: number): boolean
	if now < quietUntil or now - lastSaid < GAP or now - lastOther < AFTER_OTHER then
		return false
	end
	if player:GetAttribute("InCutscene") or player:GetAttribute("Grabbed") or player:GetAttribute("Ragdoll") then
		return false
	end
	local Scares = deps.Scares
	if Scares and Scares.isCameraLocked and Scares.isCameraLocked() then
		return false
	end
	return true
end

local function allowed(t: Trigger, s: Snap): boolean
	return (t.hidden or not s.hidden)
		and (t.chased or not s.chased)
		and (t.seated or not s.seated)
		and (t.escape or not s.escape)
end

local function ready(t: Trigger, now: number): boolean
	local at = firedAt[t.id]
	if at == nil then
		return true
	end
	return t.again ~= nil and now - at >= t.again
end

local function tick(dt: number)
	if gs:GetAttribute("Phase") ~= "Playing" or player:GetAttribute("Status") ~= "Alive" then
		return
	end
	local now = os.clock()
	local s = snapshot(dt, now)
	if not s then
		return
	end
	local canSpeak = open(now)
	local chosen: Trigger?, chosenPath: string?, chosenDone: (() -> ())? = nil, nil, nil
	-- Every trigger looks every tick (they keep their own timers); the first that may speak does.
	for _, t in triggers do
		local path, done = t.check(s)
		if path and not chosen and canSpeak and allowed(t, s) and ready(t, now) then
			chosen, chosenPath, chosenDone = t, path, done
		end
	end
	if chosen and chosenPath and think(chosenPath, chosen.id) then
		lastSaid = now
		firedAt[chosen.id] = now
		if chosenDone then
			chosenDone()
		end
	end
end

-- A creature's scream ("SfxStart" with a "scream<n>" key, played on its own body: server Minions).
local function onSfxStart(key: any, _name: any, where: any)
	if typeof(key) ~= "string" or string.sub(key, 1, 6) ~= "scream" or typeof(where) ~= "Instance" then
		return
	end
	local model: Instance? = where
	while model and model:GetAttribute("Minion") == nil do
		model = model.Parent
	end
	local cam = workspace.CurrentCamera
	if not model or not cam or not where:IsA("BasePart") then
		return
	end
	if (where.Position - cam.CFrame.Position).Magnitude > SCREAM_RANGE then
		return
	end
	local kind = model:GetAttribute("Minion")
	if kind == "Classmate" then
		heardScream = { group = "Classmate", at = os.clock() }
	elseif model:GetAttribute("TargetId") ~= player.UserId then
		-- (Not the one coming for you: that's no time to think about who else heard.)
		heardScream = { group = "other", at = os.clock() }
	end
end

function Monologue.init(dependencies: Deps)
	deps = dependencies
	newRound()
	quietUntil = os.clock() + QUIET_START -- (joined mid-round: settle in first)

	gs:GetAttributeChangedSignal("Phase"):Connect(function()
		if gs:GetAttribute("Phase") == "Playing" then
			quietUntil = math.max(quietUntil, os.clock() + QUIET_START)
		else
			newRound()
		end
	end)
	player:GetAttributeChangedSignal("InCutscene"):Connect(function()
		if not player:GetAttribute("InCutscene") then
			quietUntil = math.max(quietUntil, os.clock() + QUIET_CUTSCENE)
		end
	end)
	player:GetAttributeChangedSignal("Status"):Connect(function()
		newLife()
		if player:GetAttribute("Status") == "Alive" then
			quietUntil = math.max(quietUntil, os.clock() + QUIET_RESPAWN)
		end
	end)
	-- Any other thought (a new goal, a body you looked over, waking up) gets its moment alone.
	gs:GetAttributeChangedSignal("ThoughtN"):Connect(function()
		lastOther = os.clock()
	end)
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
		if kind == "Thought" then
			lastOther = os.clock()
		elseif kind == "Notify" and typeof(a) == "string" and string.find(a, "carries", 1, true) then
			-- A night's attention hint ("Your light carries out here.", "Sound carries out here."):
			-- give it room, and once it's said sound carries, the footsteps line has nothing to add.
			local now = os.clock()
			lastSaid = math.max(lastSaid, now - GAP + AFTER_OTHER)
			if string.find(string.lower(a), "sound", 1, true) then
				firedAt.sprint = now
			end
		elseif kind == "SfxStart" then
			onSfxStart(a, b, c)
		end
	end)

	if IS_STUDIO then
		player:GetAttributeChangedSignal("MonologueTest"):Connect(function()
			local v = player:GetAttribute("MonologueTest")
			if typeof(v) ~= "string" then
				return
			end
			local path = string.match(v, "^[^#%s]+") or v
			if path == "reset" then
				newRound()
				print("[Monologue] reset: this round forgotten")
			elseif not think(path, "test") then
				warn("[Monologue] no lines at", path)
			end
		end)
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= TICK then
			local step = acc
			acc = 0
			tick(step)
		end
	end)
end

return Monologue
