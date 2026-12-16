# Nights: how a night plugs into the game

> **2026-12-13: read this first.** This repo is now the robbing game only. `Config.Nights` is
> `{ "Career" }`, and the game's own contract is `docs/CAREER.md`. Night 1 (Willow Creek
> Elementary) moved to https://github.com/Valx01P/nightmare-survival-simulator, which was split
> from this repo at tag `split-base`. This file stays as the **engine contract**: the night
> registry, `Round`,
> parties and modes, lives, the `Game.Nights` helpers, the monster profile, `Minions`, `Search`,
> cutscenes, stealth and the debug hook all work as written below, and Career plugs into them.
>
> What below is history in this repo (that code is in the horror repo or in `backup/`):
>
> - The two opening paragraphs after this note, and every line that says Career is the second
>   level or is shown as Night 2. It is the only game here, shown as "Night Shift".
> - **Design rules**: written for the horror nights. Where they differ from `docs/CAREER.md`,
>   that file wins.
> - **World space**: only the lobby is built near the origin now, at (0, 2, 1600).
>   `Map.build()` builds it and returns `Map.Lobby` and nothing else. `Map/init` clears the
>   Terrain once at boot and sets the material colours and the water that every map shares
>   (Night 1's woods used to do this). A night still must never call `Terrain:Clear()`.
> - In **Parties, modes and the `difficulty` table**: the `CarDamages` column.
> - In **Other systems you can use**: the hide builders (`Map/Hides`; `Survivors.registerLockers`
>   is still there, but nothing calls it), vents and crawling (`client/Crawl`; the server half in
>   `Survivors` is unused), combination locks (`Game.Combo`), `Game.Gun.campRounds` and
>   `Config.CampRounds`, loose props and the kick (`Props.loosen`, `Map.kickLoose`), and the
>   client's `Music`, `Rain` and `Clutter`.
> - **Night 1's objective hooks** (`Game.Objectives` is gone) and **Night 1's woods attention**.
> - In **Per-night extras** and **Enemies per night**: everything listed under Night 1, like the
>   nights cut before it. The enemy kinds are still in `Minions`. The two data tables Career's
>   creatures borrowed from Night 1 are now `Career/Bigfoot` (`KILL`, `TUNE`, `REAR_ANIM`) and
>   `Career/Creeps` (`KIND`, `def`), and the `N1*` sound ids they play are in `Shared/Sounds`.
> - **The lobby**: everything about the campfire, its canvas tents, the notice board and the
>   omens (`Map/Lobby`, `Map/Props`, `client/LobbyOmens`). The lobby here is a freight depot's
>   back lot at night with four box trucks (`Map/TruckLobby`); a party pad is a truck's cargo
>   box. Players read TRUCK where the code says tent.
> - **Testing in Studio**: `hide`, `potty`, `shed`, `outhouse`, `vent`, `basement` and `where`
>   are gone from the debug hook. `start` with no night starts `Config.DefaultNight` (Career).

Each night is its own map with its own objectives. The monster is the same on every night:
the teacher (`src/server/TeacherRig.luau`, a nameless skinned R15 from
`CreatorStore.Monsters.Teacher`). Each night's profile changes how he hunts, never who he is.
The round flow, survivors, hotbar, HUD, death and spectating, trolls, buying and results are shared.

**Two nights now (2026-12-11):** the user cut the mine (old Night 2) and the island temple (old
Night 3). Their code is in `backup/removed-2026-12-11/` (server `Night2-full`, `Night3`, client and
shared modules, the lobby posters); the sections below that describe them are history. Camp
Sundown (`Night4`) followed the same day, its code also in that backup. `Config.Nights` is
`{ "Night1", "Career" }`: the second level is now the **career mode**, a heist game shown as
**Night 2**, with its own contract in `docs/CAREER.md`. Night 1's cave creeps came from the mine
(`Night1/Creeps`). Each night's opening cutscene is skippable (`Nights.cutscene(..., { skippable
= true })`: a quiet SKIP that everyone in the scene has to click; `Nights.CUTSCENE_ONLY` tags props a
skip clears).

Night 1 (Willow Creek Elementary) is wired through the same contract by
`src/server/Nights/Night1/init.luau` (with `Car`, `Prologue`, `Radio`, `Story`,
`Classmates`), which adapts the original `Map.Woods`, `Map.School` and `Objectives`.

## Design rules (from the user)

- **Creepy and eerie.** Use slow dread and sounds in the dark. No music at rest or in a chase;
  the only cue is the final run (Stage "Escape").
- **No advice up front.** Lobby blurbs and intro cards set the scene but never tell you how to
  survive ("keep your light low", "you're not alone"). Players figure it out the hard way: the
  less prepared, the bigger the surprise. In-world warnings (a note, a captive) are fine.
- **Objectives the characters would think of.** Never ask for something they couldn't know
  they need yet (Night 1: the phone first, and the dead line reveals the fuses).
- **Pressure with a way out.** Every threat gives a tell first (rustling, a twig snapping) and
  has an escape (hide, a gap, the edge of the teacher's ground), then a cool-down. Don't harass
  the players, but don't let them get comfortable.
- **Co-op first.** Friends play together, so every night needs:
  - parallel tasks in different places, so the group can split up;
  - 2–3 two-person obstacles, such as holding a lever while others pass, twin levers pulled
    together, pushing together, or one player cranking while another holds;
  - protect-each-other roles, such as keeping the monster frozen or warded, or handing items
    to a friend.
- **Solo still works** (MinPlayersToStart = 1). Every co-op mechanism needs a slower or riskier
  solo fallback, or scale requirements by `#Game.Nights.participants()`.
- **No arcade sounds.** The coin chime was removed (`Sounds.Coin` is blank). Pickups should
  sound diegetic: a clink, a rustle, a click.
- **Length and density.** A good team should take 10–20 minutes per night, longer for others,
  and the night should be jam-packed:
  - lots to search, landmarks worth walking to, side areas, notes and story props;
  - several objective chains running in parallel;
  - a larger area to explore, not one corridor.
- **Searching, keys and locks.** Players rummage through drawers, crates, lockers and chests
  for keys, batteries and items. Locked doors and padlocks gate areas (`Game.Search`).
- **Randomness.** Each round re-rolls where the keys and items are (`Search.fill` with a fresh
  `Random`). Where practical, also vary which route is open, where the monster starts, and the
  events.
- **Stealth.** Being seen fills an awareness meter instead of triggering an instant chase (see
  below). Crouching and keeping the light off matter, especially at a distance. Running is loud,
  but fleeing with a gap gets you away.
- **Enemies appear once.** Each minion appears once per round, from a nest or an event; once
  it's dead it stays dead and its body stays where it fell. No respawns, no timed waves. Some
  minions should come from scripted events: an ambush when you grab the key, a swarm when the
  seal breaks.
- **Cutscenes build the story.** Use short in-engine cutscenes for the opening, the monster's
  first reveal, big objective moments and the ending (`Nights.cutscene`).
- **Nothing floats.** No candles, props or debris hanging in mid-air. Raycast props down onto
  whatever they stand on, and run the floating check (Testing below) until it reports 0.

## Files a night owns

| Where | Path | What |
|---|---|---|
| Server | `src/server/Nights/NightN/init.luau` (+ any children) | map builder, objectives, monster profile |
| Client | `src/client/Nights/NightN.luau` (or `NightN/init.luau`) | `init(ctx)`: areas/grade, sound beds, monster animation, local FX |
| Shared | `src/shared/Nights/NightN.luau` | pure data: `Difficulty`, `Items`, `ItemOrder`, `Sounds` (must NOT require Config) |

All three are optional and loaded with `pcall`, so a broken night never takes the game down.
It just doesn't show up.

## World space

Maps are built far apart (see `Nights.ORIGINS`):

- **Night 1:** near the origin. The woods span about ±730 and the lobby is at (0, 0, 1600).
- **Career (shown as Night 2):** owns x ∈ [3000, 5000], z ∈ [-1000, 1000], any y. Its origin is (4000, 0, 0). (This was the mine's box.)
- **Night 3:** owns x ∈ [-5000, -3000], z ∈ [-1000, 1000], any y. Its origin is (-4000, 0, 0).
- **Night 4 (retired):** owned x ∈ [-2400, 2400], z ∈ [-6400, -1600]. Now free.
  It's the big one (4800 × 4800 of roads, lakes and forest; a 16k-part budget), so it
  budgets its forest last: `World.finish` plants trees until the map's descendant count hits
  the cap. See "Night 4 notes" below.

Rules:

- **Terrain:** you may fill or carve Terrain inside your region. Never call `Terrain:Clear()`,
  and never write Terrain outside your box. Night 1's woods live in the same Terrain. The
  terrain surface sits about 2 studs above a `FillBlock` top face.
- **Budget:** at most about 12k parts per night and a build time under 4 s. Prefer Terrain for
  rock, cliffs and ground. Build everything under the `root` folder you are given, which is
  `workspace.Map.NightN`.

## Server: `Server.Nights.NightN`

```lua
Night.build(Game, root: Folder)        -- once per server, before its first round there (see "Building on demand")
Night.spawns(): { CFrame }             -- survivor start points (one per player, cycles)
Night.respawns(): { CFrame }?          -- optional: where a caught survivor gets back up (else spawns())
Night.monster(): Monster.Profile       -- called each round start (see below)
Night.reset(difficulty)                -- round start: Intro, players frozen. Reset the map, set the stage.
Night.start()?                         -- intro over, players can move
Night.stop()                           -- round over: bump a token, stop loops, clean up spawned things
Night.onPlayerDied(player, position?)  -- drop what they carried, etc. (also on quitting mid-night)
Night.onPlayerRespawned(player)?       -- optional: they're back on their feet (fresh body, same night)
Night.onPlayerLeft(player)?            -- optional: they went back to camp mid-session (Career's "Back to the lobby"): take the night off them
Night.onRequest(player, action, value)? -- optional: night input from the client ("Drive": Night 1's car)
Night.debug = { fnName = function(player, arg) ... end }   -- Studio test helpers
```

Every hook is called through `pcall`: a night that throws gets a warning in the output, and the
round flow carries on (nobody is left frozen in the intro).

### Building on demand

Every client downloads everything under `workspace`, so a live server only builds the nights it
runs (`server/Nights` "Building"):

- **Main lobby:** builds none (its tents teleport parties to their own reserved servers). Only
  Server.Map (lobby + Night 1's woods and school, ~29k instances) is there.
- **Party server:** builds the party's night as soon as the teleport data arrives (while they
  gather at its campfire), and any other night the first time they vote to play it.
- **Studio:** everything is built at boot, for testing. Set the workspace attribute
  `LazyNights = true` (Edit mode, before Play) to test the live behaviour.

So `build` can run while players are already in the server. After building, the server sets
`root.Parts` (its descendant count). The client's `NightReady` reports `"NightLoaded"` once that
much of the folder has arrived, and `Round` waits (up to 25 s) for every party member's report
before putting anyone into the night. On the client, never `WaitForChild("NightN", timeout)`:
use `NightReady.root(id)` (the folder, then listen to `DescendantAdded`) or
`NightReady.wait(id)` (the whole map).

At round start, `Round` does the following in order:

1. Resets every player's attributes, including clearing all `Inv_*` items.
2. Sets `Battery = difficulty.StartBattery or 100`, `Status = "Alive"` and
   `Lives = LivesMax = difficulty.Lives`.
3. Spawns the monster from `Night.monster()`. It stays **Inactive** until you call
   `Game.Monster.activate()`.
4. Calls `Night.reset(difficulty)`.
5. Pivots players to `Night.spawns()` and freezes them for the intro card,
   `Config.introTime(night)`: each `Story` line stays up for its reading time
   (`Config.IntroLine`: 0.9 s + 0.038 s a character, 2.2–4 s), then the name, blurb and
   controls for `Config.IntroNameTime` (7.5 s: that card is the instructions). About 17 s for a
   three-line story.
6. Calls `Night.start()`.

The round ends when nobody is **in play** any more (everyone escaped, or caught with no lives
left), after the night's `Difficulty.MaxRoundTime` (falls back to `Config.MaxRoundTime`, 20 min;
all three nights set 35 min), or via `Game.Round.checkEnd(true)`. Someone waiting to respawn
still counts as in play. Everyone in the night gets a warning at 5 minutes and at 1 minute left.

### Parties, modes and the `difficulty` table

- A night is played by one **party** of 1–4 (`Config.MaxPartySize`): the players who got into a
  lobby tent together (`server/Tents`). In a live game they go to their own reserved server
  (`server/Party`); in Studio, or if the teleport fails, the night runs in the same server, and
  anyone else there stays at the campfire. Only the party gets `"Intro"`, `"Cutscene"` and the
  results card, and only `Status ~= "Lobby"` players count in `Nights.participants()`.
- The host picks a **mode**, `Config.Modes` (`Config.ModeOrder`, default `Config.DefaultMode`):

  | Mode | `Lives` | `CarDamages` |
  |---|---|---|
  | Easy | 3 | 1 |
  | Medium | 2 | 2 |
  | Hard | 1 | 3 |

- `Night.reset(difficulty)` receives **this round's copy** of the night's difficulty
  (`Config.roundDifficulty(night, mode)`): the night's `Config.Difficulty.NightN` fields with the
  mode's fields merged over them, plus `Mode = "Easy" | "Medium" | "Hard"`. So `difficulty.Lives`,
  `difficulty.CarDamages` (Night 1's crash: how many car parts broke) and `difficulty.Mode` are
  there. It's a fresh copy each round, so a night may tweak it mid-round without leaking into the
  next one. `Game.Round.difficulty()` returns the same table (`Game.Monster.mode()` too).
- **GameState attributes:** `Phase` ("Lobby" | "Intro" | "Playing" | "Results"), `Mode` (the
  night id), `Difficulty` (the mode: "Easy" | "Medium" | "Hard"), and the vote's `EndEnds`
  (server time it closes; 0 = no vote), `EndFailed`, `EndOption`, `EndNight`, `EndHost`,
  `EndChoice`. Each voter has `EndVoter = true` and their pick in `EndVote`.
- After the results the party picks what's next (client `UI/NightEnd`, request
  `"EndVote", pick`). Which card depends on whether anyone got out:
  - **Someone escaped:** NEXT NIGHT (or PLAY AGAIN when the next night isn't open to them) vs
    BACK TO CAMP, one choice for everyone (`"Next"` | `"Lobby"`). Most votes win, a tie goes to
    the host, and no pick in `Config.ResultsTime - 2` s goes back to camp.
  - **Nobody got out (a wipe, `EndFailed = true`):** TRY AGAIN vs BACK TO CAMP (`"Retry"` |
    `"Lobby"`), each player for themselves, solo too. The card shows "2/3 ready". It closes once
    everyone still in the server has picked (players who left don't count), or after 25 s
    (`RETRY_VOTE_TIME` in `Round`), where no pick counts as camp. `EndChoice` is then
    `"Retry"` if anyone is going again, else `"Lobby"`.
  - 1.5 s after it closes: `"ResultsClose"` to all, the vote is cleared, the monster despawns.
    Whoever goes on (the whole party for "Next", the TRY AGAIN pickers after a wipe) goes back to
    `Status = "Lobby"` for a moment and into `startRound` with the same mode: the same path as a
    tent's START (fresh lives and inventory, `Night.monster()`, `Night.reset`, the intro). The
    host stays host if they're going, else the first of them. Everyone else respawns at the
    campfire; in a party server they travel back to the main camp together (`Party.toLobby`).
    A party-server player who wasn't in the night goes with the TRY AGAIN group if there is one.

### Lives, getting caught and getting back up

- A caught survivor loses a life. With one to spare they're `Status = "Dead"` with
  `Respawning = true`, looking at their own body (`client/Spectate`: Q / E to watch a friend),
  until they ask to get up (Space / pad A / the button: the `"GetUp"` request, from
  `RespawnFrom` = `Config.RespawnMin`, 3 s, after the fall). Nothing else gets them up:
  `Config.RespawnDelay` is 0 since 2026-12-13, so no `RespawnAt` is set and the body lies there
  while they watch (a number there brings back the timer: 30 s for a few hours, 7 s with no
  choice before). Then they get a
  fresh body at the spawn **farthest from the monster** among `Night.respawns()` (or
  `Night.spawns()`), keeping their battery charge. Anything transient is reset (`Hidden`,
  `Riding`, `Ragdoll`, the light...). Then `Night.onPlayerRespawned(player)` runs.
- Out of lives, they spectate until the night ends.
- **Left for dead.** A catch with a life to spare isn't a death: whatever got them (the teacher,
  a minion, Bigfoot) thought they were dead and left. They set `Attacked = true`, and the survivor
  gets back up **where they fell** (on solid ground there: `Round.groundAt`; else the usual safe
  spawn), **keeping everything they carried**. They get "Something attacked you. N lives left." and
  the thought "It thought I was dead. It just left me here." The teacher teleports away from
  everyone and patrols (with the victim on a breather); a minion walks off and despawns once
  nobody can see it (`Minions.leave`, `Minions.leftForDead(model, player)` for a night's own kill).
  Only the **last** life loses everything.
- `Night.onPlayerDied(player, position)` runs on **every** catch, before the respawn. Inside it,
  `Game.Round.isRespawning(player)` tells you whether they're coming back: if so, drop nothing
  (release what they were doing, like a held choke); if not, drop carried items where they fell.
- `Game.Round.inPlay(player)`: still part of the night, meaning alive, or down with a respawn
  coming. Use it (not `isAlive`) for "is anyone left?" checks, e.g. "leave when nobody's left to
  wait for".
- `Game.Round.isRespawning(player)`: caught, and getting back up soon.
- `Game.Round.lastCall()`: the night's final moments (the boat left, the van drove off, the shaft
  caved in). Nobody caught from then on gets back up, and anyone waiting to stays down. Call it
  **before** ripping apart whoever is left behind, then `checkEnd(true)`. Otherwise their death
  card promises a respawn the ending won't keep. Time running out does this itself.
- Someone getting back up during a cutscene that had them is held still with everyone else until
  it ends.

### Helpers (`Game.Nights`)

- `setStage(stage, objectiveText, title?, where?)` sets the stage (GameState `Stage`,
  `Objective`). The long `Objective` text is a fallback only: the HUD shows the **goal** (below)
  when there is one.
- `setMarkers(list?)` (or `setStage`'s `where`): faint warm dots over the PLACES to go next
  (parts, models, CFrames or Vector3s; nil clears), pinned to the screen edge when off screen.
  They stay up however close you get, only shrinking and dimming a little in the last few studs
  (client `UI/Markers`), so point them at the spot itself, never at hidden loot.
- `setGoal(goal?, thought?)` is what the player sees: GameState `Goal`, a short phrase on the
  HUD's **checklist**, a scrap of notepad paper at the top left in handwriting ("☐ Check the
  tires", "☐ Bolt cutters: well or campsite", ideally 40 characters or fewer), and, when it's
  new, `Thought` (+ `ThoughtN`), the survivor's own thought, shown once in quiet italics at the
  bottom centre after any intro or cutscene ("No signal out here. There was a school back up the
  road."). Every night calls it from its stage/refresh code. Don't repeat in the thought what a
  `notify` just said; the thought is why, the notify is what happened.
  `FireClient(p, "Thought", text)` shows one to a single player (inspecting a body, waking up).
  - **The checklist** (GameState `Checklist`, JSON, kept by `setGoal`): goals never say they're
    done, so a new goal ticks off the one before it (a tick is drawn, the words struck through;
    the last 3 ticked stay up to a minute). Going back to a goal just ticked off re-opens it and
    drops the one after it (sit in the driver's seat, get out again: "Try the engine" goes, "Get
    in the driver's seat" is unticked). A goal whose text only changes in its **numbers** is the
    same item, updated in place: write counts as digits ("Fuses 2/3 · ...", "Dynamite into the
    cave-in (3/4)"). `setGoal(nil)` ticks the last one off and leaves nothing open (the HUD
    then shows the stage's `Objective` text instead). So give each real step its own goal,
    and don't blank the goal between steps unless the step is done. The side line
    (`SideObjective`) shows under it, smaller, as an open box that's never ticked.
- `setTimer(seconds, urgent?)` shows a countdown on the HUD; 0 hides it.
- `clearStage()` (every round start): clears the stage, markers, goal, thought, timer and the
  checklist.
- `notify(player?, text, color?)` shows a toast to one player, or to everyone if `player` is nil.
- `feed(text)` adds a kill-feed line.
- `participants()`
- `escape(player, subject?, text?, sound?)` marks the player as escaped:
  - pays the reward, posts to the feed and destroys the character;
  - the camera follows `subject` (a Model with a PrimaryPart);
  - `text` and `sound` set what the card says and plays.
- `ORIGINS`

Setting the stage id to `"Escape"` also triggers the chase music for everyone alive. It's the
only music in the game: there's none at rest and none when the teacher spots or chases you
(client/Music).

### Other systems you can use

- **Noise:** `Game.Noise.emit(position, radius, kind, player?)` is heard by the monster
  (`Config.Noise` has the radii).
- **Sitting in a vehicle:** only that vehicle's prompts work (a Model with attribute
  `Vehicle = true`, or tagged `FreeCar`). Client `Reach` puts every other shown prompt out of reach
  until you get up; `Search` (containers, locks, doors) refuses them on the server. A night's own
  prompt handler outside Search checks `Shared.Seated.canReach(character, part)` itself.
- **Candy bars (`Snack`):** a common find in every night's loot (and the car's crash kit in
  Night 1). Click to eat: +`Config.SnackHeal` (40) health and a full stamina bar (the client
  refills on `"Stamina"`), a wrapper crinkle and a quiet noise (radius 6). Unhurt and rested (no
  run in the last 8 s) it keeps ("You're not hurt. Keep it for later.").
- **Survivors:**
  - `isAlive(p)`, `alivePlayers()`, `root(p)`, `freeze(p, bool)`, `ripApart(p, fromPos?)`.
  - `registerLockers({ {Model, Prompt, Inside: CFrame, Exit: CFrame, Eye: Attachment} })`
    adds hiding spots. While hidden, the camera sits at `Eye` and the player at `Inside`. Leaving
    puts them at `Exit`. Tag the model `"HideLocker"`.
  - Bushes: tag a model `"HideBush"`. Its parts' `Radius` attribute makes crouching inside hide you.
- **Hiding places (`Server.Map.Hides`):** every night has E-to-hide spots indoors (lockers,
  closets, wardrobes, cupboards, under beds) and out of doors, so a chase can always be broken
  off within a short sprint. Use these builders instead of a new system. Each takes
  `(parent, floor)`, where `floor` is a CFrame on the ground whose -Z is the way out, and returns
  a `Spot` for `registerLockers`. The prompt is "Hide" on E, and its reach is kept so that
  `Survivors.hide`'s 10-stud rule always holds.
  - Builders: `outhouse`, `cabinet`, `thicket`, `hollowLog`, `treeHollow`, `leanTo` (tarp
    lean-to), `deerBlind` (hunting blind), `dumpster`, `rubble`, `portaPotty` and `shed`. The
    crawl-in ones (thicket, log, tree hollow, lean-to, rubble) hold the body under the ground
    while the camera peeks out from `Eye`.
  - **Lockable: `portaPotty` and `shed`.** Prompts "Hide · Porta-potty" / "Hide · Shed". You step
    in, the door shuts behind you and you bolt it with a click; E again unbolts it and steps you
    out in front of the door.
    - `portaPotty` is `CreatorStore.PortaPotty` (4.9 by 4.6, 9.3 tall). Its door swings on its
      hinge edge (worked out from the door's own parts), the slide bolt shoots across, the
      "VACANT" sign turns "OCCUPIED" in a dull red (and back), and you look at the inside of the
      door. Blows rattle the door against the bolt or rock the whole box on its skids (your view
      rocks with it).
    - `shed` is `CreatorStore.ToolShed` (normalised at runtime to 9.3 by 14, 9.1 tall: the Store
      copy comes ~11 times too big). Its own doors are part of its mesh, so it gets a plank
      floor, the inside of a pair of doors with a crack of moonlight between them and a bar you
      drop across, boarded walls and ceiling (nothing to see through from inside), a shovel and a
      broom by the door, a saw on a nail, a shelf of tins and jars, a workbench with a vice and a
      toolbox, and a rusty drum and a box (Creator Store). Blows jolt the doors against the bar.
    - Both fall back to an `outhouse` (with a warning) if their template is missing.
    - The Spot carries a `Lock` = `{ kind, stand, face, pitch, knock(how, strength) }` (where
      something trying the door stands, the door itself, the pitch of its sounds, a blow from
      outside: "rattle" | "bang" | "thump" | "scratch", 0..1). The model has `HideKind`
      ("portaPotty" | "shed"), `Lockable = true` and `Locked` (bolted, someone inside).
      `Hides.lockables()` lists every one in the world.
    - A creature after you comes to the door, tries it and gives up (Minions, "Locked doors"
      below). The teacher still drags you out of one he watched you get into.
    - Anywhere else (Night 4's camp, say): `local spot = Hides.portaPotty(folder, floorCFrame)`
      (or `Hides.shed`), then `Game.Survivors.registerLockers({ spot })` before the round, or let
      a placer fit it: `placer.try("portaPotty", centre, outDir)` /
      `placer.near({ "shed" }, centre, rmin, rmax, facePoint)`.
    - Debug: `GigglesDebug:Invoke("potty" | "shed", a)` puts player 1 at the nearest one's
      door. `a = "in"` bolts you in, `"knock"` also sends the nearest minion to try the door, and
      `"out"` lets you out.
  - `rubble` is a concrete slab come down at a slant: its far end lies in the dirt and its near
    end is propped on a concrete block and a fallen chunk of brick wall. You crawl into the dark
    gap under it (about 2.4 wide and 2.5 high). A corrugated iron sheet leans across the rest of
    the front, and rebar hangs from the slab's broken edge. It's built in the school's brick and
    concrete colours, so it reads as wall that came down or a builder's dumped load.
  - A thicket is also a bush: it's tagged `"HideBush"` (each clump has a `Radius`) and
    `"Concealment"`, so crouching in it hides you from minions too. Rubble is tagged
    `"Concealment"` only (crouch in among it: its bounding box). Night 3's reed beds and jungle
    thickets are tagged `"Concealment"` as well.
  - `Hides.FOOT[kind]` is each kind's footprint (w, d, h, the slope it stands on, how far it sinks).
    `canopy = true` (the porta-potty, the shed) also clears any tree whose crown would reach into
    it, not only trunks in the way.
  - `Hides.SETTING[kind]` says where a kind belongs:
    - `"wild"`: log, tree hollow, lean-to, blind, outhouse. These go only in the woods.
    - `"bush"`: the thicket. It goes where bushes grow anyway.
    - `"built"`: rubble, dumpster, cabinet, porta-potty, shed. These go anywhere people have
      been.

    A placer given `builtUp(p)` refuses every wild kind inside that area. It also refuses a
    thicket there unless a `Bush` or `Brush` model (Nature.bush, Nature.undergrowth in its
    `clear` folders) stands within 20 studs. The rule lives in `try`, so `near` and `cover` keep
    to it as well. The refusals show in `skipped` as "too wild for here" and "no bushes here".
  - `Hides.placer(opts)` places them on bare, level ground and never forces one. It keeps off
    paths, prompts, other hides and `keep` points; skips anything standing there (vegetation in
    the `clear` folders is removed instead, trees only by their trunks); and checks there's a
    clear, level way out. `try(kind, centre, out)` fits one; `near(kinds, centre, rmin, rmax)`
    searches round a point; `cover(lines, reach, pickKinds)` walks the paths and adds one
    wherever a path is more than `reach` from a hide; `worst(lines, reach)` reports the
    farthest gap, and `skipped` says what didn't fit and why. It's deterministic, so the
    nights' own randomness is untouched.
  - **Per night (out of doors):**
    - **Night 1:**
      - The school's grounds: the yard plus 60 studs round its wall (`SCHOOL_GROUNDS`), which
        takes in the wall's outside, the gate and the road in front. Both of the Woods placers
        pass `builtUp` for this area, so it never gets a log, tree hollow, lean-to or blind.
        - Beside the gate on the verge, facing the road, there's a heap of rubble
          (`GATE_RUBBLE`: the first of four spots that fits). The gate's swing and the walk
          from the gate out to the road are kept clear of hides.
        - Along the road past the school, rubble alternates with dumpsters on the verge.
        - Round the wall's outside, there are thickets where bushes grow and rubble where
          they don't.
        - The yard has a dumpster by its east wall. Its corners have thickets among the
          hedges, or rubble from the wall where no hedge or brush grows near.
      - The far woods: thickets, hollow logs and tree hollows (in the dead woods) along every
        trail and the road (reach 46). Lean-tos stand by the campsite and playground, hunting
        blinds by the blind and the tower. The outhouses and the crash cover count too.
        - Within 25 studs past the grounds' edge, `woodsKinds` adds rubble as a fallback, in
          case a spot beside the path still falls inside the grounds.
      - Lockables (`LOCKABLES` in Woods, placed before the trail cover so it counts them):
        porta-potties at the bus yard, the east trailhead, the roadside south of the road and
        outside the school's west wall; sheds round the graveyard, the cabin and the well, and
        off the bridge trail in the deep woods. Each goes in as near its mark as fits. None
        within `LOCK_WALL` (26) of the yard, so the teacher (who stops at his yard's edge) is
        never still chasing you when you go in. None inside a landmark's clearing, only round
        its edge. Night 1's camps (Map/Camps) put a porta-potty at the back of each clearing,
        facing the fire, and add it to `HideSpots`, `HideZones` and `Lockable`.
      - `Woods.build` prints "[Woods] N hiding places outside ..." with the worst gap and what
        stands on the school's grounds (for example "on the school's grounds: 3 dumpster, 6
        rubble, 4 thicket"). It also prints how many porta-potties and sheds there are, then
        "[Woods] lockable hides: ..." with where each one went. `[Camps]` lists its
        porta-potties, and "[Woods] lockable hides in all: ..." gives the final count.
        `Woods.Lockable` lists the Spots.
      - `Woods.HideZones` (centre, radius, exit) keeps `Map/Props`' trail junk off them.
      - Indoors, the entrance hall gets a coat closet (School `EXTRA_HIDES`).
    - **Night 2:** the mine's own clefts, carts and chests (Night2/Hides, Night2/Props).
      - That's the cover for the mine's attention director (`Night2/Attention`): its wandering
        miners come out of any open drift (the teacher's patrol points), so
        `night attention cover` reports how far each drift is from a hiding place (the worst
        six, and how many are over 45 studs). Crouching with no light at all works anywhere.
    - **Night 3:** `Hides.island` adds ten more thickets and hollow trees along the jungle paths.
      The coffin and the skiff now say "Hide".
      - That's the cover for the Choir's island search (`Night3/Attention`): its seekers walk
        the whole island, and thickets and reeds count as cover for its meter too (crouched in a
        `"Concealment"`-tagged one), as they do for Minions.
    - **Night 4:**
      - The camp: `Camp.outdoorHides` puts dumpsters behind the mess hall, the lodge and the
        garage, and covers every footpath (reach 48). It uses thickets, lean-tos, hollow logs
        and tree hollows, with hunting blinds by the archery range. It prints "[Night4] camp: N
        hiding places out of doors ...".
      - The roadside: the hunter's blind on the logging road is a hide, and there's one hide
        out of doors at each stop (gas, motel, tower, RV), printed as "[Night4] N outdoor
        hiding places at the stops".
      - Every one registers a `Kit.footprint`, so the forest isn't planted on it.
      - That's the cover for the woods dogs (`Night4/Attention`): a hide or a `HideBush` thicket
        (crouched in one) counts for its meter and Minions' stalk. So does the car, any
        building (`Rules.indoors`), the camp itself (the teacher's ground) and the lake. The
        stops' outdoor hides are few, so the roads could use more.
- **Round and data:** `Game.Round.reward(player, coins, reason)`, `Game.Round.checkEnd(force?)`,
  `Game.Round.inPlay(p)`, `Game.Round.isRespawning(p)`, `Game.Round.lastCall()`,
  `Game.Round.difficulty()`, `Game.Round.token()` (bumps at every round start and end: compare it
  in delayed work), `Game.Data.addEscape(player)`.
- **Items, which live on the hotbar:**
  - `give(p, item, n?)` / `take(p, item, n?)`; `has` / `equip` / `equipped`.
  - `registerUse(item, fn(player, look))` runs when the player clicks with the item equipped.
  - `registerProp(item, fn(character, hand, isR6))` builds the held prop:
    1. `local model, part = Items.prop(character, item, hand, Items.UP or Items.OUT or CFrame)`.
    2. `part(name, size, offset, color, material, shape?)` adds a welded, non-colliding part.
    3. Lights inside a prop switch on only while it's equipped. Give a light the `Manual`
       attribute to opt out.
  - `ragdoll(victim, impulse, seconds, byName, kind)` knocks a player down, for example in a
    dynamite blast. Nobody is knocked out of a seat. While down, the body's parts are solid
    against the world (collision group `Ragdoll`, which doesn't collide with itself), so the
    head and limbs don't sink through the floor.
- **Buying (`src/client/UI/Confirm.luau`):** there is no shop window and no shop key. The
  hotbar's section past the divider holds what can be bought: the three trolls (`Config.Shop`,
  owned or not) and each gun not yet yours, dim with a price badge. Picking one of those (its key,
  a tap, or landing on it with L1/R1), or clicking a troll as its last charge goes, opens a small
  yes/no card: "Buy 3 SLAPS for 💰 20?" (the biggest pack you can afford, else the 1-pack), with
  the item's picture and your coins. Short of coins, it says so with just OK. Clicking the pistol
  empty offers a box of rounds the same way ("Out of rounds. Buy 12 for 💰 30?",
  `Config.AmmoPack`, never past `Config.MaxAmmo`). Enter / E or gamepad A buys; Escape /
  Backspace or B doesn't. It frees the mouse while it's up, never comes up in a cutscene
  (`InCutscene`), while `Hidden` or over another panel, and ignores presses in its first 0.35 s.
  A "no" to an offer that came from using something holds that offer off for 4 s. BUY sends the
  existing requests (`"Buy"` → `Trolls.buy`, `"BuyGear"` → `Gun.buy`, `"BuyAmmo"` →
  `Gun.buyAmmo`); the server checks everything again and notifies ("Bought 3 SLAPS."). What
  you bought goes in your hands.
- **The guns (`Game.Gun`, see `src/server/Gun.luau`, `Config.Guns`):** gear bought once (see
  Buying) and kept for good (`Gear_Pistol` / `Gear_Rifle`, saved with the coins). Until then a gun
  sits dim past the hotbar's divider; once owned it moves to its regular slot. The AK-47 (still
  `Rifle` inside: saves, its model and its icon go by that) never runs dry. The hotbar runs
  flashlight, bat, pistol, AK (each only while owned), then carried items, then what can be
  bought. Every shot is cast from the head along the camera's look.

  | | Pistol | AK-47 |
  |---|---|---|
  | Price / comes with | 120 coins / 12 rounds | 400 coins / never runs dry (`Unlimited`) |
  | Shots | 0.4 s apart, one click each | full auto while held (`Auto`), 0.11 s apart |
  | Minion damage (bat hit = 1; on a part named `Head`) | 2 (3) | 1 (2) |
  | Range / `"Gunshot"` noise radius | 150 / 260 | 200 / 420 |
  | Friend knock (no harm, as the bat does) | 42 out, 22 up | 40 out, 20 up |

  **The napalm launcher** (its own item since 2026-12-13: `Config.Guns.NapalmLauncher`, $500,
  model `CreatorStore.Gear.NapalmLauncher`; `Flamethrower` is the stream weapon again, $350, and
  whoever owned the old one has both: docs/CAREER.md "Fire weapons". What follows was written
  under the old id and is the launcher's; `src/server/Flame.luau`, `src/client/Flame.luau`,
  tuned in the gun's `Glob*` keys and `Config.Flame`): 500 coins, never runs dry. Each click (held:
  every 0.28 s, about 3.5 a second) lobs a burning glob from the nozzle along the aim at 110 studs/s,
  falling at 55 studs/s² (the world's is 196): aimed level it carries about 45 studs and drops; aimed
  high it comes down far off like a mortar (about 220 studs at 45°, 2.8 s in the air); flying on
  100% oxygen it carries your speed and falls on what's below. The server flies every glob (20 Hz,
  `Gun.cast`'s path: through players, a Career pane broken outright on the way, out in water) and
  resolves it where it bursts: on the world, a creature, the teacher, a person or a car. There a fire
  patch lights on the floor under it (down a wall's foot, or on the roof), a 35% chance of a second
  one 5–6 studs off, and within 5 studs (`Flame.igniteNear`) a minion takes 1 and catches fire: it
  burns 6 s (refreshed while it's in the flames) at 0.6 a second (`Minions.damage` with
  `{ source = "Fire", burn = true }`: no knock or stagger per tick), and what dies burning is left
  charred and smoking. The teacher can't burn, but he catches fire (`Monster`'s `burn`,
  `Config.Monster.Burn`): he screams (1.4 s of the `Scream` clip, pitched down, at most every 6 s),
  keeps coming at 0.72× his pace while alight (4 s after the last lick), and three globs on him
  within 4 s put him down for 15 s (TeacherRig's collapse, as a gun's knockdown but half as long;
  the same 30 s immunity once he's up, when fire only slows him). A bystander in it goes down as if
  shot (once per 2 s at most); a car struck takes 8 (`Gun.carHit`). A patch burns 60 s (then dies out
  over 4 s), lit like the super flashlight (a PointLight of range 50, brightness 2, flickered client
  side through the `FlameLight` tag); one within 5 studs of another keeps that one going; at most 36
  (the oldest goes out); a patch sets any minion within 3.5 studs alight. Nothing hurts a player.
  Everyone sees each glob (`"NapalmFx"` at the launch, `"NapalmHit"` where it ends): a fireball with a
  fire and smoke trail, then a burst of flame and gobs; sounds reuse `PropBump` / `Swing` /
  `FlameLoop`. Its pilot flame lights you a little while it's held (no gun light on it). Heard as
  `"Flame"` noise: 120 where it bursts, 40 where it's fired (each at most every 0.5 s). The old
  stream (`Flame.fire`) is retired, kept for a gun without `Lob`.
  Debug: `:Invoke("gun", "NapalmLauncher")`; `:Invoke("napalm", 45)` (one glob from player 1, 45° up
  the way they face; `-90` straight down), `:Invoke("napalm", "monster")` (onto the teacher;
  `"monster", "high"` the mortar arc), `:Invoke("napalm", Vector3.new(...))`, `:Invoke("napalm",
  "count")`. Each waits till it's down and returns where it landed, on what, and the patches.

  **The teacher can't be hurt or killed, but a gun stuns him** (`Monster`'s `shot`, tuned in
  `Config.Monster.Stun`). Each hit adds the gun's `StunHit` (pistol 1, AK 0.3; ×1.5 on his head).
  2 within 5 s, so two pistol rounds or about seven from the AK, and he's `Stunned`: knocked back a
  few steps, then dazed. That lasts 4 s on Medium, 5 on Easy and 3 on Hard (the mode's
  `MonsterStunMult`; a night can set `MonsterStunTime` in its difficulty). His awareness of
  everyone drops to 0.4, and once he's up he goes to look where the shots came from instead of
  chasing anyone (he still sees you if you're in view). For 16 s after he's up he can't be stunned
  again: hits only flinch him, so a magazine can't stun-lock him. A hit that doesn't stun flinches
  him: a 0.35 s hitch in his stride (at most once every 1.2 s, 2.5 s while immune), a deep grunt,
  and, from the shared states, he comes for the shooter, as before. **Co-op:** shoot him while he
  has a friend in his grip (the mash or the locker buttons) and they tear free, as from a won
  struggle (`Struggle.release` → `breakFree`). It works once per 18 s. He reels as long as a stun
  (2.6 s if he was stunned lately), then goes to look where the shot came from. The one he's
  holding can't shoot (nobody fires while `Grabbed`). A hit does nothing during a cutscene,
  before he's out, or after the night ends. In a night's own scripted states
  (Frozen, Stare, Lurk...) it only flinches him, unless the profile lists the state in
  `stunStates`. `gunStun = false` turns the stun and the grip break off for a night. The shooter
  gets one quiet off-white line, never more than one per burst: "He flinched.", "He's reeling.
  Run.", "He let go. Run.", "He shrugs it off." or "He won't let go.". He groans through existing
  Sounds (`MonsterBreath` / `MonsterGrowl`, pitched down). A stun is wordless; a grip break
  speaks his usual "Escaped" line, as a won struggle does (heard only, never shown). Every
  shot in a night is heard, so he comes to look. The pistol's rounds (`Ammo`, saved, at most 40, on the
  hotbar label) come from the empty-click offer and from `{ ammo = n }` loot ("Found a box of rounds (+6)",
  capped; kept even without a gun). Each night calls `Game.Gun.scatter(containers)` **last** in
  its loot deal. That puts 1–2 boxes of 6 (+1 box with 3+ players) into containers that are still
  empty, using its own `Random`, so nothing the night placed moves. Rounds also turn up loose.
  Creatures you kill can have some on them (you take it as they fall: Minions' `drops`, below). Night 1 also puts a box at
  2–3 of its woods camps each round (`Game.Gun.campRounds()`, called right after `scatter`; see
  Per-night extras). `Game.Gun.ammoBox(cf, rounds, parent, onTaken?)` builds one of those boxes:
  a small open carton with brass showing, taken with E "Take" through `Gun.foundAmmo`. It stays
  where it is if your pockets are full. **Found guns:**
  `Game.Gun.lend(player, id, rounds, foundText)` puts a gun in your hands for the night only
  (`Lent_<Id>`: never saved, taken back by `Items.clearInventory`). If you own it already, you
  just get the rounds. Night 1's glovebox lends the pistol with 8. Held models are
  `ServerStorage.CreatorStore.Gear.Pistol` / `.Rifle` when present (a Model, PrimaryPart `Handle`
  at the grip, the rest welded to it, a transparent `Muzzle` part at the barrel's tip, barrel
  along -Z, up +Y; scaled to about 1.0 / 3.2 studs long), else part-built ones. Debug:
  `:Invoke("gun", which?, n?, name?)` gives `"Pistol"`, `"Rifle"` or `"all"` (the default), with
  `n` rounds in the pocket (default: each gun's own load more); `"take", which?, name?` removes
  them (`all` empties the pocket too); `"where"` lists this round's boxes (container boxes and
  the camp boxes, each with its position and whether it's been taken).
- **Item pictures:** `Config.IconImages[id] = "rbxassetid://…"` (from `assets/icons/<Id>.png`;
  `Ammo` is the box of rounds) replaces an item's emoji on the hotbar and shows on the buy card.
  On the hotbar, an item with no picture yet keeps its emoji; the buy card shows no emoji.
- **Voices:** anything that isn't a plain human sounds deep, scary or eerie. Spoken lines
  (`Audio.speak`) use low `Pitch`/`Speed`, `Deep` (pitch shifter), `Grit` (distortion) and
  `Echo` (reverb tail, seconds). Night 1's dead children use `Audio.GHOST_CHILD`. A minion
  kind's `voice` (playback speed, about 0.8–0.88) lowers its alert, bite, hit and death sounds;
  animals are left as they are.
- **Prompts in cutscenes:** the client turns `ProximityPromptService.Enabled` off while a
  cutscene plays (your frozen character still stands by the prompts). A searched container's
  prompt goes off for good until the round resets. Stacked props with the same label (Night 1's
  piled boxes) are one container, or the next box's identical "Search" would pop up as if the
  first never took.
- **Combination locks:** `Game.Combo.lock(part, { group, label, digits = 3, hint, onOpen, right?,
  wrong? })` puts a dial prompt on `part` and returns `{ set(code), reset(), open, prompt, id }`.
  `hint` shows on the dial; `right` / `wrong` replace the default success / failure lines (a safe
  isn't a shackle). Every round: `Game.Combo.reset(group)` AFTER `Game.Search.reset` (that
  re-enables every prompt), then `lock.set(code)`. A locked container that's also a Search
  container takes its own contents (`fillAmong({ container }, ...)`) BEFORE the night's general
  `Search.fill`, or the deal may drop something else in it first. Night 1's footlocker
  (`Night1/Footlocker`) and Night 2's foreman's safe (`Night2/Safe`) are the worked examples:
  a code rolled per round, its clue placed in one of two spots.
- **Bystanders (`Game.Bystanders`, see `src/server/Bystanders.luau`):** harmless NPCs to talk to
  and to knock over with the bat (or a FreeCar) for fun. Standard R15 bodies dressed in free
  Roblox-made catalog items, plus whatever a night welds on. `spawn(feetCF, { group, name,
  parent, look = { shirt, pants, hair, face, skin, hairColor?, torso?, legs? }, pose =
  "stand"|"sit"|"wander", seat?, wander, lines = { near, bonk, again }, dress, onBonk })`;
  `clear(group)` on reset and stop; `preload(looks)` at build, so the first round doesn't wait for
  avatar items. They never die and the monster ignores them; a bonk in a round is as loud as
  bonking a friend. Night 4's `Locals` and Night 3's `Captives` (the caged prisoners) use it.
- **Sound:** `Net.Event:FireAllClients("Sfx", soundName, position, {Volume=..., PlaybackSpeed=...})`
  plays a positional one-shot. Positional loops are easiest done client-side.
- **Flashlight:**
  - The `Battery` attribute runs 0–100 and drains by `difficulty.BatteryDrainPerSec` while on.
  - `WindEnabled = false` turns off the B crank. The client shows `NoWindHint` when someone
    tries to wind, and `DeadLightHint` when they click a dead light.

### Monster profile (`Night.monster()`, see `src/server/Monster.luau` `Profile`)

```lua
{
  id = "NightN",                       -- which night's brain is out (night code checks it)
  name = nil,                          -- nil = nameless (every night): feed/results use the texts below
  namelessKillText = "was dragged into the dark",          -- feed: "<player> <namelessKillText>"
  build = TeacherRig.build,            -- or TeacherRig.builder("Teacher", scale); feet-pivot CFrame
  onSpawn = TeacherRig.animate,        -- server-side keyframe animation from State + speed
  grabEscape = true,                   -- caught = one last chance (server/Struggle), every night:
                                       -- mash Space 10x in 2.8 s and a full bar always tears you
                                       -- free (it reels 3.6 s; nothing grabs you for 6 s).
                                       -- Caught again within 30 s of getting away: no struggle
  spawn = Vector3, patrol = { Vector3 }, outsidePatrol = { Vector3 }?,
  chaseByEar = true?,                  -- out of sight mid-chase it follows your running feet, but only
                                       -- within Config.Monster.EarChaseReach (32) x hearing: a gap escapes
  pacing = true?,                      -- the tension/breather rhythm (Stealth below; Night 1 uses it), or
                                       -- a table overriding some of Config.Monster.Pacing; nil = steady pressure
  gunStun = false?,                    -- shots only flinch it here: no stun, no grip break (Guns above)
  stunStates = { Stalk = true }?,      -- a night's own states a shot may stun it out of (shared ones always)
  -- Its ground, which it never leaves (Night 1: the walled schoolyard). Points outside drop out of
  -- its rounds. A noise or call from beyond (within hearOutside) brings it to the edge to look.
  -- Seen out there, it comes to the wall and stares. A chase ends once you're margin studs out.
  territory = { minX, maxX, minZ, maxZ, margin = 10, hearOutside = 40, y = 3 }?,
  lines = TeacherRig.lines({ Patrol = { "night-specific extras" } }),  -- Config.MonsterLines + extras
  agent = { AgentRadius = 1.3, AgentHeight = 7.5, ... }?,   -- PathfindingService params
  -- copied onto the model; clients read these. TeacherRig.attributes gives the shared low voice
  -- (VoicePitch 0.72, VoiceSpeed 0.78, VoiceDeep 0.72, VoiceGrit 0.3, VoiceTTS) and death card;
  -- pass overrides such as { CaughtTitle = "...", CaughtText = "..." }.
  attributes = TeacherRig.attributes({ CaughtTitle = "...", CaughtText = "..." }),
  resultText = "Lights out",           -- results card line for its victims
  sightRange = function(player, r) return r end,           -- tweak sight per player
  tick = function(api, t) return false end,                -- every 0.1 s; return true to skip the default AI
  onHear = function(pos, radius, kind) return false end,   -- return true to swallow a noise
  onKill = function(player) end, onSpawn = function(model) end,
}
```

The default AI state machine is: Inactive → Patrol ⇄ Investigate → Chase → Kill, plus Search,
Hunt and Stunned. It's Stunned when someone tears free of its grip, or when it's shot enough (see
the guns). While it's Stunned the night's `tick` isn't called, so nothing scripted cuts a stun
short or moves it, and anyone it had in its grip is already unanchored and free. A mash escape
sends it straight back after them (with `pacing`, it goes where it saw them run and has to make
them out again). After a shot it goes to look where the shots came from. The model's `Reel`,
`ReelFor`, `HitDir` and `Flinch` attributes drive the stagger (TeacherRig plays the walk backwards,
then a slow, dazed look about; client MonsterFX leans and sways his waist and neck).

- `difficulty.Monster*` sets speeds, sight, hearing and lose time.
- `Config.Monster` sets kill distance, field of view and voice range.

Hooks get the `Monster` module as `api`:

- **State and movement:** `setState(s)`, `setGoal(pos, force?)`, `followPath()`, `arrived(r?)`,
  `startPatrol()`, `investigate(pos)`, `startChase(player)`, `kill(player)`, `teleportAway()`.
- **Senses and voice:** `canSee(player)`, `clearLine(a, b)`, `say(category)`, `hunt(pos)`,
  `setEnraged(bool)`.
- **Queries:** `state()`, `target()`, `parts()` (returns model, humanoid, root, head),
  `mode()`, `isEnraged()`, `profile()`.

Use custom states, such as `"Frozen"` or `"Stalk"`, through `setState`. The model mirrors them
in its `State` attribute, and `TargetId` holds the player being chased. Clients use `"Chase"`
with `TargetId` for the camera shake, and `"Chase"` or `"Hunt"` for nearby dread. (No music
plays for a chase.)

### Minions: small enemies you CAN fight (`Game.Minions`, see `src/server/Minions.luau`)

The user wants small enemies that players can kill with the bat. The main monster is never
fazed: a bat hit on it does a dull thud, shows "It didn't even flinch." and makes it chase the
batter.

Define your kinds in `build` and spawn them during a round. `Round` clears them at every round
start and end.

```lua
Game.Minions.define("Crawler", {
  build = function(cf): Model,   -- small colliding PrimaryPart root + Humanoid (+ Motor6D limbs for animation)
  health = 2,                    -- bat hits to kill (a pistol round is 2, 3 in the head; the AK 1 / 2)
  speed = 15, wander = 5, sight = 36, hearing = 0.5,
  stealthSight = true,           -- false: `sight` whatever you do (noses, ears, echoes)
  ownLight = nil,                -- true: its `sight` already counts your light (no torch x1.2)
  sightRange = nil,              -- function(player, range): number, the night's own say (below)
  reach = 3.2, damage = 12, biteCooldown = 1.1,  -- real damage; health regenerates ~1/s
  knock = 0.15,                  -- chance a bite knocks you down for a second (then half a
                                 -- second on your feet before the one that did it bites again)
  stagger = 0.55,                -- seconds a hit stops it in its tracks
  poise = nil,                   -- seconds after a stagger in which more hits DON'T stop it
                                 -- (nil = every hit staggers; big ones: 0.8–1.8, so spamming the
                                 -- bat lands damage but it keeps biting)
  shriek = 60,                   -- noise when it spots you: the MAIN monster hears it (0 = silent)
  answersShriek = nil,           -- true, or function(model, at): boolean: goes to look when another
                                 -- kind shrieks within `answerRange` studs (default 140; below)
  drops = nil,                   -- { ammo = { chance, min, max }, coins = { chance, min, max } }:
                                 -- what's on it when a survivor kills it (Inspect, below)
  inspect = nil,                 -- { "line", ... }: what you notice on inspecting the body (else
                                 -- Minions' INSPECT table for the kind, else a default line)
  leash = 90,                    -- returns home beyond this distance from its spawn
  sounds = { Alert = "...", Bite = "...", Hit = "...", Die = "..." },
  killTitle = "...", killText = "...", feedText = "was dragged under by the crawlers",
  resultText = "Overwhelmed",    -- results card line
  agent = { AgentRadius = 1, AgentHeight = 3 },
  onDeath = function(model, killer) end,
  onSpawn = function(model) end, -- after it's in the world (e.g. EnemyRig.animate)
  hold = function(model, t) return false end, -- true = frozen this tick (no move, no bite)
  knockback = 1,                 -- how far a bat hit throws it (big things 0.1–0.3)
  rewardName = "crawler", reward = 1,  -- "Killed a crawler" coin line (default: the kind)
  stalk = { ... },               -- optional: it trails you out of sight first (below)
  warn = { ... },                -- optional: sounds you hear before it's close (below)
  door = nil,                    -- locked doors (below): false = gives up at once; a table
                                 -- overrides DOOR's fields (notice, time, beats...)
  finisher = nil,                -- { chance = 0.85, time = 2, lift = 0, reach = 3, throw = 0 }: its
                                 -- killing bite seizes you instead (Fighting free, below)
  onSpot = nil,                  -- function(model, player, why): what it does on spotting
                                 -- someone (A night's own moves, below)
  onHurt = nil,                  -- function(model, by, opts): after a hit it lived through; opts
                                 -- says what did it (server/Gun: { source = "Gun", gun = id }; a bat: nil)
  unreachable = nil,             -- false: never gives up on someone it can't get to; a table
                                 -- overrides UNREACH's fields (Out of reach, below)
  stays = nil,                   -- true: it never walks off for good (`Minions.leave` does nothing
                                 -- to it: after its kill, out of reach, a night's own call).
                                 -- Career's king and its walkers, there all night (2026-12-13)
})
Game.Minions.spawn("Crawler", cf)   Game.Minions.spawnOnce(id, "Crawler", cf)
Game.Minions.count(kind?)   Game.Minions.clear()   Game.Minions.describe(model) -- debug line
Game.Minions.damage(model, from, amount?, by?, opts?)   Game.Minions.finisher(model, player, force?)
Game.Minions.engage(model, player, quiet?)   Game.Minions.forget(model, player, seconds?)
Game.Minions.leave(model, from?)   Game.Minions.roaming(model)
Game.Minions.walk(model, goal, speed?)   -- from inside a `hold` only (A night's own moves, below)
```

**Picking you out.** Before it's after anyone, a (non-stalking) kind notices a survivor in
plain view within an acquire range: `sight` x1.2 with their torch on, x0.6 crouched in the dark
or in cover, and x0.55 again from behind it (outside ~105 degrees either side of where it faces)
unless the torch is on; never under the bush-reveal distance (9). `sightRange(player, range)`
gets the last word. Once it's after you it keeps you out to `sight` x1.6 whatever you do. So the
patrollers (cultists, miners, crawlers) can be crept past in the dark, as the teacher can.
Kinds that find you some other way skip all of it (`stealthSight = false`): the dogs (N4's camp
and woods dogs, by nose), N2's bats (echoes) and blindlings (ears), N4's gnomes (it's whether
you're watching them). Kinds that set their own `sight` by light (N2's miners, N4's Bigfoot) say
`ownLight = true` so the torch isn't counted twice.

**Stalking (`stalk`).** A stalker doesn't charge what it sees. It picks up the trail of one
survivor, keeps out of their sight at a distance, and closes in over time. Every field is
optional (`stalk = true` takes the defaults):

```lua
stalk = {
  when = function(model) return on end, -- trails only while true (nil = always); Night 1: the counting
  range = 150,          -- picks up a trail this close, no sight needed (x0.6 crouched with the light off)
  far = 58, near = 20,  -- keeps this far off: `far` at first, closing to `near`...
  closeTime = 70,       -- ...over this long (x2 while you stand still, x0.6 crouched + dark, x1.25 lit)
  speed = 15,           -- trailing speed (x1.4 catching up)
  spot = 26,            -- in its sight this close: it comes (x0.65 crouched + dark, x1.2 lit)
  exposed = 5,          -- standing still in the open near it this long: it comes (x0.6 lit)
  patience = 3,         -- at `near` this long: it comes anyway
  light = 46, lightCone = 24, lightTime = 0.35, -- a beam held on it past `spot` drives it off...
  bold = 3,             -- ...this many times; the next beam makes it charge whoever holds it
  persist = 4,          -- a chase that loses sight of you goes on blind (to where it last saw you)
  shake = 40, shakeTime = 1.5, -- ...unless you're this far ahead: unseen this long (x1.7 lit) and it
                        -- gives up on you (giveUp) and goes home. While anything chases you, and
                        -- for 8 s after you shake one, your sprinting calls nothing else (isChased)
  giveUp = 30,          -- leaves you be this long after you hide, take cover, sit or reach safety
  safe = function(pos, player?) return false end,  -- the night's safe places (lit, indoors)
  onRepel = function(model, player) end,           -- a beam just drove it off
  perTarget = 1,        -- at most this many on any one survivor
  leash = 2.5 * leash,  -- how far from home it follows
}
```

- While trailing, `MinionState` is `"Stalk"` and `TargetId` is the one it's after. It picks
  spots their eye can't see (a tree or rock in between), behind them rather than in front, and
  stands stock still there, watching.
- Not trailing anyone (before `when`, or nobody in range), it waits about its home. It still
  comes for anyone in sight within `spot`, or anyone standing still in its sight for `exposed`.
- When it comes, it's an ordinary chase, and its Alert (and shriek) plays every time.
- Driven off by a beam, it bolts (a `run` cue) to `far + 14`, lies low a few seconds, then starts
  over from `far`.

**Warning cues (`warn`).** These are positional one-shots from the creature's own body, so
you hear it before it's close enough to spot you, more often the closer it gets:

```lua
warn = {
  range = 100,          -- only while someone is this close (InverseTapered roll-off to range + 15)
  rustle = { "StalkRustle1", ... }, step = { "StalkStep1", ... }, brush = { "StalkBrush1", ... },
  crack = { "StalkCrack1", ... }, run = { "StalkCrash1", ... },  -- Shared.Sounds names
  crackChance = 0.16, volume = 1, pitch = 1, near = 14,          -- (near = full volume within)
}
```

- Far: a rustle every 4–9 s. Mid-range: soft steps or rustles every 2.5–4.5 s. Close: steps
  and brush pushed aside every 1.3–2.6 s, with a branch cracking now and then.
- Standing still, it only shifts in the leaves. Chasing, it crashes through the brush. On
  picking up a trail, a twig snaps.
- The `Stalk*` foley in `Shared.Sounds` is ProSoundEffects (leaf rustles, tip-toe steps, crunchy
  leaves, branch snaps, bursting through hedge). Any night can use it.

**Cover.** Nobody `Hidden`, `InCutscene` or seated is seen or bitten. A survivor crouched in
cover is only seen from `Config.Monster.BushRevealDistance` (9 studs). Cover is either the
`InBush` attribute (Survivors, for `"HideBush"` models) or anything tagged `"Concealment"`: a
BasePart's box, a Model's bounding box, or its `Radius` attribute.

**Locked doors.** Say someone it's chasing bolts themselves into a lockable hide (a Spot with a
`Lock`: the porta-potty, the shed) within `notice` studs of it. If it was only trailing them, it
has to have the door in plain view. It doesn't give up at once:

- It comes to the door (`Lock.stand`; a second one stands beside it, never more than `crowd`).
- It tries the door, bangs on it, claws at it and goes still to listen (`DOOR_BEATS`). A body
  under `small` studs tall scratches and thumps instead.
- Each blow goes to `Lock.knock` (the door rattles, the box rocks), and its sound plays on the
  door at the lock's pitch. A bang or a thump sets `BiteAt`, so the body lunges.
- After `time` seconds it gives up on them as at any hide (`giveUp`). It never gets in.
- Come out while it's there and it has you. A hit draws it off the door, and so does anyone else
  walking into its sight within `distract`.
- `MinionState` stays "Chase", with the one inside as `TargetId`, so Night 1's Attention counts
  it as a chase.
- A night's `safe` places stay safe: it tries no door in one. Its `hold` (frozen in a beam, a
  hall creep keeping to its halls) still comes first.

```lua
DOOR = { notice = 40, reach = 12, time = { 8, 15 }, settle = { 0.6, 1.1 }, crowd = 2,
         distract = 18, after = 25, small = 3.2 }
-- reach: seconds to get there; settle: before the first try; after: no other door this long
DOOR_GAP = { rattle = 1.25, bang = 0.62, thump = 0.8, scratch = 1.05, listen = 2.4 } -- x0.8–1.25
-- sounds: rattle LockRattle · bang N1DoorBang + PropBump · thump PropBump · scratch N1RatSkitter
```

`Minions.toDoor(model, player)` sends one to the door from anywhere (debug).

**Out of reach (`unreachable`).** Whoever it's chasing is up where it can't get to (the bus
roof, a ledge, a crate it can't climb), or there's no way there at all. It doesn't stand under
them forever:

- It counts while it's right under them going nowhere (they're 4.5+ studs higher, under 18
  across, and it's barely moving), or while it has no path to them and gets no nearer (only while
  they're staying put: someone running off is a chase). A night's `hold` (pauses) doesn't count,
  and a moment's jostle only fades the count. The check runs before a stalker goes on blind, since
  a roof's edge hides them once it's right under them.
- After 3 s it loses interest: it paces about below them for 4–7 s, stopping now and then to
  look up at them.
- Then it goes: home if that's 50+ studs from them, else 50 studs off. With `leave = true` (the
  grinner) it walks off and is gone instead (`Minions.leave`, once nobody within 80 can see it).
- It lets them be for 30 s after the pacing (`Minions.forget`), unless they come down and walk
  right up to it on its own level (within 12 studs), or hit it. Anyone else walking up to it
  while it paces is the next thing it goes for.
- Every kind does this while Minions moves it. `unreachable = false` opts out; a table overrides
  `UNREACH = { time = 3, high = 4.5, flat = 18, slow = 3, progress = 1.5, roam = { 4, 7 },
  ignore = 30, home = 50, away = 50, leave = false }`. `night enemies` shows "(pacing: out of reach)".

**Getting round things (every kind, every night; `src/server/Steer.luau`).** Every leg it walks
(a straight run, or its path's next waypoint) goes round a parked car in the way, to the car's
corner on the shorter side. The cars are the models tagged `FreeCar`, `CareerPoliceCar` or
`SteerAround`, while any of their parts collides, so a car that's driving doesn't count. Every leg
also keeps out of fire on the ground (parts tagged `GroundFire`: Flame's patches, Career's yard
fire pits), taking the heading nearest its way that stays out of the flames for 8 studs.
- Its path agent pays `Steer.costs()` (`Fire` = 30 a stud) through a patch's `FireZone`
  PathfindingModifier.
- A goal inside a car or a fire moves beside it. A waypoint inside one is skipped.
- When chasing, it goes into a fire after someone who's standing in it. If going round fire gets
  it no nearer them for 3.5 s and they're within 22 studs, it charges through for 2.5 s.
- Stuck (walking at under 30% of its speed): after 0.8 s it paths instead of running straight.
  After 1.8 s it steps aside to the clearer side and keeps to that side round the obstacle for
  3 s. Still stuck, it steps aside again the other way every 2.5 s.
- None of this happens when it's at its target, or right under someone out of its reach.
- The teacher goes round cars the same way. He walks through fire, which doesn't catch him.
- `GigglesDebug steer [fire [n] | ring]`.

**A night's own moves (`onSpot`, `onHurt`).** `onSpot(model, player, why)` runs when it has just
spotted someone it isn't after (a fresh encounter: not a hit, not the same chase picked up again
within 6 s) and is about to come for them, alert and all. `why` is "sight" for a kind that
doesn't stalk, else "spot" (walked up in plain view), "exposed" (stood still in the open),
"patience" (it's done waiting) or "bold" (one beam too many).

- Return nil and it comes as usual.
- Return "trail" and it stays on them its own way (`MinionState` "Stalk", `TargetId` them; no
  other stalker takes them meanwhile). Return false and it lets them be (Idle). Either way the
  def's `hold` moves it from then on.
- The `hold` ends the move with `Minions.engage(model, player, quiet?)` (it goes for them now;
  it screams and shrieks unless `quiet`) or by returning false (Minions has it again).
- `Minions.forget(model, player, seconds?)` has it let someone be for a while (default its
  `giveUp`, else 30 s), with the same come-down-and-walk-up exception as Out of reach.
- `onHurt(model, by, opts)` runs after any hit it lives through, last (after the stagger and the
  "it's yours now"), so the night can overrule it. Night 1's grinner charges, flanks or bolts this
  way (below).
- `Minions.walk(model, goal, speed?)`, called from inside a `hold` that then returns true, walks it
  toward `goal` that tick instead of standing it still (2026-12-13): Minions' own walking (a
  straight run or its path, round parked cars and fire, unsticking itself), at `speed` (default
  its `wander`), with its `warn` sounds. Ask again every tick it should keep walking. Career's
  walker goes round the park this way, and nothing else of Minions (no targeting, no bite) runs
  meanwhile.

**Fighting free (`finisher`).** A kind with a `finisher` turns the bite that would kill you into a
short kill animation (`Minions.finisher`): it seizes you (held `reach` studs in front of it, `lift`
off your feet), your camera is pulled onto its face (client/EnemyFX), it strikes twice, and after
`time` seconds you die.

- You can still swing the bat and shoot. While you're held, server/Gun takes the shot from your
  kill cam, so it lands where you look. (The teacher's grip is still the struggle or nothing.)
- Any hit on it breaks it off, your own or a friend's: you drop free with the health you had and
  2.5 s before anything bites you again; it reels 1.4 s. "It let go. RUN."
- The first time each round, the one held reads "Hit it. Make it let go."
- A bite that knocks you flat (`knock`) leaves you down 1 s. The one that floored you then waits
  half a second after you're up before it bites again: down, you can't fight back.

Kinds are global across nights: give a new one a name no other night defines.

- **Behaviour:** minions wander near home, chase what they see (stalkers: see above), and
  investigate noises. Lockers and other hiding places keep you safe from them (a lockable one
  after it's tried the door: see Locked doors). Killing one pays 1 coin (silently).
- **Loot and Inspect (`drops`, `inspect`):** when a survivor kills one, its killer takes what it
  had half a second later: each `drops` entry rolls its `chance`, then a count from `min` to `max`.
  Rounds go through `Gun.foundAmmo`, coins through `Round.reward` ("Off the body", so `CoinMult`
  applies). Nothing is laid on the floor. The body gets an E "Inspect" prompt (hold 0.6 s, 8
  studs): whoever inspects it thinks one line about it (`Thought`), nothing more. Bodies stay. A kill with no killer (the debug
  `hitminions` without a damage amount, say) has no prompt; `hitminions <radius> <damage>`
  credits you. Keep drops modest: big ones more and more often, small ones mostly coins
  sometimes, animals nothing.
- **Screams:** a kind's alert scream (`Minions.scream(models, props)`, keyed per model) stops
  the moment that one dies or is cleared, wherever it is in the sound.
- **Answering a shriek (`answersShriek`):** the big ones come when something small screams.
  When a `"Shriek"` noise goes up within `answerRange` of one, it goes to look, as it does at
  any noise it hears. A function can limit where it answers (Night 1's hall creep answers only
  inside the school). Rules that stop it snowballing:
  - Only the 2 nearest answer.
  - Anything already chasing, stalking someone or heading home ignores it.
  - It ignores its own scream (the same model, or within 6 studs).
  - It never answers another answering kind's scream: a grinner's shriek doesn't bring the
    other grinners, only the teacher.
- **Fight or flee:** the big ones are meant to be avoided, not farmed. They take 7–14 hits, bite
  for 22–34, knock you flat often, and with `poise` only the first blow in a while stops them.
  A head-on fight alone usually goes badly; two or three with bats (or a gun and some rounds)
  can take one. Animals (rats, bats, dogs) stay cheap.
- **Client animation:** models carry `Minion = kind`, `MinionState` (Idle, Stalk, Chase, Hurt, Dead),
  `TargetId` and `BiteAt` (the moment of its last lunge). Animate your own primitive kinds in
  your client module. When a minion dies, its Motor6Ds go limp, and a skinned R15 body ragdolls
  on its BallSocketConstraints (`RigidDeath` models only let go of their `Root`). The body
  stays where it fell for the rest of the round.
- **Real bodies (`server/EnemyRig`):** models made like the teacher's (Hunyuan3D from the
  user's images: `assets/enemies/<Name>`), kept in `ServerStorage.CreatorStore.Enemies`.
  `build = EnemyRig.builder("Cultist")` and `onSpawn = EnemyRig.animate` give an R15 body with
  server-side idle/walk/run (matched to its speed), a lunge on `BiteAt` and a dead stop while
  `Frozen`. The Rat and the Bat are rigid pieces joined with Motor6Ds (`Root`, `WingL`/`WingR`,
  `Tail1`/`Tail2`), and `client/EnemyFX` flaps, sways and bobs them. `EnemyRig.SPECS` sets each
  body's in-game size. Until a template is imported, `build` gives a faceless stand-in
  (`StandIn = true`) of the right size. HallCreep, ForestCreep and GhostKid were too thin, or
  too big-headed, for Studio's avatar auto-setup. They are cut into the 15 R15 parts instead
  (`assets/enemies/tools/r15split.py`, arms bent down and cuts capped by `r15bend.py`) and
  joined as a classic Motor6D R15 rig (`build_r15.lua`).
  - 2026-12-13: **Shade** and the **Cultist** are Roblox-generated meshes (Studio's mesh
    generator from `model_images/new_shadow_enemy.webp` and `cultist_enemy.webp`), rigged by
    avatar auto-setup. The Shade's texture came out mid-grey, so its body parts'
    `SurfaceAppearance.Color` is tinted (52, 52, 58) and its head (235, 235, 235): black body,
    white mask. The Cultist replaces the Hunyuan body whose auto-rig had put the whole robe on
    the left upper leg (15 parts, one of them everything): that mesh is fine, and its re-cut
    (`assets/enemies/Cultist/Cultist_R15v2.glb` + joints, `NECK=4.72` for the hood) is ready
    for `build_r15.lua` once it is imported. FleshKing and Skinwalker have no body yet (the
    generator's moderation refused both), so they use the stand-in.
  - The steps, and the scripts that run them from a terminal, are in `tools/studio/README.md`.
- **Seats are safe:** minions don't see, bite, knock down or grab anyone in a seat (a car, a
  cart, the `Riding` attribute). They lose interest until the player gets out. Bigfoot already
  ignores riders. The teacher is unaffected.
- **Knock-down text:** a bite that knocks someone flat reads "Knocked down by the
  `knockName`." (default: `rewardName`; with neither, just "Knocked down.").
- **Design use:** minions create co-op moments. Friends with bats cover whoever is working,
  and a minion's shriek risks drawing the real monster. Spawn them as nests, swarms triggered
  by an objective, or ambushes. Don't line every corridor with them.
- **Generic card:** `Net.Event:FireClient(p, "Card", title, subtitle, seconds?)` shows a
  blackout card on anyone's screen. It's drawn quietly (client `UI/Scares` `card`): the title
  small in off-white over a thin dim red rule, the subtitle as one plain line, both fading in.
  The same goes for a monster's `CaughtTitle` / `CaughtText`, a minion's `killTitle` /
  `killText`, and the results card. Titles show as written: keep them to a few words.

### Searching, keys, locks, doors (`Game.Search`, see `src/server/Search.luau`)

```lua
-- containers: hold E to search (noisy); loot is re-rolled every round
local c = Game.Search.container(part, { group = "Night2", label = "Toolbox", time = 1.5, noise = 12,
                                        lid = lidPart?, lidOpen = worldCFrame? })
Game.Search.reset("Night2")                                  -- in Night.reset: all empty/closed/locked again
Game.Search.fill("Night2", {                                 -- then scatter this round's loot at random
  { item = "Key_Storeroom" }, { battery = 35 }, { battery = 35 }, { item = "Dynamite", n = 2 },
  { coins = 3 }, { minion = "Crawler", text = "Something was curled up inside!" },
  { text = "A photo of the crew. Someone scratched out their eyes." },   -- story flavour
}, Random.new())
Game.Search.fillAmong({ c1, c2, c3 }, { { item = "Key_Office" } })     -- "it's in one of these desks"

-- keyed lock (padlock, chain, grate...) and hinged doors (optionally locked)
Game.Search.lock(part, { group = "Night2", key = "Key_Storeroom", label = "Padlock", onUnlock = function(player) end })
local door = Game.Search.door(doorModelOrPart, hingeWorldCFrame, { group = "Night2", key = "Key_Office"?,
                              angle = 100, label = "Office door", oneWay = false })
door.set(true)  -- open it from code
```

- **Keys** are ordinary items. Define them in your shared config `Items`, for example
  `Key_Storeroom = { Icon = "🗝️", Name = "STOREROOM KEY", Hint = "Opens the storeroom padlock" }`.
- **Sounds:** `Rummage`, `KeyJingle`, `Pickup`, `LockRattle`, `Unlock`, `DoorCreak` and
  `CutsceneBoom` are in Shared.Sounds.
- **Reach:** a container's prompt works from 7 studs. Pass `reach = n` for one you search from
  a ladder or a hole's edge (Night 1's cellar chest uses 10).
- **The glow** (`client/Glow`): the nearest 6 things with a live prompt within about 13 studs
  get a faint white Highlight (fill 0.9, outline 0.6, occluded) that grows as you come closer.
  It's client-only and never on a player. A model bigger than 10 studs glows only on the
  prompt's own part. There's nothing to wire: any enabled prompt with
  `MaxActivationDistance > 0` counts, so a prompt you switch off stops glowing. In a car seat
  only that car's prompts glow, and nothing glows while you're hidden, crawling or in a
  cutscene.
- **Don't leave a decoy:** a bag, box, cooler or locker that looks searchable should be a
  container (empty is fine: "Nothing. Just dust.") or not be there. A row of identical ones
  is one search, or every other one, so the next "Search" doesn't pop up where the last was.

### Cutscenes (`Game.Nights.cutscene`, see `src/client/Cutscene.luau`)

```lua
Game.Nights.cutscene({
  { from = cfA, to = cfB, time = 4, fov = 60, text = "The cable snapped at 40 metres.", sound = "CutsceneBoom", fadeIn = true },
  { from = cfC, to = cfD, time = 3, focus = monsterHead, shake = 0.02, text = "Something is down here with us." },
  { from = cfE, time = 2.5, fadeOut = true },
}, { wait = false, monsterActive = false })
```

- Everyone in the round sees letterbox bars, the camera moving through the shots, and
  subtitles. The other HUD is hidden.
- Survivors are frozen, and the monster and minions hold still (`Monster.pauseFor`,
  `Minions.pauseFor`) unless `monsterActive` is set. Each frozen survivor has the
  `InCutscene` attribute meanwhile: the bat, the trolls and hiding are off for them.
- The pauses are reset at every round start, so an ending cutscene never holds the next night
  still.
- Returns the duration; `wait = true` yields until the cutscene ends.
- Keep each one short (4–12 s). Good uses: the opening after the intro card (in
  `Night.start`), the monster's first reveal, a door blowing open, and the escape.

### Night 1's objective hooks (`Game.Objectives.hooks`)

Night 1 keeps the original `server/Objectives.luau` chain (Woods → Enter → FindPhone → Fuses →
Generator → Phone → Survive → Escape) and bends it with optional hooks, set by `Nights/Night1/init.luau`.
Every task is one the characters would think of. Inside, you look for a PHONE (the principal's
office, locked). The dead line ("the POWER's out") is how you learn about the fuses. Fuses found
before then still count, and filling the box early skips ahead.

The prologue teaches the objective panel. Until the car's been looked over (Car, Inspect), nobody
gets more than 30 studs from it. Client Night1 holds you at the edge, notifies you, and pulses the
panel (`HUD.pulseObjective`). GameState `Tether` / `TetherRadius` carry the center and radius, and
Prologue pulls back anyone past 38. After that you roam freely.

The teacher stays on the school's grounds (profile `territory`). The woods belong to the creatures.

The hooks:

- `stageGoal(stage) -> (goal?, thought?)`: the night's own short goal and thought for a stage
  (`Prologue.goal`: "Try the engine", "Check the tires"...). Nil falls back to Objectives'.
- `stageText(stage) -> string?` and `stageWhere(stage) -> { marker }?`: the night's own HUD text
  and markers for a stage while it wants them. `Prologue.text` / `Prologue.where` use these for
  the opening in the crashed car (Car → Inspect → School → Done at the chained gate). Returning
  nil falls back to Objectives' own text.
- `sideText(stage) -> string?` and `sideWhere(stage) -> { marker }`: a second, quieter HUD line
  (GameState `SideObjective`) and its markers. `Car.sideText` / `Car.sideWhere` list what's left
  to fix on the car, the parallel escape route.
- `placeName(id)`, `wake()` (yields: the reveal cutscene), `phoneCall(player)` (yields),
  `onCall(player)`, `rescue(van)` (yields), and `onReset`, `onGateOpened`, `onEnter`, `onAwake`,
  `onPower`.

`Car.reset(difficulty)` reads `difficulty.CarDamages` (from the mode) to decide how many things
the crash broke.

### Stealth (shared monster AI)

When a survivor is in the monster's view, their awareness meter (0..1) fills instead of
triggering an instant chase:

- At full, it chases.
- Above about 0.45, it comes to look.
- Out of sight, the meter drains.

The fill speed depends on:

- **Distance:** near-instant up close, about 3 s at the edge of sight.
- **Flashlight:** on makes you obvious; off hides you.
- **Crouching:** helps more the farther away you are.
- **Moving:** standing still is better.

Survivors see their own meter as a faint eye above the crosshair (player attribute `Seen`).
Profiles can use `api.noticeRate(player, dist)` and `api.setAwareness(player, a)`.

Footsteps sound like how you move (`client/Footsteps`). It sets the engine's "Running" loop under
every HumanoidRootPart from the Crouching / Sprinting attributes:

- crouch-walking: soft, muffled and slower, and it makes no noise anything hears;
- walking: normal (Noise "Walk");
- sprinting: loud and quick (Noise "Sprint", 45: it carries).

Fleeing is never a beacon:
- the teacher's chase-by-ear stops at EarChaseReach;
- a creature gives up once you're `shake` studs ahead and out of sight;
- nothing else hears a chased player sprint.

**Pacing (profile `pacing`, `Config.Monster.Pacing`; Night 1 uses it):** a tension/breather
rhythm, so searching the school isn't harassment. Without it, every new round of his patrol
heads for a survivor 45% of the time, which in one corridor means he's always on top of you.

- **The breather.** An encounter ends when he loses you, you get off his ground, he's stunned,
  you tear free, or someone is caught. Everyone in it, plus every survivor within 45 studs, gets a
  breather of 40–70 s. Meanwhile his rounds go to the far side of his ground: a random pick
  among the 40% of his points farthest from them, preferring ones whose straight line doesn't
  pass within 24 studs of them. No round drifts toward them, and even enraged he doesn't smell
  them out. It's tracked per survivor, so a friend's chase across the school doesn't give you a
  free minute too.
- **The ramp.** After a breather, and from the moment he wakes, the chance that a round drifts
  toward you climbs from 0.1 to 0.45 over 100 s. A drift heads for one of his points 14–55
  studs from you, not the one on top of you. It never heads toward someone hiding, or toward a
  spot within 45 studs of someone on a breather.
- **No re-checking.** For 30 s after he finishes looking somewhere, a quiet noise (radius ×
  hearing under 30: a locker door, a drawer, a door, walking) within 26 studs of that spot
  doesn't bring him back. So hiding right where he just looked, or searching the room he just
  left, isn't punished at once.
- **Unchanged:** hunts (the phone, the car horn), louder noises (sprinting, the fuse box, the
  generator, a gunshot) and sightings work as always. A breather is a lull, not blindness: walk
  into his view and he sees you.

### Night 1's woods attention (`Night1/Attention`)

The idea is to reward stealth, not only fighting. Out in the woods, each survivor has a hidden
attention meter (0..1) for how much the grinners have noticed them. It isn't shown on the HUD.
You learn it from sounds.

**When it runs:** in the Woods stage, once the prologue has left the car (`Prologue.state()` is
`"School"` or `"Done"`). While it runs (`Enemies.direct(true)`), a grinner trails only when the
director sends it. The others wait about their dens and still go for anyone who walks up to
them. `Debug:` spawns keep the old rule.

**What moves the meter** (per second; refuges are `Enemies.refuge`):

| Doing | Rate |
|---|---|
| Light on | +0.0085 (×0.75 crouched) |
| Sprinting | +0.016 (nothing while chased, or for 8 s after you lose it) |
| Walking upright | +0.002 |
| Light off | −0.006, then −0.010 more crouched, −0.004 more standing still |
| Hidden, or crouched in a thicket | −0.04 |
| Refuge, a seat or a cutscene | −0.05 |
| After the counting | gains ×1.3 |

Noises you make (any `Noise.emit` with you as the source, except footsteps, shrieks and the phone)
add radius × 0.0012 each. One noise adds at most 0.2, a burst at most 0.3 (it drains at
0.06 / s), and the crank counts ×0.35. So walking with the light off slowly drains the meter, and
crouch-walking drains it fast.

**Levels:**

- **Low** (under 0.30): nothing.
- **Rising** (0.30; drops back under 0.24): every 18–32 s, a faint rustle or twig snap 85–100
  studs off in the dark. It comes from the direction one would arrive from: the one on its way,
  else the nearest idle grinner within 300, else behind you. The first time, one quiet line
  shows: "Your light carries out here." (or "Sound carries out here." if your light is off).
- **Building** (0.55; drops back under 0.45): one is sent. That's the nearest idle grinner within
  300 studs, or one spawned 115 studs behind you, out of your sight. It walks up at 15 studs/s
  (20 when it's over 150 off). Meanwhile the sounds come nearer (58–72 studs) and more often
  (every 9–15 s) until its own steps are in earshot. At 80 studs, the stalk system takes over
  with its own cues.
- **Full** (0.98): it walks right in at 18 studs/s. Once it can see you from 22 studs, Minions
  has it: it rolls what it does (mostly comes for you; it may flank you or bolt: the grinner's
  "When it spots you", under Enemies per night).

**Losing interest:** any of these makes the one sent after you walk off. A den's grinner goes
home if that's 125+ studs from everyone, otherwise it goes 125 studs away.

- crouched with your light off, or in cover, for 6 s;
- the meter falls under 0.32;
- you hide, sit, or reach a refuge;
- it has been on you for 180 s;
- it loses the trail twice.

The meter then drops to at most 0.22. You get a 2–4 min cooldown before anything else is sent.
A full meter cuts the cooldown short once it's 60 s old.

A spawned one that ends 150+ studs from everyone, out of sight, is despawned. The same one comes
back for the next send, so it isn't a new spawn. Up to 2 are spawned a round (3 with 3+
players). One that's killed stays dead.

**Passes:** every 3–6 min of woods time, careful or not, one comes by. Woods time counts only
while you're out there, not hidden and not safe. The interval is ×(1 + 0.25 per extra player),
and ×0.8 once the woods are awake. Passes are at least 45 s apart across the party, and after
the counting one comes within 20–40 s.

1. A twig snaps far off.
2. It walks in and passes 24–34 studs to one side of you, from 85 studs before you to 90 past,
   at 8 studs/s. Its own cues grow and then fade.
3. It notices whoever it can make out within 60 studs, at full strength within 30. Hearing you
   without seeing you counts ×0.6.

   | You | Seconds to be noticed, close up |
   |---|---|
   | Light on, or sprinting | 2 |
   | Walking upright | about 3.6 |
   | Standing upright, light off | about 17 |
   | Crouch-walking in the dark | about 50 |
   | Hidden, or in a thicket | never |

   If it finds you, a branch cracks, it stops dead, then comes in (Full). Otherwise it walks on
   and you get the cooldown.

**Not harassing:**

- At most one pursuer per survivor (Minions' `perTarget` too) and two across the party.
- Nothing is sent in the first 90 s.
- Nothing is sent to anyone who is in a cutscene, in a seat, in a refuge, in cover, or already
  stalked or chased.
- Nothing new for 75 s after you're hurt, or for 150–240 s after you get back up from being
  caught.

**Debug:** `GigglesDebug:Invoke("night", "attention", arg)`.

- No arg: the report. It lists each survivor's meter, level, cooldown, hurt back-off, woods time
  and time to the next pass, plus what's been sent and its phase. It also prints them.
- `"pass"`: one comes by you now. `"send"`: one is sent at you now. Both ignore the timers and
  the caps.
- `"set 0.7"` sets your meter. `"calm"` sets it to 0 and clears your cooldowns.
- `"recall"`: the one after you loses interest.
- `"on"` runs it whatever the stage or prologue, `"off"` goes back to the old counting rule, and
  `"auto"` is the default.
- `"log"` prints each step as it happens (toggles).

`night enemies` marks a sent grinner `[sent, walking, trails]`.

## Shared: `Shared.Nights.NightN` (pure data)

```lua
return {
  Difficulty = {                -- merged over Config.Difficulty.NightN
    Name = "Night 2", Title = "...", Locked = false, Color = Color3..., Blurb = "...",
    Place = "BIG INTRO WORD", Story = { "line 1", "line 2", "line 3" },
    Controls = "Click / F light · 1-9 items · Shift run · C crouch · E hide",
    StartBattery = 0, WindEnabled = false, NoWindHint = "...", DeadLightHint = "...",
    MonsterActivateDelay = ..., MonsterPatrolSpeed = ..., MonsterChaseSpeed = ..., MonsterEnragedBonus = ...,
    MonsterSightRange = ..., MonsterHearingMult = ..., MonsterLoseTime = ..., MonsterRoamsOutside = false,
    BatteryDrainPerSec = ..., StaminaSeconds = ..., CoinMult = ...,
  },
  Items = { Crowbar = { Icon = "🪝", Name = "CROWBAR", Hint = "...", Use = true?, Swing = true?, Cooldown = 0.6? } },
  ItemOrder = { "Candle", "Crowbar" },   -- appended after Night 1's items
  Sounds = { CaveDrip = "rbxassetid://..." }, -- joins Shared.Sounds (Audio.play / loop / playAt by name)
}
```

## Client: `Client.Nights.NightN`

`init(ctx)` runs once at client boot. `ctx` holds Audio, Areas, Avatar, Controls, HUD, Hotbar,
MonsterFX and Scares.

- **Areas:** `ctx.Areas.register({ name, contains = fn(pos) -> bool, grade = {...}, woods = 0,
  reverb = Enum.ReverbType.Cave, priority? })`.
  - `grade` takes the fields of Atmosphere's `Grade` type: tint, saturation, contrast,
    brightness, density, haze, fog, decay, ambient, outdoor (Vector3), exposure, bloom, dof,
    fogRate, dustRate, plus `lightning = true`. Missing fields fall back to the woods grade.
  - `woods` sets how much of Night 1's crickets and wind you still hear there.
- **Brightness setting (`client/Brightness`):** a player who finds it too dark presses **K** (in
  the lobby or a night) to step through levels 0–4 (0 = the look as designed; the top level is
  still dark). It adds an exposure offset on top of whatever `Lighting.ExposureCompensation`
  is, re-added whenever something else writes it, and its own ColorCorrection
  (`PlayerBrightness`: a slight lift of the blacks). So grade a night as usual (Areas,
  Atmosphere, your own effects) for level 0, and don't clear Lighting's effects you didn't make.
  Saved with the player's data (player attribute `Brightness`, `server/Data`; Request
  `"Brightness"`).
- **Audio:**
  - `ctx.Audio.loop(name, props)`, `loopAt(name, part, props)`, `play(name, props)`,
    `playAt(name, pos|part, props)`, `speak(text, part?, {Pitch, Speed, Volume})`.
  - Find sounds with the Studio MCP `search_asset` tool, or `/tmp/rbx-tools/audio/search.py`.
    Use Roblox-licensed audio (ProSoundEffects / APM) where possible.
- **Monster animation:** the teacher animates himself on the server (`TeacherRig.animate` in
  the profile's `onSpawn`; it replicates). Client code doesn't animate him. MonsterFX gives
  every night the dread, heartbeat, footsteps and voice. `Monster.say` is heard only: no
  speech bubble and no subtitle, because on-screen text broke the immersion.
  (`client/Nights/Night2/Creature`, `Night3/Demon` and `Night4/Sunny`, plus the server
  `Night2/3/4/Rig.luau`, animated the old per-night monsters and are unused now.)
- **Tags:** `"FlameLight"` gives any Light a candle or torch flicker (`Flicker` attribute is the
  amplitude). `"Coin"` parts spin, and their pickup is up to you.
- **Gating:** check `GameState.Mode == "NightN"`, `Phase`, or the camera being inside your area.

## The player's monologue (`client/Monologue`)

The survivor's inner voice teaches the systems without a tutorial, the way Night 1's attention
hint ("Your light carries out here.") does. It's client-only: it reads your own state and thinks
one short line through `HUD.thought` (bottom-centre italics). Every word is in its `LINES` table.

- **Rules:**
  - one line every 25 s at most, and 8 s clear of any other thought (a goal, a body);
  - each trigger speaks once a round, and a few come back rarely once re-armed;
  - only in `Phase == "Playing"`, `Status == "Alive"`, never in a cutscene or with the camera
    taken, and quiet for 20 s at round start, 8 s after a cutscene and 10 s after a respawn;
  - most triggers stay silent while you're hidden, seated, chased or on the final run;
  - it all resets when Phase changes.
- **Triggers** (in priority order):
  - `sight`: the first sight of each `Minion` kind (on screen, in a clear line, held 0.4 s,
    within 28 studs in the dark or 60 in your beam or a lit place). A kid or hall creep frozen
    in your own beam gets its `frozen` line.
  - `scream`: a creature's scream within 90 studs (keyed `SfxStart`). A kid's has its own line;
    others count only if it isn't coming for you.
  - `hurt`: health 45% or less (with a candy bar: "Now's the time"); re-arms at 80%, every 150 s.
  - `lightDead` / `lightLow`: the battery runs flat, or drops under 25% with the light on. Each
    is armed only after the battery was charged this round, and the wording depends on whether
    the night lets you wind (`WindEnabled`).
  - `breath`: stamina runs out while running; every 300 s once re-armed.
  - `watched`: `Seen` reaches 0.45 before any chase.
  - `lost`: a 3 s+ monster chase ended 4–25 s ago (a different line if you're hidden).
  - `area`: walking into a place: `N1School`, `Night2Mine`, `N3Temple`, `N3Crypt`, `N4Camp`,
    `N4Basement`.
  - `sprint`: 3 s of running, not from anything, every 240 s at most (out / inside / under
    wordings). A night's "Sound carries…" hint counts as this line already said.
  - `dark`: you switch the light off somewhere dark after it was on for 4 s or more.
  - `creep`: 2 s of crouch-walking with the light off.
- **Adding to it:** new `Minion` kinds get a `LINES.sight.<Kind>` entry, or they fall back to
  `sight.default`. New places need an `LINES.area.<AreaName>` entry plus a `PLACE_KIND` entry.
  Don't make a server notify repeat what a monologue line already teaches.
- **Testing in Studio:** each line prints `[Monologue] <trigger>: <text>`.
  `GigglesDebug:Invoke("give", "MonologueTest", "sight.ForestCreep")` thinks a line from that
  path now. `"reset"` forgets the round. Add `#2` to send the same value again.

## Per-night extras (searches, puzzles, hazards)

- **Night 1:** the coach's footlocker in the gym (combo: the note under a classroom chalkboard
  or a slip in a teacher's desk); Hazards (`Night1/Hazards`).
  - **Abandoned camps** (`Map/Camps`, built once after `Map/Props`; `Game.Map.Camps`): three
    small camps a short walk off the trails, BusTrail (near (334, 192)), ShedTrail (near
    (324, -307)) and GraveyardTrail (near (-25, 215)), plus the landmark Campsite at
    (-330, -60).
    - Each has a cold fire ring, a tent (standing or fallen in), a log bench, a camp chair and
      a cooler, all Creator Store props snapped onto the terrain. The coolers and packs are
      Search containers (Night 1's `wireWoods`: loot for whoever passes), and the camp chairs
      knock over (`Props.loosen`).
    - A camp is fitted near its anchor on level ground. It keeps clear of the trails,
      landmarks, hides, the yard, the creek, the road and the crash (read from `Map.Woods`).
      The plants in its clearing are removed, and the ground round the fire is trodden to
      dirt. The build prints where each one ended up (`[Camps] ...`).
    - Each round, `Game.Gun.campRounds()` (Night 1's reset, after `Gun.scatter`) puts a box
      of `Config.AmmoBox` rounds on a cooler lid or a log seat at a random
      `Config.CampRounds` (2–3) of them. A box is taken with E "Take", and the batch goes when
      the round ends. `gun where` lists them, and each night's own boxes too (`Gun.addWhere(night,
      list)`: Nights 2–4's Caches register theirs).
  - **Things you can knock over** (`Map/Props` `LOOSE` and `CLATTER`, client `Clutter`):
    - In the school: chairs in the classrooms, gym, library and cafeteria, waste baskets, a music
      stand and wet-floor signs. In the woods: the camp chairs at the camps and the campsite, and
      a waste basket between the yard's benches. In Night 2's mine: ore buckets, oil lamps and
      oil cans about its places (`Night2/Props.clutter`, placed by `Night2/Areas`). Under and in
      Night 3's temple: clay pots, candle stands, stools, offering bowls and buckets
      (`Night3/Clutter`; a spot with no floor or no room is skipped, and warned).
    - Walk into one and it goes over: the client kicks it (`Net` "Kick"), and Main calls
      `Map.kickLoose`. Each round `Props.resetLoose` puts them back.
    - Each one is set on the highest ground under it, clear of doorways, desks, hides and every
      other prop (the `solids` list). None of them is a container.
    - A `CLATTER` kind hit at more than 8 studs/s makes its own sound, which the other players
      hear too. It also makes a `Noise.emit` of 14–30 studs (60 % of that at a walk) that the
      teacher and the minions hear.
    - `[Props]` prints how many there are.
  - **The playground's swings** rock on their own from the start of the night (`Night.start`).
    Each has its own arc and timing (attributes `Amp` and `Phase`; client `stepPlayground`), so
    you see them from the trail.
    - The first survivor within `SWING_STOP` (22 studs) of them stops them dead (`Halted`),
      seen or not. Then the screaming kids climb out of the sandbox (event `Playground`, once a
      round).
  - **Where the bolt cutters can be** (`CUTTER_SPOTS`): only in the named place's own obvious
    containers, never in a crate off in the trees. Those are:
    - the campsite's duffel bag
    - the bus's seats or its lost property box
    - the well's crate or bucket
    - the crypt's offering box
    - the park's lost and found or its sandbox
    - the footlocker in the tower's cab
    - the hunting blind's pack
  - **Thoughts at key places:** once the gate notice is read, the first time each player walks
    into one of the two named places, they think what to look for there (`Thought`). Pike's
    cabin has its own line (the hatch, or the cellar once it's open) until someone has his
    keys.
  - **Lockers:** every third plain corridor locker opens (Search "Locker"). The rest carry a
    small padlock, so a locker you can't open looks like it.
  - **The bus** (`Map/Landmarks` `B.Bus`): its folding door on the low side is the "Bus seats"
    container. It stands clear of the lunchbox and the gazette.
  - **HUD markers** (`objectiveWhere`) point at the bus door, the tower's cab and the cabin's
    hatch, not at the middle of the clearing.
  - **Debug:**
    - `night playground`: the swings rock again, the event is ready, and you stand 30 studs off.
    - `night cutters 1|2`: takes you to this round's named place and says where the cutters
      really are.
    - `night cabin`: takes you to the hatch.
    - `night loot`.
  - **Ways round the school** (`Map/School`, see the layout at the top). These give you room
    to search without the teacher on you every minute. Nothing here is required.
    - **Side doors:** 1A ↔ 2B, 2B ↔ gym, gym ↔ library, library ↔ 3C, restroom ↔ music,
      music ↔ entrance ↔ office ↔ cafeteria. You can cross a wing without the corridor.
      Nothing opens into the boiler room or the principal's office except their own locked
      doors.
    - **Vents** (`Survivors.crawl`, `client/Crawl`; built from School `VENTS` into
      `School.Vents`). Each one runs under the corridor:
      - A: 2B (-52, 12) to the restroom (-52, -20).
      - B: 3C (92, 12) to the cafeteria (92, -12).
      - C: the front office (18, -16) to a duct mouth high in the basement storage room's east
        wall, with a ladder below it.
      - Hold E on a floor grate ("Crawl in"), or at the ladder ("Climb in").
      - The crawl is scripted, so every avatar fits. The body lies flat in the duct, anchored
        and `Hidden` (player attribute `Crawling` = the vent's name). Nothing sees, hears or
        grabs you in there. The camera follows the vent's path: W / S (or the stick) crawls the
        way you're looking, and E / Space / A climbs out at an end. In mid-duct it crawls you
        to the nearer end first. F / click works the flashlight, which lights from your eye.
      - The server keeps the client to crawling pace (`CRAWL_SPEED`) and lays the body where
        you are, never under an open end.
      - Inside, you're silent. Going in or out lifts the grate (a quiet clank, Noise "Vent",
        14).
      - The teacher can't follow. If he was chasing you when you went in, he loses you like
        a hide. With chance `HEAD_ROUND` (0.6), 1–2.5 s later he heads for the far end's exit
        to look there.
      - Forced out (died, round over): `Survivors.unhide(player, true)`, which puts you at the
        nearer end.
    - **The basement** (y -10.4, under the corridor's middle; carved out of the terrain).
      - Stairs: from the gym (x 7..13, top at z 26.5) and from the music room
        (x -14.5..-8.5, top at z -26.5). Both come down to the furnace room. Both have railings
        round the hole and a "BASEMENT" plate. Each is a walkable wedge sized for the path agent, so the
        teacher patrols down there too (3 patrol points: `School.Basement` Furnace / Archive /
        Storage).
      - Furnace room (x -16..16, z -9..9): the furnace, a water heater, a workbench with a
        toolbox and a fuse spawn, and a hide locker.
      - Archive, an old classroom (z 9..31 west of the gym stairs): a chalkboard, desks,
        filing cabinets, bookcases, record boxes and a wood closet hide.
      - Storage, under the entrance hall (z -33..-9): shelving, crates, a crib, a lost and
        found bin, a fuse spawn, a hide locker, and vent C's mouth.
      - 16 containers (Searchables, wired in by Night1 like the rest; every box down here
        opens, and a stack is one search), 3 hides, 2 fuse spawns, 2 coin spawns.
      - Red emergency lamps and EXIT signs before the power returns. Ceiling lights come on
        with `School.Lights`.
      - `School.isInside` counts it as inside.
- **Night 2:** the foreman's safe in the boarded office (`Night2/Safe`, combo: the lamp-check
  board's chalk, or Brother Amos's prayer list in the chapel when the board only says
  "ASK BROTHER AMOS"). It holds a battery, coins and the foreman's pay book.
  - **Rounds lying out** (`Night2/Caches`, built at the end of Objectives.init so every prompt
    is in place): nine places a miner would have left a box. They're the junction crates, the
    camp table and its cold stove, the geologist's camp, the Black Pool shore and the floor
    under the Teeth. Behind doors: the powder store's crates, the foreman's office and the
    shaft yard's crates.
    - Rests are found once by casting onto each place's crates and tables (or its floor). A
      rest needs a flat top, room for the box (nothing on it, no plate or note), its four
      corners on the same surface and head room. It stays out of the water, 4 studs from any
      E prompt, 3.5 from a pickup spot (batteries, ladder sections, the crowbar, the wire,
      coins), 5 from a respawn point and 4 from a hide.
    - Each round (Objectives.reset, after `Gun.scatter`) `Config.CampRounds` (2–3) of them get
      a box of `Config.AmmoBox` rounds (`Game.Gun.ammoBox`, E "Take"). At least one of those
      is somewhere open from the start. They're gone at the next reset or stop. The build
      prints each place's rests in Studio.
    - Debug: `night caches` (each place's rests, this round's boxes and whether they're taken).
  - **What the HUD knows** (`Night2/Objectives` `known`, cleared every round): nothing is asked
    for before someone could know they need it.
    - **The way up first** (stage `WayOut`, "THE WAY UP"): the opening only says the main
      shaft's ladder is the way up. Whoever gets within 16 studs of the ore cart (or 22 of the
      rock face) finds the drift caved in. Tom's chalk on the wall by the cart says "NO WAY
      THROUGH / STORE'S NAILED UP / BAR IN THE WARRENS / MAG KEY AT CAMP", and the Supplies
      stage follows. A line after that says blasting takes caps and fuse wire too, and that the
      shot-firer's box is at the junction.
    - **The shot-firer's log** (the note by his box at the junction) says where the caps are
      (his box, spares in the foreman's office) and where the fuse wire is (the Black Pool
      island's toolbox, the survey man in the grotto, the chapel vestry, whose key the foreman
      has). Until it's read, the wire and caps jobs and markers point at the junction. The
      office side line ("boarded up: the chapel key, and spare caps") also waits for it.
    - **The lift room notice** (pinned by its door in the shaft yard) says a spare ladder
      section is inside and where the spare keys are (the yard toolbox, the grotto's sample
      crate, the chapel collection box). Until it's read, the Ladder line only says there's a
      notice on the lift room.
    - Debug: `night cavein` (as if someone just reached it), `night known [caveIn|shotlog|liftKeys]`.
      `night stage <Stage>` sets everything a party would know by then.
- **Night 3:** the Choir's captives (`Night3/Captives`): up to three iron cages in the basement
  (placed where the floor is clear, 14+ studs apart). Wrenching one open is loud (radius 60);
  the hooded captive hands over a battery or coins and wanders outside the cage.
  - **The Choir's offerings** (`Night3/Caches`, built after Hazards and before Objectives.init):
    what they took off the visitors, laid out on a spread robe with candle stubs: a rucksack (E
    "Read": whose it was), a folded jacket, a camera, boots.
    - Five heaps: the wayside shrine, the bell stones, the crossroads and the village (fitted
      with `Hides.tryFit`, clear of the paths, the hides and the blackthorn), and one in the
      sanctum beside the idol.
    - Each round (Night.reset, after Objectives.reset) a box of `Config.AmmoBox` rounds
      (`Game.Gun.ammoBox`, E "Take") lies at 2–3 of them, picked at random. They're gone when
      the round ends. `Gun.scatter` still deals its share into the containers (Loot).
    - Debug: `night rounds` (where they are), `night rounds deal` (deal again).
  - **What the HUD knows** (`Night3/Objectives` `known`, cleared every round): the objective and
    clue lines only say what someone could know. That's the opening (the boat at the dock, the
    temple barred from inside, the sealed stair), what someone has come near (the seal, the
    reliquary cage, the main doors, the boat, MARROW's tomb gate, the dock locker), what's been
    read (a page by the robes at the doors says where the hammer went and who has the vestry
    key; the notice on the dock says where the plug went), and key tags. Locked doors describe
    what you see ("Locked. Cut over the gate: MARROW, KEEPER OF THE LIGHT.").
- **Night 4:** Route 9's locals (`Night4/Locals`): Earl (gas station), Dot (diner), Wade and
  Lorna (RV park), and the CITs Becca and Todd at the camp flagpole. Bonk a CIT three times and
  they shout for the counselor, the teacher (noise radius 140 at the flagpole).
  - **Where the must-finds are** (`Night4/Objectives` CUTTER_SPOTS, KEY_SPOTS, FUSE_SPOTS):
    each is dealt only into a named place's obvious containers.
    - The bolt cutters: the gas station's toolbox or storeroom shelf, the motel's front desk, or
      the RV park's host booth or trailer cabinets.
    - Each key (office, cabinet, boathouse): one of two places, named once someone tries what it
      opens ("Locked. It needs the office key: try the lodge or the mess hall."). That's also
      when the goal names them.
    - Fuses: the tool places (garage, the workshop under the lodge, barn, mess kitchen), plus
      the medicine cabinet's spare. The fuse line lists the places still not turned out.
    - Walking into one of those places while it's still wanted, you think where in there it would be
      (once each, each of you).
  - **Kickable clutter** (Map/Props LOOSE): folding camp chairs by the lodge hearth, the
    Vespers Point fire ring and the RV park, and waste baskets in the canteen, office, mess
    hall, kitchen, counselors' cabins and infirmary.

## Enemies per night (bat-killable; the teacher is still the only monster)

Every enemy spawns once per round (`Minions.spawnOnce`), and its body stays where it fell.
Each night's debug hook has `night enemy "<Kind> [n]"` (spawns n about 12 studs in front of
you) and a listing command.

What each kind can have on it when you kill it (Minions' `drops`: chance, then a count):

| Kind (night) | Rounds | Coins |
|---|---|---|
| HallCreep (1) | 70%, 3–5 | 60%, 3–6 |
| ForestCreep (1) | 55%, 2–4 | 60%, 2–5 |
| Classmate (1) | 8%, 2 | 35%, 1–3 |
| LostMiner, WanderingMiner (2) | 45%, 2–4 | 65%, 2–5 |
| Blindling (2) | 6%, 2 | 30%, 1–2 |
| Cultist, ChoirSeeker (3) | 50%, 2–4 | 70%, 2–5 |
| Husk (3) | 6%, 2 | 30%, 1–3 |
| Bigfoot (1, once a grinner's down) | always, 4–5 | always, 6–10 |
| Gnome (4) | 8%, 2 | 35%, 1–3 |
| SchoolRat, CaveBat, TempleRat, CampDog, WoodsDog, Rat | nothing | nothing |

- **Night 1** (`Night1/Classmates`, `Night1/Enemies`):
  - **Class 2B** (`Classmate`, GhostKid body; the primitive kid is the fallback) freeze while
    a flashlight is on them. A frozen kid's head turns to follow you.
  - **Class 2B** take 3 hits, bite for 12 and knock you down now and then.
  - **A kid's shriek** (radius 70, each time one spots someone new) reaches the teacher. Out in
    the woods it also brings the two nearest grinners within 170 studs (not into the yard or
    the school). In the school it brings a hall creep within 110. They walk over to look, and
    whoever is still fighting the kid there is what they find.
  - **SchoolRat** packs (1 hit, quiet squeal; a beam scatters them) come out once each:
    - from the yard's maintenance shed when its padlock comes off
    - from the kitchen cupboards when they're searched
    - from the restroom stalls when someone walks in
    - from behind the boiler at the first generator pull
  - **HallCreep** (9 hits, 34 a strike, often knocks you flat; poise) comes out in the main hall when the power returns, plus a
    second at the phone call with 3 or more players.
    - A beam pins it. Once it's out of the beam it is briefly stunned, then slinks off into the
      dark and circles back.
    - It hunts by sight and is patient: it stares first, and ignores crouched players with
      their light off far down the hall. It never leaves the school.
    - A kid shrieking inside the school brings it to look (within 110 studs).
  - **ForestCreep** (the grinner; 9 / 12 / 14 hits on Easy / Medium / Hard, bites for 28, knocks
    you flat a quarter of the time, poise 1.6):
    - **Dens:** 2 / 3 / 4 by mode (+1 with 3 players, +2 with 4; at most 6) are out from the
      start. Each is 28–48 studs off a trail in the trees, 150+ apart, and away from the crash,
      the schoolyard and the landmarks' clearings (`Enemies.dens`, event `Dens`).
    - One waits across the creek at the footbridge. Once the school is open, another waits in the
      clearing of the first landmark someone revisits.
    - **The counting:** a child's voice counts to twenty out in the woods (event `Counting`). It
      comes at the graveyard, or 25–45 s after the gate notice is read (from ~48 studs off,
      deeper into the woods than whoever's out there), or once the school's open. About 6 s
      later every grinner starts **stalking** (`Enemies.setStalking`): each trails one of you,
      tree to tree. During the Woods stage the attention director (below, "Night 1's woods
      attention") decides who gets trailed instead, and the counting wakes the woods: everyone's
      meter jumps and a pass comes soon.
    - You hear it first (`warn` cues). It comes when you walk within ~26 studs of it in view,
      stand still in the open for 5 s (3 s with your light on: searching counts), or stay at
      its closest for 3 s.
    - Holding your beam on it past ~26 studs drives it back into the trees (a one-time hint
      says so). It's driven off three times; the fourth, it charges.
    - It gives up on you for 35 s if you hide, crouch into cover, sit in the car or reach a refuge
      (`Enemies.refuge`). The refuges are the schoolyard, the school, and the pools of the
      landmark lanterns, the campsite embers and the road's sodium lamp.
    - **When it spots you, you never know what it'll do** (`grinSpot`, Minions' `onSpot`). Each
      encounter it rolls, by how far off you are. The one it picked last time counts half, so it's
      never the same thing over and over:

      | You're | Charge | Flank | Flee |
      |---|---|---|---|
      | under 10 studs off | 70% | 15% | 15% |
      | under 22 | 55% | 25% | 20% |
      | farther | 15% | 60% | 25% |

      - **Charge:** it rears up and screams for 1.4 s, then comes in bursts.
      - **Flank:** it breaks off as if it's leaving (14 studs/s, 46 studs off) until it's out of
        your sight. Then it circles wide round you (34 studs out, at 16, out of sight where it can
        be) to your back, and creeps in from behind, quiet (10; 13.5 if you're walking off), with
        a soft step now and then if you're listening. From 9 studs behind you it strikes,
        screaming, with no rear-up. Turn and look right at it while it sneaks (in the middle of
        your view, within 80, nothing in between, for 0.2 s) and it either comes for you then
        and there (55%, a short 0.5 s rear-up) or melts back into the trees (it bolts). Anyone
        walking right into it (8 studs) while it's sneaking round, it strikes. Never round you in
        20 s (you kept turning) or not in close in 14: near enough (22), it comes; else it's gone.
        A hit ends the flank (it's on you), and so does Attention calling it off. Hiding, a seat or
        a refuge do too (Minions then gives up on you as ever).
      - **Flee:** it crashes off out of everyone's sight (18 studs/s, ~60 studs off, at most 8 s)
        and lets you be for 25 s (`Minions.forget`; unless you walk right up to it). Then it
        drifts back about its den, and it can come another time.
      - One beam too many ("bold": the fourth) is always a charge.
    - **A bullet can scare it off** (`grinHurt`, Minions' `onHurt`): every pistol or rifle round
      that hits it has a 20% chance to send it bolting away from whoever fired. It lets them and
      whoever it was going for be. It still takes the round. A bat never does, and a bat on a
      bolting one turns it round on you; more bullets on a bolting one only keep it going.
    - **Seized, you can fight free.** Its killing bite seizes you for 1.8 s (`finisher`). Swing
      or shoot and the first hit breaks it off (Minions' Fighting free).
    - **Up out of its reach** (the bus roof, a ledge): it paces about below, then goes home, or
      walks off and is gone if home's right there (Minions' Out of reach, `leave = true`).
    - **Its pace:** at most 18 studs/s in its bursts, a little under your sprint (20; a walk is
      12), with stops between bursts until it's within 7 studs of you. Keep running (stamina; a
      candy bar refills it) and you get away; walk and it has you. It trails you at 13 (18.2
      catching up). Bolting from a beam it goes 20.8, and the flank's speeds are above. Attention
      walks a sent one in at 15, 20 from over 150 off, and 18 on a full meter. Its shriek draws
      the teacher, but never the other grinners.
    - A kid's shriek out in the woods brings the two nearest (within 170 studs) to look.
    - **You can outrun it.** Get 40+ studs off and out of its sight for 1.5 s (2.6 s with your
      light on), and it loses you (`forestHold`'s shake-off). For half a second you count as in a
      refuge, so Minions has every grinner on you give up and head home.
  - Debug: `night enemies` lists the live ones (with each stalker's progress / exposure / bold,
    a grinner's move (`/ flank:circle`, `/ flee`) and what it did last time it spotted someone);
    `night stalk on|off` starts or stops stalking; `night stalker n` puts n grinners ~80 studs
    behind you, stalking; `night tactic charge|flank|flee|auto` forces what every grinner does on
    spotting someone (auto: the roll); `night grab` has the nearest grinner (or one spawned in
    front of you) seize you, to try fighting free; `night shoot n` puts up to n pistol rounds
    from you into the nearest grinner within 80, stopping once it bolts or dies;
    `night event <RatsShed|RatsKitchen|RatsRestroom|RatsBoiler|HallCreep|HallCreep2|ForestCreek|ForestReturn|Counting|Dens>`
    re-fires a spawn event.
  - **Bigfoot** (`Night1/Bigfoot`, the cut camp night's body and charge; 12 / 14 / 16 hits by
    mode, bites for 18 / 24 / 28 and knocks you flat 60% of the time, charge 22 / 30 / 34):
    - **When:** 20–60 s after the first grinner goes down (`Enemies.onGrinnerDeath`) it turns up
      ~80 studs from whoever's out in the woods (the killer first), out of sight where it can be
      and 140+ from the schoolyard. A far roar and a tree cracking. Once a round.
    - **It comes looking** for 45 s (`Minions.investigate` every 4 s, at a walk) until it sees
      you. Hiding, the car, a refuge or getting past its 110-stud leash stops it.
    - **It calls the cave creeps:** with one of you within 150, every 25–40 s (15–22 while it's
      after someone; the first 9–15 s after it turns up) it plants and roars for 1.8 s (heard
      ~320 studs off), and 2–3 creeps (+1 with three or more of you; `Creeps.call`) come out of
      the trees ~24 studs behind it, out of your sight, and go to look for the nearest of you.
      At most 4 / 6 / 8 of its creeps up at once (+2 per extra player, max 12). It stops only
      when it dies.
    - Fighting it: as on the camp night. Slow to turn; it plants, huffs and charges straight
      (side-step; into a tree stuns it). A beam in its eyes makes it rear up. A bullet may drive
      it back (20%). It sees a lit torch from 46, a dark shape from 26. Its spotting roar is 100
      (short of the yard) and brings no grinners. It turns back 25 studs from the yard, gives up
      on anyone in a refuge and never goes for anyone in a car. Drops: always 4–5 rounds, 6–10
      coins.
    - **Second wind** (Minions' `secondWind`): the first time it's killed it only plays dead.
      Same fall, Die sound, limp body and "It's down" thought, MinionState `Dead`, calls stop,
      no drops or reward, and a bat knocks the body about as any. 5 s later it heaves itself up
      (1.1 s) with a roar ("It's getting up. It's getting UP." for whoever's within 130) at half
      its health, and goes for the nearest of you, calling again 5–9 s later. The next death is
      for good. A troll used while it's down queues onto it (no second one).
    - **Its kill** (`finisher.sequence`, Minions' Finisher sequences; 5.4 s, always): it grabs
      you, lifts you overhead, slams you down three times (thuds, the kill cam jolting, a red
      flash each), holds you to its face and roars, then hurls you into the trees (120 studs/s).
      The kill cam is from your own eyes (`cam = "eyes"`). A hit on it still breaks it off.
    - **The BIGFOOT troll** (Config.Shop `Bigfoot`, 💰60, 1 charge max, 60 s cooldown; its square
      only shows in a Night 1 round with 2+ alive): sends it after the friend nearest your
      crosshair (35° cone, else the nearest). They must be out in the woods (not hidden, in the
      car, in or within 40 of the yard, or in the school), or no charge is spent and you get a
      quiet line. One already out turns and follows them for 75 s as far as it takes (its home
      moves with it), letting everyone else be for 30 s. Else a fresh one comes out of the trees
      50–70 studs from them. The target only hears the far roar and a tree crack. It doesn't use
      up the night's own arrival, which still comes but never while one is out.
    - Debug: `night bigfoot` (status), `night bigfoot spawn` (~45 studs from you, coming for you),
      `night bigfoot call` (call creeps now), `night bigfoot arm` (as if a grinner just died),
      `night bigfoot troll [n]` (the troll after player n, default 1; no two-player rule),
      `night bigfoot grab` (its kill on you), `night bigfoot hurt <n>` (n hits into the nearest
      one on its feet), `night bigfoot kill` (all its health: the first time, its second wind),
      `night enemy bigfoot`.
- **Night 2** (`Night2/Miners`, `Night2/Bats`, shared beam helpers in `Night2/Beam`;
  `client/Nights/Night2/Roosts` plays the roost chitter):
  - **Lost miners** (`LostMiner`, CaveCreep and CaveCreepPale bodies alternating, 7 hits, 24 a bite, poise) are
    the No. 9 men, feral and half blind.
    - In the dark they only see you close up (10 studs). A lit candle or flashlight within 36
      studs draws them.
    - They stand still and listen, rush toward noises (none farther than 70 studs), and lunge
      when close.
    - A beam in the face makes one flinch away, until the glare gets too much (4.5 s) and it
      pushes through.
    - **Spotting you, it doesn't always come straight in** (`Night2/Tactics`, Minions' `onSpot`
      / `onHurt`, walked by Miners' `hold`). By distance (close: mostly a charge; a light seen
      from down the drift: as likely to stalk) it charges, falls back into the dark, waits and
      creeps up behind you (`back`: hold it in your sight or your beam and it charges or bolts),
      or bolts. A gunshot it lives through sends it bolting one time in five. Its bite floors
      you 20 % of the time. Not one Attention is leasing. Blindlings roll too (mostly straight
      in, now and then off down the drift, silent). `night tactic charge|back|flee|auto`.
    - One player blinds a miner while the others club it. Solo: flash and hit in turns, or go
      dark and crouch past.
    - **Where:** in the Black Pool, digging at this round's cave-in, in front of the chapel
      altar (2–4, when the door is unlocked) and in the lift room (when it's unlocked).
    - **You hear them** (`warn` cues, pitch 0.82, heard within 90 studs): a lamp knocking
      (N2Clank), a boot on the rock (MonsterStep), a pick dragged (N2Scrape), stones going when
      it runs (N2Rocks). One standing still shifts every 7–14 s while someone is 18–55 studs off.
      These stay clear of the teacher's own sounds (N2Click, N2Breath).
    - **A shriek brings them** (`answersShriek`): a blindling finding someone, or a roost
      bursting, wakes the two nearest miners standing listening within `answerRange` (90,
      inside their leash; a wandering miner 140). Never one Attention is walking somewhere,
      and a miner's own howl brings no other miner.
    - **You can get away.** Once it loses you, it stands listening for 3 s. For 8 s after
      that (`Miners.fleeing`: also while anything chases you, or the teacher is after you),
      your running feet wake no other miner and no roost.
    - **Kills in the water:** nothing's laid on the floor (the killer takes it at once), so a
      kill in the Black Pool is as good as any other.
  - **Wandering miners** (`WanderingMiner`, `Miners.ROAMER`): the same men, with a 600-stud
    leash and no idle wander (they've no post to go back to). Only the mine's attention director
    sends them. `night enemy "Wanderer 1"` spawns one, unleased.
  - **The mine's attention** (`Night2/Attention`; Night 1's woods attention is the model, but
    down here it's about **sound**): it runs in the WayOut, Supplies, Store, Charges and Ladder
    stages, never during the blast or the escape.
    - **The meter** (0..1 per survivor) is how much the mine has heard of you. Running is the
      main thing (+0.017/s, never while something's after you or ~8 s after). Walking upright
      adds +0.0015/s. A torch adds +0.0045/s (×0.75 crouched); a candle adds nothing. Noises
      add radius × 0.0016 each (at most 0.2, and 0.3 a burst, leaking 0.05/s). Wading counts
      ×0.12 per splash and creaking boards ×0.5. Footsteps, shrieks, hiding and the phone
      don't count.
    - **What drains it:** with the torch off −0.003/s; with no candle either −0.002 more;
      crouched −0.008 more; still −0.003 more. Hidden −0.04/s; a cutscene or a seat −0.05/s.
      After the blast, gains count ×1.2.
    - **Rising** (0.30): a lamp knocking or a boot on rock, 70–105 studs off, from a drift you
      can't see toward where one would come. The first time, one quiet line ("Every sound
      carries down here." / "Your torch carries a long way down here.").
    - **Building** (0.55): a wandering miner is sent. It's one already about (within 260 studs),
      else one comes out of a patrol point 85–140 studs off, out of everyone's sight, 65+ studs
      from everyone and 40 from the teacher, never in the water.
      - It shuffles toward you (walks 4–7 s, stops dead and listens 1.2–2.6 s), then stands
        about 26 studs off listening, its lamp knocking every 4–8 s.
      - It makes you out from how conspicuous you are within 40 studs. A torch in its view
        counts 1 (round a corner, 0.2), a candle in its view 0.6, running 1, wading 0.8
        (crouched 0.3), walking upright 0.5, standing upright 0.08, creeping 0.04. Sounds
        count ×0.75 when it can't see you, and full strength within 14 studs. It takes 2 s at
        1.0; the count fades while you're doing nothing.
      - When it has you, it stops dead (a lamp knock) and comes at 14 until you're in its sight
        (9 studs in the dark, or a light it can see within 33). From there Minions has it.
    - **Full** (0.98): it comes for you.
    - **It gives up** when your meter drops under 0.32, you stay low (crouched with no light, or
      hidden) for 6 s, you hide, or after 150 s. It shuffles off to a drift 110+ studs from
      everyone. A spawned one that nobody can see 130+ studs off is gone, and the same one comes
      back next time. You get 2–4 minutes before another is sent (a full meter cuts that short
      after 60 s).
    - **Passes:** every 200–380 s in the mine (×1.25 per extra player, ×0.85 after the blast),
      one comes to listen. It stops about 24 studs off for 5–8 s, then shuffles on.
    - **Caps:** nothing in the first 120 s of the round (the opening's in there) or for 75 s
      after the blast. At most one on anyone and two across the party (anything chasing anyone
      counts). Nothing on anyone hidden, seated, in a cutscene, chased or just escaped, or with
      the teacher within 70 studs or after them. A bite backs it off for 75 s, a death for
      150–240 s. At most 2 spawned a round (+1 with three or more), and the dead stay dead.
      The miners at their posts are never sent.
    - Debug: `night attention` (report) and
      `night attention pass|send|set <0..1>|calm|recall|on|off|auto|log|cover`.
  - **No territory for the teacher** (`Lurker.profile` has no `territory`), and that's on
    purpose:
    - The whole mine is his: his patrol covers every open drift, and the night's lore is that
      he was down here the whole time.
    - A box edge would cut across tunnels with no edge you could see, so a chase that stopped
      mid-drift would read as a bug. The shared AI clamps goals into the box in x/z, which in a
      tunnel maze can land a goal inside rock.
    - The breathers come from the night's own rules instead: a beam freezes him and sends him
      off, the hides, the no-sends-near-him rule above, and the pacing options being added to
      Monster.
  - **Bat colonies** (`CaveBat`, Bat body, 1 hit) roost in the Teeth vault and the camp roof.
    - Noise underneath (radius × 0.38) or a beam shone up at them for half a second wakes them
      into a fast, erratic swarm. The wake is a "Shriek" the teacher hears.
    - The swarm stays near the roost and goes back up after 15–21 s.
    - Crouching with the light off gets you past.
  - The surprise blindlings in containers drop by one to make room. Blindlings stay at 2 hits
    (Night2/Objectives' hint says so) but bite for 11.
  - Debug: `night miners` (both kinds; wandering ones are marked), `night roost`
    (`roost Teeth`/`Camp` teleports, `roost wake`), `night enemy "Wanderer n"`.
    `night door Chapel` skips onUnlock, so no miners spawn with it: use the key instead.
- **Night 3** (`Night3/Cultists`, `Night3/Rats`; the Husks stay at 2 hits, which
  Night3/Objectives' hint quotes, but bite for 15 and keep coming through the bat):
  - **The living Choir** (`Cultist`, 7 hits, 22 a blow, poise) are the masked survivors the teacher passed over.
    The candle circles and the salt don't stop them.
    - **Vigil:** most kneel, murmuring the hymn, and see nothing. Any of these makes one rise:
      - a nearby noise (radius × 0.5, at most 40 studs)
      - a light held on the gold mask from in front for about a second
      - bumping into one
      - a blow
    - Crouch with your light off and you can pass them.
    - **Patrollers** walk the robing room and the temple's west aisle.
    - **The call:** when one sees you it calls out. The teacher hears the shriek, and every
      cultist within 55 studs comes (a `"Choir"` noise, which `Demon.onHear` ignores).
    - **A husk's shriek** brings the Choir (`answersShriek`): the two nearest awake ones (never
      one at prayer) within 110 studs (seekers: 130) go to look. A rat's squeal brings nobody,
      and nobody answers a shriek inside the temple.
  - **Meeting one** (`Night3/Tactics`, the def's `onSpot` / `onHurt` / `hold`, after the grinner):
    a cultist, seeker or husk that spots you rolls charge, flank or flee by distance (under 10:
    70/15/15, to 22: 55/25/20, farther: 15/60/25; never the same twice running if it can help
    it). A flank turns away, gets out of your sight, goes round to your back (13 studs round you
    indoors, 28 on the island) and creeps in, quiet (`Sneaking`: no hymn), striking from 6 (8)
    studs; catch it at it and it comes (55%) or backs off. A flee backs out of everyone's sight
    and lets you be ~22 s. Every gun hit it lives through: 20% it backs off. Debug: `night tactic
    charge|flank|flee|auto`, `night shoot n` (the nearest within 80).
  - **The vestry key:** on half the rounds, the sexton praying before the idol wears it on his
    belt. Lift it while he prays (crouched, hold E), or kill him: his killer has it at once.
  - **The keys' places** (`Loot.keyPlace`): each key goes into something at one named place of
    its area, and the side line (and a thought, for the cage key) names it with one other
    ("Cage key: the robing room or the cistern").
  - **When the cultists appear** (each once):
    - two or three in the basement at round start, one of them in whichever catacomb passage
      is open
    - two in the temple when the Temple stage begins
    - one when the first cage is wrenched open
    - one to three on the path to the dock when the motor starts
  - **TempleRat** (Rat body, 1 hit): a few sit at the refectory's unfinished supper.
  - **The Choir's search** (`Night3/Attention`, the island's attention director; Night 1's
    woods attention is the model): it runs only in the Island stage (doors open → the cord's
    first pull) and only for survivors out on the island (not the temple or its forecourt).
    - **The meter** (0..1 per survivor): a torch is the main thing (+0.008/s), then running
      (+0.015/s, never while something's after you or ~8 s after), walking upright (+0.0018/s),
      and noises (radius × 0.0012, at most 0.2 each and 0.3 a burst: bailing counts ×0.8).
      Torch off it drains (−0.006/s; crouched −0.010 more, still −0.004 more), cover −0.04/s,
      back in the temple −0.05/s.
    - **Rising** (0.30): a verse of the hymn far off on the wind (N3CultHymn pitched down,
      4.5–6 s) or something moving in the trees, from where one would come. The first time,
      one quiet line ("Your light carries a long way out here." / "Sound carries out here,
      even through the rain.").
    - **Building** (0.55): a **seeker** is sent (`ChoirSeeker`: a Cultist with leash 420 and its
      own jungle foley, spawned at an island patrol node ~110 studs off and out of everyone's
      sight, or one already out there). It walks to where you **last gave yourself away** (your
      torch, your running, a noise: not where you are now). Rats scatter between it and you.
      There it searches in circles, 30 studs wide closing to 11 over ~70 s (faster with your
      torch on, slower while you're low), stopping to listen. Within ~44 studs of the spot it
      stops singing (attribute `Hush`): the silence is the tell.
    - **It has you** if you're in plain view within 12 studs (not crouched dark), move about
      upright near it (40 studs; 64 with a torch; half as much if it can only hear you), or
      hold a torch on its gold mask (46 studs, 0.4 s). Then it stops dead, then walks straight
      at you until it can see you, then it's a plain Minions chase: break its sight and it
      loses you (Cultist sight 26).
    - **Full** (0.98): it comes straight for you.
    - **It gives up** when your meter drops under 0.32, you've stayed low (crouched dark,
      undergrowth, a hide) for 12 s, you get back into the temple or the boat, or it has
      searched 95 s. It walks off out of earshot (a spawned one nobody can see is gone, and
      comes back next time), and you get 2–4 minutes before it sends another.
    - **Passes** (the procession): every 3–6 minutes of island time (longer with more of you),
      one comes by singing about 30 studs to one side and walks on. Keep still in the dark or
      in cover and it passes.
    - **A husk's shriek** within 130 studs of a seeker on its way or searching sends it there.
    - **Caps:** nothing in the first 75 s of the stage. At most one on anyone, and two across
      the party (any of the Choir chasing someone counts). Nothing on anyone hidden, in a
      cutscene, or already chased. A bite backs it off for 75 s, a death for 150–240 s. At most
      2 new seekers a round (+1 with three or more of you). When the stage ends, every seeker
      nobody can see goes.
  - **The teacher's ground** (`Demon.setGround`, `Demon.GROUND`; the shared AI's
    `profile.territory`): from the doors opening to the first pull of the boat's cord, he keeps
    to the temple and its forecourt (world X O.X ± 66, Z O.Z + 10 to + 196, margin 10,
    hearOutside 40). The island is the Choir's search and the husks' then, so threats don't
    stack. He doesn't step through the dark, come to a hide or answer `Demon.drawTo` beyond it.
    The cord's first pull lets him out, with a far growl from the temple ("Up at the temple,
    something answers the motor."). The Escape stage always lifts it too.
  - Debug: `night cultists`, `night wake`, `night sexton`, and `night enemy "Cultist 1 vigil"`
    to spawn one kneeling (`night enemy "Seeker 1"`: an unleased seeker).
    - `night attention` (report) and `night attention pass|send|set <0..1>|calm|recall|on|off|auto|log`.
    - `night ground` (status), `night ground on|off`.
    - `night know` lists what the HUD thinks the party has found out; `night know all|none`.
- **Night 4** (`Night4/Bigfoot`, `Night4/Gnomes`; the camp dogs take 4 hits and bite for 16, and the boathouse
  rats use the Rat body once it's imported). LakeCreep was left out on purpose: no grabbers
  in the water routes.
  - **Bigfoot** (one per round, 14 hits, poise) lives past a Forest Service car that went into the
    trees about 220 studs before the staff gate. One of its headlights still burns.
    - The first car up the road sees it standing in the beam, watching. It never touches
      anyone in a car.
    - On foot it roars (the teacher hears) and is slow to turn. It plants and charges in a
      straight line: side-step it, or bait it into a tree to stun it.
    - A torch in its eyes makes it rear up and stop, but then it ignores the light for a few
      seconds and charges whoever held it.
    - Its den holds the ranger's tool bag with a second pair of bolt cutters: the risky
      shortcut past the chained gate.
  - **Lawn gnomes** (4 hits) stand on the director's lawn and between the cabins as
    ornaments.
    - They wake when the director's safe or PA is disturbed, or when someone reads a cabin
      banner.
    - After that they move only while nobody is looking at them (view cone, not the light),
      and bite ankles.
  - **The camp dogs** (`CampDog`, `Night4/Dogs`) are guards in pairs: at the burnt gas station
    and the maintenance yard, and two in the kennel run behind the director's house. They have
    a stalk that never trails (`when` is always false):
    - They go for anyone in plain view within 40 studs, and stare at anyone standing about in
      their sight for 4 s before they come. A torch doesn't drive them off (`light = 0`).
    - Get 30 studs ahead and out of sight for 1.5 s and the dog gives up on you (`shake`,
      `giveUp` 25 s). Your running doesn't call it back while you get away.
    - Their bark (shriek 220) draws the teacher on his ground. Out at the gas station it adds
      to the meter of anyone nearby instead.
  - **Woods dogs** (`WoodsDog`, `Night4/Pack`) are the camp dogs' body, a shade darker: the
    ones that ran off into the forest. None wait anywhere. Each one is sent by the attention
    director below, or spawned with `Debug:`.
    - 4 hits, a 14 bite, sight 44, a low voice (0.82). They drop nothing.
    - It runs in bursts: 2–3 s at 21 studs/s, then it stops for 0.8–1.1 s, often with a
      snarl. Inside 8 studs it doesn't stop. On open ground a sprint gains on it.
    - Its stalk is gated by its lease (`Pack.setTrail`): range 130, it keeps 50 closing to 18
      studs off over 55 s, spot 24, exposed 5 s.
    - A torch on it within 42 studs drives it back into the trees, twice, then it charges.
      The first time, the one holding the torch sees one quiet line.
    - Get 34 studs ahead with trees between you for 1.5 s and it loses you (`shake`), then
      leaves you be for 35 s (`giveUp`). The car, a hide, a building, the camp and the water
      are refuges (`Pack.refuge`, which is `Attention.refuge`).
    - Cues: Stalk foley plus a growl in the brush and twigs. Far tells are a bark (pitch
      0.78–0.86), a howl and a growl (`Pack.call`).
  - **Meeting a dog** (`Night4/Tactics`, the grinner's moves: the def's `onSpot` / `onHurt`,
    stepped from its `hold`): a woods dog or camp dog that spots you rolls charge, flank (off as
    if it's going, round to your back, in quiet) or flee, by distance. Woods dogs: under 10
    studs 70/15/15, under 22 55/25/20, farther 15/60/25. Camp dogs (guards) mostly come:
    80/5/15, 60/20/20, 35/35/30. Every gun hit it lives through: 20% it bolts. Woods dogs that
    can't reach you (a car roof, a dock post) pace and leave (`unreachable = { leave = true }`);
    camp dogs go home. Debug: `night tactic charge|flank|flee|auto`.
  - **Bigfoot, hit or floored:** a gun hit has a 20% chance to send it back to its bed for
    up to 7 s, letting the shooter and its target be for 18 s. Anyone it knocks flat gets
    0.9 s on their feet before it comes again (it stands over them, huffing).
  - **Shrieks:** nothing answers a shriek on Night 4 (no `answersShriek`), so threats don't
    stack. In the camp the teacher hears the barking (`Sunny.drawTo`, on his ground only). On
    the roads a minion's shriek within 75 studs adds 0.12 to the meter of anyone out on foot.
    Bigfoot's roar brings nobody.
  - **The pack's attention** (`Night4/Attention`, Night 1's director on the lake roads):
    - **When it runs:** in Drive, Detour, BackRoad, Gate and CampRoad, everywhere. In Camp it
      runs only for anyone who leaves the camp's ground. It doesn't run in Tree or Escape.
      Nothing is sent in the first 120 s.
    - **On foot** the meter moves at Night 1's rates (see the table there). Refuges count as
      safe (−0.05 / s): the camp's ground (`Sunny.owns`), a building, the island or the water.
    - **In a seat** the headlights add 0.0013 / s and a running engine adds 0.0009 / s, up to
      0.32 (Rising, no further: about 2.5 min of a lit drive). Parked dark, it drains at
      0.02 / s. Nothing is ever sent at anyone in a seat. A horn or a crash (an `Engine` noise
      of radius 140 or more) counts as a noise.
    - **Noises** are `Noise.emit` with you as the source: radius × 0.0012, up to 0.2 each and
      0.3 in a burst (it drains at 0.06 / s). These don't count: Walk, Sprint, Shriek, Phone,
      Rule.
    - **Rising** (0.30; it drops back under 0.24): every 18–32 s, a rustle or a twig 85–100
      studs off, toward where one would come from. Sometimes (30%) it's a bark 150–190 off, and
      once per Rising a howl 200–240 off. The first time, one quiet line shows: "Your light
      carries out here." (or "The engine carries out here." / "Sound carries out here.").
    - **Building** (0.55; it drops back under 0.45): a dog is **sent**. That's an idle woods dog
      within 300 studs, or one spawned 115 behind you out of everyone's sight. It walks up at
      15 (20 from over 150 off). From 75 studs Minions' stalk has it. If it loses the trail it
      walks in closer (55 studs, at most twice).
    - **Full** (0.98): it comes in at 18 until it sees you within 22 studs, then it's a
      Minions chase.
    - **It loses interest** when your meter drops under 0.32, you stay low (crouched dark, or in
      cover) for 6 s, you hide or get into a seat or a refuge, or it has trailed you 180 s.
      Then it walks off 130 studs, or home. A spawned one nobody can see 150 studs away is
      gone (it comes back as the same one next time), and you get 2–4 minutes of breather.
    - **Passes:** every 4–7 minutes of time out on foot (longer with more of you), one walks by
      about 30 studs to one side. You hear it come. Hidden, or still in the dark, and it walks
      on. A torch, running, or walking upright near it, and it finds you: it stops, growls,
      and comes.
    - **Other things' ground:** nothing is sent, passed or hinted within 110 studs of the gas
      station's guard dogs while they live, or within 230 of Bigfoot's den while it lives.
    - **Caps:** at most one woods dog on anyone and two across the party. Nothing goes at
      anyone in a cutscene, in a seat, in a refuge, or already stalked or chased by anything (a
      camp dog, Bigfoot, the teacher). A bite backs it off for 75 s, a death for 150–240 s. At most
      3 are spawned a round (+1 with three or more of you). Running from something doesn't count,
      during the chase or for 8 s after you lose it.
  - **Rounds lying out** (`Night4/Caches`, `Gun.ammoBox`): each round, `Config.CampRounds` (2–3)
    boxes of `Config.AmmoBox` rounds, at least one on the roads and one in the camp.
    - On the roads: the RV campground's picnic table, the hunter's blind floor, the fire
      tower's map table, or the dropped tools on the ranger's trail into Bigfoot's woods (the
      risky one).
    - In the camp: the archery bench, the garage workbench, the director's desk.
    - They sit in the `RoundsLyingOut` folder and are gone at the next deal. Studio prints
      "[Night4] rounds lying out: N (...)".
  - Debug: `night wreck` (on foot by the den, so Bigfoot comes), `night bigfoot`,
    `night gnomes`, `night enemy "Gnome 2 dormant"`.
    - `night enemy "WoodsDog 2"` (`wolf` and `pack` work too): `Debug:` spawns trail whoever's
      near. `night pack` lists every woods dog, its state, target and lease.
    - `night attention` (a report: each survivor's meter, level, where they are, and the
      leases) and `night attention pass|send|set <0..1>|calm|recall|on|off|auto|log`.
    - `night rounds` (where the boxes are and which are taken), `night rounds deal`.

## The lobby

- **Corner text (`client/UI/Lobby`):** quiet grey lines, top left: what to do next, then the
  controls (with "Hold Alt  free look": `client/FreeLook`, keep going one way while you look or
  aim another), last "K  brightness" (with the level once it's turned up: `client/Brightness`).
- **Seats:** `Map/Props` puts invisible `SitSpot` Seats (E: Sit, never by bumping; Space stands)
  on the detailed log bench across the fire (lying along the ring) and the three camp chairs.
  Sitting turns your view to face the fire (client/Avatar).
- **Notice board:** one missing poster per `Config.Nights` entry (Read prompt for the story);
  a smiling face shows on the posters of nights you've beaten (`NightsBeaten`, client
  `LobbyOmens.refreshPosters`).
- **Omens (`client/LobbyOmens`):** every couple of minutes at the campfire, for each player
  separately: something circling, or a gust that gutters the fire (`Atmosphere.gutter`). The
  watcher in the treeline (the teacher standing there) is out of the rotation, like Night 1's
  woods glimpses (`GLIMPSES = false`): no teacher hallucinations. In Studio, set the
  LocalPlayer attribute `DebugOmen` to watcher/circling/gust to trigger one.

## Night 4 notes (Camp Sundown)

- **Two parts:** Part 1 is free-roam driving (Dad's wagon, a `Server.Vehicles.FreeCar`) around
  the lake country, ending at the cut-off by the camp's staff gate. Part 2 is the camp on
  foot. The finale drives the camp truck out of the county gate, or legs it. The other way
  out is the boathouse launch across the lake: it needs gas, three pulls and the bay door up,
  and once someone boards there's a 20 s countdown. Stages:
  Drive → Detour → BackRoad → Gate → CampRoad → (cut-off) → Camp → Tree → Escape.
- **Cars:** `Server.Vehicles.FreeCar` (`spawn(template, cf, opts)`; `velocity()` / `speed()`
  come from its sim: the body rides rigid aligns, so `AssemblyLinearVelocity` reads zero, and
  the client measures speed from position for the speedo, the engine pitch and the wheels).
  FreeCar is required in a pcall. Without it the cars are props, and a "Drive on"
  prompt moves the party stop to stop. `Night.onRequest` gets every "Drive" request:
  `"N4Radio"` (a string value) changes the radio station, and anything else goes to
  `FreeCar.onRequest`. Into deep water, the car sinks and drowns whoever is still inside.
  They respawn at the road checkpoint nearest the car, and the car comes back at a
  checkpoint.
- **The killer:** the teacher, posing as the camp's counselor (`Night4/Sunny.luau` is his
  Night 4 brain), runs custom states through `profile.tick`: Lurk, Stalk, Watch, Whistle,
  Hold, Reveal, Slash and Pursue. Those states handle their own kills.
- **His ground** (`Sunny.CAMP_GROUND`, the shared AI's `profile.territory`): in the Road and Camp
  phases he keeps to the camp (`Layout.CampBox`, margin 12, hearOutside 50). The roads belong
  to the woods dogs and the island is outside it: he stands at the shore and never swims out.
  - A stalk ends once its victim is 12 studs off his ground. `Sunny.drawTo` (rules, CIT
    shouts, barking) ignores anything more than 50 studs out. No swimming reaches 320.
  - The Finale lifts the territory, so the escape run has him anywhere.
  - `ROAD_HAUNT` is off: Part 1's headlight apparitions were glimpses, which break the
    nameless-monster rule. Part 1's threats are the pack, the guard dogs and Bigfoot.
- **Camp rules:** the PA's camp rules (Lights out, No swimming, No running, Buddy system /
  Curfew) draw him when you break them. Pull the PA plug in the director's office to end
  them; that enrages him. Rules only count on his ground (No swimming from 320 studs out).
- **What the HUD knows** (`Night4/Objectives` `knows`, cleared every round): the stage line and
  the side line (`SideObjective`, the Camp stage's missing pieces) only say what someone could
  know.
  - Part 1: the road's stops count as passed once someone's been near (within 140; the wreck
    within 200). The map read, the binoculars, the bridge, the logging cut and the forks
    each tell their own part.
  - Part 2: what someone has seen or tried. That's the truck (its door opened, or someone in
    the garage), the safe (in the office), and the power and the fuse box (within 14 of the
    box or the generator cord). Fuses show as found / 3.
  - Locked or dead things say what you see ("Locked, and no keys in it. A tag on the dash:
    SPARE KEYS · DIRECTOR'S OFFICE. The gas gauge reads empty.").
  - `night stage` lists the known flags.
- **Debug:** `:Invoke("night", <cmd>, arg)` runs one of `Night.debug`'s commands:
  - stages: `stage`, `camp`, `cutoff`, `gate`, `power`, `truck`, `tree`, `escape`, `boat`
  - the killer and the rules: `code`, `rule <name>`, `pa`, `calm on|off`, `sunny` (the killer's state)
  - player helpers: `tp <Stop|Camp place>`, `give <item>`
  - map and hazard info: `hazards`, `map`
  - the pack and the rounds: `attention [pass|send|set <0..1>|calm|recall|on|off|auto|log]`,
    `pack`, `rounds [deal]`, `enemy "WoodsDog 2"`

## Testing in Studio

See memory `studio-mcp-testing`.

- **Run Luau:** `/tmp/rbx-tools/lua Server|Client|Edit - <<'EOF' ... EOF`.
- **Sync:** `python3 /tmp/rbx-tools/sync.py $(cat /tmp/rbx-tools/.studio)` (stop play first).
- **Start or stop play:** `/tmp/rbx-tools/rbx start_stop_play '{"studio_id":"…","is_start":true}'`.
- **Debug commands:**
  - `ServerStorage.GigglesDebug:Invoke("start", "NightN")` starts that night now and bypasses
    `Locked`.
  - `:Invoke("night", "fnName", arg)` runs one of your `Night.debug` helpers.
  - `:Invoke("floating", "NightN")` prints every group of parts hanging in mid-air under
    `workspace.Map.NightN` and returns the count. Get it to 0. Mark deliberate floaters with
    the attribute `Floating = true`.
  - `:Invoke("pause", secs, "monster"?)` holds every minion still (and the monster too with
    `"monster"`) until the next round start. Call it through the hook: `execute_luau` runs in its own VM, so requiring a
    module there gets a separate copy and calling it does nothing to the live game.
  - `:Invoke("hide")` hides you in the nearest school locker or Night 1 woods/yard hide
    (`:Invoke("hide", false)` gets you out).
  - `:Invoke("vent", "A"|"B"|"C", 1|2, "in"?)` stands you at that end of a school vent. With
    "in" it crawls you in too. `:Invoke("vent")` says how far along you are, and
    `:Invoke("vent", "out")` climbs out at the nearer end (only from an end).
    `:Invoke("basement", "Furnace"|"Archive"|"Storage")` takes you down there.
  - `:Invoke("tp", Vector3|CFrame)`, `:Invoke("give", attr, value)`,
    `:Invoke("monster", "activate"|"hunt"|"say", arg)`.
  - The gun stun and pacing: `:Invoke("monster", "shoot", "Pistol"|"Rifle"?, "head"?)` puts one
    round into the main monster from player 1, wherever you stand. It's a real hit (sound, line,
    noise; no rounds spent) and works even while he's holding you. `"stun", secs?` stuns him now,
    whatever the hits or the immunity, and frees whoever he's holding. `"grab"` makes him step up
    and grab player 1. `"pacing"` returns the stun meter, the immunity and grip-break timers, and
    each survivor's breather and drift chance. `"pacing", "rest"` gives player 1 a breather now,
    and `"pacing", "press"` ends every breather with the pressure at full.
  - `:Invoke("start", "NightN", "Easy"|"Medium"|"Hard")` picks the mode too. Then
    `:Invoke("lives", n)`, `:Invoke("die")` (caught: uses a life), `:Invoke("escape")`,
    `:Invoke("endround")`, `:Invoke("vote", "Next"|"Retry"|"Lobby")` and `:Invoke("round")` (a
    state summary) walk the lives / results / vote flow. A quick wipe: `lives 1` then `die`
    (or `endround` while nobody has escaped) gives the TRY AGAIN card; "Next" counts as "Retry"
    there. `:Invoke("tent", 1-4)` (no number = get out)
    and `:Invoke("progress", 0-3)` drive the lobby tents.
  - All of these act on the first player only: multiplayer flow needs **Test → Clients and
    Servers** with 2–4 players.
