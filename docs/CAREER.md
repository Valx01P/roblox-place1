# Career mode: night heists (the game)

**2026-12-13:** this is the whole game now. It began as the second level ("Night 2") of a horror
game; that game (Night 1, Willow Creek Elementary) moved to
https://github.com/Valx01P/nightmare-survival-simulator, split from this repo at tag
`split-base`. What was
removed and what moved is in "The split" at the end of this file. Where the text below says
"Night 2" or "the second level", or points at Night 1's files, read it as history. The engine
Career plugs into is described in `docs/NIGHTS.md`.

The user's brief, 2026-12-11 (condensed; the full words are in the session):

> Night 2 becomes a separate kind of game: you drive and rob places at night. You start in the back
> of a truck, alone or with up to 4 friends; one of you picks a heist (for now only one: the rural
> neighborhood). On a heist you have a big truck you drop loot in, and a car to ride around the
> neighborhood and carry loot in. Every house is robbable and has people who say "help" when you're
> in their home and start dialing 911 within 5 seconds; a bat knocks them out for 15 s, a gun kills
> them for good. A real road with decent street lights; still night; houses well lit inside; less
> dark overall. Monsters are still out there looking for people. Called cops pull up in police cars
> at the scene, look around, then leave; if they see you they pursue (slower than your run, so with
> stamina you get away); close enough, they handcuff you: out for the night unless you have extra
> lives. Shoot a cop and they return fire; they tank a couple of bullets, not many. At 7 am you
> leave automatically; whatever is in the truck comes back to base camp, where you move each item
> into a giant crate and pull a lever to sell. Money buys upgrades (speed and more), bullets,
> weapons. Lots of loot: E puts it in your inventory (6 slots, more with upgrades); the car holds
> 20; the truck is unlimited. Each item has a value. Click any item to hold it and move it around.
> Rocks to pick up and throw; windows break when hit by a rock, and you can jump in and out through
> them. No homeowner defenses yet besides calling the cops.

## Identity

- Night id **`Career`**. `Config.Nights = { "Career" }` and `Config.DefaultNight = "Career"`
  (until the 2026-12-13 split: `{ "Night1", "Career" }`, shown as Night 2). It's shown as
  **Night Shift** (`Difficulty.Name = "Night Shift"`, `Title = "Night work"`, both placeholders
  until the game has a name; `Place = "BASE CAMP"`).
- It replaces Camp Sundown (`Night4`). Don't edit, move or delete anything under
  `src/*/Nights/Night4*`. If you need Night 4 code (Kit builders, `World` terrain helpers, `Pack`
  and `Tactics` for dogs, `Attention`), **copy** it into `Career/` with a `-- (from Night4/X)`
  note. Night 4 gets retired (backed up) after this lands.
- The teacher is still the monster, plus multiple roaming enemies (Minions kinds: grinners, dogs).
  It's a heist game, not a story night: no intro story text beyond one short line, and the opening
  is plain (catch them off guard later, never prepare them).

## World space

**`Career` owns x ∈ [3000, 5000], z ∈ [-1000, 1000]** (the old Night 2 box). Origin
`Vector3.new(4000, 0, 0)`; add `Career = Vector3.new(4000, 0, 0)` to `Nights.ORIGINS`.

- **Base camp** is the south-east corner, x ∈ [4600, 4950], z ∈ [600, 950]. You come back at dawn,
  so it's day there (client Career/Session's DAY sky and BASE_GRADE, the town's woods backdrop
  hidden while it's day): a fenced freight depot's yard (COUNTY NINE FREIGHT, DEPOT 2) on asphalt
  with painted bays, the office and the warehouse, lot lights, a generator (switched off, silent),
  parked cars, conifers and bushes; the truck's open back, the giant sell crate with its lever, the
  shop computer and an exit sign. It sounds like quiet countryside by day: birdsong and a light
  wind (client Career/World's `CareerBirds` bed, ProSoundEffects "Birds Peaceful 2", 0.25, 0.09
  inside the truck), no crickets (the CareerBase area's `woods` is 0), and no far dog, owl, lamp
  buzz or flicker. All of it is back once the heist starts.
- **The rural neighborhood** fills the rest. It has:
  - a two-lane road loop with side streets and street lights (decent, warm sodium);
  - 10–14 houses (one and two storeys, lit inside, with breakable windows, doors and furniture);
  - yards, fences, mailboxes, a few parked cars as scenery, a field, and woods around the edge
    (Night 1's trees: `Map/Nature`);
  - one road out, where the police come in.
- **Budget:** at most about 12k parts for the whole Career map, with a build time under 4 s. Use
  Terrain for ground and grass. Prefer Creator Store models (`ServerStorage.CreatorStore`) over
  primitives for furniture, vehicles and loot; strip scripts from them.
- **Lighting:** night, but noticeably less dark than Night 1. You can read the street and see
  houses across the road by street light; interiors are well lit. Do it through the client area
  grade (`client/Areas`) and lights, not by making it day.

## Files and owners (four agents work in parallel: stay in your own files)

| Owner | Files |
|---|---|
| **A: core** | `server/Nights/Career/init.luau` (the night contract, wiring), `Career/Session.luau` (phases, clock, 7 am, return, selling), `Career/Base.luau` (base camp map + truck interior), `Career/Upgrades.luau` (shop, Data); `shared/Nights/Career.luau` (data); `client/Nights/Career/init.luau` (loads every child ModuleScript that has `init(ctx)`), `client/Nights/Career/Session.luau` (clock HUD, heist picker, shop UI); edits to `Config`, `Data`, `Round`, `Nights/init` (ORIGINS), `Tents` / lobby labels |
| **B: map** | `server/Nights/Career/Neighborhood.luau` (+ children `Career/Houses.luau` etc.), `client/Nights/Career/World.luau` (areas, grade, ambient beds, street-light flicker) |
| **C: loot** | `server/Nights/Career/Loot.luau` (catalogue + spawning), `Career/Storage.luau` (bag / car / truck), `Career/Handling.luau` (hold + throw, rocks, windows); `client/Nights/Career/Carry.luau` (click-hold, throw aim), `client/Nights/Career/Bag.luau` (bag HUD) |
| **D: people** | `server/Nights/Career/Residents.luau`, `Career/Cops.luau`, `Career/Monsters.luau` (minions + the teacher's profile); `client/Nights/Career/People.luau` (phone glow, sirens, cuff FX) |

**Shared files:** `shared/Nights/Career.luau` (`Sounds`, `Items`) and `docs/CAREER.md`.
- A creates `shared/Nights/Career.luau` with empty, commented `Sounds` sections: `-- A`, `-- B`,
  `-- C`, `-- D`. Each agent adds its own entries in its own section, with small Edit calls only.
  If A hasn't created the file yet, create it with exactly that skeleton.
- Shared engine modules (`Minions`, `Items`, `Gun`, `Survivors`, `Bystanders`, `Search`,
  `Monologue`, `HUD`, `Props`) get only **small, additive** edits: a new optional hook or a new
  exported function. Say so in your report. Never rewrite them, and never run stylua on a file
  another agent may be editing.
- FreeCar (`server/Vehicles/FreeCar`, `client/Vehicles/FreeCar`) belongs to the lead (headlights,
  no flashlight while driving, crash sound). Use its public API only (`FreeCar.spawn`,
  `FreeCar.carOf`, the car model's seats and attributes).

## Contracts between the parts

### B → everyone: `Neighborhood.build(root, out)` fills `out`

```lua
out.Houses = { {
	id = "H1", name = "the blue farmhouse",
	model = Model,
	inside = { BasePart },          -- invisible, CanQuery=false boxes covering the interior (is-inside test)
	doors = { Model | BasePart },   -- hinged (Search.door) or open doorways
	windows = { BasePart },         -- glass panes, tagged "CareerWindow" (C breaks them)
	rooms = { { name = "kitchen", loot = { CFrame }, people = { CFrame } } },
	front = CFrame,                 -- outside the front door, facing it (cops walk here)
	curb = CFrame,                  -- on the road in front (police cars park here)
} }
out.Road = { nodes = { Vector3 }, links = { { number } } }  -- road graph for police driving (node indices)
out.PoliceIn = CFrame                 -- where police cars enter (the road out); they leave the same way
out.TruckSpot = CFrame                -- the getaway truck's parking spot (back doors facing the street)
out.CarSpot = CFrame                  -- the heist car's spot near the truck
out.Arrive = { CFrame }               -- survivor spawns at the truck when a heist starts
out.Rocks = { CFrame }                -- rock spots (C spawns throwable rocks; 30+, along yards and roadsides)
out.Wilds = { { center = Vector3, radius = number } }  -- woods and field edges where monsters roam (D)
out.StreetLights = { BasePart }       -- the lamp heads (for World flicker)
```

### A: Session, phases and the clock

- `gs` (GameState) attribute **`CareerPhase`**: `"Base"` (in the truck or the yard), `"Heist"`
  (the clock runs), or `"Return"` (the 7 am fade).
- **`CareerClock`**: game minutes since midnight. A heist runs from 23:00 to 07:00 over
  `Config.Career.HeistMinutes` real minutes (default 16).
- **Start:** players spawn inside the truck's back at base. A map board in the truck offers the
  heists (only "Rural Town"); anyone can pick, and everyone in the truck goes. It's a
  black fade with the truck's engine, then the truck is parked at `out.TruckSpot` and players are
  at `out.Arrive`.
- **07:00:** a dawn notice at 06:45, then the fade. Everyone (alive, arrested or dead) comes back
  to base with `Lives` reset. `Storage.truckItems()` is unloaded at base as physical loot
  (`Loot.spawnAt(item, cf)`), heaped by the truck's back. Then `Storage.clearTruck()`, and
  A calls `Loot.clearHeist()`, `Residents.clear()`, `Cops.clear()`, `Monsters.stop()`.
- **Selling:** the giant crate is a box volume. Pulling the lever sells every `CareerLoot` model
  inside it (each has a `Value` attribute), destroys them, and splits the sum evenly between
  everyone in the session (`Data.addCoins`; `Round.reward`-style feed lines).
- **Upgrades board** (bought with coins, saved in Data under `Career`):
  - `Speed`: walk/run bonus per level;
  - `Bag`: +2 loot slots per level, from a base of 8 (2026-12-12: the kit takes none);
  - `Stamina`: longer sprint;
  - `Lives`: +1 per level, max 2.

  Ammo and weapons use the existing gun shop paths (`Gun`, `Config.Guns`). Keep the UI quiet: off-white Oswald, no big red text.
- **Leaving:** a "Back to the lobby" sign at base ends the session (the usual results card is
  fine). There's no `MaxRoundTime` cut-off while in Career.
- **Lives:** `Round` handles death and lives as usual. Arrest counts as being caught (D); with no
  lives left you spectate until 07:00.

### C: Loot, storage and handling

- A loot item is a model tagged **`CareerLoot`**, with attributes `LootId`, `Value` (coins) and
  `Size` (`"S"` | `"M"` | `"L"`). Have 25+ kinds: cash, jewelry, a watch, phone, laptop, game
  console, TV, painting, guitar, microwave, a toolbox, a gold-framed mirror and so on, with values
  from about 5 to 250.
- **E** (prompt "Take", object = the item's name and value) puts it in your bag.
  - The bag has `8 + 2 × Upgrades.Bag` slots; one slot per item (loot only: the kit is separate,
    "Two inventories" below).
  - Size L items can't be bagged ("Too big. Carry it."): carry them.
- **Click-hold:** aiming at a loot item, a rock or any small loose prop within reach, click picks
  it up in front of you (physics, network-owned by you). Click again drops it; right-click (or R)
  throws it.
  - This takes priority over the equipped item's click only while you're aiming at a holdable
    thing.
  - A held item can be dropped into the car's trunk or the truck's back; each has a trigger
    volume, and an item dropped in is stored.
- **Car:** 20 slots. A prompt at the trunk, "Load bag (n)", moves your whole bag in, and "Take
  out" moves one item to your bag.
- **Truck:** unlimited. "Unload bag" at its back, and "Unload car" when the car is parked within
  12 studs of it.
- **API for A:** `Storage.truckItems(): { { id, value, name } }`, `Storage.clearTruck()`,
  `Loot.spawnHeist(out)`, `Loot.clearHeist()`, `Loot.spawnAt(item, cf): Model`,
  `Storage.bagSize(player)`.
- Mirror state for UIs as attributes:
  - player `Bag` (JSON list of { id, name, value }) and `BagSize`;
  - car model `Stored` / `StoredValue`;
  - the truck model `Stored` / `StoredValue`.
- **Rocks:** spawned at `out.Rocks`, holdable, and thrown with force. A thrown rock or held item
  that hits a `CareerWindow` hard enough breaks it: glass shards, a crash sound, and noise for the
  monsters and residents. The pane's frame then lets you climb through: E "Climb through".
- **Bag on death or arrest:** it's lost, dropped where you fell.

As built (C):
- `Loot.init(Game, out, ctx)` starts Storage and Handling too; those two have no `init` of their own.
- Storage attaches the car and the truck by their tags (`CareerCar`, `CareerTruck`). The truck's
  `LoadZone` part is its volume, and the prompts sit on `BackPrompt`.
- Trunk and truck prompts:
  - E: "Load bag (n)" and "Unload bag (n)".
  - G: "Take out" and "Unload car".
- Session calls `Storage.endHeist()` at 7 am, which empties the bags and the car.
- Car and truck models also carry `StoredCount`. `Stored` is the JSON list.
- Client ↔ server go over the `Remotes.CareerCarry` RemoteEvent: "hold" / "drop" / "throw", and
  "climb" back to the client.
- A held thing has attribute `HeldBy` = the holder's UserId.
- Anything the map tags `CareerHoldable` can be held: a Model or a BasePart, welded on first
  grab.
- Other modules can call:
  - `Handling.breakWindow(pane, by, push?)`;
  - `Handling.onWindowBroken(fn)`;
  - `Storage.dropBag(player, cf)`, which is idempotent.
- Window noise goes out as `Noise` kind "Glass" (radius 70).

### D: People

- **Residents:** 1–3 per house at its `people` spots, using `Bystanders` (`Bystanders.spawn`,
  `say`, `bonk`).
  - Each house's `inside` boxes tell when a survivor is in their home and in their sight. Then
    they say "Help!" with a real voice clip (not text spam; one short subtitle at most) and pull
    out a phone.
  - The 911 call completes 5 s after they start dialing, unless they're stopped. A completed call
    runs `Cops.dispatch(house)`.
  - A bat hit knocks them out for 15 s: they ragdoll, then get up, and if you're still there they
    call again. A gun kills them for good; bodies stay.
  - Residents are harmless.
- **Cops:** `Cops.dispatch(house)` sends a police car (Creator Store model, sirens and lights)
  from `out.PoliceIn` along `out.Road` to `house.curb`. Two officers get out, walk to `front`,
  look around the yard and through the house for about 45 s, then drive away.
  - On sight of a survivor they pursue on foot at speed 16 (a sprint is 20) and lose you after
    about 6 s out of sight.
  - Within 3 studs they cuff you over 1.2 s (a struggle you can break by getting away is fine).
    A cuffed survivor is caught (`Round` lives as usual).
  - They're only hostile to whoever shot at one of them. Each cop takes 4 pistol hits (the AK
    does 1 damage, so about 4 AK hits too); once hit, they and their partner return fire
    (hitscan, inaccurate at range, about 12 damage).
  - Gunshots near a cop count as a call.
- **Monsters:** while `CareerPhase == "Heist"`, `Monsters.start(out)` keeps a few roaming
  grinners and woods dogs in `out.Wilds` that drift toward noise and light. Use Minions defs and
  copy Night 4's `Pack` / `Tactics` if you need them.
  - The teacher's profile comes from `Monsters.profile()`, which A returns from
    `Night.monster()`. He roams the woods edge and the dark streets late in the night, never
    inside lit houses.
  - Also `Monsters.stop()`.

### A's wiring (what's built; the other parts can rely on it)

- **Hooks** `Career/init.luau` forwards to every part that exports them (all optional, all
  pcall'd): `init(Game, out, ctx)` once after the map's built, `reset(difficulty)`, `stop()`,
  `onPlayerDied(player, pos?)`, `onPlayerRespawned(player)`, `onRequest(player, value)` (return
  true when it was yours), and `debug(d)` (or a `debug` table).
  - `ctx` = `{ root, out, base, truck(), inTruck(pos), phase(), car(), profile }`, where `car()`
    is the job's FreeCar `Car`.
- **Job-time calls from Session:**
  - At a job's start: `Loot.spawnHeist(out)`, `Residents.spawn(out)` (or `Residents.start(out)`),
    `Cops.start?(out)`, `Monsters.start(out)`. A activates the teacher after
    `MonsterActivateDelay`; D doesn't call `Monster.activate`.
  - At 7 AM, in this order: `Storage.truckItems()`, `Storage.endHeist?()` (empty the bags and the
    car), `Storage.clearTruck()`, `Loot.clearHeist()`, `Residents.clear()`, `Cops.clear()`,
    `Monsters.stop()`.
  - Then everyone is revived at base (`Round.revive`) and the haul is spawned with
    `Loot.spawnAt(item, cf)`, where `item` is one of `truckItems()`' tables.
  - Optional: `Storage.attachCar(model)` when the car spawns, and `Storage.takeBag(player): { item }`
    (empty a bag and return its items). If `takeBag` exists, the crate gets an "Empty your bag in"
    prompt.
- **Client → server:** `Net.Request:FireServer("Drive", { career = "<Action>", ... })` reaches
  `Night.onRequest`. A uses `"Pick"` (the job board) and `"Upgrade"` (the board). Any other
  `career` action goes to the parts' `onRequest`. A `"Drive"` without `career` goes to FreeCar.
- **The truck** is a model tagged `CareerTruck`.
  - Its pivot is on the ground under it; LookVector is the cab's way.
  - Its `LoadZone` part is the cargo box's inside (invisible, CanCollide/CanQuery off, CanTouch
    on). Its `BackPrompt` part sits in the open back and holds the truck's prompts.
  - `out.TruckSpot` is that pivot: the cab front ends 13.5 studs ahead, and the ramp's foot is 19
    behind. 10 wide.
- **The car** is FreeCar's model, named and tagged `CareerCar` (group `"Career"`).
- **Base camp**
  - Yard x 4700..4850, z 715..835 (`Shared.Nights.Career.BaseYard`), pad top y = 2.4.
  - The sell crate counts every `CareerLoot` model inside it, by its `Value` attribute.
  - The haul is unloaded behind the truck's ramp.
- **Player attributes** `CareerSpeed`, `CareerBag`, `CareerStamina` and `CareerLives` are the
  upgrade levels (saved). Upgrades also set `WalkBonus`, `RunBonus` and `StaminaMult`, which client
  Controls reads.
- **Client events:** `"CareerFade"` `{ t, hold, title, sub, sound }`, `"CareerJobs"`,
  `"CareerShop"`.

## Testing

Agents don't use Studio (the lead tests live). Keep `selene src` at 0/0/0 for your own files. Run
stylua on your own files only. Add Studio debug helpers to `Night.debug` through your module
(`Module.debug(d)`, which A's init calls):
- A: `career phase Base|Heist`, `career clock 6:40`, `career sell`, `career coins n`;
  `career shop [section]`, `career shopkey up|down|left|right|enter`, `career hotbar [n]`,
  `career hotbarkey page|1..0` (2026-12-13: the store's keys and the hotbar's pages);
- C: `career loot`, `career bag`;
- D: `career call H1`, `career cops`, `career residents`.

---

# Phase 2: the heist expansion (2026-12-11)

## The user's brief (condensed; their words in quotes)

- **Already there, must keep working:** you can drive the car, store loot in its trunk, and the
  cops work. The lead's smoke test (2026-12-11) confirmed driving, the trunk and police
  dispatch/drive/search/leave all work. Cops already have their own vehicles. You can attack cops.
- **Monsters** can spawn *outside* in Career: cave creeps (the most common, pale ones too), then
  grinners/"screechers", hall creeps, cultists and gnomes, and rarest Bigfoot or the teacher.
  There are **no ghost kids, rats or bats**. The more people you kill a night, the more monsters
  come. Dead NPCs stay where they fall for the night. The teacher stays (still never named), but
  **in Career he is killable "like the other monsters"**.
- **Progress saved:** everything you unlock or buy in this mode is saved.
- **Buy and unlock things to help with robberies:**
  - zip ties;
  - more inventory space (the Bag upgrade, more levels);
  - the weapons;
  - grenades you throw, with a **trajectory preview of where they'll land**; they break windows;
  - stealth tools: a **blowtorch** for safes, a **window cutter** to be quiet, a **lockpick**
    ("a lock pick won't take any inventory room, you just unlock the ability");
  - an **axe** "so you can just break down doors by force".
- **New places in the rural town** (alongside the regular houses):
  - a **tech shop** full of electronics, more valuable. It has security cameras, **2 security
    guards patrolling**, and a **glass storefront** "like stores showcase their goods, so you can
    smash into these glass walls with your car";
  - **apartments**: multiple floors of guests and many windows you can break, jump out of, or
    throw held things out of. One strategy: clear a floor by breaking windows and throwing loot
    down, then collect it all outside;
  - **more valuable homes** with more people and security;
  - a **party home** with lots of people partying ("you can ruin their fun");
  - **low-value "hood" homes**;
  - a **police station** you can take on to reach the **evidence room**;
  - **one super-rich person's house** with insane loot that's super well defended;
  - **houses with basements**: "just variety";
  - lots of different loot of differing values.
- **Security:** if a building's camera sees you, that building's guards are notified. Guards that
  see you but aren't yet fighting you may call the cops.
- **Police:** "at most up to 5 cop cars can spawn per night, so if you kill them all, no more cops
  spawn for the night". "If you go on a cop-killing spree, more will come: strong units."
- **Light:** "ensure enough street light and illumination in the small rural town" (said twice).
- **Cars:** in your car you're **not safe from bullets**. You can **run over NPCs** (rare: most
  aren't on the road).
- **How people behave:**
  - A resident who sees you in their home runs away "to some corner of the house in fear" and
    tries to call the cops. **They won't leave the house.**
  - **Security guards stay within a set range of their building.**
  - **Cops follow you anywhere until they lose sight of you.** You run faster than cops: "if you
    have full stamina you can easily lose them".

## Decisions (the lead's)

- **Police cap.** Each night has a pool of **5 police vehicles**. Each vehicle that rolls out
  counts, and a car that drives off and comes back is the same one.
  - Once an officer has been killed tonight, every later dispatch is a **strong unit**: an
    armored SUV of 4 tactical officers, tougher, with rifles and better aim, who hunt the wanted
    player rather than just answering a call. Strong units still count toward the 5.
  - When all 5 vehicles' crews are dead, no more police come tonight. Dead officers stay.
- **Kit.** The tools you bring on a heist are your kit (the hotbar's); since 2026-12-12 they take
  no bag room ("Two inventories" below). The lockpick is an ability.
  - The board at base has a "Bring tonight" toggle per tool, on by default once owned.
- **Tool use**
  - Lockpick, blowtorch and window cutter show as hold-E prompts when you have them. They have no
    hotbar slot.
  - Axe and grenade are hotbar items you equip and click.
  - Zip ties work by a hold-E prompt on a person who is knocked out or cowering. Their count shows
    in the pouch's line, bottom left (client `Career/Bag`).
- **The axe** is a melee weapon. On people it knocks them out like the bat, with no gore. On
  creatures and cops it does 2 damage, and it is very loud on doors.
- **No floating text over heads anywhere** (memory: serious tone). Voices plus at most one quiet
  subtitle line at the bottom, via `Monologue` or `HUD.notify`.
- **Party music** is diegetic (from the party's speakers, positional, muffled outside). It stops
  when the speaker is broken or the party panics. That's the only music. No soundtrack, no
  stingers.
- **Creator Store models.** Agents can't use Studio. Where a detailed model would help, look for
  `ServerStorage.CreatorStore.Career:FindFirstChild(<Name>)`, clone it and fit it to your box.
  Otherwise fall back to your own primitive build, so the code works today. The lead stocks that
  folder later.
  - Names to use (pick from these; ask in your report for more): `Safe`, `SecurityCamera`,
    `FlatTV`, `Laptop`, `GameConsole`, `DisplayCase`, `ShopShelf`, `CashRegister`, `Sofa`, `Bed`,
    `Fridge`, `PartySpeaker`, `DJTable`, `OfficeDesk`, `Locker`, `PoliceCruiser`, `SwatSUV`,
    `Axe`, `Blowtorch`, `Grenade`, `ZipTies`, `WindowCutter`, `Lockpick`, `GoldBar`, `Painting`.
- **Budget**
  - The whole Career map stays at or under about **24k parts** (8.1k today) and about **420
    lights**. Prefer fewer, larger-range lights.
  - Build time stays under about 6 s, yielding (`task.wait()`) between buildings.

## Who owns what (seven agents in parallel; stay in your own files)

| Agent | Owns (create / edit freely) | May make small additive edits to |
|---|---|---|
| **T: town** | `server/Nights/Career/Neighborhood/init.luau`, `Houses.luau`, `Furniture.luau`, `Parts.luau`; `client/Nights/Career/World.luau` | `client/Areas.luau` (Career grade only) |
| **L: landmarks** | new `server/Nights/Career/Neighborhood/Landmarks.luau` (index) plus `TechShop.luau`, `Apartments.luau`, `Mansion.luau`, `PoliceStation.luau` (and any `LandmarkKit.luau` helper) | none; require Parts/Furniture/Houses read-only |
| **C: loot & tools** | `Career/Loot.luau`, `Storage.luau`, `Handling.luau`, new `Career/Tools.luau` (lockpick, blowtorch, window cutter, axe, safes, locked doors), new `Career/Grenades.luau`; `client/Nights/Career/Carry.luau`, `Bag.luau`, new `client/Nights/Career/Throw.luau` (grenade arc) | `server/Search.luau` (an unlock / break hook if you need one) |
| **P: people & security** | `Career/Residents.luau`, new `Career/Guards.luau`, new `Career/Cameras.luau`, new `Career/Party.luau`, new `Career/ZipTies.luau`; `client/Nights/Career/People.luau` | `server/Bystanders.luau` |
| **K: cops** | `Career/Cops.luau`, new `Career/Police.luau` (station, the 5-car pool, strong units) if you split it; a new client file if needed (`client/Nights/Career/Cops.luau`) | `client/Nights/Career/People.luau` only via a new required child module (ask P's file owner by keeping your code in your own file) |
| **M: monsters** | `Career/Monsters.luau`, new `Career/Creatures.luau` if you split it | `server/Monster.luau` (the `killable` profile option), `server/Minions.luau`, `server/Nights/Night1/Enemies.luau` / `Creeps.luau` / `Bigfoot.luau` (export defs for reuse; don't change Night 1 behaviour), `server/TeacherRig.luau` (a death pose) |
| **A: core, shop, saves** | `Career/init.luau`, `Session.luau`, `Base.luau`, `Upgrades.luau`; `client/Nights/Career/init.luau`, `Session.luau` | `shared/Config.luau`, `server/Data.luau`, `client/UI/Hotbar.luau` (Career-only items), `server/Items.luau` |

The lead owns `server/Vehicles/FreeCar` and `client/Vehicles/FreeCar`. That covers run-overs and
smashing glass with the car, below.

**Shared files.** In `shared/Nights/Career.luau`, add only your own entries:
- in its `Sounds` table, under a `-- <Agent letter> (phase 2)` comment of your own;
- or in a new top-level key of your own, named after your agent (`Gear`, `LootKinds`,
  `Creatures`...).

Use small Edit calls, and re-read before each one: others edit the same file. `docs/CAREER.md`
takes an **"As built (phase 2, <letter>)"** section from you, appended at the end.

Never run stylua on a file you don't own. `selene src` must stay at 0 errors and 0 warnings for
your files. Never `rojo build`. Don't touch `backup/`, `Night4*`, or `ServerStorage._Removed`.
Don't use Studio or `/tmp/rbx-tools`: the lead tests live.

## Contracts

### T + L → everyone: the map (`out`, from `Neighborhood.build(root, out)`)

Each building is one entry in `out.Houses`. The existing fields stay: `id`, `name`, `model`,
`inside`, `doors`, `doorStates`, `windows`, `rooms`, `front` and `curb`. New fields:

```lua
house.kind = "Home" | "Hood" | "Rich" | "Party" | "Apartment" | "TechShop" | "Mansion" | "Police"
house.tier = number            -- loot value multiplier: Hood 0.5, Home 1, Party 1.2, Apartment 1, Rich 2,
                               -- TechShop 2.5, Police 3 (evidence room), Mansion 5
house.floors = number          -- storeys above ground (basement not counted)
house.basement = boolean?      -- has one (its rooms are in `rooms`, name starting "basement")
house.leash = { center = Vector3, radius = number }  -- the grounds: residents and guards never go past it
house.corners = { Vector3 }    -- hiding corners inside (where frightened residents run to); 3+ per floor
house.cameras = { BasePart }   -- camera heads, tagged "CareerCamera" (attr HouseId); LookVector = the view axis
house.guardRoutes = { { Vector3 } }  -- one patrol loop per guard (TechShop: 2; Rich: 1-2; Mansion: 5-6; Police: 0)
house.safes = { Model }        -- tagged "CareerSafe" (attr HouseId); a PrimaryPart "Body" and a hinged part "Door"
house.posts = { CFrame }       -- Police only: where officers stand inside (front desk, offices); 3-4
house.speakers = { BasePart }  -- Party only: tagged "CareerSpeaker"
house.partyFloor = { center = Vector3, size = Vector3 }?  -- Party only: where the crowd dances
```

- **Rooms.** `rooms[i].people` holds the spots for residents and guests: a party has 12–18; a
  mansion has 2–3 family members besides its guards. A room named `"evidence"` (Police) or
  `"vault"` (Mansion) marks the premium loot.
- **Windows** stay tagged `CareerWindow`, on every floor. They get attribute `Floor` (0 = ground).
  Storefront panes get attribute `CarSmash = true`: large, starting near the ground, with no
  wall in front, so a car can drive through. Apartments have breakable windows on every floor,
  at least one per unit room facing out.
- **Doors** still use `Search.door` with group `"Career"`:
  - locked ones use key `"Key_CareerHouse"`; the evidence room uses `"Key_CareerEvidence"` and
    the mansion vault `"Key_CareerVault"`;
  - every door model has attr `HouseId` and attr `Kind` (`Front` | `Back` | `Inner` | `Evidence`
    | `Vault`);
  - `house.doors[i]` and `house.doorStates[i]` stay aligned.
- **`out.PoliceStation`** = `{ house = <its out.Houses entry>, bays = { CFrame } (5 parking bays,
  facing the lot's exit), exit = CFrame (on the road at the lot's mouth) }`. `out.PoliceIn` stays:
  units start at the station's bays when it exists.
- **`out.Road`** must reach every new curb and the station exit.
- **The town agent (T)** reserves the landmark plots in its layout. It calls
  `Landmarks.build(root, out, plots)` once the roads exist. Plots are
  `{ [kind] = { cf = CFrame, size = Vector2 (width x, depth z), curb = CFrame } }`, with `cf` at
  the plot's ground centre and `cf.LookVector` pointing at the street. The minimum sizes are:

  | Plot | Size (studs) |
  |---|---|
  | TechShop | 80 × 60 |
  | Apartments | 70 × 50 |
  | Mansion | 180 × 160 (walls, gate, driveway, grounds) |
  | Police | 120 × 90 (with a 5-bay lot) |

  - The landmarks agent (L) builds inside those plots. It appends its entries to `out.Houses`
    and sets `out.PoliceStation`.
  - Until `Landmarks.luau` exists, T guards the require with `pcall` / `FindFirstChild`.
- **T's own building mix:** the existing regular houses become `kind = "Home"`, plus:
  - 3–4 `Hood` homes (run-down, cheap loot, 1–2 people);
  - 2 `Rich` homes (bigger, fenced, a camera or two, 1–2 guards, a safe);
  - 1 `Party` home;
  - basements in at least 3 homes.
- **Light.** The town must read clearly at night:
  - street lights about every 45–60 studs along every road (warm sodium, `Brightness` about 2
    and `Range` about 45–60), plus at every corner;
  - a porch light at every front door, lit windows, and yard or flood lights at the rich homes,
    the mansion, the shop and the station;
  - a slightly brighter Career grade (client `World` / `Areas`).

  It should still be night, but you can see the street and the houses across the road without a
  flashlight.

### C: loot, tools, grenades

- **More loot.** 50+ kinds in all.
  - **Electronics** (TechShop): laptops, phones, tablets, cameras, drones, headphones, a gaming PC,
    smartwatches, TVs.
  - **Mansion:** gold bars, a diamond necklace, art, a luxury watch, cash stacks, a statue.
  - **Evidence room:** seized cash bags, a gold chain, evidence boxes.
  - **Hood:** an old radio, sneakers, a phone, loose cash.
  - **Party:** speakers, a DJ deck, wallets.

  Value = the base × `house.tier`, with some spread. A room named `vault` or `evidence` gets the
  premium kinds. Use the sizes S, M and L sensibly (a TV is L).
- **Safes** (`CareerSafe`) hold premium loot (cash, gold, jewelry). Opening them:
  - **Blowtorch:** hold E 6 s ("Torch the safe"). Sparks and a bright flicker, with `Noise` kind
    `"Torch"` radius 40.
  - Nothing else opens them, except a grenade in Rich/Mansion homes, which blows the door off.
- **Locked doors.** A door state with `locked = true` gets one of these, depending on what you have:
  - **Lockpick** (ability): hold E 4 s ("Pick the lock"). Silent.
  - **Axe:** equip and click the door; one hit breaks it, the leaf flies off, then it's an open
    doorway. The hit makes `Noise` `"Axe"` radius 90. Locked or not, open or shut: the axe never
    just opens a door (2026-12-13; it was 3 hits on a locked one, and an unlocked one swung open).
- **Window cutter:** hold E 2.5 s on a pane ("Cut the glass"). The pane is removed cleanly, with
  no glass noise, and "Climb through" works as for a broken pane.
- **Grenade** (hotbar item, a count):
  - Hold click to aim: the client draws the arc and a landing ring.
  - Release to throw: a server projectile, bouncing, with a 2.5 s fuse.
  - The explosion (keep joints intact: `DestroyJointRadiusPercent = 0`, `BlastPressure = 0`, plus
    your own effects):
    - creatures take damage with falloff (8 at the centre; radius 14);
    - people (residents, guests, guards, cops) are killed within 7 and knocked out within 14;
    - players within 12 take up to 60 damage and are ragdolled;
    - windows within 16 break, and Rich/Mansion safe doors within 6 blow open;
    - `Noise` `"Explosion"` radius 320; cops treat it as an attack.
- **Axe as a weapon:** bat-like swing, a little slower. Creatures and cops take 2. Residents,
  guests and guards are knocked out (`Bystanders.bonk`), never killed.
- **`Handling.breakWindow(pane, by, push?)`** stays the one way to break glass. The lead's FreeCar
  calls it through `Game.FreeCar.onSmash(fn)`: register
  `fn(part, carModel, speed, driver?)` in Handling's init when `Game.FreeCar` and
  `Game.FreeCar.onSmash` exist.
- **Bag slots.** `Storage.bagSize(player)` = 8 + 2 × Bag level (2026-12-12: was 6 + 2 × level
  less the kit's slots; the kit takes none now, "Two inventories" below).
  - The zip-tie count and grenade count show in the pouch's line, bottom left.
- Debug: `career safe`, `career doors` (lists locked doors), `career grenade` (gives 3).

### P: residents, guests, guards, cameras, zip ties

- **Residents** (Home, Hood, Rich, Apartment and Mansion family): when one sees you inside
  their home, they cry out (a voice clip, or the existing text-to-speech, but **no overhead
  text**), then **run to the nearest `house.corners` spot away from you** and crouch there,
  dialing. The call completes after 5 s (`Cops.dispatch(house, "911")`) unless they're stopped
  (knocked out, killed, zip-tied, or the phone dropped by a hit).
  - They never leave `house.leash` (or the `inside` boxes for plain homes).
  - Bat or axe knocks them out for 15 s; guns, grenades and run-overs kill them. Bodies stay.
  - The counts: Hood 1–2, Home 1–3, Rich 2–3, Apartments 1–2 per unit, Mansion 2–3 family.
- **Party** (`kind = "Party"`): 12–18 guests dancing and mingling on `partyFloor` and the
  rooms, with music from the `CareerSpeaker`s.
  - The party **panics** on a gunshot, an explosion, a broken window nearby, a guest knocked
    down in view, the speaker being broken (shoot it, bat it, throw something at it), or
    someone seeing you with a gun out.
  - When it panics, the music cuts, there's screaming, guests scatter to corners, and 2–3 of
    them dial 911 at once (each one has to be stopped).
  - "Ruin their fun" is the point: make it chaotic and funny but not gory.
- **Guards** (TechShop 2, Rich 1–2, Mansion 5–6): `Bystanders` bodies in a dark security
  uniform with a holstered pistol. They walk `guardRoutes` and **never go past `house.leash`**.
  - When a guard sees you (or a camera alerts him), he goes to look. If he sees you and isn't
    fighting you yet, he radios the cops: `Cops.dispatch(house, "guard")` after 4 s, unless you
    take him down first.
  - He attacks if you're inside the property, armed and close, or if you attack anyone there.
    Then he shoots (hitscan like the cops' return fire, about 10 damage, wild at range),
    including at players **in cars**.
  - He takes 4 pistol hits. Bat or axe knocks him out for 20 s. Zip ties hold him.
- **Cameras** (`CareerCamera`): each sweeps ±40° about its axis, sees 45 studs in a 50° cone,
  less if you're crouched in the dark. A red LED on the camera is fine; no screen text.
  - If it sees a survivor for 1 s, **its building's guards are alerted** to where you were. A
    building without guards (Police) alerts the posted officers.
  - A camera breaks when shot, batted, or hit by a thrown thing or a grenade. Broken cameras see
    nothing.
- **`Bystanders.onKilled(fn(model, by: Player?))`**: add this hook. It fires once per death; M counts tonight's kills with it.
- **Zip ties:** "Tie up" (hold E 1.5 s) on a person who is knocked out, cowering in a corner, or
  frozen in fear within 5 studs. They're tied for the rest of the heist: they sit and can't call
  or move. It uses one zip tie (A's count attribute).
- Debug: `career residents`, `career guards`, `career cameras`, `career party panic`.

### K: cops

- **Pool:** 5 vehicles a night (see Decisions).
  - `Cops.dispatch(house, why)` returns false when nothing's left in the pool or every vehicle is
    already out.
  - Units leave from `out.PoliceStation.bays` when the station exists, else from `out.PoliceIn`.
- **Strong units** once an officer has died tonight: an armored SUV (`SwatSUV` model, or your
  own build), 4 officers with 10 HP, rifles (about 14 damage, tighter aim) and helmets. They
  drive to the wanted player's last known position and hunt.
- **Pursuit:** "cops follow you anywhere until they lose sight of you".
  - Speed about 15 (a sprint is 20); they lose you about 4 s after losing sight.
  - Full stamina plus a sprint should shake them reliably. Tune with
    `Config`/`Career.Difficulty.StaminaSeconds` and your own constants.
- **Bullets reach players in cars.** Cops aim at the seated body.
- **The station** (`out.PoliceStation`): one officer at each of `house.posts` (8 since
  2026-12-13, 4 before) from the heist's start.
  - They're part of the station, not the pool: killing them doesn't use a vehicle.
  - Breaking in (the evidence room is locked with `Key_CareerEvidence`; lockpick or axe) makes
    them hostile. A camera sighting does too.
  - Station officers stay inside its `leash` unless they're pursuing someone who's wanted.
- **Attackable:** cops take hits from the bat, axe, guns, grenades and cars. Hitting a cop makes
  you wanted, and he and his partner fight back.
- **Gunshots and explosions** within 120 studs of an officer count as a call to that spot.
- Debug: `career cops`, `career pool`, `career wanted`, `career swat`.

### M: monsters

- **Outdoor creatures in Career** (outside only: woods, fields, dark streets; never inside lit
  buildings; they give up at lit thresholds as today). The user's list (2026-12-11):
  - by how common they are:
    1. **cave creeps** (groups; `CaveCreep` and `CaveCreepPale`);
    2. **grinners** (`ForestCreep`);
    3. **hall creeps**, **cultists** and **gnomes** (rarer);
    4. **Bigfoot** or **the teacher** (rarest);
  - **no ghost kids ("no screaming kids"), no rats, no bats**;
  - the existing woods dogs may stay as a minor kind;
  - Bigfoot comes in after the crew kills a grinner tonight, as in Night 1, at most one a night;
  - reuse Night 1's defs and behaviours (export them; don't change Night 1). Cultist and Gnome
    models exist in `CreatorStore.Enemies`; give them simple Minions defs of your own if there's
    no live def to reuse (check `backup/` read-only for the old Night 3 / Night 4 ones, and copy
    with a `-- (from ...)` note);
  - all of them are killable, as their defs already allow.
- **The body count drives it.**
  - Dead NPCs (residents, guests, guards, cops) and dead creatures **stay where they fell for the
    rest of the night**; nothing tidies them before 7 AM.
  - The more people the crew kills tonight, the more monsters come out: a spawn rate and an
    at-once cap that rise with tonight's kill count (count it from `Bystanders` deaths:
    agent P adds `Bystanders.onKilled(fn(model, by: Player?))`. Use it when it exists, else
    poll `Bystanders.isDead` over `Bystanders.roots()` every couple of seconds; don't edit
    Bystanders yourself),
    plus a little with the hour and the crew size. The cap is about 16 at once.
  - Calibration (the user: "if I massacred an entire party, I'd better be prepared to see
    monsters semi-often"):
    - 0 kills: an encounter (a creep group, a grinner) every 4–5 minutes or so, near the dark
      edges;
    - about 5 kills: every 2 minutes;
    - 15 or more kills (a whole party): every 45–60 s, closer in, along the streets too.
  - The teacher isn't a fixed late-night wake-up any more. He's a rare roll, likelier with more
    kills: one appearance a night at most, never before midnight.
- **The teacher is killable in Career.** Add an optional profile field to `server/Monster.luau`:
  `killable = { health = 40 }`.
  - Gun hits do the gun's minion damage. The bat does 1, the axe 2. Fire does 0.8/s while
    burning. Grenades use the falloff above.
  - His Down and stun still happen as today.
  - At 0 he dies: TeacherRig's ragdoll collapse, and he stays down (no rise). The body stays.
    He's out for the rest of the heist and comes back next heist.
  - Nights without `killable` are untouched: **Night 1 never changes**.
  - Low death groan only (deep voice, no text).
- Debug: `career creatures`, `career spawn <Kind>`, `career kills <n>` (fake tonight's body count), `career teacher hp|kill|call`.

### A: core, the board, saves

- **Gear catalogue** in `shared/Nights/Career.luau` key `Gear` (ids, names, descriptions, prices,
  kinds):

  | id | kind | attribute | price | notes |
  |---|---|---|---|---|
  | `Lockpick` | ability | `CareerTool_Lockpick` | 250 | no slot |
  | `WindowCutter` | tool | `CareerTool_WindowCutter` | 300 | |
  | `Blowtorch` | tool | `CareerTool_Blowtorch` | 450 | |
  | `Axe` | tool, hotbar | `CareerTool_Axe` | 350 | |
  | `Grenade` | consumable, hotbar | `CareerCount_Grenade` | 3 for 120 | cap 9 |
  | `ZipTie` | consumable | `CareerCount_ZipTie` | 5 for 50 | cap 20 |

  - Bring toggles: `CareerKit_<Id>` (true by default once owned).
  - `kitSlots(player)` counts brought tools that aren't abilities, plus one for each consumable
    pack you have (2026-12-12: just a count now, no bag room).
  - The Bag upgrade gets 6 levels (+2 each: 8 slots up to 20).
  - Weapons (pistol, AK, flamethrower, napalm launcher) also show on the board, using the existing `Gun.buy` /
    `BuyGear` path.
  - Every attribute here is **saved** (Data's Career record, next to the upgrade levels).
- **Hotbar.** `Items` entries in `shared/Nights/Career.luau` for `CareerAxe` and `CareerGrenade`
  (using `Attr` to point at the attributes above), shown **only during Career**: gate them in
  `client/UI/Hotbar.luau`. They need realistic icons (the lead makes them; use
  `Config.IconImages[id]` when it's set).
  - C registers their uses (`Items.registerUse`) and props (`Items.registerProp`).
- **The board UI** (client `Career/Session`): a Gear section and a Weapons section next to the
  upgrades. Quiet off-white Oswald, no big red text.
- **Consumables are spent** with `Shared.Nights.Career.spend(player, id, n)` on the server: a
  helper in A's `Upgrades.luau`, exposed as `Game.CareerGear` = `{ has, count, spend, give }`.
  C, P and K call those.
- **Lighting** belongs to T. A just keeps `Session` and the clock right.
- **Wiring:** `Career/init.luau` loads every new part module that exports the usual hooks, in
  this order: Loot, Storage, Handling, Tools, Grenades, Residents, Party, Guards, Cameras,
  ZipTies, Cops, Police, Monsters, Creatures. A heist start calls each module's `start(out)`, and
  7 AM calls each one's `clear()` / `stop()`, so new parts only need those hooks.
- Debug: `career gear all` (gives every tool and full packs), `career gear reset`.

## As built (phase 2, A)

**Gear attributes** (player, written by the server, replicated, saved):
- `CareerTool_<Id>` = true once an ability or a tool is yours (`Lockpick`, `Crowbar`,
  `WindowCutter`, `Blowtorch`, `Axe`).
- `CareerCount_<Id>` = how many of a consumable (`Grenade` cap 9, `ZipTie` cap 20, `Medkit` cap
  3); nil at 0.
- `CareerKit_<Id>` = a tool's "Bring tonight" toggle (Crowbar, WindowCutter, Blowtorch, Axe): `false` means
  left at base; true or nil means brought. Buying sets it true. The lockpick has none, and nor do
  consumables: a pack is always on you while you have any.
- The catalogue is `Shared.Nights.Career.Gear`: `{ id, kind = "ability"|"tool"|"consumable", name,
  desc, price, pack?, cap?, hotbar? }`. `GearById[id]` looks one up.

**Pure helpers** in `Shared.Nights.Career` (attributes only, no requires; client or server):
- `count(p, id)`, `owns(p, id)`, and `brings(p, id)` (alias `has`): yours and on you tonight.
- `kitSlots(p)`: how many things `kitList` lists (no bag room since 2026-12-12).
- `kitList(p)`: `{ { id, name, count? } }` in catalogue order, for the inventory's KIT list.
- `kitAttrs()`: every attribute `kitSlots` and `bagSize` read. Watch these to keep `BagKit` and
  `BagSize` fresh.
- `toolAttr(id)` / `countAttr(id)` / `kitAttr(id)` give the attribute names.
- `spend(p, id, n?) -> boolean` and `give(p, id, n?) -> number` write attributes, so they're
  server only.

**Server API**: `Game.CareerGear`, set in `Upgrades.init` before any part's `init`:
- `has(p, id)`, `count(p, id)`;
- `spend(p, id, n?) -> boolean` (false and nothing spent when you're short; consumables only);
- `give(p, id, n?) -> number` (n defaults to a pack, clamped to the cap; a tool becomes yours and
  brought; returns how many went in);
- plus `owns`, `kitSlots` and `def(id)`.

**Bag**: 6 Bag levels (+2 each: prices 120, 260, 480, 850, 1400, 2200). C's `Storage.bagSize`
is `Shared.bagSize`: 8 + 2 a level, loot only (2026-12-12).

**Hotbar**: `Items.CareerAxe`, `Items.CareerGrenade` and `Items.CareerMedkit` in
`Shared.Nights.Career`.
- Axe: Attr `CareerTool_Axe`, `Kit = "CareerKit_Axe"`, `Use`, `Swing`, Cooldown 0.3 a tap, Hold 0.5
  held (2026-12-13, was 0.55: "Weapon input" below).
- Grenade: Attr `CareerCount_Grenade`, `Use`, Cooldown 1. The hotbar fires `Use` on the press; C's
  hold-to-aim can take the click first through `Hotbar.intercept`.
- Medkit: Attr `CareerCount_Medkit`, `Use`, Cooldown 1 (K's Wounds registers the use).
- `Only = "Career"`: `Config.itemInReach(player, item, mode)` hides an item outside a Career round
  (Night 1 and the lobby). `Kit` hides it while it's left at base.
- `UI/Hotbar` and `server/Items` (`has`, plus a re-equip on the Kit attribute) check it. Items
  without `Only` or `Kit` take the old path unchanged.
- Icons: `Config.IconImages["Career" .. id]` for the gear and the upgrades (CareerAxe,
  CareerGrenade, CareerMedkit, CareerLockpick, CareerCrowbar, CareerBlowtorch, CareerWindowCutter,
  CareerZipTie, CareerArmor). An entry without one shows its name in the picture's place.

**The store** is the shop computer's website; see "As built (phase 2b, A)" below. Its requests
(`"Drive"`): `{ career = "Upgrade", id }`, `{ career = "Gear", id }` (buy the tool or the next
pack), `{ career = "Kit", id, on }` and `{ career = "LogOff" }`.

**Save format.** Data's `Career` record:

```lua
Career = { Speed = 2, Bag = 3, Stamina = 1, Lives = 1, Armor = 2,   -- levels (absent = 0)
           Tools = { Lockpick = true, Axe = true },        -- owned abilities/tools
           Counts = { Grenade = 3, ZipTie = 10 },          -- consumables (absent = 0)
           Kit = { Axe = false } }                         -- tools left at base (absent = brought)
```

- Loading a record without `Tools` / `Counts` / `Kit` gives no gear.
- The save's change key includes every gear field.
- Gear buys save at once. Toggles and spends ride the autosave and the save on leaving.

**Wiring** (`init.luau` `PARTS`, in this order): Neighborhood, Loot, Storage, Handling, Tools,
Grenades, Residents, Party, Wounds, Guards, Cameras, ZipTies, Cops, Police, Monsters, Creatures.
All hooks are optional and pcall'd.
- **Heist start:** `Neighborhood.resetDoors()`, then for each part in order: its phase-1 name if
  it has one (`Loot.spawnHeist(out)`, `Residents.spawn(out)`), then `start(out)` if that's a
  different function.
- **7 AM:** `Storage.truckItems()`, `endHeist()` and `clearTruck()` first. Then for each part:
  `Loot.clearHeist()` (Loot only), `clear()`, then `stop()` (each distinct function once). Then
  `Minions.clear()` and the teacher's respawn.
- **Session end:** the same without `stop`, then `Night.stop` runs every part's `stop()`. So
  `clear` and `stop` must be safe to call twice.
- The fixed teacher activation after `MonsterActivateDelay` is unchanged. M's Monsters keeps him
  away until it decides.

**Debug**: `night career gear all` gives every tool (brought) and full packs. `gear reset` takes
it all away. `gear` alone lists what you have and how many things are in the kit.

# Phase 2b: additions (2026-12-11, later the same day)

The user's later asks, condensed:
- "the catalog of stuff and player upgrades you can buy at the base ... your character gets on
  a computer, and it's like he's ordering these from online";
- "for cop and security guard aim, it'd probably have some success rate of like 30 percent ...
  you can only tank like one bullet ... if you're down and alone that's it, if you have a
  teammate with you, they can buy a medkit and use it to revive you, alternatively you can buy
  bulletproof armor and upgrades for it, that can protect you from 1 bullet and scaling up";
- "an abandoned scary house you can break in, but this one requires a crowbar or something,
  because it has boarded up windows and doors, and inside is full of monsters";
- the car crash sound at speed stays (the lead did that in FreeCar: a body, a creature or a shop
  window hit at speed plays the full crash, at most one every 0.35 s).

### A: the computer (the shop is a website)

- **The board becomes a computer** on a desk in the base: a monitor, keyboard, mouse and an
  office chair. Use a CreatorStore model if one fits, else build it from parts.
  - Prompt "Use computer" (hold E 0.5 s). The camera eases onto the screen over about 0.6 s:
    the player sits on the chair, or stands at the desk.
  - The shop UI reads as **a web store in a browser window**:
    - an address bar with a made-up generic URL, no real brand;
    - the site header, then the existing UPGRADES / GEAR / WEAPONS as the site's sections;
    - item cards with a picture, a price and ORDER.
  - Ordering: "Order placed" (quiet), then the item is yours at once, as now. Optional flavor:
    a cardboard parcel appears by the base door.
  - "Log off" or Esc or walking away closes it.
  - While at the computer, **clicks must not leak**: no flashlight toggle and no swings.
    `client/Controls.inScene()` and `UI/Hotbar` already early-return during scenes. Make
    `inScene` also true while a player attribute `AtComputer` is set. You may make that small
    edit in `client/Controls.luau`.
- **New catalogue entries:**

  | id | kind | attribute | price | notes |
  |---|---|---|---|---|
  | `Crowbar` | tool | `CareerTool_Crowbar` | 200 | 1 slot; pries boards (C) |
  | `Medkit` | consumable, hotbar | `CareerCount_Medkit` | 1 for 150 | cap 3 |
  | Armor | **upgrade** `Armor`, 5 levels | player attr `CareerArmorLevel` (0–5) | 300, 600, 1000, 1600, 2400 | level n stops n bullets a heist |

  - Hotbar entries: `Items.CareerMedkit` (Attr `CareerCount_Medkit`, `Only = "Career"`).
    `CareerCrowbar` is not on the hotbar (a prompt tool, like the blowtorch).
  - Icons: `Config.IconImages.CareerMedkit`, `CareerArmor`, `CareerCrowbar`. The lead uploads
    them.
  - All of it saved (the Career record), as with the rest.

### K: wounds (new `Career/Wounds.luau`; cops and guards both use it)

- **Aim.** `Wounds.hitChance(from: Vector3, player, shooter: "Police" | "Swat" | "Guard")`:
  - base 0.30 (Swat 0.36);
  - ×1.3 within 15 studs (never above 0.45), ×0.6 beyond 70 studs;
  - ×0.7 sprinting;
  - a seated driver or passenger gets no discount: "you're not safe in your car".
  - Shooters roll it, then call `Wounds.shot` on a hit. K's `Cops.fire` and P's guards both
    use it (replacing their own hit maths).
- **`Wounds.shot(player, from, cause)`**, in order:
  1. **Armor:** a player attribute `CareerArmor` (plates left tonight) above 0 loses one. A dull
     thunk and a short hit on the screen edge; no health lost.
  2. **First unarmored hit → Wounded:** health to 35% of max; attribute `CareerWounded = true`;
     no natural regeneration while wounded; a slow dark-red edge pulse on the client.
  3. **Second → Downed:** attribute `CareerDowned = true`; health held at 1. Can't stand: a slow
     crawl (WalkSpeed about 3), no tools or items, can't drive (get out of the seat).
     - **Bleed-out:** 40 s, then death.
     - **"If you're down and alone that's it":** if nobody else in the heist is alive and not
       downed, death at once.
     - The last one standing going down kills everyone downed.
     - Death goes through Round's lives as any death (with `DeathCause`).
- **Revive.**
  - A teammate with a medkit holds E 5 s on a downed player ("Patch up", the prompt on the downed
    body; `Needs`-style "You need a MEDKIT" when they have none). That spends 1
    (`Game.CareerGear.spend(p, "Medkit")`).
  - The downed player is back on their feet, `CareerWounded` (one more hit downs them again),
    health 50%.
- **Self-use** (solo play): using the hotbar medkit while wounded and not downed takes 3 s
  standing still. It clears `CareerWounded` and restores full health.
- **Heist start:** `CareerArmor = CareerArmorLevel` (A's saved upgrade level). Clear everything
  at the heist's end, on death and at respawn.
- **Client:** new `client/Nights/Career/Wounds.luau`:
  - small shield pips by the lives hearts, one per plate left;
  - the wounded pulse;
  - downed: the screen dims and greys, and one quiet line in off-white Oswald, "Bleeding out",
    with a thin bar. No big red text.
- Monster grabs, cuffs, falls and the rest are unchanged.
- Debug: `career wound`, `career down`, `career armor <n>`.

### L + T + C + M: the abandoned house

- **T** reserves an `Abandoned` plot (90 × 70) at the town's edge, at the end of a dead-end
  lane off the road graph.
  - The lane stays lit up to its last stretch. Near the house, one dead or flickering street
    light only: it must look wrong from the road.
  - `Landmarks.build` gets it in `plots`.
- **L** builds it (new `Neighborhood/Abandoned.luau`):
  - a big two-storey decrepit house with a cellar;
  - an overgrown yard, a dead tree, a sagging fence and a collapsed porch corner;
  - **every door and ground-floor window boarded**. Upper windows are boarded or broken.
- **The boards.**
  - Each set of boards is a model tagged `CareerBoards`, with attr `HouseId`, covering a door or
    window gap. It's solid until pried.
  - The house entry: `kind = "Abandoned"`, `tier = 4` (old valuables: antiques, an old jewelry
    box, silver, cash in a tin, a painting, a cellar safe), no residents, no cameras, no
    guards, no `corners`.
  - It has `monsterSpots = { CFrame }` (10–12 across its rooms, cellar and attic) and
    `leash = { center, radius }` (the house).
  - Inside it's unlit except moonlight through gaps: dust, sheeted furniture, a collapsed stair
    section you climb round. Nothing floats.
- **C:**
  - The crowbar pries boards: hold E 2.5 s ("Pry the boards", `Needs` "You need a CROWBAR").
    Loud-ish creaks, `Noise` about 60. The boards drop to the floor and the gap opens.
  - The axe chops them too: 4 s, much louder.
  - Nothing else opens them; not a grenade either, so the house stays a crowbar job.
- **M:**
  - The house is **full of monsters** from the heist's start: at the `monsterSpots`, about 9–12
    of cave creeps, pale creeps, hall creeps, grinners and a cultist or two.
  - They're dormant (idle, out of sight) until someone's inside or the boards come off.
  - They stay inside the house's `leash`. The "no more after 6 AM" rule is for new outdoor
    encounters only; these are already there.
  - Bodies stay. They don't count towards the kill-driven outdoor rate (that's people only).
- Debug: `career abandoned` (teleports you to its lane).

## As built (phase 2b, A)

**The shop computer** (server `Career/Base`, client `Career/Session`):
- A desk against the site office's yard wall: a monitor (its screen part is `ShopScreen`, showing
  the site's home page), a keyboard, a mouse, a clamp lamp and an office chair pushed back.
  - `CreatorStore.Career.OfficeDesk` and `CreatorStore.Career.OfficeChair` replace the plain
    desk and chair when they exist. The monitor stays a build of its own.
  - `Base.screen()` returns the screen part.
- The prompt is "Use computer" (hold E 0.5 s, 7 studs), in Base phase only.
  - The server sets player attribute `AtComputer` and fires `"CareerShop"`.
  - It clears the attribute on `{ career = "LogOff" }`, more than 14 studs from the screen,
    death, leaving Base phase, or the session's end.
- `client/Controls.inScene()` is also true while `AtComputer` is set, so clicks and F don't
  leak.
- The client eases the camera onto the screen over 0.6 s (Scriptable; it eases back and returns
  to Custom on close) and hides the prompt locally.
- The store appears as a browser window over the screen:
  - a tab, `‹ ›`, and an address bar reading `https://lateshift-supply.example/<section>/<item>`
    (the reserved `.example` domain: no real site);
  - the site "LATE SHIFT SUPPLY", its tagline and your account balance;
  - nav UPGRADES · GEAR · WEAPONS · PRANKS. Each section is a list on the left and the picked
    item's page on the right (2026-12-12; it was a grid of cards):
    - a row has a thumbnail, the name, a status line ("Level 1 of 3", "Yours till it's lost",
      "Have 5 / 20", "Owned · bringing tonight" or "Owned · left at base") and the price, dimmed when you
      can't pay it, or the state (`Owned`, `Maxed`, `Full`, `Locked`);
    - a click picks it; the section's first item is picked until then. The picked row is lit,
      with a line down its edge and a thin ring round it;
    - keys (2026-12-13): up / down move the picked row (the list scrolls to it), left / right
      change the section, Enter or keypad Enter orders the picked item as its ORDER button does.
      See "Hotbar pages and the store's keys and text" at the end;
    - the page shows the picture large, the name, the line about it, the status (or the
      "Bring tonight" box for an owned tool or gun), and a till: `PRICE` (`PRICE FOR 5` for a
      pack), how short you are, and `ORDER` / `ORDER 5`. When there's nothing to order, the state
      takes the price's place and ORDER is hidden;
  - a footer with the loot bag's slots ("Loot bag: 8 slots."), and a quiet "Order placed ·
    <name>" once the money goes.
- It closes on LOG OFF, Esc (also the game menu opening), Backspace, moving more than 3.5 studs
  from where you stood, going down, a fade, or leaving Base phase.
- No parcel flavor yet.

**New catalogue entries:**
- `Crowbar`: a tool, `CareerTool_Crowbar` (and `CareerKit_Crowbar`), 200 coins, not on the
  hotbar.
- `Medkit`: a consumable, `CareerCount_Medkit`, 1 for 150, cap 3, hotbar `Items.CareerMedkit`
  (`Only = "Career"`).
- The `Armor` upgrade: 5 levels (300, 600, 1000, 1600, 2400).
  - Its level is player attr **`CareerArmorLevel`**, through the upgrade's `attr` field:
    `Shared.Nights.Career.upgradeAttr(id)` gives each upgrade's attribute.
  - `Upgrades.apply` keeps it a number 0–5 while a session runs.
  - It's saved as `Career.Armor`. Data now takes its upgrade list from
    `Shared.Nights.Career.Upgrades`.

## As built (phase 2, P)

**Files:** server `Career/Residents`, `Guards`, `Cameras`, `Party` and `ZipTies` (new except
Residents); client `Career/People`; small additions to `server/Bystanders`; P's sounds in
`Shared.Nights.Career` Sounds (`CareerParty1/2`, `CareerYell1/2`, `CareerZip`, `CareerSpark`).

**Bystanders (additive):**
- `Bystanders.onKilled(fn(model, by: Player?))` fires once per death (the shooter, the bomber or
  the driver as `by`).
- `Bystanders.setScripted(model, on)` hands a body to its own AI or back to the wander.
- Spawn opt `quiet = true`, the default for every `"Career..."` group: a bonk is a body-fall
  thud. No "BONK!" pop text, no slap, no feed line.

**Residents** (`Residents.kit` is the shared toolbox Guards, Cameras, Party and ZipTies use:
sight, walking, leash, poses, voice, hit checks):
- States: Calm, Return, Flee, Cower (crouched in a corner, maybe dialing), Frozen (hands up:
  gun or axe out within 5 studs), Out, Tied, Dead.
- The cry is TTS only. They flee to the corner farthest from you on that floor, and 5 s later
  the call goes through (`Cops.dispatch(house, "911")`), unless they're knocked out, killed,
  tied, frozen or hit by a thrown thing (the phone drops). A house calls once per 40 s.
  Housemates within 34 studs hear the cry.
- Body attributes: `Resident` = house id, `Role` = `"resident"` | `"guest"`, `PhoneUp`,
  `DialAt`.
- API:
  - `houseAt(pos)`, `litHouseAt(pos)` (M: lit, lived-in, not Abandoned)
  - `peopleOf(house)`, `stateOf(model)`, `homeOf(model)`, `isRuined(house)`
  - `scatter(house, at?, by?, why?)`, `calmHouse(house)`
  - `onScatter(fn(house, by, why))`, `onAttacked(fn(house, by, model, how))`

**Party:** a speaker per party (a `CareerSpeaker` from the map, `CreatorStore.Career.PartySpeaker`,
or a plain cabinet). Its attributes are `Music`, `MusicT0`, `Playing`, `Broken` and `HouseId`;
the clients play it positionally and muffled through walls.
- Guests dance (classic R15 emotes) or face each other.
- It panics on a gunshot within 70 studs, a blast within 120, glass within 35, an axe within
  30, a guest downed in view, a weapon seen or a broken speaker. Then the music cuts, there are
  up to 5 screams, guests scatter and 2–3 of them dial.
- The music comes back after 150 s if nobody died and nobody is near.
- API: `Party.panic(house?, at?, by?, why?)`, `Party.breakSpeaker(part, by?)`.

**Guards:**
- Counts and routes come from `guardRoutes`; the fallback is TechShop 2, Rich 1–2, Mansion
  5–6. They stay inside the leash.
- He watches for 4 s, then radios (`Cops.dispatch(house, "guard")`, with one more radio per 60 s).
- He fights when you're armed (gun within 30 studs, melee within 10) on the grounds, or once
  you hurt anyone.
- He fires about once a second up to 90 studs, through car glass. He uses `Wounds.hitChance(...,
  "Guard")` and `Wounds.shot(..., "Shot by a guard")`; without Wounds, a 30% roll and 10
  damage.
- He never shoots or chases the downed.
- He takes 4 hits; a bat or axe puts him out for 20 s. Body attributes: `Guard`, `GuardState`.
- API: `Guards.alert(house, pos, player?, why?) -> number sent`, `Guards.attacked(house, by?,
  pos?)`, `Guards.has(house)`.

**Cameras:**
- Each camera is a `house.cameras` part or a `CareerCamera`-tagged part, its head anchored.
- The sweep is a shared clock (`SweepBase`, `SweepT0`, `SweepPeriod`, `SweepAngle`); clients
  rotate the head and run the LED (`Spotting`, `Broken`).
- Seeing you is 45 studs in a 50° cone, ×0.45 crouched in the dark and ×1.15 with your light
  on. After 1 s it calls `Guards.alert`; with no guards there (Police), it calls
  `Cops.cameraAlert(house, pos, player)` if K adds it, else `Police.cameraAlert`, else
  `Cops.alert(pos, player)`.
- A camera breaks from a gun, a bat or axe, a throw at 16+ studs/s, or a blast within 12 studs.
- API: `Cameras.breakCamera(part, by?)`, `Cameras.isBroken(part)`.

**Zip ties:**
- `ZipTies.register(model, { canTie = fn(model) -> bool, onTied = fn(model, by) })` gives
  anyone the "Tie up" prompt (hold E 1.5 s, 5 studs). It spends `CareerGear.spend(p, "ZipTie")`,
  falling back to the `CareerCount_ZipTie` attribute, and the prompt is hidden without ties.
- Tied people sit on the floor all heist (attribute `Tied`).
- K can register cops too. Also `ZipTies.isTied(model)`, and `ZipTies.tie(model, by?)` (free).

**Hits on gadgets:** Gun has no world-hit hook, so clients report hits on cameras and speakers
as `Drive {career = "PHit", part, how = "gun" | "melee"}`. The server checks for a recent
gunshot or an equipped melee tool, the range and the line of sight.

**Debug:**
- `career residents [spawn|scare|calm]`
- `career guards [spawn|hostile|calm]`
- `career cameras [break|fix]`
- `career party [panic|resume]`
- `career ties <n>`

## As built (phase 2, K)

**Files:**
- `server/Nights/Career/Cops.luau`: the police.
- `server/Nights/Career/Police.luau`: cars and uniforms only. It has no part hooks, so loading
  it as a part does nothing.
- `server/Nights/Career/Wounds.luau`: what rounds do to survivors.
- `client/Nights/Career/Cops.luau`: the car drive smoothing, light bar, siren, engine, shot
  sounds, radio chatter and the cuff bar.
- `client/Nights/Career/Wounds.luau`: plates, wounds and the downed screen.

People.luau's old `CareerCruiser` and cuff code no longer fires: cars carry the new
`CareerPoliceCar` tag, and K's client file handles the `"CareerCops"` events.

**The pool:**
- `POOL` = 5 vehicles a night, each with a persistent crew. A car that leaves and comes back is
  the same slot; its dead stay dead.
- A dispatch takes a home vehicle with a live crew, then a fresh one. It fails once every crew is
  dead or out.
- After any officer dies, dispatches are strong units while the pool has one. A strong unit is
  an SUV (a bay cruiser swaps for it only when nobody is within 150 studs) with 4 Tactical
  officers: 10 HP, rifles, the "Swat" hit chance.
- Strong units drive to the wanted's freshest `lastKnown`, hunt for 80 s, and redeploy (up to 3
  times) to news more than 220 studs off.

**The station:**
- With `out.PoliceStation`, cars park nose-out in `bays` from the heist's start, leave through
  `exit` (or 16 studs ahead of the bay) and back into the bay on return. The response is 9–15 s.
- Without a station, cars come and go via `PoliceIn`, with a 16–26 s response.
- Posted officers (`house.posts`, outside the pool) turn hostile on any of:
  - someone seen inside;
  - the evidence door unlocked, opened or broken;
  - glass, an axe, a torch, a shot or a blast on the grounds;
  - `Cops.alarm` / `Cops.cameraAlert`.
  Hostile posted officers call one car out after 6 s and stay inside the leash unless pursuing
  someone wanted.

**Pursuit and sight:**
- Pursue speed 15 (a sprint is 20); sight is 72, 58 once chasing.
- They lose you 4 s after losing sight, then hunt your last spot.
- Seated players are seen. Shots ignore the car, so the body inside takes the round.
- Cuffs: 1.2 s within 3 studs, broken past 5; never while you're seated. Being cuffed counts as
  a catch (lives as usual, and the bag drops).
- The downed are cuffed, never shot.

**Hurting officers:**
- Damage: Gun / Flame 1, bat 1, axe 1 per C's `Bystanders.shot` call (2 a swing), run-over
  floor(speed / 5), blast 3.
- A blast with no reach kills within 7 studs and hurts within 14.
- Whoever hurts an officer is wanted for the rest of the heist.
- A gunshot or explosion within 120 studs of an officer is a call to that spot.
- Bodies stay all night.

**Wounds:**
- `Wounds.hitChance(from, player, "Police"|"Swat"|"Guard")`: 0.30 / 0.36 / 0.30. Within 15
  studs it's ×1.3 (capped at 0.45); past 70 studs ×0.6; sprinting ×0.7. Seated players get no
  discount.
- `Wounds.shot(player, from?, cause?)` returns `"Armor"`, `"Wounded"`, `"Downed"`, `"Dead"` or
  `"None"`:
  - an armor plate (`CareerArmor`) stops it;
  - otherwise you're Wounded: health is capped at 35% with no regen;
  - a second hit puts you Downed: health 1, `Ragdoll`, ejected from the car, crawling at speed 3,
    40 s until you bleed out (`CareerBleedAt`);
  - downed alone, or once nobody is left standing, you die;
  - a round into a downed player kills them.
- Revive: a "Patch up" prompt (hold 5 s, `Needs` = CareerMedkit) on the downed player's root
  spends a medkit and brings them back to 50% health, still wounded.
- Hotbar medkit: 3 s standing still clears the wound and restores full health.
- `start` sets `CareerArmor` = `CareerArmorLevel`; `clear` / `stop` are idempotent.
- P's guards can use either `require(script.Parent.Wounds)` (`kit.part`) or
  `Game.CareerWounds`, which is set at Wounds' init.
- If init.luau ever stops loading Wounds, Cops runs its hooks itself.

**APIs:**
- `Cops.dispatch(house | id | Vector3, why?)` and `Cops.alert(pos, player?)`
- `Cops.alarm(house, pos, player?)`, also exported as `Cops.cameraAlert`
- `Cops.hurt(model, dmg, by?, from?, cause?)`
- `Cops.isOfficer`, `isWanted`, `lastKnown`, `active`, `pool`, `describe`
- `Cops.onPlayerDied` / `onPlayerRespawned`
- Client events, `"CareerCops"`: `shot`, `radio`, `cuff`, `arrest`. `"CareerWounds"`: `plate`,
  `wounded`.

**Debug:** `career call [H1]` · `cops` · `pool` · `wanted [off|list]` · `swat` · `wound` ·
`down [test]` · `armor <n>`. 2026-12-13: `police` (what they have on you: cleared, the grace
left, wanted, last known, what last put them on you, officers and units after you) ·
`arrest [hot]` (the cuffs now, and `police` before and half a second after; `hot` first puts
everything on you) · `burn` (an old fire of yours hurts the nearest officer: held against you or
not) · `cleared [on|off]`.

# Phase 2c: cultists and the cell (2026-12-11, later still)

The user: "cultists will be in groups ... keep the monsters inside [the abandoned house], and the
cultists are on the outside, cultists may wander the sidewalks ... not aggressive, they will just
stare at you until you leave them, and they will stand still until you leave, if you attack them
then they will attack you, if they down you, they won't kill you ... you'll wake up teleported in
the basement of the abandoned house ... locked in a jail cell ... the key is within reach and you
have to grab it, from the cell, then you can unlock yourself out, getting killed by cultists
doesn't count as a death ... the cultists move fast ... maybe they can hold some kind of dagger".
Also: **the currency is dollars**. Every player-facing amount is written `$1,000` (`+$25`,
`3 for $120`). The word "coins" never shows. Internal names (`Coins` attributes, Data's `Coins`)
stay as they are: no save migration.

### M: cultists (Career only; Night 1 untouched)

- **Not in the abandoned house.** Its stock is creatures only (cave creeps, pale creeps, hall
  creeps, grinners).
- **Groups of 3–5** from the heist's start, 2–3 groups. They wander the town's sidewalks slowly
  (offset from `out.Road`) and its dark edges. They're not part of the kill-driven encounter
  rate.
- **Passive.** A player within about 35 studs and in sight: the whole group stops and turns to
  stare at the nearest one. They stand still until every player is beyond about 45 studs or out
  of sight for about 4 s, then wander on. No sounds, no text.
- **Provoked.** Any hit on a cultist makes its whole group hostile to whoever did it. That's the
  bat, axe, gun, grenade, fire or the car (the car still kills the one it hits).
  - They're fast: about 22 (a sprint is 20). They carry daggers (`CreatorStore.Career.Dagger`,
    else a primitive blade in the right hand), with a slash about once a second.
  - They give up after about 20 s out of sight, or 150 studs from where it started. Then they
    calm down and wander again.
  - They can't reach anyone seated in a car: they surround it and wait.
- **A cut.** `Wounds.cut(player, from)` (the lead added it) wounds on a first cut; plates don't
  stop blades. If it returns false (already wounded or down), they **take** you:
  - **no death, no life lost**, nothing in Round;
  - a fade to black, one quiet line ("You come to somewhere cold.");
  - you're moved to the abandoned house's cell (`house.cell.inside`), with
    `Wounds.heal(player, 0.6)`;
  - the bag drops where you fell (`Storage.dropBag`, as an arrest);
  - the cell is re-locked and its key put back on its hook.
  - Taken, the group calms and walks off.
- **The cell** (L builds it; `house.cell`):
  - Inside, a prompt on the key, "Reach for the key" (hold E 1.5 s), works from inside the bars.
    Then "Unlock" on the cell door from inside.
  - A teammate outside can take the key and open it too.
  - The door swings open on its hinge (CanCollide off).
  - The basement's creatures (2–3 of the house's stock, none within 12 studs of the cell door)
    stay dormant until the cell opens. Then the house is awake.
  - Two players taken share the cell (two wake spots).
- Cultist bodies stay. Killing cultists doesn't count as killing people (the encounter rate).

### L: the cell (in the abandoned house's cellar)

- An iron-barred cell of about 8 × 8 studs: a cot, a bucket, straw.
- A barred door model tagged `CareerCell` (attr `HouseId`), its pivot on the hinge side.
- The key on a nail or a small table **just outside the bars, about 3–4 studs from them, reachable
  from inside**. Use the `Key` CreatorStore model if one fits, else a small brass key.
- `house.cell = { inside = { CFrame, CFrame }, door = Model, key = BasePart }`.
- The cellar is dark but readable: one dim bulb or a lantern. Nothing floats.

## As built (phase 2, T)

Files: `Neighborhood/Layout.luau` (phase 2d: the plan for one seed, pure data),
`Neighborhood/init.luau` (builds the plan: terrain, roads, lights, houses, vacant lots, the park,
woods, plots, road graph), `Houses.luau` (templates, basements, cameras, floods, safes),
`Furniture.luau`, `Parts.luau` (`fit`, `weld`, colours), `client/Nights/Career/World.luau`
(grades, the unsteady lamp, the fountain loop). Local coordinates below: world = (4000, 0, 0) +
(x, y, z); ground ≈ 2 (`out.Ground`).

**The seed (phase 2d).**
- `Neighborhood.build(root, out, opts?)`: `opts.seed` is a number, or nil for a random one. The
  same seed gives the same town: Layout and every builder draw from `Random.new(seed)`, and each
  lot gets its own seed from it. `out.Seed` holds the seed, and so does the Neighborhood
  folder's `Seed` attr.
- `Neighborhood.destroy(root)` destroys `root.Neighborhood` and `root.Landmarks`. `build` calls
  it itself if a town is still there.
- `out` is refilled in place: `table.clear(out)` first, then every field. There's no module
  state: each build's working set is a local `Town` record.
- Each build fills the box's terrain again first: air over y 0..32, then the ground and the
  grass. Once `root.BaseCamp` exists, it leaves base camp's corner (x, z ≥ 580) alone
  (`Base.reground` redoes that corner).
- It yields after the terrain, after the lamps, after each house, after the park, and every 6
  woods columns.
- The print: `[Career] town seed N: <kind site, …> · shop <kind> · <counts>, park <feature>`,
  then the phase-2 parts/lights/times line.
- `out.Town = { seed, sites = { Mansion = "M2", … }, shop, roads = { names }, houses, vacant }`.

**Roads.**
- Always: Maple Loop (x ±280, z -220..200), Mill Road (z -10) and County Road 9 (east from
  (280, -10); the police come in at (925, -35)).
- Present when a site needs them, else at random when they're clear of the plots:
  - Main Street (z -10, x -280 → -520, with sidewalks), 70%;
  - Pine Court (x 0, north to a circle at (0, -410), r 30), 60%;
  - Elm Court (x 150, south to a circle at (150, 290), r 30), 35%;
  - Rail Street (x -520, south to a turnaround at (-520, 262)), 65%.
- The abandoned house's dead-end lane is one of three, each gravel at the end:
  - Hollow Lane (x -520 north, ending at (-520, -250));
  - Quarry Road (x 780, north off County Road 9, ending at (780, -318));
  - Rail Street's long run past the tracks (ending at (-520, 428)). The rails are cut where it
    crosses them, with a crossing sign each side.
- `out.Road` covers every road present: ring nodes at 0.6 r round each turning circle, and a
  road that leaves another between its nodes is joined to the two nearest.

**Sites** (`out.Town.sites`; Layout's `SITES`). Each landmark takes the first site, in shuffled
order, that fits with the others: the roads it needs clear of every plot, and the plots 8 apart.
After 40 tries it falls back to M1 P1 W1 S1 A1 G1 K2. Over 300 seeds there were 221 different
combinations. (z < 0 is north.)

| Landmark (size) | Sites |
|---|---|
| Mansion (180 × 160) | M1 beyond Pine Court's circle · M2 beyond Elm Court's · M3 County Rd 9 at x 810 |
| Police (120 × 90) | P1 County Rd 9 at x 630 · P2 the loop's east side at z 110, facing west · P3 Main St at x -440, south side |
| Apartments (70 × 50) | W1 Main St at x -410, south side · W2 Mill Rd at x -20, south side · W3 Rail St at z 160, west side |
| Shop (80 × 60) | S1 Main St at x -430, north side · S2 County Rd 9 at x 480 · S3 Mill Rd at x 140, north side |
| Abandoned (90 × 70) | A1 Hollow Lane's end · A2 Quarry Road's end · A3 Rail Street's long end |
| GasStation (76 × 54) | G1 County Rd 9 at x 340, south side · G2 Main St at x -340, north side · G3 Mill Rd at x -20, north side |
| Park (190 × 178) | K1 the loop's north block (x ±95, z -204..-26) · K2 its south block (z 6..186) |

**Plots** (`out.Plots`, also the `plots` argument): `Mansion`, `Police`, `Apartments`, `Shop`,
`Abandoned`, `GasStation`.
- Each: `cf` (ground centre, LookVector to the street), `size`, `curb` (on the near lane, facing
  along it; a ring node at the court sites), `ground`, `site`, `kind`, and
  `paint(x0, z0, x1, z1, material)` (terrain, in `cf`'s object space).
- `Shop.kind` = `Shop.variant` = TechShop | JewelryStore | Boutique, about a third each.
- Police also gets `mouth` (a CFrame on the front edge at plot-local x 33, the middle of
  PoliceStation's lot) and `exit` (the near lane at the mouth, heading along the plot's right,
  which is toward town on every site). The exit is a road-graph node joined to the two nearest.
- `Landmarks.build(root, out, plots)` runs if `Neighborhood.Landmarks` exists (FindFirstChild +
  pcall; a warn on failure), after `out.Road`/`out.Plots`, before the woods. Trees keep 4 studs
  off every plot. Only the Abandoned plot is pre-painted (weeds, bare earth).
- The park isn't a plot: T builds it.

**Houses** (16–20, ids H1.. in slot order; vacant lots are V1..). Layout has 35 slots along the
roads that can be present. They're filled in this order:
1. a Party house in about 80% of towns (party-tagged slots);
2. Rich 1–3: walled colonials on the rich-tagged slots (big lots outside the loop, Pine Court's
   stem);
3. Hood 2–5: bungalows, Rail Street's slots first;
4. 1–2 vacant lots;
5. Homes (ranch, cottage or farmhouse; 45% of ranches get a garage) up to the house count;
6. basements in 3–6 houses (farmhouses and colonials; Homes are rebuilt as farmhouses to make
   up the count).

Every lot must fit clear of the roads, the plots, the lay-by, the field, the rails, base camp
and the other lots.

Per lot:
- a colour, unique for its colour and type ("the faded blue bungalow");
- locks;
- at the Rich, 1–2 cameras and 1–2 guard beats, and a safe in the study (or in the basement,
  when there is one);
- how much of it is lit, a car, a fence, and on some ranches an office instead of the second
  bedroom;
- its own seed for its furniture and yard.

Per entry, beyond the contract (unchanged from phase 2):
- `rooms[i].floor` (-1 basement, 0 ground, 1 upstairs; basement rooms are named "basement …").
  Windows and inside boxes carry a `Floor` attr on the same scale.
- `leash`: the house + 5 for most; the walled lot at Rich; the house + back yard at Party.
- `guardRoutes`: world points on the ground.
- `corners`: 4 per room, world.
- `cameras`: heads tagged `CareerCamera`, attr `HouseId`, LookVector = view.
- `safes`: a Model tagged `CareerSafe`: PrimaryPart `Body`, a `Door` part with a `Hinge`
  attachment and attr `Hinge` (world CFrame), a `Loot` attachment in `Body`.
- `speakers` (Party: parts tagged `CareerSpeaker`) and `partyFloor = { center, size }` (Party).
- `doorStates`, `frame`, `porchLight`.

House models carry attr `HouseKind`. Rich fronts: a brick wall with pickets (not jumpable) and
an open iron gate; the side and back walls can be climbed. The party's guest cars stand on
Layout's `guestSpots`, which are clear of lamps, driveways and junctions.

**Vacant lots** (model `Vacant_V1`…, attr `Vacant`; not on `out.Houses`):
- weeds and bare earth, and a FOR SALE board at the front;
- 40% have an old slab with two pipe stubs;
- a tree or a stump, and one rock spot.

**The park** (folder `Neighborhood.Park`; `out.Park = { center, size, fountain, feature, site }`).
It fills K1 or K2.
- The fountain: a stone basin (16 rim blocks) of glass water (`FountainWater`, tagged
  `CareerFountain`, with a soft cool PointLight), a pedestal and bowl, and a small particle
  jet. If `Career/Fountain` is stocked it's used, and an unseen `FountainWater` part carries
  the tag.
- Paved (terrain Pavement): a plaza (r 18), a ring path (r 52), a path straight through between
  the two roads, and a path out to the corner feature.
- Mown lawn, and 4 round flower beds (soil, a stone curb, leaf clumps with flowers).
- 8 benches: 4 round the fountain and 4 on the ring facing out (`Career/ParkBench` if stocked).
- 5 bins (`TrashCan`).
- 9 lamps: iron posts with a lantern and one warm cone each (40 / 150° / 3.5). They're tagged
  `CareerStreetLight` and are on `out.StreetLights`.
- Up to 11 pines on the outer lawns (`Career/ParkTree` if stocked), and 3 hideable bushes in
  the corners.
- Low hedges (3.2 tall) with gaps at the path ends and halfway along each side.
- In one corner, 50/50: a gazebo (8 posts, rails, a stepped roof, a step up) or a playground
  (swing set, slide, seesaw, bark underfoot).
- About 300 parts and 10 lights. No loot spots, no people, no `out.Houses` entry; creatures and
  the wild ground may cross it.
- The sound: client/World loops `CareerFountain` from every `CareerFountain`-tagged part
  (Volume 0.6, InverseTapered, 8–60 studs). A new town's fountain gets its own.

**Lights.** Layout places them (`plan.lamps`).
- One shadowless sodium SpotLight per pole: 52 range, 125°, 4.5 (corners 58 / 140°).
- About every 48 studs on each road (56 on County Road 9), alternating sides. When something is
  in the way (a driveway mouth, a guest car, a sign, a frontage), the lamp shifts ±6 or ±12
  along the road or moves to the other side.
- None along a storefront or the gas station's forecourt, at the police lot's mouth or at the
  estate's gate: there's a lamp just past each front corner instead.
- Two at each junction (opposite corners when they're free). Two round most turning circles;
  none at the gravel ones.
- Every lamp is lit. The dead-end lane is lit up to its `darkAfter` (Hollow Lane 150, Quarry
  Road 170, Rail Street's long run 300). Past that it's dark, and one lamp near the end has attr
  `Unsteady`: the client stutters it every 2–6 s and lets it rest at 35–70 %.
- Over 300 seeds: 79–102 road lamps (avg 93). No point on a lit stretch of road is more than 44
  studs from a lamp. The park adds 9.
- House lights are as in phase 2: a porch light, warm lit-room glass and ceiling lights, Rich
  floods (2 each) and gate lamps, Party deck bulbs and the fire pit (`FlameLight`).
- Estimate: about 290 lights for the town with L's landmarks. The build prints exact counts.

**Grades** (World): STREET ambient 7.2, outdoor (4.2, 4.3, 4.7), exposure 0.32; WOODS 3.5 /
(2.6, 2.7, 3.1) / 0.18; INDOOR 2.9 / 0.06.
- The street grade (folder attr `Core`) is Layout's `plan.street`:
  - the loop ± 24 and the field side;
  - every lot (+6), every plot but the abandoned house's (+12), the park (+12), the paved courts;
  - each lit road's corridor (±30) up to its dark stretch.
- The abandoned house is in the woods grade.
- World reloads `Core` on a new Neighborhood folder or a new gs `CareerTownSeed` (R).

**Wild ground** (`out.Wilds`): 11 candidate circles, each shrunk to keep 8 off the lots, the
plots (but the abandoned house's) and the park, and dropped when too little is left.

**Parts.** Estimated 12–14k for the town: houses ~7–8k, the park ~300, the woods capped at
2,700 parts, the rest roads, lamps and extras. Each house is built a frame apart.

**CreatorStore.Career names tried** (primitive fallbacks otherwise):
- houses: `Safe` (used only if it has `Body` and `Door`), `SecurityCamera`, `PartySpeaker`,
  `DJTable`, `Sofa`, `Bed`, `Fridge`;
- the park (phase 2d): `Fountain`, `ParkBench`, `ParkTree`;
- the existing `OldCar`, `TrashCan`, `RustyDrum`.

**Checking it offline.** `Layout.luau` has no requires, so it runs in Lune over thousands of
seeds. The checks:
- every landmark is present, the counts are in range, and nothing overlaps;
- every lot is clear of the roads;
- no lamp stands in a lot or on the road, and no two lamps are within 9;
- exactly one unsteady lamp;
- no dark road point on a lit stretch.

`init.luau` was also smoke-tested in Lune with stubbed engine services: 80 seeds, a
same-seed rebuild with identical counts, `out` kept and cleared in place.

## As built (phase 2, C)

**Files.** Server `Career/Loot`, `Storage`, `Handling`, new `Tools` and `Grenades`; client
`Career/Carry`, `Bag`, new `Throw`. A small additive edit in `server/Search.luau` (below). Shared:
C's own Sounds entries and the `Grenades` numbers in `Shared.Nights.Career` (nothing else there).

**Loot** (70 kinds). The old 33, plus electronics (gaming PC, drone, smartwatch, VR headset,
graphics card, earbuds, monitor, projector, boxed phone), mansion pieces (gold bar, diamonds,
luxury watch, cash stack, statue, fine art, crystal bowl, candelabra), evidence (cash bag and evidence
box, premium-only; gold chain), hood (old radio, sneakers, burner phone, loose cash), party
(speaker, DJ deck, mirror ball) and the abandoned house's old valuables (antique clock, old jewelry
box, silver tea set, cash tin, old portrait, pocket watch, gramophone).
- `Loot.TIER` by house kind: Hood 0.5, Home / Apartment 1, Party 1.2, Rich 2, TechShop 2.5,
  Police 3, Abandoned 4, Mansion 5 (`house.tier` wins when set). Value = base × tier with spread,
  rounded to $5 above $100. Kinds have `places` (the house kinds they turn up in, 3 % elsewhere),
  `premium` (the slots they fill: `"safe"`, `"vault"`, `"evidence"`), `onlyPremium` and `boost`.
- Rooms whose name holds `vault` or `evidence` are filled (every spot) from the premium kinds.
- New: `Loot.pick(room?, houseKind?)`, `Loot.pickPremium(slot, houseKind?)`,
  `Loot.spawnPremium(slot, cf, { house, tier, kind })`, `Loot.entryFor(kind, tier?)`,
  `Loot.tierOf(house)`, `Loot.spawnAt(item, cf, { tier })`.
- Every player-facing amount reads `$1,000` (prompts, trunk and truck lines, the bag HUD).

**Storage.** `bagSize` = 8 + 2 × Bag level (2026-12-12; it was 6 + 2 × level less the kit). Gear
wrappers prefer `Game.CareerGear`, else the shared helpers, else the attributes:
`Storage.gearCount / hasGear / spendGear / giveGear / kitList / kitSlots`. The player attribute
`BagKit` (JSON `{ id, name, count? }`) mirrors the kit for the inventory; the bag refreshes when any
`CareerTool_` / `CareerCount_` / `CareerKit_` attribute changes.

**Tool prompts** (`CareerToolPrompt`; Tools and Handling make them, client Carry applies them).
Attributes: `Tool` (gear id), `Action`, `Hold`, `On`, `Need` (shown with no hold to whoever lacks
the tool: E gives the server's "You need a …" line), `Unless` (hidden from whoever has that tool),
`Over` (while it's yours, the other prompts on its part are out of reach, unless one `Needs` an
item you hold: your key wins; two Over prompts that are both yours both stay, either works). The
server always checks again.

**Tools** (`Career/Tools`).
- Doors (every `house.doors` / `doorStates`, except anything tagged `CareerCell` or inside a
  `CareerCell` model: M's cell gets nothing of ours). Nothing hands out `Key_Career*` keys, so
  the tools are the way in. Three grades:
  - **Wood:** "Pick the lock" (Lockpick, 4 s, no Noise, a faint ratchet only you hear) unlocks.
    The axe (2026-12-13): one hit and the door is smashed apart, not pushed through whole
    (`shatter` in Tools: the leaf in three to five planks broken in two or three lengths, each
    panel, rail and handle its own piece, a ragged stub left on the hinge side; every piece
    flies into the room away from the blow and lies where it fell after 5 s, anchored and not in
    anyone's way; the door's hidden and its prompt off till Search's reset), locked or unlocked,
    open or shut; it never just opens a door. A glass leaf goes in shards. A leaf that isn't a
    plain block still goes in one piece (`fling`). Noise `"Axe"` 90, `Forced = "axe"`, `Tools.onForced("door", ...,
    "axe")` as before. The door's own E (or a click on its prompt) with the axe in hand is the
    same blow: with a prompt in reach E is the prompt's, and it used to open the door. So is
    the start of a hold on "Pick the lock" or "Cut the lock" (never a vault's): put the axe
    away to open or pick a door quietly.
  - **Metal** (a Metal / DiamondPlate / CorrodedMetal leaf that isn't a vault: the police
    evidence room's, barred doors): the pick works but takes 8 s; or "Cut the lock" (Blowtorch,
    8 s, Need "You need a BLOWTORCH.", Noise `"Torch"` 70 every second). The axe takes these off
    their hinges in one hit too (2026-12-13, `AXE_BREAKS` in Tools: it rang off them before); at
    the station that trips the alarm, as an unlocked evidence door does.
  - **Vault** (model attr `Kind == "Vault"` or named `VaultDoor`: the mansion's): no pick; "Cut
    the lock" takes 15 s with Noise `"Torch"` 90 every second (the guards come). The axe rings
    off (the one door it doesn't break); grenades open no door.
  - Torched: unlocked and swung open, model attr `Forced = "torch"`. While torching, the door
    model is tagged `CareerTorchable` with `Torching` and `TorchAt` (the lock's world CFrame on
    your side), for client Throw's sparks.
- Safes (`CareerSafe` or `house.safes`; `Body`, `Door`, the door's `Hinge` attribute; loot spot =
  model attr `Inside`, else Body's attachment `Loot`, else an `Interior` part, else the floor in
  front): "Torch the safe" (Blowtorch, 6 s, Need "You need a BLOWTORCH."). While held, the safe's
  `Torching` attribute (client sparks + flicker), a hiss, Noise `"Torch"` 40 a second. Open: the
  door swings out about 105° and 2 + tier/2 (max 5) premium `"safe"` items appear in it. A grenade
  blows the door off instead in Rich / Mansion homes (or with `Blastable = true`). The axe only
  rings off steel. Model attr `Opened` = `"torch"` | `"blast"`.
- Boards (`CareerBoards`): "Pry the boards" (Crowbar, 2.5 s, Need "You need a CROWBAR.", a creak,
  Noise `"Pry"` 60) or "Chop the boards" (Axe, 4 s, `Unless` Crowbar, Noise `"Axe"` 110 every 0.7
  s; five swings do it too). The planks come loose (joints to the house off), drop toward you
  and settle after 4 s; model attr `Open`. Panes inside the boards' box (+1.5) are boarded
  (`Handling.setBoarded`): no breaking, cutting or climbing till they're off. Grenades never
  open boards. Everything is put back at a heist's start and at 7 AM.
- The axe (`CareerAxe`): 0.3 s a tap, 0.5 s held (2026-12-13, was 0.55; the server's floor is
  `AXE_COOLDOWN` 0.18), the blow lands 0.16 s after the click, nearest first among a
  door / boards / glass / safe / car along your look (8 studs) and a creature, the teacher, a
  person or a player in front (7). A car takes it as the bat's blow (2026-12-13: `Gun.carHit`, 12
  hp; a locked parked car's glass goes in, it's open and its alarm goes; never the one you're
  sitting in). Creatures take 2 (`Minions.damage`, `source = "Axe"`); the teacher
  `Monster.damage(model, 2, by, "Axe", from)`; police (`Officer`) two `Bystanders.shot`; anyone
  else `Bystanders.bonk` (never killed); a friend is knocked flat. A primitive held axe (a haft,
  a red head, a bright edge).
- API: `Tools.onForced(fn(what, model, house, by, how))` (`"door"` | `"safe"` | `"boards"`;
  `"pick"` | `"axe"` | `"torch"` | `"blast"` | `"pry"`), `Tools.safesNear(pos, r)`,
  `Tools.blowSafe(model, by, from) -> boolean`, `Tools.isLocked(doorModel)`.

**Search.luau** (additive): `Search.door` states also carry `prompt`, `part` (the leaf), `model`
and `unlock()`, and call `state.onReset()` (when set) at the end of their reset.

**Handling.** The window cutter ("Cut the glass", `Tool = "WindowCutter"`, 2.5 s, silent: the
pane's gone clean, attr `Cut`, then "Climb through" as for a broken one). `Handling.canCut`
(set by Tools), `cutWindow`, `setBoarded`, `panesNear(pos, r)`, `sweepPanes(from, to, vel, by)`,
`breakWindow(pane, by, push?, { quiet })`. Car smashes: `FreeCar.onSmash` → `Handling.carSmash`
breaks a `CarSmash` / `CareerWindow` pane along the car's velocity (`FreeCar.carOf(driver)`), the
glass only (FreeCar plays the crash).

**Grenades** (`Career/Grenades`, client `Career/Throw`). Hold click (R2) to aim: an arc of
beams and a ring where it first lands (panes skipped: it goes through glass). Release: "Drive"
`{ career = "Grenade", start, look }`; right-click / B cancels; on touch, tap Use to aim, tap
again to throw. The server checks it's out, you've one, you're on your feet and not seated, a
0.8 s cooldown, then spends one. A dense, springy ball (clanks on hard bounces); 2.5 s fuse.
- No `Explosion` instance at all (its stock sound is arcade, and nothing should break joints or
  be pushed by the engine). `"CareerBlast"` (pos, radius) to every client: flash, fireball, smoke,
  sparks, dust, the boom and the debris after, camera shake by distance.
- Damage as the contract; walls count: creatures and the teacher × 0.4, people's distance × 1.6,
  players × 0.4 (a third in a car). `DeathCause` "Caught in a blast"; the knock-down reads
  "Knocked flat by the blast." Noise `"Explosion"` 320 and `Cops.alert(pos, by)`.
- `Grenades.explode(pos, by)`, `Grenades.onExplode(fn(pos, by))`. A plain click without the aim
  (Items' use) throws it along your look.

**Bag HUD.** The loot bag's slots in a column on the right (2026-12-12; the kit's dim slots are
gone), and "Grenades 2 · Zip ties 3" bottom left when you've any.

**Sounds** (all ids already in the game): `CareerAxeDoor`, `CareerDoorBreak`, `CareerPick`,
`CareerTorch`, `CareerSafeOpen`, `CareerSafeBlown`, `CareerGlassCut`, `CareerClank`, `CareerPin`,
`CareerBlast`, `CareerBlastDebris`, `CareerPry`.

**Debug.** `career safe` (a test Rich safe in front of you), `career safe open | list`,
`career doors` (locked ones with their grade, nearest first), `career doors unlock`,
`career door [locked | unlocked | metal | vault]` (stands you in front of the nearest whole door of
that sort, the axe in hand; default locked), `career door info | hit` (what the nearest door is;
the axe's blow on it with no click), `career boards open | close`,
`career grenade [n]` (gives n, default 3), `career grenade boom` (one goes off 10 studs ahead).
`career smoke [n]` (gives n smoke bombs, default 2), `career smoke here` (a cloud 8 studs ahead).

**Phase 2d (C): glass that takes rounds, the smoke bomb.**
- **Rounds through glass.** `server/Gun.luau` got one additive hook: `Gun.glassHit(part, at,
  normal, shooter, dir) -> boolean`, asked in the shot's cast for each solid part it meets.
  Handling sets it (heist town only) to `Handling.shootWindow(pane, by, at, dir)`. The round
  makes a hole and goes on through the pane (it can still hit whoever's behind it).
  - Health (2026-12-13, was 2 / 6 / 3: "windows should shatter in 1-2 bullets"): a house window
    or a case lid (attr `Case`) 1; a `CarSmash` pane, or any of 30 sq studs or more, 2. Attr
    `GlassHealth` on a pane overrides it, never past 2.
  - Each round: a hole (an invisible plate through the pane, the lead's image on both faces,
    0.6 stud, a random turn, at most 14) and a tink (`CareerGlassHit`, pitched up).
  - At half health and below: the cracks image as Decals over both big faces, the pane's
    Transparency down 0.12 and its Color 25 % toward white (its own look saved). At 0 the usual
    shatter.
  - Still at once: a car at speed, a grenade's blast (every pane within 16), a thrown thing. The
    axe (`Handling.strikeWindow`) breaks a house window or a case at once; a two-round pane cracks
    right across at the first blow (Noise `"Glass"` 40) and goes at the second. The bat still
    doesn't touch glass (Items is not C's).
  - Holes and cracks are cleared when the pane breaks (the saved look is the clean one), at
    `resetWindows` (a heist's start) and at `rebuild` for panes that stay.
- **The smoke bomb.** Gear `SmokeBomb` (consumable, 2 for $100, cap 6, `CareerCount_SmokeBomb`)
  and hotbar item `CareerSmokeBomb` (`Only = "Career"`) in `shared/Nights/Career.luau`, after the
  grenade in `ItemOrder`; `Grenades.SmokeRadius = 18`, `SmokeTime = 25` there too.
  - Thrown like a grenade (the same arc; "Drive" `{ career = "Grenade", kind = "SmokeBomb" }`). A
    grey can; it goes off where it first lands (a hard bounce or at rest, after 0.3 s; 4 s in the
    air at most): a hiss (`CareerSmokeHiss`, up to 9 s), Noise `"Smoke"` 30.
  - The cloud: an invisible anchored part tagged `CareerSmoke` 2 studs above the spot (attrs
    `Radius`, `Time`, `Start` = server time), gone after `Time`. Client Throw grows a cloud there
    from two ParticleEmitters (volume-shaped, about 160 particles a cloud, shared out when more
    than three are up), swelling over 3 s, no new smoke for the last 8.5 s so it thins away.
  - Server: `Grenades.inSmoke(pos)`, `Grenades.smokeBetween(a, b)` (either end in a cloud or the
    segment through one). A cloud's radius grows from 20 % over 3 s and shrinks over its last
    5 s.
  - `Wounds.hitChance` × 0.2 (`SMOKE_MULT`) when `smokeBetween(shooter, target)`: cops and guards
    both go through it. `Cameras`' sight check returns unseen through smoke. Nothing else: ears
    still hear you.
  - The clouds and cans go at `clear` / `stop` / `start`.
- The pouch's count line (bottom left) adds "Smoke bombs n".

## As built (phase 2, M)

**Files.** `Career/Monsters.luau` (the director, the teacher, debug) and the new library
`Career/Creatures.luau` (the kinds, placement, the big one's brain, the abandoned house, its
cell, the cultists). Creatures has no part hooks, so Career/init calls nothing in it.

**Small engine edits** (additive; Night 1 behaves as before):
- **Monster:**
  - Profile `killable = { health, burn? }`, `onDeath(model, by)` and `stunStates`.
  - `Monster.damage(model, amount, by?, kind?, from?) -> (took, died)`. This is the call for
    the axe (2), grenades and anything else. Kind `"Car"` never hurts.
  - Also `Monster.killable(model?)`, `Monster.health(model?)` and `isDead`.
  - Guns do their minion damage (`Damage`, or `HeadDamage` on a head hit), and fire does 0.8 a
    second while he burns. Down and stun work as before.
  - At 0 his State becomes `"Dead"`. `Monster.models()` and `nearest()` skip him.
- **Minions:**
  - `Minions.addTarget(model, onHit)` and `removeTarget`. The bat reaches the teacher this way
    (inFront and damage), and only on a killable night.
  - New def fields:
    - `alias`: the Minion attribute, so `CareerBigfoot` reads as `Bigfoot` to the car and
      first-sight thoughts.
    - `carProof`: source `"Car"` does nothing.
    - `onBite(model, player) -> handled`.
- **TeacherRig:** `Dead` keeps him collapsed with no rise; the body is anchored 5 s later.
- **Night 1 exports:** `Night1/Creeps.def(Game)`, plus `Night1/Bigfoot.KILL`, `.TUNE` and
  `.REAR_ANIM`.
- **Shared/Nights/Career:** the `CareerCult*` and `CareerGnome*` sounds.

**Kinds** (all `Career*`, so Night 1's defs are never overwritten):
- **Creep:** Night 1's def, plain and pale bodies.
- **Grinner:** as phase 1. Quick since 2026-12-13: about its home at 10, trailing you at 19, coming
  for you at 24 (it was 5, 13, 17; your run is 20). See "The king, the shades, the walker" below.
- **Hall:** a beam pins it, then it slinks off and comes round.
- **Gnome:** moves only while unwatched.
- ~~**Dog:** as phase 1.~~ Cut 2026-12-11 (the user: no dogs as monsters).
- **Called:** the teacher's grinners. 9 health (×1.8), speed 26 (18.5 until 2026-12-13) and bolder.
- **Bigfoot:** Night 1's brain copied (charge, rear in a beam, creep calls capped 6 + 2 a
  survivor, second wind, KILL). It's carProof.
- **Cultist:** see below.
- **Brute** (the king), **Summoned**, **Shade**, **ShadeKin**, **Skinwalker** (2026-12-13): the
  night's fixtures and what they bring out. See "The king, the shades, the walker" below.

Every outdoor kind turns back at a lit house's door and the truck's back, and can't see in.
None is ever put out in the base camp (2026-12-13: "No monsters at the base camp" below).

**The encounters** (they count people killed only, via `Bystanders.onKilled`, else polling):
- **Rate:**
  - One every 270 s at 0 dead, 120 s at 5, 52 s at 15+, straight lines between, ±11%.
  - The first is at 70–130 s.
  - The distance goes from 105–200 studs to 55–120, clear of everyone by 85 down to 45.
  - Streets: 15% of placements at 5+ dead, 40% at 15+.
  - More of them come looking as the count rises (15% → 90%).
- **Table:** Creep 42 (2–3, +1 at 10+), Grinner 24 (1, sometimes 2 at 15+), Hall 12, Gnome 12
  (2–4, in yards). (Dog 8 cut 2026-12-11: no dogs.)
- **Cap:** 14 + 1 every two hours + 1 a survivor past the first (up to 3), at most 20. The house
  and the cultists aren't counted, nor the king, the original shades and the walkers (2026-12-13);
  what the king and a shade bring out is.
- **Linger:** after 240 s, one that's after nobody and is hidden from everyone within 160 studs
  goes.
- **06:00 on:** nothing new at all, no calls included. What's out keeps going.
- Bodies stay until 7 AM (`Minions.clear`).

**The big one** (as first built; Career's own numbers and what it calls now are under "Second playtest list", 2026-12-13)**:**
- It comes 20–40 s after the crew kills any grinner, once a night, near the killer (or anyone out
  on foot). It gives up after 180 s.
- A car into it: the car's thrown (FreeCar), then `Creatures.carHit` makes it rear up and roar.

**The teacher:**
- **The roll:** every 20 s from midnight to 05:40, at a chance of 0.6% + 0.4% per body (at most
  7%). That's about 1 night in 5 with nobody dead, 3 in 5 at 5 dead, 9 in 10 at 15.
- **Out:** 180–270 s, once a night. He walks the woods' edge and dark road toward the crew.
  At six (or when his time's up) he leaves once unseen.
- **Calling:** every 45–70 s (the first 25–40 s in) he stops, State `"Calling"` (stunnable),
  and growls low. 1–2 Called grinners come (+1 for a crew of 3+), capped at 3 + 1 a survivor
  past the first (at most 7) and by the overall cap. It stops when he dies or at six.
- **A car into him:** State `"Slash"` for 0.9 s, facing the car, with a growl (`FreeCar.onBigHit`).
- **Dead:** a deep groan and breath, and a thought ("He isn't getting up."). His body moves into
  `workspace.Minions`, so his dread effects stop, and it's cleared at 7 AM. The next heist's
  respawn brings him back.

**The abandoned house** (it skips quietly without `kind = "Abandoned"`):
- **Stock:** 9–12 house variants of creep, grinner and hall at shuffled `monsterSpots`, snapped
  to the floor. No cultists.
- **Dormant until:** someone's inside (within 16 studs, or 42 in sight), boards come off nearby
  (attr `Open`), there's a loud noise (Noise radius 50+) or one is hit.
- They're leashed to `house.leash`.
- **With `house.cell`:**
  - 2–3 on the cellar floor (12+ studs from the cell door; the rest of that floor stays empty)
    wait for the door.
  - Prompts: "Reach for the key" (1.5 s, 7 studs), then "Unlock" (0.6 s), which works from
    either side.
  - The door swings 100° on its pivot with CanCollide off. Then the cellar wakes.
  - Anyone inside the shut cell is ignored by the house.

**Cultists** (2c):
- **Groups:** 2–3 groups of 3–5 (always 3 for a crew of 3+), 1.5 s after the heist starts, out of
  sight. Odd groups walk the sidewalk (road graph, 14 off the centreline), the others the wild
  rims, in a loose file at 5.5.
- **Passive:**
  - They stare when someone's within 35 studs and in sight.
  - They walk on once everyone's past 45 studs (0.5 s) or out of sight for 4 s.
  - No sounds.
- **Provoked** (any hit or kill, the car too):
  - The group goes for the attacker only, at speed 22, with a dagger
    (`CreatorStore.Career.Dagger`, else a primitive blade).
  - Riders are ringed and waited out.
  - They give up after 20 s unseen or 150 studs from the start.
- **The bite** calls `Wounds.cut`. If that's false they take you:
  - a `CareerFade` with "You come to somewhere cold.";
  - the bag dropped;
  - into the cell, which is re-locked, with `Wounds.heal(p, 0.6)`.
  - Without a cell: "You come to. They're gone." where you fell.

**Debug** (`career …`):
- `creatures` / `monsters`: the full state.
- `spawn creep|grinner|called|hall|cultist|gnome|bigfoot|encounter|teacher`
- `kills <n>`
- `teacher hp|kill|call`
- `cultists [provoke]`
- `cell open|take|wake`
- 2026-12-13: `king [here|go|call|kill]`, `shade [here|go|hit]`, `walker [here|park|go]`,
  `pace [radius]`, `basecamp [n]`, and `spawn` takes `king|pack|shade|shadekin|walker` too. See
  "The king, the shades, the walker" below.

# Phase 2d: a different town every heist, voices, cops vs monsters (2026-12-11)

The user: "make it so that the spawn and layout of the map is a bit varied or randomized each
time, so like sometimes instead of a tech shop, it might be a jewelry store, or there might be more
or less high value homes, but of course some things will always be the same ... the one super high
value home, the one police station, the one abandoned house ... layout can of course be
dynamically generated so when you and your teammate leave base camp to go on a heist, the
experience will always feel a bit different".

### Done by the lead (no action)

- **Voices:**
  - an NPC in a building (a resident, a guest or a guard) who hears you but doesn't see you says
    only "What was that?";
  - a resident or guest who sees you says only "Help!", then dials.
  - The 911 calls and the guards' sight and fight lines stay.
- **Cops and monsters ignore each other.** While an officer is cuffing a player, player attr
  `CareerCuffing = true` (Cops' `syncCuffing`). Minions, Monster (the teacher), Creatures and
  Monsters treat that player like a hidden one, so they lose interest. Cops already don't cuff
  someone a monster has `Grabbed`.

### T: a seeded town (Neighborhood/init, Houses, Furniture, Parts)

- `Neighborhood.build(root, out, opts?)` with `opts.seed` (a number; nil means random). The same
  seed gives the same town. Store the seed in `out.Seed`.
- **Always, every seed:**
  - exactly one Mansion, one Police station and one Abandoned house;
  - one shop landmark (`TechShop` or `JewelryStore`);
  - one Apartments building;
  - the base camp's road in (`out.PoliceIn`, the truck and car spots).
- **Varies with the seed:**
  - **The shop slot:** TechShop or JewelryStore, 50/50. The plot is passed as `plots.Shop`
    with `kind`, or as `plots.TechShop` / `plots.JewelryStore`. Agree on one with L; L reads it.
  - **Landmark sites:** each landmark picks one of 2–3 candidate sites that your layout can
    hold, and the roads follow (lanes and cul-de-sacs added or left out).
  - **Lot mix:** Rich 1–3, Hood 2–5, a Party house in about 80% of towns, Homes the rest, and
    basements in 3–6 houses, all on random lots.
  - **Looks:** house styles, colours, furniture and which rooms hold what; vacant lots and a
    for-sale sign or two.
  - Street lighting stays as dense as now.
- **Re-entrant.** A second `build` into the same root must work:
  - no module-level state left over from the last build;
  - `out` is refilled **in place**: `table.clear(out)`, then fill. Never replace the table:
    every part holds it.
  - The lead or R destroys the old town's instances first, using
    `Neighborhood.destroy(root)` (yours).
- Build time stays under about 6 s, yielding between buildings. Tune any heavy step.

### L: the jewelry store and re-entrant landmarks

- New `Neighborhood/JewelryStore.luau`, built on the same plot as the tech shop, chosen by the
  seed:
  - a glass storefront (CarSmash panes, as the tech shop's);
  - lit glass display cases (rings, necklaces, watches, gold chains, loose diamonds; the case
    glass breaks);
  - a back office with a safe (`CareerSafe`);
  - cameras and 2 guards (`guardRoutes`);
  - `kind = "JewelryStore"`, `tier = 4`.
  - C's loot must have jewelry kinds. If C's `Loot.luau` has none for "JewelryStore", note it
    in your report and the lead adds them.
- Every landmark build must be re-entrant, as with T above (no leftover module state).

### R: rebuild-safe parts (Career/init, Session, every part, the Career client)

- **When:**
  - the first town at `Night.build`, as now;
  - then a **new seed after every heist**, rebuilt while the crew is back at base, after the
    sale and before the job board reopens. That way the board lists the next town's houses.
  - The town must be out of sight of the base camp during the rebuild, or it happens behind the
    return fade.
- **How:** in order,
  1. each part's `clear()`;
  2. `Neighborhood.destroy(root)`;
  3. `Neighborhood.build(root, out, { seed })`;
  4. each part's `rebuild(out)` if it has one;
  5. the next heist's `start(out)` as now.
  - gs attr `CareerTownSeed` = the seed. Clients watch it to rescan.
- **Every part** must take everything derived from `out` from `out` at `start` (or in a new
  `rebuild(out)`), not only at `init`. That's houses, doors (`Search.door` states), windows,
  boards, cameras, guard routes, posts, corners, safes, speakers, loot spots, the road graph,
  plots, the police station, monster spots and the cell.
  - Registrations on destroyed parts are dropped: prompts, connections, Search door states,
    CollectionService caches.
  - Audit each of these: Loot, Storage, Handling, Tools, Grenades, Residents, Party, Wounds,
    Guards, Cameras, ZipTies, Cops, Police, Monsters, Creatures, Session, Base, and Search's
    door registry.
- **The client** (`client/Nights/Career/*`: World, People, Cops, Carry, Throw, Bag, Session,
  Wounds) must not cache map parts from the first build. Listen for tags being added and
  removed, or rescan when `CareerTownSeed` changes.
- **FreeCar / the truck:** the car and truck are reset to the new `out.CarSpot` and
  `out.TruckSpot` at the heist's start, as now. Check that nothing holds the old town's parts.
- Debug: `career town [seed]` rebuilds now with that seed (or a random one) and prints it, the
  part and light counts, and the time taken.

## As built (phase 2, L)

Landmarks, phases 2, 2b (the abandoned house), 2c (its cell) and 2d (the jewelry store). Files in
`Neighborhood/`: `LandmarkKit.luau` (the shared toolkit), `TechShop.luau`, `JewelryStore.luau`,
`Apartments.luau`, `PoliceStation.luau`, `Mansion.luau`, `Abandoned.luau`, `Landmarks.luau`.

**`Landmarks.build(root, out, plots)`:**
- Builds under `root.Landmarks`, in this order: the shop, the Apartments, the Police station, the
  Mansion, the Abandoned house. Each is pcall'd (a failure only warns) and yields between.
- The shop's plot: `plots.Shop` (its `kind` "TechShop" | "JewelryStore"; default the tech shop),
  else `plots.JewelryStore`, else `plots.TechShop`.
- It appends each record to `out.Houses` and sets `out.PoliceStation = { house, bays, exit }`.
  It prints `[Career] landmarks: <name> parts/lights, …`.
- Re-entrant: no module state anywhere. Everything is placed from each plot's `cf` / `size`
  (tested: two builds into fresh roots, the plots moved, turned and enlarged).

**Records:**
- Ids and kinds: `TechShop`, `JewelryStore`, `Apartments` (kind `Apartment`), `Police`,
  `Mansion`, `Abandoned`. Tiers 2.5, 4, 1, 3, 5, 4.
- Floors count from 0: the ground storey is 0, a basement or cellar -1, the abandoned attic 2.
  That goes for windows' `Floor`, rooms' `floor` and inside boxes' `Floor`.
- Windows: `CareerWindow` panes with `HouseId`, `Floor` and `Inward` (a world vector).
  Storefront panes also have `CarSmash`. Jewelry case lids also have `Case = true` (a
  horizontal pane).
- Doors: `Search.door` (group "Career") with `HouseId`, `Kind` and `Key` (when locked).
  `doors[i]` and `doorStates[i]` line up.
- Safes (`CareerSafe`): PrimaryPart `Body` (the plinth; its top is the cavity floor). The part
  `Door` has attr `Hinge` (a world CFrame; a positive turn about its Y opens it). The model has
  attr `Inside` (the cavity floor's CFrame, facing out).
- Cameras: `CareerCamera` heads (LookVector = the view). The lens and hood are welded to the head.
- Inside boxes: `CareerInside`, with `Floor`. The apartments' also have `Unit` ("core" or "3B").
- Extras: `house.units` (Apartments: `{ name, floor, rooms = { room indices }, inside }`),
  `house.boards`, `house.monsterSpots` and `house.cell` (Abandoned).
- Creator Store models used when stocked (each has a primitive fallback): `Career/Safe` (needs
  `Body` and `Door` parts), `SecurityCamera`, `DisplayCase`, `CashRegister`, `OfficeDesk`,
  `Locker` and `Key`.

**The buildings** (counts from the minimum plots):
- **TechShop**: a 52 × 34 brick box behind its lot.
  - Six storefront panes and a locked glass door; the sales floor (tables, wall counters, the TV
    bench, two cases, the checkout); the stock room; a locked office with the safe.
  - 57 loot spots, 12 windows, 4 doors, 4 cameras, 2 routes (the floor; the lot and building),
    7 corners. About 320 parts and 16 lights.
- **JewelryStore**: a 44 × 30 stone box behind its lot.
  - Six storefront panes and a locked glass door.
  - The showroom has 14 lit cases: 3 down each side wall, 4 along the back, 4 islands. Each is a
    cabinet with a velvet deck under a glass box; the lid breaks. There's also a service counter
    with the till.
  - Behind a locked staff door: the stock room (racks, the jeweller's bench, the locked back door)
    and a locked office with the safe.
  - Rooms: "display cases" (36 spots, on the decks under the lids), "showroom counter",
    "stock room", "back office"; 45 loot spots in all.
  - 23 windows (14 of them lids), 4 doors, 5 cameras, 2 routes, 6 corners. About 420 parts and
    15 lights.
- **Apartments**: four storeys, 56 × 34.
  - A core stair (stacked flights) with 2 units per floor (great room, bedroom, bath). The lobby
    door and the fire exit are locked; about half the unit doors are.
  - Windows on every floor of every unit, facing out.
  - 56 windows, 10 doors, 25 rooms, 49 loot spots, 15 people spots (1–2 per unit), 37 corners,
    12 inside boxes. About 1,250 parts and 30 lights.
- **Police**: a 60 × 52 station with its 5-bay lot (60 × 48 until the lobby became a hall,
  2026-12-13: see "The police station's lobby is a hall" in the second playtest list).
  - Lobby and front desk, offices, the chief's office, the locker room, three barred cells, and
    the evidence room (`Key_CareerEvidence`, Kind `Evidence`, room "evidence").
  - `bays` face the exit. `exit` is `plots.Police.exit` when given, else the lot mouth on the
    curb's lane.
  - 38 loot spots, 10 windows, 9 doors, 8 posts, 4 cameras, 6 corners, no routes. About 580 parts
    and 25 lights.
- **Mansion**: a walled estate.
  - The main gate stands open (static). The locked service gate at the back is a Back door.
  - Driveway, fountain, lawns, a pool, floods. The 84 × 44 house has two floors and a basement.
  - The vault: `Key_CareerVault`, Kind `Vault`, room "vault", floor -1.
  - 3 safes (study, dressing room, vault), 102 loot spots, 3 family spots, 36 windows, 8 doors,
    8 cameras, 6 routes (5 on the grounds, 1 in the hall), 21 corners. About 1,030 parts and 38
    lights.
- **Abandoned**: 46 × 32, two storeys, a cellar and an attic. No residents, cameras, guards or
  corners; `windows` is empty (no glass).
  - 16 sets of boards: every ground-floor gap (9 windows, 2 doorways) and 5 upstairs windows,
    including all 3 at the front over the porch roof. The other 4 upstairs windows are broken
    open (sides and back, out of reach).
  - Each set is a model (`BoardedDoor` / `BoardedWindow`) tagged `CareerBoards`, with `HouseId`,
    `Kind` (Door | Window), `Floor` and `Inward`. PrimaryPart is the middle board. The planks are
    solid, with gaps under half a stud.
  - Inside: 4 old doors standing open (`Search.door` startOpen), the main stair with treads 6–8
    gone and a debris ramp beside it, the cellar stair from the kitchen, and a steep attic stair
    from the upstairs stair room.
  - 12 rooms, 46 loot spots, the cellar safe.
  - `monsterSpots`: 12, on the floor (parlor, dining, study, kitchen, two bedrooms, nursery,
    stair room, attic ×2, cellar ×2). The cellar's are at least 12 studs from the cell door.
  - `leash = { center = the house's middle (8 up), radius = 32 }`.
  - Light: 7 shadowed moonlight spots aimed in through the gaps (one through a hole in the roof),
    a cold wash on the front, and the cellar lantern. 9 lights, about 990 parts.
- **The cell** (`house.cell`), in the cellar's front-west corner, 8 × 8 with iron bars floor to
  ceiling, a cot, a bucket and straw:
  - `inside`: 2 floor CFrames facing the key.
  - `door`: Model `CellDoor`, tagged `CareerCell`, attr `HouseId`. It isn't a Search door.
    PrimaryPart is `Lock`. WorldPivot is on the hinge jamb; a positive turn about its Y swings it
    out into the cellar.
  - `key`: BasePart `CellKey`, anchored, CanCollide off, attrs `HouseId` and `Home` (its CFrame).
    It lies on a table 3.4 studs outside the bars, by the lantern.

**Totals:** about 4,040 parts and 113 lights with the tech shop; 4,140 and 112 with the jewelry
store.

### Phase 2d additions: the boutique, a park and a gas station

The user: "a clothes shop with like designer clothes, purses and whatever else, watches, etc
like another variant of the jewelry shop"; "a park somewhere in town, just to fill a block ...
make it feel realistic, maybe a fountain in the middle of it, no loot here"; "a gas station
somewhere in town too, probably would have pretty bad loot there".

- **The shop slot has three variants**, chosen by the seed (about 1/3 each):
  - `TechShop` (tier 2.5);
  - `JewelryStore` (tier 4);
  - `Boutique` (tier 3): designer clothes on racks and mannequins, handbags and purses on
    shelves, shoes, sunglasses and watches in a lit case, a fitting-room corner, a back stock
    room with a safe.
  - All three have the glass storefront (CarSmash), cameras and 2 guards. T passes `plots.Shop`
    with `variant`, or the variant's own plot key, as agreed with L. L builds
    `Neighborhood/Boutique.luau`.
- **A park (T), every town.** It fills a block:
  - a central fountain (basin, water, a soft splash loop, with `Sounds` added by the lead if
    needed);
  - paths, lawns, trees, flower beds, benches, bins, a gazebo or a small playground;
  - park lamps along the paths, so it's lit like the streets.
  - No loot, no people, no `out.Houses` entry. Creatures may cross it like any open ground.
  - Nothing floats. It's within the part budget: prefer CreatorStore models when present
    (`Fountain`, `ParkBench`), else your own build.
- **A gas station (L builds, T reserves the plot), every town.** A plot of about 76 × 54 (it was 70 × 50 until 2026-12-13) on a
  through road:
  - pumps under a lit canopy, a small shop (`kind = "GasStation"`, tier 0.4), shelves of
    snacks, a counter with a register, a back room;
  - one clerk (a resident at the counter: `posts`), one camera, no guards;
  - a car can pull onto the forecourt.
- **Loot (the lead, after R):** `TIER.GasStation = 0.4`, `TIER.Boutique = 3`,
  `TIER.JewelryStore = 4`.
  - Gas station kinds: snacks, energy drinks, boxes of batteries, gift cards, motor oil, the
    register's till.
  - Boutique kinds: designer handbag, purse, designer jacket, dress, heels, sunglasses, plus
    watches (existing).
  - Jewelry store: rings and bracelets, plus Diamonds, GoldChain, Pearls, LuxWatch (existing).

## As built (phase 2d, R)

**The rebuild** is `Night.rebuildTown(seed?)` in `Career/init.luau`; parts reach it as
`ctx.rebuildTown`, and `ctx.townBusy()` is true while it runs. In order:
1. every part's `clear()` (PARTS order, pcall'd; Neighborhood skipped: its lifecycle is destroy /
   build);
2. `Neighborhood.destroy(root)`. If it errors, the `Neighborhood` and `Landmarks` folders under the
   root are destroyed anyway. If `destroy` doesn't exist, nothing at all happens (a warn): the
   town's terrain can't be told apart safely without it;
3. `Search.prune("Career")`;
4. `Neighborhood.build(root, out, { seed })` into the same `out`;
5. `Base.reground()`;
6. every part's `rebuild(out)` (the new optional hook; Neighborhood skipped);
7. the root's `Parts` attribute is counted again (client NightReady: a late joiner's target), and gs
   `CareerTownSeed` = `out.Seed`, or the seed passed.
- gs `CareerTownBuilding` is true from step 1 to step 7.
- The first town: `Night.build` builds with a random seed (also `{ seed }`), and sets
  `CareerTownSeed`.
- It returns `{ seed, built, parts, lights, secs }`, or nil and the reason. It prints `[Career] new
  town: seed …, … parts, … lights, … old doors dropped, …s`.

**When** (Session `returnToBase`, at 7 AM or when everyone's caught), behind the return fade:
- First, as before: the bags, the car and the truck are emptied (the haul is read off with
  `truckItems`), and every part is cleared and stopped. Then `Minions.clear()`, and the teacher is
  despawned. The heist folder goes, and the truck goes home. Everyone is revived in its back,
  frozen, so nobody's standing on the old town.
- Then the rebuild. The fade is sent again (the same lines, the engine, `t` 0.1, hold 4) whenever
  it's within 1.4 s of lifting, so the screens stay black until the build's done.
- Then the teacher's respawn (his profile, walk and waiting spot come from the new town), the haul
  unloaded at base (`Loot.spawnAt`), phase `Base`, and the board reopens on the new town. The job
  prompt and `Pick` also refuse while a rebuild runs.
- Selling is unchanged: the haul is put down at base after the rebuild. "After the sale" is read as
  "after the truck's been emptied": the lever is manual and comes later.

**Search** (additive): `Search.prune(group) -> number` forgets a group's containers, locks and doors
whose part (a door's model) is no longer in the DataModel. Live ones stay. Locks and doors now
remember their part for this. Nothing else changes; Night 1 never calls it.

**Base:** `Base.reground()` runs base camp's ground again: the gravel fills, then the bare yard now,
1 s later and 4 s later. The town's terrain fill covers the whole Career box, base camp's corner
included.

**The parts** (at start / rebuild / clear):
- **Loot:** `spawnHeist` reads `out.Houses` rooms and `out.Rocks` every heist. Loot and rocks live
  under `root/CareerLoot/{Heist, Rocks, Base}`, not in the town's folders, so the base haul survives
  a rebuild. No `rebuild`.
- **Storage:** the car and truck come by their tags. A car model that's gone is dropped. No
  `rebuild`.
- **Handling:** `rebuild` drops everything held and forgets panes that are gone. It takes the tagged
  panes again and redoes the pane filter. The tag's add and remove signals do the rest; a bulk of
  them redoes the list once, deferred.
- **Tools:** doors (from `house.doors` / `doorStates`), safes and boards come from one `scan()`, at
  init and at `rebuild`.
  - `rebuild` stops any torch first. It drops the doors, safes and boards whose models are gone (and
    a door's flown-off leaf), then scans the new `out`.
  - Safes and boards tagged while `CareerTownBuilding` is set are skipped; `rebuild` scans them.
- **Grenades, Wounds, Police:** nothing of the map.
- **Residents:** `rebuild` clears and reads the street lights again (`scanLamps`). The sight
  filter's glass is read again at once. Homes and people come from `out.Houses` at the heist's
  start, as before.
- **Party, Guards, Cameras, ZipTies:** they take everything from `out` at start and drop it all at
  clear. No `rebuild`.
- **Cops:**
  - `rebuild` clears, then reads the lamps (`readLamps`) and the road graph again, and resets the
    ray caches.
  - The station (bays, exit, posts, the evidence doors) is read at start, as before.
  - `dispatch` returns false while `CareerTownBuilding` is set.
- **Monsters / Creatures:**
  - `Monsters.rebuild` stops anything live. It runs `Creatures.setup` + `newNight` (the house, the
    cell, the boards and the road links forgotten).
  - It fills the teacher's patrol again (the same table Monster holds) and picks his parking spot,
    and re-parks him if he's away. `profile()` refills both too.
  - Creatures has no hooks: Monsters drives it.
- **Session / Base / Upgrades:** Session reads `out.TruckSpot`, `CarSpot` and `Arrive` at each
  heist's start, as before. `Neighborhood.resetDoors()` still runs first.

**The client:**
- **World:** reads the layout (`Core` / `Base`) from each new `Neighborhood` folder (its
  `ChildAdded`, and `CareerTownSeed`). Lamps and inside boxes were already tracked by tag.
- **People:** looks over the camera and speaker tags again on `CareerTownSeed` (and 3 s later). Dead
  ones drop out in its update loops.
- **Throw:** drops a safe's or a door's torch watch when it leaves the game.
- **Carry, Bag, Cops, Wounds, Session:** nothing cached from the map (tags, or base camp only).

**FreeCar** (the lead's, unchanged): nothing keeps the old town. Its ignore cache is weak-keyed, and
its ray filters skip unparented parts whenever they're redone (a car spawn does it).

**Debug:**
- `career town [seed]` works in a Career session at base with no job picked, or with no round on.
  - It closes the board, rebuilds (it yields for the build), respawns the teacher (in a session) and
    reopens the board.
  - It returns `town seed N · P parts · L lights · S s`. The counts are the town's only, without
    base camp, the loot or a heist's folder.
- `career state` shows `TownSeed`.

### Phase 2d additions: the station's glass, the smoke bomb, glass that cracks

The user: "the police station should also have some large glass walls in the front ... so
players can crash / ram their car in ... or use grenades to blow that up, or ... throw a smoke
bomb (add a smoke bomb) and that might affect a large area and make police aim decrease heavily
when shooting if they're in it, and if a player wants to shoot up the glass, ideally it doesn't
all break with a single bullet ... it might leave holes and cracks until it breaks".

- **L:** the police station's lobby gets floor-to-ceiling glass panes along the street (CarSmash
  panes). A car can drive straight into them: no kerb or bollards in the way.
- **C: glass takes damage.** It applies to every breakable pane: CareerWindow, CarSmash, display
  cases.
  - Pane health by area:
    - a house window (under about 30 sq studs): 3 bullets;
    - a storefront or station pane: 6 bullets;
    - a display case: 2.
  - Each bullet leaves a hole where it hit: a Decal (or a SurfaceGui ImageLabel sized about 0.6
    stud) with the lead's image `rbxassetid://109253863923026` (white on transparent), on both
    faces, at the hit point, slightly rotated at random. Use a short tink and crack sound.
  - At half health and below, the pane also shows the cracks texture
    `rbxassetid://131075339803570` (white on transparent), scaled to the pane on both faces, and
    the glass looks slightly whiter (Transparency down a touch).
  - Breaking at 0: the existing shatter.
  - These still break at once, as now: a car smash at speed, a grenade's blast (every pane within
    its radius), a bat or axe hit, or a thrown object. Bat and axe could take 2 hits on
    storefront panes if you prefer; your call.
  - Shot holes and cracks reset with the pane at a heist's start (and at R's `rebuild`).
- **C: the smoke bomb.** A new consumable, thrown like the grenade (the same arc preview).
  - On landing: a hiss, then a big, thick grey cloud, about 18 studs in radius, for about 25 s,
    fading at the end. Build it client-side from ParticleEmitters, kept within a sensible
    particle budget.
  - `Grenades.inSmoke(pos) -> boolean` on the server, true for any point inside a live cloud
    (spheres).
  - **Aim:** `Wounds.hitChance` ×0.2 when the shooter or the target is in smoke, or when the line
    between them passes through a cloud. C may make that small edit in Career/Wounds.luau (K's
    file; K is done).
  - Cops and guards may still hear you; the smoke doesn't hide you from footsteps.
  - Cameras can't see through it (Cameras' sight check: P's file, done; a small edit is fine).
  - Catalogue (A's `Gear` in shared/Nights/Career.luau; A is done, so C may add it):
    `SmokeBomb`, consumable, hotbar, `CareerCount_SmokeBomb`, 2 for 100, cap 6. It's an
    `Items.CareerSmokeBomb` hotbar entry like `CareerGrenade`, with `Only = "Career"`. The icon
    `Config.IconImages.CareerSmokeBomb` is set by the lead.

## As built (phase 2d additions, L)

**Plot keys.**
- The shop slot: `plots.Shop` with `variant` (or `kind`) "TechShop" | "JewelryStore" |
  "Boutique". Without `plots.Shop`, the first of `plots.Boutique`, `plots.JewelryStore` or
  `plots.TechShop` that's there.
- The gas station: `plots.GasStation`. It is built last.
- Every building is still re-entrant: no module state, and everything is placed from its plot's
  `cf` and `size`.

**Boutique** (`Neighborhood/Boutique.luau`; id, kind `Boutique`, tier 3). A 46 × 30 charcoal box
behind its lot, like the jewelry store.
- The front: six CarSmash panes and a locked glass door. The outer panes are window displays
  (four mannequins on plinths); you drive in through the middle panes.
- The floor:
  - three rails of clothes and two knitwear tables;
  - two mannequins on a round plinth;
  - the handbag wall (lit cubbies) and the shoe wall with its bench;
  - a lit case of sunglasses and watches (its lid is CareerWindow + `Case`);
  - the cash desk with the till;
  - three fitting rooms whose curtains block sight but not movement (CanQuery on, CanCollide
    off).
- Behind a locked staff door: the stock room (racks, a rail of bagged garments, the packing
  table, desk, filing cabinet, `CareerSafe`) and the locked back door.
- Rooms and loot spots: "shop floor" 4, "handbag display" 8, "shoe display" 4, "shop fitting rooms" 3,
  "display case" 6, "shop counter" 1, "stock room" 12 (38 in all).
- 9 windows, 3 doors, 4 cameras, 2 routes, 7 corners, 1 safe, no people. About 470 parts and 15
  lights.
- Creator Store, optional: `Mannequin`, `CashRegister`, `OfficeDesk`, `Safe`, `SecurityCamera`.

**GasStation** (`Neighborhood/GasStation.luau`; id, kind `GasStation`, tier 0.4).
- The forecourt is one flat asphalt slab from the road apron to the plot's back, with no kerb.
- Two pump islands (four pumps, bollards at the ends) under a 36 × 14 canopy, lit by 4
  downlights.
- Also outside: the price sign on its pylon (blank lit panels), an air machine, 3 parking bays,
  a dumpster, an ice chest and a propane cage.
- The 36 × 22 shop (30 × 18 until 2026-12-13) has an unlocked glass Front door. Inside: four snack
  gondolas, two banks of drinks coolers
  (solid glass doors with CanQuery off), a coffee counter, and the counter with the register, a
  gift-card stand and the stock rack behind it.
- Behind a locked staff door: the back room (racks, desk, CCTV screen, boxes, a mop sink) and the
  locked back door out to the side walk.
- The clerk: `house.posts = { clerk }`. The same spot is also the "shop counter" room's one
  `people` spot. Residents takes one clerk from the posts.
- Rooms and loot spots: "shop aisles" 25, "shop counter" 5, "back room" 9 (39 in all).
- 5 windows, 3 doors, 1 camera, no routes, 4 corners, no safe. 365 parts and 14 lights.
- Creator Store, optional: `Career/GasPump`, `CashRegister`, `OfficeDesk`, and the plain
  `TrashCan` and `FireExtinguisher`.

**Police lobby glass:**
- ~~Two 6 × 11 CarSmash storefront panes either side of the open glass door.~~ Changed by the
  lead after the live test (see below): one 12 × 11 pane, the door at its east end.
- No bollards in front of the lobby. The canopy hangs on tie rods instead of posts.
- The 0.65 landing became a 4-stud concrete ramp up to the floor. A paved walk as wide as the
  lobby runs out to the road.
- The rest of the station is unchanged: 10 windows (2 CarSmash), the Evidence door, 4 posts
  (8 posts and a wider glass front since 2026-12-13).

**Totals:** about 4.36k parts and 125 lights with the tech shop, about 4.5k and 124 with the
others.

## Live test fixes (lead, 2026-12-11)

Driven end to end in Studio: computer shop, car through glass, glass shots, smoke, armor, cops,
guards, cultists → cell → key, the old house, a return to base with a new town.

- **Police lobby glass** (`Neighborhood/PoliceStation`). The car (about 8 wide with its mirrors)
  broke a 6-wide pane and then jammed on the 0.2 piers beside it. Now one 12.15 × 11.15 pane
  (x −33.45…−21.3) and the glass door hard against it (x −21.3…−16.7), with no pier between. The
  frames, the canopy (−31…−16.6), its tie rods and `house.front` (x −19) moved to match.
  Verified: the car goes through and stops halfway in, at the front desk. Storefronts were already
  fine: 7.1 panes edge to edge, and the car breaks two at once.
- **No spawn camping** (`Cops`, `Guards`). A dead player came back at the truck still wanted, and
  was shot down there again (and again). Now `Cops.onPlayerDied` / `onPlayerRespawned` forget them
  (`wanted`, `known`), and the new `Guards.onPlayerDied` / `onPlayerRespawned` clear every site's
  `hostile[player]` and send whoever was on them back to their rounds. Crimes after that count
  again.
- **The old house's come-to loop** (`Round`, `Career/init`, `Creatures`). Round's rule "attacked
  with a life to spare → you come to where you fell" woke the player in the cellar among the same
  creatures, and they died again at once (two lives for one mistake). New optional night hook:
  `night.comeToAt(player, at) → Vector3?` (nil = get up where any catch does). Career returns nil
  inside the abandoned house (`Creatures.inOldHouse(p)`: `houseAt(p, true).kind == "Abandoned"`,
  the cellar's inside box included), so the respawn is by the truck. Verified.
- **The smoke was a haze** (client `Career/Throw`). Body rate 15 → 32 a second, puffs 7–14 → 9–18,
  denser alpha, a bigger first burst (30, 110 for a late joiner). Now a thick dome you can hide in.
- **Text.** The police death card now says "The police opened fire." (it said "You fired on the
  police", which was wrong for a plain wanted player). The bat's hint is "Click: swing" (it said
  "swing at a friend" in every night).
- **Debug.** `career car x,z,tx,tz`: the heist car at (x, z) facing (tx, tz), you at the wheel.

Observed and left as designed: guards and cops land about 1 in 3 at a player who stands still; two
guards kill a careless solo player in seconds. Firing near homes gets the police called ("Someone
called the police."). Store interiors read very bright at night (fluorescent white walls).


## Audit pass (lead + 3 read-only audits, 2026-12-11)

Every requirement in the user's Career messages was checked against the code (economy and saves;
people, guards and police; monsters, world and vehicles; Night 1 regressions). Then the fixes
below were tested live.

- **Crew of five** (`Config.partySize`, `Tents`, UI `Tents`, `Base.truckSpawns`, `Neighborhood`
  Arrive). Career takes 5 (`Config.NightPartySize`), every other night 4. The tent's size buttons
  follow the night, and the party row was tightened so five fit in the 360 panel. The fifth truck
  spot is (0, 6.7, −3) in the bed (z 10 was over the ramp). There are five arrival spots.
- **The kit's pouch** (`Shared.kitList`). Consumables (grenades, smoke, zip ties, medkits) share
  one line in the kit, "Pouch", instead of one each. Verified: smoke ×2 + medkit + zip ties ×5 =
  1 slot (2026-12-12: the kit takes no bag room at all now).
- **Carry controls** (client `Carry`). Click picks up, click again throws, R / right-click / L2
  puts it down. Verified both.
- **Thrown things sinking into floors** (`Handling.unsink`). A thin item thrown hard came to rest
  0.19 under the shop's floor surface and was anchored there, so it could never be aimed at again.
  Before a thrown or dropped thing is anchored, it's lifted onto the floor it's in (a ray from just
  above its top, an upward-facing surface less than 1 stud above its bottom).
- **Boards couldn't be pried** (`Tools.middleOf`). The prompt attachment's `WorldPosition` was set
  before its parent, so it was kept as a local offset. Every "Pry the boards" / "Chop the boards"
  prompt sat about 4,800 studs from the house. It's parented first now. Verified: the crowbar
  opens the old house's door and the creatures wake.
- **The store only at the computer** (`Upgrades.onRequest`). Upgrade and Gear orders count only in
  Base with `AtComputer`. Verified: refused away from it, bought at it.
- **Only "Help!" and "What was that?"** (`Residents`, `Guards`, `ZipTies`). The 911 call, a
  hands-up freeze, a tied captive, a guard's challenge, fight, search and radio are all silent now.
  The phone, the radio static and the dispatch itself are unchanged. Verified: the gas-station
  clerk sees you, takes out the phone, and a cruiser comes.
- **Police fire back only when hit** (`Cops.heard`). A blast near officers no longer makes you
  wanted. It's a call to the spot, and `blastFallback` / `hurt` mark whoever actually hurt one.
- **Outrunning them** (`Cops`). On foot they pursue at 14 (was 15; a sprint is 20) and keep you in
  sight to 46 (was 58) once they're after you. Patrol officers take 3 hits (was 4); tactical
  units still take 10.
- **Spawn camping, the rest** (`Cops.forget`, `Guards.onPlayerDied`). A death also clears
  `bonkedBy` on officers and guards, so they don't get up after the new face. A guard who's Out,
  Tied or Dead isn't sent back to his rounds (that had stood him up). Guards stay knocked out 15 s
  (was 20), the same as a resident. Verified: a guard knocked down by a player who then died woke
  into Search, not Fight.
- **The old house's yard** (`Creatures.inOldHouse`). The respawn veto now covers its grounds too
  (inside, or within its creatures' leash + 6), not just the indoor boxes. Verified: taken at the
  boards, back at the truck. Cultists never spawn or walk there (`oldHouseGrounds(p, 10)` in
  `Creatures.cultists` and `edgePoint`).
- **The car and a downed teacher** (`Vehicles/FreeCar`). A shot-down teacher (`Downed`) or Bigfoot
  playing dead was cached as a body for good, and the car ghosted through him after he got up.
  Now he's re-checked every time, and his parts leave the filter on the next step.
- **No first sight of him after six** (`Monsters`). A parked teacher doesn't try `wake()` at dawn.
- **Debug.** `career guards ko`: the nearest guard knocked down as a bat does it, by you.

Already as asked, confirmed: the lever's sale is split evenly between everyone in the match (the
odd dollars go to whoever pulled it), and the feed says "· $N each". **No dogs** (the user's call):
the Dog row (weight 8) is out of the encounter table and `spawn dog` is gone; the def stays in
`Creatures`, never spawned. Not tested live: the split with more than one player, the
blowtorch, the window cutter, grenade glass, a monster run over, the teacher or Bigfoot throwing
the car (checked in the code).

# Phase 2e: wrecks, new weapons, perks, the spell book, stolen cars (2026-12-11, night)

The user's asks, condensed: cars blow up in a 40 mph crash (riders thrown and burning, loot
scattered, the car dead for the night, fire for a minute) but only wear out below it; car HP;
weapons blow cars past their HP, and a dead engine blows at the next hit; explosions fling,
ragdoll and badly hurt you but only kill someone already hurt; every flame lasts a minute and
hurts NPCs, never the crew; a minigun, molotovs, a fire staff; a spell book of loyal creeps; body
perks, a heavy carry and a tonic; an inventory; cars to steal and sell; headlights on every
vehicle. The cops leave after an arrest when nobody else is wanted, and monsters walk off from
someone they've downed or killed.

## Wrecks (lead: `Career/Wrecks`, `Vehicles/FreeCar`, `Shared/Vehicles.Wreck`)
Every Career car has HP (`FreeCar.setDamage("Career", { hp = 100, explodeSpeed = 40 mph })`; the
speedo's mph is studs/s × `Vehicles.SpeedScale`; the HUD shows an ENGINE bar from the `CarHP`
attribute). Wear: crashes past `CrashFree` (×`CrashMult`), bodies, glass, scrapes and hard landings
take it down; at 0 the engine dies (`Wrecked`): the car coasts to a stop, the hood smokes, and it
won't turn over. Never an explosion from wear. Going up: a head-on hit on something solid at
40 mph or more (crashes, a window at speed, a big creature or the teacher, another car), any
player weapon past its HP (`FreeCar.weaponHit`: bullets ×`GunMult`, the bat `Bat`, bolts 10), the
first weapon hit on a dead engine, a grenade or another car's blast within `BlastNear` (hurt out to
`BlastFar`), or `HEAT_LIMIT` (10) seconds of fire on or under it (`Flame.heatAt`; more patches,
faster). Then: everyone in it is thrown clear (`RiderShare` 70% of max health; they die only if
that's more than they had; flung by `Items.ragdoll`), the shell tumbles on real physics (a welded
`WreckHull` box), `Grenades.explode × 2.2` (sparing its riders), three waves of fuel patches out
to ~15 studs, the shell and the dead burning (`Flame.burn`, charred after), the trunk spilt
around it (`Storage.spillCar`). A car that's gone up is `Burnt` for the night. Chains are real:
one car's blast sets off the next. `BLAST_GRACE` (Grenades, 1.5 s, player attr `BlastAt`): a
player caught by one blast (or thrown by their own car) isn't hit again by the next in that
moment, so a chain counts once. Studio: `career wreck [sit | boom | hp n | ram studs/s | fire |
info | bail [studs/s] | seats]` (the car you're in, else the nearest),
`career cars <Name|all> [lights] | clear`.

## Body perks, the heavy carry, the tonic (agents; verified live: falls, carry, tonic stats)
Body upgrades (server Career/Upgrades + Career/Body). Soft soles (Quiet, 3 levels) sets
CareerNoiseMult 0.8/0.6/0.4: footstep noise, and the teacher's ear-chase reach, are multiplied by
it (Survivors.stepNoise). Conditioning (Health, 3) raises MaxHealth to 100 + 25 a level on every
body. Recovery (Regen, 3) heals 1/2/3.5 health a second on top of the body's own (Roblox's 1% a
second) after 6 s unhurt, never the wounded, downed or dead. Headlamp (1) sets CareerHeadlamp:
F lights a lamp on your head (same battery) whenever you hold anything but the flashlight or a
gun with its gun light (with that gun in hand F steps the gun's light instead: full, low, off;
off is the one switch both share, so the headlamp stays off too: "Weapon input", 2026-12-13).
Heavy lifting (Heavy, 2) sets CareerHeavy for the heavy carry. Falls
(Career/Body, server-side): the drop from the highest point to the landing, in 11-stud storeys:
up to 2 almost nothing, 3 about 15, 4 about 72, 5+ lethal or near it; the tonic makes up to 2.5
free and halves the rest. Teleports, slow descents, water, seats, ragdoll, down, hidden, grabbed,
cutscenes never count. DeathCause "Fell".

Heavy carry: size L loot (TV, paintings, safe, statue, the Ming vase, the duffel of cash...) is
held low in both hands and never goes in the bag. On a job it takes Heavy lifting or the
nitrogen ("Too heavy to lift" otherwise). Level 1 walks at ×0.6 with no sprint; level 2 has no
slowdown. While CarryingHeavy: no hotbar, tools or prompts, the light off unless headlamp;
throwing, putting down and loading a trunk or the truck still work. The nitrogen (5 for
$180, cap 10, the pouch; renamable) is a minute a breath: faster running with no stamina, high
jumps (estate walls, first-floor windows), smashing through glass at a run, lifting as Heavy 2,
half the rounds shrugged off, and the bat kills people. Studio: `career tonic [n|on|off]`,
`career carry [0-2]`, `career body [max|reset|<Id>=<n>]`, `career fall <storeys>`.

## The inventory (agent; verified live: I opens it, drop and pick up the bat)
See `Career/Storage`'s header. The loot bag is 8 slots + 2 a "Bag" level; the kit you brought
(the flashlight, unless the headlamp, the bat, a gun, a tool; one pouch for all consumables) takes
none of it (2026-12-12, "Two inventories" below). I (DPadDown, the Bag button) opens the
inventory on a heist (KIT, then LOOT BAG); X quick-drops. Dropped
gear lies as a `CareerGear` model anyone can pick up (a pick-up by someone else is theirs for
good). At 7 AM gear in the truck goes back to its owner and anything else dropped is lost; the
flashlight and bat are bought again at the computer ($25 / $40).

## Arms (agent; verified live: fire staff hits a car and breaks a window at 67 studs, molotov)
Three Career-only weapons. The **minigun** ($1,800) winds up for 0.6 s while you hold the trigger,
then sprays two wide rounds a tick from its own belt (`MinigunBelt`, 1,200, full every job, never
bought). It slows you in hand and more while firing, and is heard across town. The **fire staff**
($1,200, never runs out) throws a bolt of fire every click (0.15 s at most: spam it), up to 3,000
studs (2026-12-13, from 120: from the sky to the ground, across the town; "Fire weapons" below): through players,
breaking every window on its way; where it lands one to three fire patches, creatures and the
teacher within 4 burned, people hit as a round would, 10 to a car. The **molotov** (gear, 3 for
$150, the pouch) is thrown like a grenade, breaks on the first thing it strikes (or the window in
its way) and lights 5–7 patches over ~6 studs (inside, through a window). Every fire patch from
any source burns a minute and fades; it hurts creatures and people who walk in, never players.
The **napalm launcher** (its own item since 2026-12-13, `NapalmLauncher`, $500, any night; "Fire
weapons" below) lobs burning globs that
arc and fall (aimed high, a mortar ~220 studs off; from 100% oxygen flight, onto what's below): a
patch where each bursts, creatures and the teacher within 5 caught (killable here: 1 a glob, then
the burn), people hit as by the stream, 8 to a car; a heist pane in its way breaks outright and
it carries on in (`Flame.paneHit`, set by `Career/Arms`). Studio: `napalm [deg|monster|count]`.
The **flamethrower** (`Flamethrower`, $350, any night) is a stream again: held, a jet of fire 30
studs long that burns what's in it and lights the floor where it ends. Studio: `flame [deg] [s]`.
Server `Career/Arms`, `Gun`, `Flame`; client `Career/Arms`, `Gun`. Studio: `career arms`,
`career belt [n]`, `career fires [out]`, `career bolt [deg]`, `career molotov [n|boom]`, `career rates [seconds]`,
`career gunlight [full|low|off]` (2026-12-13: "Weapon input" below). (Not yet seen live: the
minigun's held fire; Studio ran at 1–2 fps in the background, too slow for its wind-up.)

## The spell book (agent + lead; verified live)
Gear `SpellBook` (a tool, $1,200, hotbar `CareerSpellBook`; server and client `Career/SpellBook`).
A click summons a cave creep out of a puff of ash (every click, 0.15 s at most, fanned out to the
sides when several rise at once; ten a player, thirty in all) on
its summoner's side (`Minions.summon`, attribute `Summoned` = owner UserId): it never goes for a
player and keeps at heel, catching up or reappearing at their side when left behind (and gone if
they're moved 150+ studs at once: the cells). It goes for people (`Bystanders.roots()`) within 40
studs of itself and 70 of its summoner; a bite is a `Bystanders.shot` from nobody (residents die,
guards and police count a hit, nobody becomes wanted for it). With the book in hand, a click on
someone sends them all there. A survivor's hit dismisses one (no body). Police and guards shoot
any they see; **shot, it goes for the shooter, and so do its packmates within 40 with nobody to
go for** (`Minions.damage` opts.attacker, the lead's addition). Their deaths leave a body, and
dead officers bring stronger units as usual. Studio: `career spellbook [take]`, `career summon
[n]`, `career summons [dismiss|sic]`.

## Cars to steal and the chop spot (lead: `Career/Parked`; verified live)
Every heist 2–3 Creator Store cars (`CreatorStore.Cars`, never the job's FamilyCar; by house kind:
rich ones a muscle car / SUV / sedan, Hood ones the old pickups and the minivan) stand on
driveways nothing else is on (Neighborhood's `house.drive` / `driveTaken`; never the party
house), nose in or backed in, locked, no keys. They're Career cars (wear, wrecks, a 20-slot trunk).
In: "Pick the lock" on any door with a Lockpick (hold 6 s, silent; Tools' tool-prompt contract,
so it shows only to whoever brought one and the door's own prompt steps aside), or force: any
player weapon on a locked one (a bat, a round, a blast) puts the glass in and sets off the alarm
(horn and lights for 24 s, Noise "CarAlarm" every 1.5 s, and a neighbour calls it in after 8 s:
`Cops.dispatch(house, "alarm")`). Starting it: no keys; with the **Hotwiring** upgrade ($350,
`Shared` "Hotwire", `seconds` 5) W puts you under the dash and it turns over (`FreeCar` api
`crank`); without it, "No keys in it". The **chop spot** is a tarp with a work lamp, oil drums
and a crate beside the truck, on the side away from the job car. A stolen car stopped on it gets
"Chop it" (on foot, G / ButtonY, hold 3 s, on the car itself; the prompt names it and its price;
still seated, every 30 s: "On the tarp. Get out and chop it."): the trunk is put down on the tarp's edge,
everyone's put out, the car's gone, and the price is split between the crew (`Session.payOut`
with a label: "Sold the SUV for $950"). Price: value × (0.4 + 0.6 × HP), a burnt one nothing.
Values: sedan $700, SUV $950, minivan $550, old pickup $450, pickup $650, muscle car $1,400.
FreeCar gained `opts.onLocked` (true = handled, a string = said instead), `opts.onWeaponHit` and
`api.crank()`. Studio: `career parked [list | here | pick | smash | chop | sell | clear]`,
`career hotwire [0|1]`.

## The cops and the monsters let go (lead)
`Cops`: after an arrest (and when someone respawns or dies), a unit that isn't busy with anyone
else wraps up and drives off (`wrapUp`: back to the car, Return, Leave). Verified: the arrest,
then gone within ~15 s.

**An arrest is a clean slate (2026-12-13, agent; verified live: wanted, a unit hunting → after
the arrest not wanted, the unit called off, nobody after you for the 40 s watched).** "After getting
arrested, the police keep finding me somehow." What survived a life lost, and what's done now
(all in `Cops`; the new state and helpers live in one table, `slate`, because the file's
top-level chunk is 2 locals from Luau's limit of 200):
- What they'd left behind was blamed on them again. A fire patch burns 60 s and hurts officers
  in their name (`Flame` → `Bystanders.shot(npc, patch, by)`); `hurt` then made them wanted and
  sent the officer, his unit (`radio`) and the strong units (`known`) to **where they stood at
  that moment**, at the truck. The same through a police car cooked by that fire (`carFire`),
  and the car going up (`Grenades.explode` → `Cops.alert` and the Explosion noise, both in their
  name). Now `slate.culprit(by, from)`: nobody arrested or dead; once `cleared`, only a hit from
  their own hands (within `HANDS` 16 studs of them) or within `LOUD_FRESH` 3 s and `LOUD_REACH`
  200 studs of a shot of their own (`slate.fired`: a Gunshot, Flame or Explosion noise within
  `OWN_NOISE` 90 studs of them; a noise a beat behind its hit still counts, `LOUD_LAG`). The
  officer or the car is hurt all the same. Players who haven't lost a life are blamed as before.
- A call still on the line named them: `Cops.dispatch(house, "911", who)` un-cleared a dead or
  just-respawned player, and the car came. Now `slate.named`: the call is theirs only if they're
  on their feet, past the grace and (once cleared) within `REPORT_NEAR` 80 studs of the place
  or in that house; a call about someone dead or in the grace sends no car unless another
  survivor is there. `Cops.alarm` (a camera, a guard) the same.
- Any loud shot anywhere un-cleared them (`heard`). Now only one an officer is in earshot of.
- Officers kept the spot: `letGo` dropped the target but left `lastSeenPos`, the sweep and the
  Hunt, and a strong unit on the road kept its `target`. Now all of it goes, Hunt and Pursue end,
  and a car still **on its way** only for them (`unit.suspects`: who its call named; or hunting
  them) is called off, `slate.standDown`: one that hasn't pulled out stays, one on the road turns
  for home with lights and siren off, and the HUD's ETA goes. Not if someone else is named,
  wanted, being chased, or within 80 studs of where it was going.
- The grace (`RESPAWN_GRACE` 20 s unseen) now starts at the death and again at the respawn, and a
  fresh crime ends it.

Still a crime after the slate: seen in a house or carrying something heavy, a shot or a blast
in an officer's earshot, hurting an officer or a police car by hand, a call or a camera while
you're there, a police car's door. `career police` says what last put them on you.

`Creatures.onPlayerDied`: tracked creatures within 45 studs of someone
downed or killed walk off (`Minions.leave`) unless another living player is within 28. Verified:
the creeps despawned one by one over ~20 s after the kill.

## 100% Oxygen and demolition (agent + lead; verified live: lift-off, rise, flight, fireballs through a house wall, 6 clicks → 6 blasts in 1 s)
Gear `Oxygen` (a consumable: $2,500 for five, ten at most, hotbar `CareerOxygen`; server
`Career/Oxygen`, client `Career/Oxygen`). On a job, clicking with the canister puts a mask over the
face; a long breath in (`Shared.Oxygen.Breath`, 1.4 s), then 45 s of flight (player attrs
`CareerOxygenAt` / `CareerOxygenUntil`; another breath restarts the 45 s, never stacks). Flight is
client-driven: a LinearVelocity and AlignOrientation on the root, PlatformStand. W flies where the
camera looks, back and strafe follow the camera (free look, Left Alt held: by the look at the
press, `client/FreeLook`), Space/A rises and C/B sinks (touch: Up / Down);
110 studs/s after a 0.55 s ramp, hover with a drift when you let go, a ceiling 500 studs over the
ground. The last 6 s or more: laboured breathing, greying edges, a guided soft landing; Body never
counts the flight as a fall, but a breath that ends high up falls as usual. Flying with the
flashlight or bat in hand, **every click throws a fireball** from the left fingertips to the
crosshair (2026-12-13, "Fire weapons" below: `ClickGap` 0.1 s; held down, or E, one every 0.16 s):
320 studs/s, range 3,000 (to the town's edge at most), along Gun.cast,
breaking panes on the way. Where it lands: `Grenades.explode` ×2.5 (the thrower spared, teammates
flung only within 14 studs), `Gun.carHit` 45 on a car, a pool of fire 12 studs round, and
`Career/Demolish.blast` within 20 studs (up to 90 parts a fireball). (Before: 0.12 / 0.45 s, 230
studs/s, range 650, ×1.1, one to three fire patches, 13 studs.)
Demolish indexes the town's `House_*` models and Landmarks (never the abandoned house) on their
first hit; each blast tears loose up to 60 parts nearest first (furniture models up to 18 studs
whole), charred, flung, colliding, prompts off, anchored at rest or after 15 s (500 in the air at
most). Wooden doors come off (`Tools.blowDoor`), panes break, cameras and speakers break, loot is
knocked flying (`Handling.knock`). Ground-level flats, basements, parts over 60 studs, trees,
safes, boards, cells, holdables and cars never move. 7 AM (`clear`) puts every part back. The
"Someone called the police." line now shows once per 15 s (a fireball spree called them house after
house). Studio: `career oxygen [n]`, `career fly [off]`, `career fireball [deg]`, `career demolish`,
`career debris [clear]`.

## Rapid fire (lead, the user's call)
The fire staff, the spell book and the oxygen fireballs fire on every click (0.12–0.15 s at most,
server-checked). The minigun alone stays hold-to-fire: it already sprays. (2026-12-13: every
weapon now does both, a tap and a hold: next section.)

## Weapon input, rates, bullet holes, the gun light's low (agent, 2026-12-13; verified live: E and hold fire, the rates, holes, the light's three steps)
(Superseded the same day: **E no longer uses the weapon; it switches first / third person**. See
"Second playtest list". What follows about E is how it was; the tap, the hold, the rates, the holes
and the light stand.)

Every night, not Career alone. **E uses the weapon in your hands** (`Config.isWeapon`: the bat,
anything in `Config.Guns`, an item with `Swing`), as a click does, unless E has something to work:
a prompt on screen or gone within 0.35 s (`client/Reach.busy`), or anything that sank the key (a
hiding place's "leave", the car's "get out", the buy confirm's "yes"). E is never sunk, never
grabs or throws what Carry would, and never opens the box-of-rounds offer on an empty gun (E is
that confirm's "yes"). The mouse, R2 and the Use button are as they were.

**A tap and a hold** (`UI/Hotbar.attempt`): tapped, a weapon goes as fast as its `Cooldown`
(`Config.useGap`: pistol 0.1 from 0.15, bat `BatCooldown` 0.2 from 0.22, axe 0.3 from 0.55), and a
tap up to 0.35 s early waits its turn instead of being lost. Held down (the mouse, R2, the Use
button or E) every weapon keeps going at `Config.holdGap`: its `Hold` (pistol 0.24, bat `BatHold`
0.36, axe 0.5, fire staff 0.2), else its `Cooldown` if `Auto` (AK 0.11, minigun 0.07, the flame
weapons), else twice its `Cooldown` (0.25 at least): so a gun added to `Config.Guns` later repeats
with no more code. The server holds each use to `Config.serverGap` (the tap gap less `UseSlack`
0.12, never under 0.6 of it): `Gun.use`, `Items.use` for the bat and registered uses, and
`Career/Tools`' `AXE_COOLDOWN` 0.18. Ammo rules are as they were.

**Bullet holes** (`client/Gun`): "GunFx" and each "GunBurst" hit carry the part a "World" round
struck; each client lays a small dark mark there (pale on a dark surface), flat on the surface,
turned at random, welded to the part so it rides a door or a car. Client-only and pooled
(`workspace.BulletHoles`, attribute `Showing`): 60 at once (the oldest makes way), 40 s then a 5 s
fade, none past 250 studs from the camera, none on terrain, on anything thinner than 0.4, or on an
unseen part (but a car's hull, on its sides). Never on people or creatures (not "World"); a
heist's panes keep their own holes (`Handling`), and the flame weapons and the fire staff leave none.

**The gun light's low**: with a gun that has the gun light in hand, F steps full → low → off →
full (`Hotbar.lightKey` → `stepGunLight`), and the hint under the hotbar says what F does next.
Low (`Config.GunLightLow`: brightness ×0.5, range ×0.75, the plain bulb even with the super
flashlight, `Config.lightReach` 1) is the player attribute `GunLightLow` ("GunLight" request →
`Gun.setLight`; needs the perk), drawn by `client/Avatar` for you and for everyone else. Off and
on are the flashlight's own switch (the "Flashlight" request: `FlashlightOn`, and with it
`CareerHeadlampOff`), so one off covers the gun light and the headlamp alike and nothing relights
by itself when you change what's in hand; low is the gun's alone and comes back to full only when
F brings the light up from off. With anything else in hand F is the flashlight / the headlamp,
on and off, as before. A lit gun now answers F with no flashlight on you and no headlamp.

Studio: `career rates [seconds]` (each weapon's tap / hold / server gap, and what the server took
from you in the last seconds: `Accepted`, `PerSecond`, `MinGap`), `career gunlight [full|low|off]`
(grants the gun light if you lack it, sets the mode, returns the state).

## The store (agent; verified live: tools into the bag, the 5th order and a pistol on the floor by the stool, "You've already got one.", PRANKS tab, hotbar shows only what you have)
In a Career round nothing is bought anywhere but the truck's computer, at base or on a job (`Shared.Nights.Career`
`inRound` / `atStore`: CareerPhase "Base" or "Heist", and `AtComputer`). The hotbar shows only what you have
(the trolls you've charges of past the divider; no dim squares, no prices) and no square, key,
bumper or empty pistol opens the buy confirm (`UI/Confirm.blocked`; the pistol says "Out of rounds.
The computer at base sells them."). Server side every buy is the store's: `Career/Upgrades.order`
takes "Upgrade", "Gear", "Gun", "Perk", "Ammo" and "Prank" (`count`: a pack) only at the computer,
and `Gun.buy` / `buyPerk` / `buyAmmo` and `Trolls.buy` hand a Career round's requests to it
(`Game.CareerShop.order`). The lobby and every other night are as they were. The store's sections:
UPGRADES and GEAR as before, WEAPONS (the five guns, the gun light and the super flashlight, the box
of rounds) and PRANKS (Slap, Jumpscare, Fart: `Config.trollAvailable` for Career, so never the
Bigfoot; the button orders the biggest of the troll's packs you can pay for under its cap, as the
confirm did; "Have n"). Prices, packs and caps are the game's. An order is one of the thing: a
tool, a gun (with its rounds or a full belt) or the flashlight / bat after a loss goes into your
kit ("Crowbar: in your kit."); consumables keep their packs and caps (the pouch). Never a second
one: "You've already got one." (2026-12-12: the kit takes no bag room, so an order never goes on
the floor any more; `Storage.overfull` is gone, `Storage.layOut` and `ctx.benchDrop` are kept with
no caller. Before, an order with no slot left lay by the workbench, "No room on you. It's on the
floor.") "Pick up" works at base too (never "No room": the kit has no cap). At a heist's start gear lying in the truck's back rides
along in it (`Storage.start`). At 7 AM (`settleGear`) gear stowed in the truck, lying in its back,
or lying anywhere in the base yard (`Shared.BaseYard`) goes back to its owner ("Your crowbar was
waiting at base."); anything else dropped is lost for good and ordered again. Forgiving (a session's
end or start, after 7 AM) also clears the models still lying about, so nothing's had twice. Known
edge: a gear model carried into the sell crate is sold for $0 and so lost.

## The truck's workbench (lead; verified live)
The store's computer moved from the site office into the truck. Across the cargo box's front wall
stands a workbench (Creator Store "Workbench", 129587597624069, scaled to 8.4 wide: pegboard,
shelves, a vise, bins) with the monitor, keyboard, mouse and clamp lamp left of its middle
(`Base.workbench`: the top and the pegboard found by rays, so the monitor sits on it whatever the
model), and a wooden shop stool before it (Creator Store 2782193901, `ShopStoolModel`, with an unseen
`Seat` "ShopStool" on top: `Base.stool`). "Use computer" (a press, at base and on a job: `B.shopPrompt.Enabled`
follows the phase, `Session` storeOpen; the truck setting off or coming home logs everyone off: `logOffAll`) sits you on the stool (`Session` sitDown) and opens the store; LOG OFF, Esc,
standing up, going down or the job ending logs you off and stands you in the aisle behind the stool
(`Base.offStool`). A buy with no room lands on the floor beside it (`Base.benchDrop`, ctx.benchDrop).
The job board moved to the left wall forward of the bench, the blankets onto the bench's back end.
The job is now called "Rural Town". The crew's own gear in the sell crate isn't sold: it stays in
the crate. Fixed on the way: the truck model's PrimaryPart (its floor) had become its pivot, so
every `moveTruck` sank it 3.35 into the ground with the door floating over the roof
(`Floor.PivotOffset` now keeps the pivot on the ground under it, as all Base's frames assume).

## The scooter (agent; verified live: rides, 37 studs/s on grass, folds away when you go down)
An electric kick scooter, Career-only tool gear ($750, `CareerScooter`, in the kit). Server
`Career/Scooter`: a click with it in hand on a heist builds `CareerScooterRide` under your feet
(~65 welded parts: deck with grip tape and battery, raked fork, two urethane wheels, folding stem,
T-bar with grips and a thumb throttle, rear brake fender, a stem headlight with two SpotLights),
hung off the root by the Motor6D `ScooterMount`; player attr `CareerScooter`. Click again, switch
items or grab something to fold it (a stumble above 38 studs/s); seats, hiding, grabbed, down,
cuffed, ragdoll, cutscenes, crawling, the computer, oxygen, death and leaving the Heist phase take
you off it; no heavy loot, no trunk. Client `Career/Scooter` drives you to 67 studs/s (50 mph; the
car 62 = 46) with ramp, momentum and gentle surface penalties (grass ~56, sand ~54, mud ~51).
2026-12-13 ("the scooter should be able to go up to 50mph"; verified live: 50 mph on the road,
0 to 50 in 2.2 s; 42 on grass): 50 on every
hard surface, not asphalt alone (a sidewalk read 49, the gravel shoulder and floors 48); soft
ground costs pace only after 0.35 s on it (a worn road's patches don't dip the speedo); 0 to 50
in about 2.3 s (was 3.1: the last few mph crawled); a stick 60% forward is flat out (pushed up
and across to steer it was 0.7 of the throttle, 35 mph); the "no phantom pace" cap goes by how
fast the body moves, not by the heading alone (it read a bend as slowing); and rolling freely,
the body is topped up to the speedo's pace, whatever the humanoid makes of a WalkSpeed of 67.
A/D steer and the view follows; Space jumps 7.4; in the air Q/Y spin, Z/X tailwhip, R/B backflip (big air
only); landing a trick under 82% or falling over 80 studs/s is a bail. Crashes (client-reported,
the server caps the claimed speed at what it saw plus 12): a wall or car head-on at 45, a creature
at 30, a person at 22 (they're knocked down too) throw you (4–15 health, never fatal); a whole
window at 28 breaks and you go through. Headlight L / F / d-pad right (attr
`CareerScooterLightOff`), drawing creatures like a torch; an electric whine of radius 14–42 by
speed. Studio: `career scooter [take|info|bail]`, `career ride [off]`, `career scooter speed
[reset|off]` (2026-12-13: mph now, the best of the last second and of the ride, 0 to 50 from a
standstill, and the rider's own speedo: the pace asked and done, the ground and what it costs,
the throttle).

## Hacking (agent; verified live: the ATM on the gas station's wall by its door, a gold card run on the skimmer for $260)
A three-level upgrade (`Hacker`, "Hacking", $300 / $700 / $1,300; rules in `Shared.Nights.Career.Hacking`;
server and client `Career/Hacker`). Homes hold a few bank cards as loot (Debit, Gold, Platinum,
Black; size S; face value $5–$25, the better ones in Rich homes and Mansions; a town short of cards
gets one or two swapped in at the heist's start). Running a card turns the best one in your bag
your level allows (1 Debit; 2 + Gold; 3 + Platinum and Black) into cash of about $120 / $300 / $650
/ $1,500 (4 s), at the town's ATM ("Run a card") or anywhere with the Card skimmer ($250 tool, on
sale only with Hacking 1+, in the kit), which stops if you move, are hurt or put it away; a full
bag drops the cash at your feet. Each heist a part-built ATM stands against the outside wall of
one store, beside its front door where the wall is solid, under a small lamp. "Hack the ATM"
(hold 10 / 8 / 6 s by level, quiet key beeps) works once a heist and pays about $400 / $800 / $1,400
in 3–5 bundles from its cash slot; then it's out of service and its silent alarm calls the police
15 s later. Without the perk a press only says what it takes. Studio: `career hacker [0-3]`,
`career cards [town]`, `career atm [here|reset|crack]`, `career skim [run|take]`.

## Audit pass 2 (lead + 2 read-only audits + 3 fix agents, 2026-12-11, late)
Verified live unless marked (code).
- **Store on a job:** the truck's computer works on a heist too (above). Verified: a molotov
  bought mid-heist went straight to the hotbar.
- **Intro:** a night can set its own `IntroLastHold` / `IntroNameTime` (`Config.introNameTime`).
  Career's is 0.4 / 3.2, so about 6 s from START to play (was about 13). The map's loading
  (`Nights.awaitClients`) still comes first.
- **Bat:**
  - Glass uses your real aim, pitch included (`Items.use` hands `swingBat` the camera's look). The
    flat look ran at head height into the wall just under a house pane's sill, so no window broke.
  - `Items.batGlass` (Handling's `strikeWindow`) breaks a house pane at once; a storefront takes two.
  - Nothing is hit through a wall (`Items.clearReach`, from the eye to the target). That covers
    players, creatures, residents, bodies and the monster; the axe uses the same check (`Tools`
    inReach).
- **Residents:**
  - They see out of windows: anyone inside, or within 70 studs of the front, is watched, and panes
    don't block sight. Seen: "Help!", then the first one dials. The 9-1-1 keypad tones and ringback
    play from the phone (`CareerDial911`, our own `assets/sounds/Dial911.wav`), then the police
    are called.
  - A house calls again after 20 s (`CALL_GAP`, was 40).
  - Heard (footsteps or any noise in their ear's reach, half through walls): "What was that?",
    at most once every 9 s each, and they face it.
  - Party guests still mind only weapons (P).
  - Studio: `career residents hear` (a sprint's noise where you stand).
- **Clicks:** `Hotbar.addIntercept(fn, order)` is one ordered list: Carry first (hold, throw, the
  grenade's aim), then the spell book, then Oxygen. The old wrappers swapped places every frame and
  dropped Carry, so click-to-hold, throws and the grenade arc were dead.
- **Downed or ragdolled:** the loot, bag and tool prompts go out of reach (client Carry
  `handsOff`); Storage, Loot and ZipTies refuse it server side. `Items.ragdoll` skips a downed
  player.
- **Off a job:** the tonic, skimmer, grenades, smoke bomb and molotov say "Save it for a job." and
  spend nothing. The sell crate's "Empty your bag in" is gone (a bag is never full at base).
- **Zip ties:** not with your hands full (client and server).
- **Leaving the crew:** `Night.onPlayerLeft` (new optional hook, `Round.leave`) clears the
  upgrades' stats, the computer and the player's dropped gear.
- **Physics (code, mostly):**
  - Held loot keeps up with a fast holder, and a long fall always lands on the ground, never back
    at the release point in the air (Handling).
  - Things don't anchor on a car, a character or loose parts. Demolish knocks the loot nearest
    first, plus any standing on a part it tore loose. Past 500 loose parts the flying ones are
    hidden, not frozen in the air.
  - Released items don't collide with the holder until clear. No climbing a window on the scooter.
  - NPC ragdolls use the Ragdoll collision group, restored when they get up (verified).
  - Bodies anchor only once at rest on solid ground.
  - The minigun's burst knock has no lift. The blast fling scales with health share and is
    capped, with a random flat direction when the blast is straight under you.
  - Throws carry the thrower's velocity (server and the client's arc).
  - Cars: a burnt shell is solid to other cars and to rays; a sunk car that blows up stays a
    wreck; a summoner's car spares their own creeps; a dead rider's limbs are all server-owned;
    the teacher's throw says "Thrown from the car."; a burnt parked car's picks go off.

## Day camp, people, police and glass pass (lead + 3 agents, 2026-12-12)

Verified live unless marked.

- **Base camp by day**: see "Base camp" above. Props are grounded with `Parts.settle` (exported as
  `Base.settle`): the chop spot's drum and crate, the store props and the parked cars.
- **People**:
  - Long sleeves on everyone (`look.sleeves` colours both arm segments; the hands keep the skin).
    Skin runs from pink to brown, and no paler than `Bystanders.humanSkin` lets it be
    (2026-12-13: "Human skin, no Pal Hair" below). The police too (2026-12-13, `Police.looks`: they'd been missed
    and had bare arms): patrol and the station in navy sleeves the colour of the shirt, the
    tactical unit in a darker navy shirt and sleeves under its black vest (it was charcoal).
  - Guards: a light-blue uniform shirt with SECURITY lettering, a badge, epaulettes, a duty belt
    and a navy cap. A pistol rides holstered at the hip and is drawn into the right hand to shoot
    (shots start at `DrawnGunMuzzle`).
  - Wall clipping: `wallRoom` / `easeOff` / `clearWalk` (WALL_MARGIN 1.6) keep spawn spots,
    corners and walks off the walls.
- **Sight, about four body lengths**: residents SIGHT 22 (10 in the dark, ×1.25 at the edges,
  your light ×1.15 up to 1.5×). Guards SIGHT 24. Cops SIGHT 24 and CHASE_SIGHT 28. Through a
  window as before.
- **The bat on people**:
  - Two blows: the first knocks them over limp for STAGGER_TIME (2.4 s; guards 2), and a second
    within STAGGER_WINDOW (25 s) knocks them out (KO_TIME 15, settled where they lie). The axe, a
    car or a throw is out at once.
  - The ragdoll handles both Motor6D and AnimationConstraint rigs. `smack()` layers three hits.
  - A knocked-over caller's 9-1-1 stops at once (client People `stopDial`).
- **Cops**:
  - Much tougher: `HURT.Bat` 0.5 against 3 hp, so 6 blows (the tonic bat takes 3).
  - Calls: GameState `CareerPoliceETA` drives client Career/Heat's "Police on the way · 0:42",
    then "Police are here." A real 911 call gives 16–26 s before the car sets off, plus the drive;
    the debug `call` gives 2 s.
  - Spotted: "Spotted by the police." with a dispatch crackle, then "Wanted · 0:30" (each
    sighting resets it) and "Lost them."
  - Chase music: `CareerCopChase` = APM "Police Chase" (1842577632), volume 0.25, only while
    you're wanted (the user's exception to no chase music).
  - Sirens are looped on the server per car (Volume 1.5, heard to 350 studs) until 20 s after
    arrival. The client's old `Siren` attribute loop never fires now.
- **Stealing a responding police car** (not the station's): "Search the car" (hold 3 s, once)
  puts 2–4 police-themed loot kinds in your bag. "Drive" (instant) turns it into a Career FreeCar
  with a trunk, and the crew radios for backup. It can't be sold at the chop spot.
- **Police cars have hp** (2026-12-12): a cruiser 100, the armored SUV 250, worn like any Career
  car by `Vehicles.Wreck` (a round = gun Damage × 4, bat 12, fire 4/s, a blast all of a cruiser
  inside 9 studs and up to 70 out to 20). Rounds, napalm globs, fire bolts and the bat reach them
  through `Gun.carTarget` (the `CareerPoliceCar` tag); blasts through the Explosion noise; fire
  through `Flame.heatAt`. A thin bonnet plume under 35 %. At 0 it goes up wherever it is (bay,
  road, scene): the crew inside dies with it (you're wanted, backup's sent), and it becomes a
  burnt Career FreeCar wreck via FreeCar's explode, so its blast sets off cars and people round
  it. A crew that wasn't inside comes again in a new car on the road in (only dead crews end
  the police for the night). Debug: `night career copcar [hit n | boom]`.
- **Instant E**: Take, Carry, Drive, Get in, Climb through and the trunk's G "Take out" all have
  hold 0. Locks, glass cutting, safes and boards keep their holds.
- **Driving**: in a car seat the zoom opens to 32 studs (`CAR_ZOOM_MAX`), so you can scroll out
  to third person.
- **Death**: you respawn inside the truck (`Session.respawns()` returns `Base.truckSpawns()`).
- **Shelter** (code-reviewed, not live): inside the truck's back or any house, creatures and the
  teacher outside can't see you; whatever is in there with you can (`Creatures.sheltered`,
  hooked into `Minions.shelter` / `Monster.shelter`).
- **Glass**:
  - Panes are never clearer than GLASS_SEE 0.22, with sheen 0.16 and a faint green-grey tint;
    Glass material at 0.38 still read as an empty frame at night.
  - A crack whitens the pane and drops its transparency by 0.12.
  - A break throws 10–22 shards (45% big wedges), leaves slivers in the frame's corners and
    edges, and layers three glass sounds.
- **Upper floors**: ground-floor walls stop at the slab's underside. A live scan found all 69
  that meet an upper floor at or under it. Kit.slab bares the grass under the mansion, and a scan
  found none under any of its floors.
- **Inventory pictures**: loot shows its own model in a ViewportFrame (client Career/LootView:
  `ReplicatedStorage.CareerLootModels`, built once by `Loot.init`). The kit keeps the hotbar's
  images (Shared.CareerIcons.kit). Debug: `night bag Id,Id,...`.

## No regulated content (2026-12-12)

Roblox moderated the account over an uploaded loot icon of a wine bottle ("illegal or regulated
content": alcohol, drugs, tobacco, bomb or weapon making). Nothing like that goes in the game or
in any upload: no alcohol, tobacco, drugs, gambling (lottery, scratch cards) or how-to-make
weapons. The five such loot kinds were swapped like for like (same size, value, rooms, places):
Wine → Espresso pot (`MokaPot`), Crystal decanter → Crystal bowl (`CrystalBowl`), Champagne →
Mirror ball (`MirrorBall`), Carton of cigarettes → Box of batteries (`Batteries`), Scratch cards →
Gift cards (`GiftCards`). The mansion's wine cellar is now the basement cellar (storage racks), and
the gas station's cigarette rack and lottery dispenser are a stock rack and a gift-card stand.

## Monsters heal, people don't (2026-12-12)

The user: "make it so monsters can heal while you dont attack them, cops dont heal". A monster
left alone 8 s since its last hurt heals 10% of its full health a second back up to full; any
hurt (bat, axe, gun, fire, grenade, a cop's or a guard's round) starts the 8 s over. One helper,
`server/Regen` (`Regen.step`, its `DEFAULTS` the place to tune), used two ways:
- Minions: a def's `regen = true` (or `{ after, rate }`), ticked in `step` on `m.health`. Career
  sets it on every creature kind (Creatures `define`: creeps, grinners, the teacher's grinners,
  the tall thing, gnomes, dogs, the big one, the abandoned house's copies) and on the spell book's
  summoned creeps. Not the cultists: they're people. Dead stays dead; the big one doesn't heal
  while it plays dead, and its rise starts the 8 s over (it gets up at half, as before).
- Monster: a killable profile's `killable.regen` (Career's `KILLABLE`). The teacher heals only
  while he's up: not while stunned or down (a gun's 30 s, the flames' 15 s), and never once dead.
People never heal: officers' and guards' `hp` only ever goes down (a wounded officer's carries
over in his crew), and residents have no health to heal (blows and rounds are states).
Debug: `night career hp [radius]` (creatures near you, health of full), `night career teacher
hit` (10 off him) and `teacher hp`; GigglesDebug `hitminions [radius] [damage]` hurts them.

## Two inventories (2026-12-12)

The user: the kit and the loot are two separate inventories.
- **Kit**: what you buy and bring (the flashlight, the bat, the tools, the guns, the pouch of
  consumables). It's the hotbar, and it takes no loot room and has no cap: an order always goes
  straight into it ("Crowbar: in your kit."), and "Pick up" on dropped gear never says "No room"
  (only "You've already got one."). The computer's "Bring tonight" boxes still decide what comes
  along on a job. `Shared.kitList` / `BagKit` still list it for the inventory; `kitSlots` is only
  a count now.
- **Loot bag**: what you steal. `Shared.bagSize` = `BagBase` 8 + the Bigger bag's 2 a level (six
  levels: up to 20), the kit not counted (`bagTotal` is kept as the same number). Server
  `Storage.bagSize`, the `BagSize` attribute, the HUD, the inventory and the store all read it.
- **Gone**: `Storage.overfull` and the order-on-the-floor path in `Upgrades` (`deliver`).
  `Storage.layOut` and `ctx.benchDrop` stay, with no caller.
- **Bag HUD** (client `Career/Bag`): a column on the right side of the screen, one slot a row,
  top to bottom, centred between the dollars (top 108) and the speedometer (bottom 140): a full
  row has the name, the worth in gold and the loot's own 3D view (LootView) at the row's end; an
  empty one is a dim bar; `BAG 3/8 · $245` over it. Rows are 46 tall at most and shrink to fit the
  slots (8 to 20) and the screen; below 22 the empty rows thin out first (to 6), then the whole
  column scales down (UIScale, not under 0.5). On touch it's the pictures only, 6 from the edge
  (clear of the jump button), over the bottom 104. The pouch's line ("Grenades 2 · Zip ties 5")
  stays bottom left over the lives.
- **Inventory** (I): title INVENTORY, sections KIT and LOOT BAG, `BAG 3/8 · $245` at the top.
- **Store**: the gear's lines lost their slot talk ("One bag slot.", "Shares the pouch"); status
  lines read "Yours till it's lost" (a tool, a gun), "Lost on a job" (the flashlight or bat after a
  loss), "Always on you" (the lockpick), "The headlamp's your light", "Kept for good" (the gun
  lights); the footer reads "Loot bag: 8 slots."

## Guns in hand (2026-12-12; agent, lint-checked, not yet seen live)

The user: "i dont see cops or security guards holding their weapons when they attack". Officers had
no gun at all, and the guards' pistol was a 0.66-stud sliver lost in the blocky fist. Now
`Career/Armed` (a helper of Cops and Guards, not a part) gives each one a real gun: the players'
own model (`CreatorStore.Gear.Pistol` / `.Rifle`, as server/Gun holds it), else server/Gun's part
build. It is a size up on these bodies (pistol 1.25 studs, rifle 3.2).
- **Put away**: the pistol sits barrel down in the holster at the right hip (Police's holster;
  the guards' holster grew to fit it). The tactical rifle is slung across the vest, muzzle by the
  left shoulder, and replaces Police's metal stand-in bar (Cops removes it).
- **Drawn**: the gun is up in front of the eyes in both hands. It is placed from the head like the
  players' hold (`HOLD`) and pitched at the target on each shot. The arms come from client/Avatar's
  two-bone reach, solved on the server once per draw or new pitch.
  `Bystanders.hold(model, pose)` keeps them there: a Weld at each arm joint's rig attachments
  takes over and the joint is switched off, so the walk and run anims can't swing them. This
  works for Motor6D and AnimationConstraint rigs, with nothing per frame.
- **When**: officers draw while they're after someone wanted (Pursue, Hunt and the looks in
  between, not at a downed target, who gets cuffed) and for 2 s after a creep is in their
  sights. Guards draw while they fight, as before (`drawn`; kit.pose no longer does "aim").
- **Shots** start at the muzzle (`Armed.muzzle`), or from in front of the face as before when
  the muzzle is through a wall from the eyes. The client shows a brief spark there as well as
  the flash light.
- **Down**: `fall()` lets go of anything held before the ragdoll, so `goLimp` sees the joints as
  always. A drawn gun stays in the limp hand (massless, no collisions, rays or touches). Up again,
  the next tick re-holds it or puts it away. A tied guard's pistol goes back in the holster.
- Debug: `night career aim` (every officer on his feet holds his gun up, nobody shot) / `aim off`;
  `night career guards aim` / `guards holster`. Then `night career wanted` and `night career call`
  or `swat` for the real thing.

## Free look (agent, 2026-12-12; lint-checked, not yet seen live)

The user: flying on the oxygen "its hard to fly and then aim … i wanna be able to move and shoot
at the direction i want in the same time", and on foot they want to keep running one way and look
behind. No A/D turning ("maybe instead we might have some way to lock something").
`client/FreeLook` (every night, not only Career): **hold Left Alt** (pad: click R3 in to toggle,
which takes R3 from the default camera's zoom; V / d-pad up still switch views). The way you were
looking at the press is locked: WASD / the stick move by its heading (the ControlModule's
`moveFunction`, wrapped), run, crouch and jump as ever; the mouse turns only the view. The body
still turns with the view (so the gun and the torch arm stay on the crosshair and the first-person
body is unchanged; the legs run as when backing up with S). Flying (`Career/Oxygen`), WASD go by
the whole locked look, pitch too; Space / C still straight up and down. On the scooter
(`Career/Scooter`), W no longer eases the heading round to the look. A quiet "FREE LOOK" (Oswald
12, off-white, half transparent) under the crosshair while it's on. It lets go (a fresh press
needed) on death, a new body, a seat, hiding, the intro or a cutscene, grabbed, down, cuffed,
ragdoll, crawling, a car or the van, the computer, the Roblox menu, a panel or Tab freeing the
mouse, the camera taken, or the window losing focus. To take it out: the file, its line in Main,
`FreeLook` in Oxygen's `fly` and Scooter's `drive` (and their requires), the lobby's "Hold Alt"
line and Oxygen's hint sentence.

## Creatures round cars and fire (agent, 2026-12-12; lint-checked, not yet seen live)

The user: "sometimes the npc monsters get stuck walking into a car, or they dont avoid the fire on
the ground".

**Why it happened.** A creature ran straight at you whenever one ray from its root to you was
clear. That ray slips over a car's bonnet or boot, past a corner, or through glass, since a
FreeCar's non-collider parts don't take queries. So the creature ran into the car and pushed
against it: nothing noticed it was getting nowhere unless you were up out of its reach. Fire never
came into its walking: patches had no tag and no PathfindingModifier.

**What changed.** New `server/Steer` does the avoidance. Minions' `moveTo` (every kind's walking),
the teacher's `walk` and Creatures' own `steer` all use it. Details are in docs/NIGHTS.md,
"Getting round things".
- A parked car in the way (a stopped FreeCar, a police car, the Neighborhood's old cars, now
  tagged `SteerAround`, and a wreck's hull) is walked round by the corner on the shorter side.
  Someone crouched against its far side gets reached round the car. Someone up on it is still
  Out of reach's.
- Fire on the ground: Flame's patches (`startPatch`) are tagged `GroundFire` with `Radius`, and
  carry a `FireZone` with a `Fire` PathfindingModifier (paths cost 30 a stud). So are the yard
  fire pits. Creatures go round fire. When chasing, they go into a fire after someone standing in
  it, and charge through once going round has got them nowhere for 3.5 s within 22 studs (a ring
  of fire is no hiding place). The teacher ignores fire: patches don't catch him.
- Stuck: they path, then step aside and go round the other way. The teacher steps aside on his
  2nd and 3rd stuck checks, before his old teleport on the 4th.
- The cultists' ring round a car you're sitting in stands beside the car, not in its side.

**Testing.**
- `GigglesDebug steer` lists every creature, nearest first: straight | path | car | fire | boxed |
  sidestep, and "(brave)" while charging through fire. It also shows how long each has been stuck
  and how many cars and fires Steer knows.
- For a car: `night career parked here` (a locked car 14 studs in front, side on), step behind
  it, then `night career spawn creep`. Watch for "car" and a walk round the corner, never a stuck
  count climbing.
- For fire: with one coming at you, `steer fire 3` lights a wall halfway (they should go round),
  and `steer ring` lights a ring round you (they circle, then come through after ~3.5 s).
- Not verified: whether the navmesh honours a `CanQuery = false` `FireZone`. The steering doesn't
  need it. Check with Studio's "Show Navigation Mesh" and its labels.

## Hotbar pages and the store's keys and text (agent, 2026-12-13; verified live: 23 items on three pages, Q, Enter buys)

The user: "after enough items, i run out of the hotkeys 1-0"; "you should be able to press enter
on your keyboard to automatically buy if you have the funds"; the store's names and prices are
"way too small, like the level is literally bigger"; "the text description for the items is hard
to read".

**Hotbar pages** (`client/UI/Hotbar`). With all the gear there are over ten squares and only ten
number keys.
- The bar shows a page of ten squares (`PAGE_SIZE`). Keys 1 to 9 and 0 pick from the page
  shown, so the first ten work as before.
- Past ten, a chip stands at the bar's end: the page key in a key cap, "PAGE", and "1/2". **Q**
  (`PAGE_KEY`) turns the page, round to the first again. So does a click or tap on the chip.
- The page follows what's in your hands whenever that changes: the bumpers (which still step
  through every square), F, a buy, a server re-equip. Otherwise it stays where Q left it.
- The bar is never wider than ten squares and the chip (about 790 px), so it only shrinks on
  screens narrower than that.
- The divider before the trolls shows only on a page with squares on both sides of it.
- Not the mouse wheel: it's the camera's zoom (first person out to third, `client/Avatar`), and
  a trackpad scroll would spin through the squares.
- Q is free on foot. The scooter's spin takes it in the air at its own higher priority;
  spectating rebinds it while you're down.
- `Bar` (PlayerGui.Hotbar) carries the attribute `Paged` = "<squares> <page>/<pages>" for tests.

**Enter orders** (`client/Nights/Career/Session`, "The store's keys").
- While you're on the computer the action `CareerStoreKeys` is bound at High priority: up / down
  move the picked row (the list scrolls to keep it in view), left / right change the section,
  Enter and keypad Enter order the picked item. A gamepad: the d-pad, A orders, B logs off.
- Enter runs the row's own `press`, the same code as the ORDER button, so it sends the same
  "Drive" request. At most one order every 0.45 s (the server takes one every 0.4 s).
- With nothing to order, or not enough cash, nothing is sent. The line where "Order placed"
  goes says why: "Crowbar · Owned", "Minigun · $1,300 short".
- Keys don't count for the first 0.7 s (the window is still coming up). The keys are sunk while
  the store is open, so the arrows don't walk you off the stool.
- ORDER shows its key small beside it ("ORDER  Enter"); the footer reads "Arrow keys: pick ·
  Enter: order".

**Bigger text in the lists** (same file; the sizes are constants above `card`).
- Why it looked wrong: Oswald has a tall line and narrow letters, so at TextSize 22 its letters
  came out smaller than the typewriter status line's at 15.
- A row is now 80 high in a 420-wide list: the name at 30 (`NAME_SIZE`), the price or `Owned` /
  `Maxed` / `Full` at 26 (`TAG_SIZE`) at its right, the status under the name at 16 in the reading
  face. A name too long for its 200 px ends in "...".
- The page: the name at 34, the till's price at 32, ORDER 170 × 44, the balance in the header
  at 28.
- The window grows on a big screen (up to 1.3×, `STORE_SCALE_MAX`, leaving 48 px round it) and
  still shrinks to fit a small one (0.45× at the least). It re-fits while open.

**Readable descriptions.**
- `Theme.Read` (Gotham, regular), `Theme.ReadSize` 17, `Theme.ReadLine` 1.3 and the helper
  `Theme.reading(props)` are the game's reading text. It was the typewriter face at 15, 18%
  transparent, at the default line spacing.
- The store page's line about the item uses it at full strength, in a 522 px column (60 to 70
  characters a line). A line too long for its five lines steps down a size (`DESC_SIZES`).
- The store's status lines, tagline and footer use the same face, smaller.
- The store window is a plain Frame now, not a CanvasGroup: a group draws its words into a
  texture, which softens them (more at low graphics quality). It comes up and goes behind a veil
  of the page's colour instead (`veilStore`).
- `UI/Confirm` (other nights' buy card): its line about the thing is reading text at 14, and the
  card grows to fit it (it used to run over the balance line at three lines).
- `Career/Inventory`: the pouch's line and the footer use the reading face at 13.

**Debug** (all under `night career`):
- `shop [upgrades|gear|weapons|pranks]` puts you on the stool with the store open at that
  section.
- `shopkey up|down|left|right|enter` presses that key at the store.
- `hotbar [n]` gives things until the hotbar has `n` squares (default: everything: guns, held
  gear, three of each troll, a candy bar, cutters, a fuse).
- `hotbarkey page|1..0` presses the page key or a square's number key.

## Fire weapons: bigger fireballs, long range, the flamethrower back (agent, 2026-12-13; verified live: the stream, the launcher, fireballs and bolts across the town)

The user: the oxygen's fireballs "should be like an explosion and a much bigger area, and you
should be able to spam it more"; "the napalm, we can have that be its own item, and the flame
thrower is separate"; "the range for the flame staff and the pure oxygen fire balls should be as
far as possible, so in case im flying in the air i can make it rain hell".

**The oxygen's fireball** (`Shared.Oxygen`; server and client `Career/Oxygen`, `client/Flame`).
- Pace: tapped, 0.1 s apart (`ClickGap`, from 0.12); held, 0.16 s (`Cooldown`, from 0.45). E
  throws it too, tapped or held, when no prompt is in reach. The server lets through ten a second
  with three bunched up (`FIRE_BURST`), and 64 of one player's in the air at once.
- Flight: straight, 320 studs/s (from 230), 3,000 studs (from 650) and never past the town's edge
  (`Shared.fireReach`). From the 500-stud ceiling that reaches the ground at any slant.
- Where it lands, in this order: `Grenades.explode` at ×2.5 (from ×1.1; a car going up is ×2.2):
  creatures hurt out to 35 studs, people dead inside 17 and flat to 35, glass out to 40. The
  thrower is never caught; another player only within 14 studs (`FRIEND_REACH`: about the old
  reach, so the bigger blast is for the town, not the crew). Then `Demolish.blast` within 20
  studs (from 13), up to 90 parts a fireball and 240 a second between everyone's
  (`DEMOLISH_RATE`). Then a **pool of fire** 12 studs round (`FireRadius`) and every creature in
  that radius alight.
- A pool (`Flame.spill`'s `opts.radius`, `server/Flame`) is one big patch: flames on its middle
  and on six spots round it, each on the floor there and this side of any wall. One landing on
  another feeds it, it swallows the ordinary patches under it, and at most 16 burn at once
  (`Config.Flame.PoolCap`, of the 36 patches). The patch longest left alone now goes out first.
- On screen: its own ball in the air (`"FireballFx"`, 24 drawn at most), and `"FireBlast"` on
  top of the grenade's `"CareerBlast"`: a white core, a fireball 24 studs across, a ring over the
  ground, a column into smoke, a deeper boom. Spammed, one explosion every 0.2 s is drawn in
  full and the rest lighter (`client/Flame` `FULL_GAP`, `Career/Throw` `BLAST_CROWD`).

**The fire staff** (`Config.Guns.FireStaff`): `Range` 3,000 (from 120), `BoltSpeed` 240 (from
150), held down five bolts a second (`Hold` 0.2). Same clip to the town's edge. `Gun.cast` takes
`opts.passes` (48 for the staff and the fireball, 12 as before for everything else), so a long
shot isn't lost in leaves.

**Two items** (`Config.Guns`, `Config.Gear`, `Shared.Guns`).
- `Flamethrower` ($350, "FLAMER") is a stream again: held, a tick every 0.1 s, 30 studs, a cone
  14° either side. Creatures in it take 0.4 a tick and catch fire, the teacher is licked, people
  go down as if shot, a car takes 2 a tick, and the floor under where it ends burns (down a wall
  to its foot, or up to 14 studs below thin air). `Flame.fire`.
- `NapalmLauncher` ($500, "NAPALM") is the launcher as it was (`Flame.lob`), with its own held
  model (a fat olive tube and a red drum, `server/Gun` `primitiveNapalmLauncher`). No picture
  yet: the hotbar shows its emoji until `Config.IconImages.NapalmLauncher` exists.
- Saves (`server/Data`): a save from before the split has no `NapalmLauncher` entry, and whoever
  owned `Flamethrower` then keeps both. From then on the entry is written (`false` when not
  owned), so buying the flamethrower later doesn't bring the launcher with it.
- `docs/NIGHTS.md` still describes the launcher under the id `Flamethrower`.

**Debug.**
- `:Invoke("gun", "Flamethrower" | "NapalmLauncher" | "FireStaff" | "all")` grants them.
- `:Invoke("flame", degrees, seconds)`: the stream from player 1 (default -12°, 1 s). Returns
  `Reach`, `Ended`, `Floor`, `Caught`, `Lit`, `Patches`.
- `:Invoke("napalm", degrees)`: one glob. Now also `Radius`, `Caught`, `Alight`.
- `night career fireball [degrees]` (default -30): one fireball, no dose needed. Returns `On`,
  `Landed`, `Flew`, `BlastRadius`, `FireRadius`, `Fire`, `Caught`, `Loosened`, `Patches`, `Pools`.
- `night career bolt [degrees]` (default -20): one staff bolt. Returns `On`, `Landed`, `Flew`,
  `Radius`, `Lit`, `Alight`.
- `night career fires [out]` counts the patches or puts them out, as before.

## The king, the shades, the walker; quick grinners (agent, 2026-12-13; verified live on stand-in bodies for the king and the walker)

The user: "you can make the new monster king a new enemy that can summon many other enemies, up to
8 in a group and they also move fast, seeing this monster is a death sentence if you dont run
away, only one of these guys per map, the new shadow enemy will start as one initially, but when
you attack the first initial one then 4 more will come from the shadows, attacking these spawned
ones does not yield anymore, attacking the main one that spawned them initially after their
initial spawn wont spawn subsequent ones, there are a few of these guys on the map in the dark,
the new skinwalker monster will walk around the park, sometimes on the sidewalk, when they see
you, they just stop and stare, if you get close, they sprint at you quickly to attack, and
remember, forest creep enemies or grinners as we called them, should be quick movers".

The three bodies from 2026-12-12 (FleshKing, Shade, Skinwalker) were in the encounter table as
plain creatures for a day. They're out of it. They're the night's **fixtures** now: `Monsters`
puts them out once, 1.5 s after the heist starts, like the cultists. Fixtures aren't in the cap and
are never culled. All of it is in `Career/Creatures.luau` ("The king, the shades, the walker");
each one's numbers are one table there (`KING`, `SHADE`, `SKIN`, and `QUICK` for the grinners).

**The king** (key `Brute`, body FleshKing):
- One a night (`Creatures.king`), in the trees with nobody within 220 studs where the map has the
  room. Dead, there's no second.
- Slow: speed 11.5, under your walk (12). 45 health, and a car does nothing to it (`carProof`).
- It notices anyone in plain view within 70 studs whatever they do (crouched, dark, behind it).
- The moment it's after someone it stands 2.2 s and calls: 1.1 s in, **5–8 grinners** (key
  `Summoned`: speed 25, 4 health) come out of the dark 26 studs behind it and go straight for
  them. Again every 20–28 s while it's after anyone.
- Never more than **8 of its own up at once**. Its packs count in the director's cap, so
  encounters wait while a pack's up, and nothing of its comes out past 28 creatures up
  (`HARD_CAP`) or from 06:00.
- Kill it and what it called runs off. A life lost beside it: it stands 12 s where it is (it
  doesn't leave: Minions' new `stays`).
- With nobody to go for, every 80–140 s it moves on along the woods' edge.

**The shades** (keys `Shade`, `ShadeKin`):
- 3–4 originals, each alone in a dark spot (a yard's edge, an unlit stretch of road, the woods):
  no lamp within 34 studs, 90 from each other, 100 from the truck. One that's gone is put back
  every 300 s, not from 06:00.
- An original trails whoever comes within 75 studs of its spot, no further than 130 from it, and
  a beam drives it back.
- The first time one of the crew hurts an original, or kills it outright, **4 more** come out of
  the shadows 12–20 studs round it, 0.25 s apart, and go for whoever did it. Once: a hit on one
  that has called brings nothing, and a hit on one of the four brings nothing.
- The four count in the cap. An original that gets its kill leaves like any creature.

**The walker** (key `Skinwalker`):
- 1–2 (2 for a crew of 3+), on the park's ring path (12 waypoints at radius 52). At a gate it has a
  35% chance to go out and walk the roadside along that side of the park, 4 studs outside the
  park's edge, to one corner, back past the gate to the other, and in again. Without a park it
  walks the sidewalks as the cultists do.
- It walks at 7. Anyone in plain view within 75 studs: it stops, turns to them and stares, for as
  long as they're in view (3 s after it loses them it walks on).
- Anyone on foot within **26 studs**, in plain view: it sprints at them at 26 (your run is 20).
  It follows up to 150 studs from where it started to run, looks 6 s where it lost them, then
  goes back to its walk. Hit, it comes for whoever hit it.
- It doesn't leave after a kill (`stays`): it takes up its walk for 20 s and ignores everyone
  meanwhile. Someone just back on their feet isn't run at for 8 s.
- Walking is `Minions.walk`, new: a `hold` that walks its own route with Minions' pathing.

**Grinners are quick** (`QUICK`): wander 10, trailing 19, chase 24, the teacher's 26, the king's
25. The abandoned house's grinners are the same def, so they are too. Night 1's is untouched.

### No monsters at the base camp (2026-12-13)

The user: "remember no monsters on base spawn during the actual game, though it's fine to test
there i guess, probably makes more sense too since that's in day mode".

- **The rule:** nothing is put into the world in the base's corner of the map
  (`Career/Base.corner()`, x 4600..4952, z 600..952: the fenced yard and the grass round it) or
  within 30 studs of it. That goes for encounters, fixtures, the cultists, the big one, the
  teacher's way out and his walk, and what creatures bring out (the king's packs, a shade's four,
  the big one's creeps, the teacher's grinners).
- **One check:** `Creatures.inBase(pos)`. `Creatures.spawnOne` is the only way a creature gets
  into the world, and it refuses a spot in the base. The spot pickers (`wildSpot`, `streetSpot`,
  `yardSpot`, `spotNear`, `group`) and the walks (`edgePoint`, `sidewalk`, the walker's
  waypoints) skip the same ground, so what would have stood there stands elsewhere. A new kind
  gets the rule without doing anything.
- **Debug spawns are the exception** (`opts.debug`): `career spawn <Kind>`, `king here`,
  `shade here`, `walker here` still put one next to you in the yard. One put there that way
  behaves as anywhere, and what it brings out is debug too: a debug king calls its packs whatever
  the hour, a debug shade's four come. A debug walker too far from the park walks a small round
  (16 studs) where it was put.
- It's about where they're put, not where they go: one that's after someone follows them as far
  as its leash. In play the yard is fenced and the crew is only there by day, between heists,
  when nothing is out.

### Debug (`night career …`, or `night …`)

- `king`: its state, health, how many of its own are up, when it calls next. `king here`: put it
  40 studs in front of you (a debug spawn). `king go`: put you 60 studs from where the night put
  it. `king call`: it calls a pack onto you now. `king kill`.
- `shade`: the originals, which have called, how many of the four are up. `shade here`: an
  original 25 studs in front of you. `shade go`: put you 45 studs from the nearest of the
  night's. `shade hit`: 1 damage from you to the nearest original.
- `walker`: each one's mode (Walk, Stare, Charge, Search) and what it's walking. `walker here`:
  one 45 studs in front of you. `walker park`: one more on the park's walk. `walker go`: put you
  on the park's plaza.
- `pace [radius]`: every creature near you with the speed it's set to and the speed it's making,
  against your walk and run.
- `basecamp [n]`: proves the base rule. It runs every spot picker `n` times (default 300) with
  nothing put out, as if someone stood in the base and at its edges, and prints how many spots
  landed in the base (0 for every row, "RULE HOLDS"). Then how many spots `spawnOne` turned down
  tonight, and every creature standing in the base now with how it got there: a debug spawn,
  brought out by a debug one, walked in, or "PUT THERE" (the rule broken).
- `spawn king|pack|shade|shadekin|walker` also work.

### The 200-local limit (2026-12-13)

Luau gives one function 200 locals. `Creatures.luau`'s top level was at 197 before this work and
went over with it; Studio refused the module ("Out of local registers"), which selene can't see.
Each kind's own code now sits in a `do` block (the dog, the hall creep, the gnomes, the big one,
the three fixtures), and the rest of the file reaches a block through `defs.<Key>()`, `Big.*` and
`Fixed.*`. The top level is at about 137 now, 140 at its highest inside the fixtures' block.
`lune run tools/check/compile.luau` catches it. A new kind goes in its own `do` block.

## Live test pass (lead, 2026-12-13)

Everything from the 2026-12-13 playtest list was run in Studio (Career, a heist, all gear): the
sections above say what was seen. What changed on the way, and what was added after it:

- **Item pictures from the model.** An item with no uploaded icon (`Config.IconImages`) shows its
  own model: `client/UI/ItemView` (`ItemView.has(id)`, `ItemView.set(holder, id?, dim?)`) puts
  `ReplicatedStorage.ItemModels.<Id>` in a ViewportFrame; `Gun.publishModels` (server, at init)
  fills that folder from `CreatorStore.Gear.<Id>` for every gun without an icon. Used by the
  hotbar, the store's rows and page, the buy card, the lobby shop, the inventory and the bag. The
  napalm launcher is the first: no upload, so nothing for moderation to look at.
- **The napalm launcher's model**: `CreatorStore.Gear.NapalmLauncher` (a Roblox-generated mesh,
  3.4 long, the pivot at the grip, a `Muzzle` attachment); `GUN_HOLD.NapalmLauncher` in
  `client/Avatar` holds it low on the right, clear of the crosshair.
- **Nothing is placed outside the town's walls.** `Creatures.inBase` also says yes within 8 studs
  of `map.Bounds` or past it: the wild circles reach beyond the walls, and a king put there stood
  idle behind the boundary. (The base-camp rule itself: "No monsters at the base camp" above.)
- **The held axe is a fire axe**: `CreatorStore.Career.Axe` (a Creator Store mesh that was in the
  store unused) on the hand, 3.3 long, turned in the fist so your own view shows the head's face
  and edge (`AXE_MESH_SCALE`, `AXE_MESH_HOLD` in Tools; the part-built axe is the fallback).
- **A smashed door comes apart** (`shatter` in Tools, "Doors" above). Seen: a locked wooden door
  by click, an unlocked one with E on its prompt, a locked steel one by click; 9 to 14 loose
  pieces each. A vault's still rings.
- **Human skin, no Pal Hair.** Under a torch, the sun and the bloom the paler skin tones washed
  out to a blank white (a helmeted tactical officer looked like a mannequin). `Bystanders.humanSkin`
  now holds every body built there to a warm hue (8 to 28 degrees), at least 0.46 saturated and
  no brighter than 0.81, and the residents', guards' and officers' lists were redrawn inside
  that (pink `206,128,108` through to dark brown `92,58,38`). The free "Pal Hair" is off every
  list and swapped out in `Bystanders` if a look ever asks for it; officers wear the short or
  the swept hair in four colours. Checked on all 81 people of a heist. (Night 1's classmates are
  grey on purpose, and the boutique's mannequins are mannequins.)
- **Down, you stay with your body** (`client/Spectate`). The camera no longer goes to a friend
  4.5 s after you fall: it holds on your own body; Q / E (or the arrows) are your choice to watch
  a friend, and step back to your body. With a life to spare, getting up is your choice too:
  Space, pad A or the GET BACK UP button sends `"GetUp"` (`Round.onRequest`), allowed from
  `RespawnFrom` (`Config.RespawnMin` = 3 s after the fall); left alone you were up at `RespawnAt`
  (`Config.RespawnDelay`, 30 s then, 7 with no choice before) so nobody could hold a night open
  lying there. The HUD line read "SPACE: get back up · 2 lives left · on your own in 25". Seen:
  down 30 s untouched; up within 1.5 s of Space; the view on the body throughout. (Later the
  same day `RespawnDelay` went to 0: nothing gets you up but you. See the second playtest list.)
- **The hint line clears the pouch line.** The item hint and the battery hint lift over the hotbar
  when it would cover them (`UI/HUD`), and over Career's "Grenades 9 · ..." line too.
- **Checks**: `lune run tools/check/compile.luau` compiles every script (selene can't see Luau's
  200-local limit, which stopped Creatures and Monsters loading once). Test hook:
  `career hotbarkey use|e|light|hold<N>` beside `page|1..0`.
- **The king's and the walker's own bodies: let go** (the owner, 2026-12-13: Roblox's generator
  refused both drawings as too gory). They no longer walk as faceless block stand-ins:
  `EnemyRig.BORROWS` gives the walker the pale cave creep's body and the king Bigfoot's, each at
  its own size (`SPECS`). A template put in the store under `Skinwalker` or `FleshKing` takes
  over. The meshes made on the GPU pods on 2026-12-12 are still on the stopped pods.

## Second playtest list (lead, 2026-12-13)

- **Everything unlocked for testing** (`Config.TestUnlock`, `Data.testUnlock`). A tester (anyone
  in Studio, or the game's owner on a live server) joins owning every gun and perk, a full box of
  rounds and the minigun's belt, and all of Career's gear with full packs. The grants are marked
  `Test_<Id>` / `Test_Career_<Id>` and never written to the save, so switching it off (`false`)
  gives the real save back. Buying one for real clears its mark.
- **A weapon in hand puts no words on the screen.** Gone: the toast the first time a gun is
  drawn (`client/Gun`), and the hint line and the "F: gun light on" line while a gun, the bat or
  the axe is held (`UI/HUD`, `Config.isWeapon`). Other things in hand keep their line. "Out
  of rounds" stays: it answers a key. (The "Gun light: full / low / off" word on F went later
  the same day, with every other line for a switch you flip yourself: see the second list.)
- **A person takes one bullet.** Guards (`HP` 1, was 4; whatever reaches a guard's `onShot` is
  the end of him, a flame or a blast too, as it is of a resident) and every officer, tactical
  ones too (`Cops.onShot`: a round or a bolt is all he has; was 3 and 10, double in the head).
  The bat, the axe, the flamethrower and a grenade hurt officers as before. Only police cars
  (`CAR_HP`) and the creatures take more than one round.
- **Glass goes in one or two rounds** (`Handling.maxHealth`): see phase 2d above.
- **The pistol, held down, fires as a fast hand taps it** (`Config.Guns.Pistol.Hold` 0.13, was
  0.24: nearly eight a second), and **never runs out for a tester** (`Config.endless`: the
  player attr `TestAmmo`, set by `Data.testUnlock`; server `Gun` spends no round, the client
  never clicks dry, the hotbar square reads ∞). Belt-fed guns keep to their belts.
- **(Superseded the same day: T is the view's key and F the light's again, see "T is the view,
  F is the light" below.)** **F switches first / third person with a weapon out; E is the prompts' alone** (the owner's
  second swap the same day: first E stopped firing and switched the view, then "instead of e
  being an alt way to go third person also, maybe f could do that"). With a weapon in hand, or
  flying on the oxygen, F does what V does (`UI/Hotbar.viewOrLight` -> `Avatar.toggleView`),
  with no words on the screen; with anything else in hand F is the light, as ever. **L is the
  light whatever you hold** (the gun light's full / low / off moved there from F). The click, R2
  and the Use button fire and hold as before; the oxygen's fireballs are the click's only
  (`client Career/Oxygen`: its E key gone). The hints and the lobby's controls say so.
- **R reloads** (`Config.Guns.Pistol.Mag` 12, `.Reload` 1.4 s; `server/Gun.reload`, `client/Gun`
  `Gun.reload`, request `"Reload"`). The pistol fires from a magazine: the player attr
  `Mag_Pistol` (`Config.magRounds`; not saved, the pocket's `Ammo` includes what's loaded, so a
  new session's gun comes full). Empty, the next click changes it by itself; R changes one
  that's part used. Nothing fires for the 1.4 s; putting the gun away half done leaves it as it
  was. The hotbar reads `PISTOL 7/28` (in it / left to fill it from), `--/28` while it's out.
  The client counts the magazine down shot by shot so a held trigger stops on the last round.
  A tester's endless pistol (`TestAmmo`) has no magazine and R is only the motion's two clicks;
  `gun endless off` (debug) puts the real rules on for the session, `gun endless on` back.
  R stays Career/Carry's "put down" while something's held and the scooter's flip in the air.
- **Aiming up over the shoulder keeps the camera out of the ground** (`client/Avatar`
  `shoulderPull`). The default camera swings round a point by the head, so looking up takes it
  down behind you; its own zoom lets it pass a thin slab (a road, a lawn) and look up from
  under the map. The ground is now a hard limit: the camera stops 2 studs over it and, as you
  look further up, comes in along its own line toward your shoulder (the owner's call: "the
  camera go closer to our player's face"), about four studs off at the steepest, never under
  2.2. Over open air (flying, a roof's edge) nothing changes. (A first version lifted the
  camera's pivot instead and kept the distance; replaced the same day, before it was played.)
- **A click on loot picks it up; it no longer bags it** (`client/Reach`). The owner: "when i
  click something, that's not the same as pressing e, it should let me hold the object". Click
  to hold and click again to throw were there all along (`client Career/Carry`, first say on
  the click, a gun in hand or not), but every `ProximityPrompt` is clickable unless told
  otherwise, and with the mouse locked to the middle of the screen the thing you aim at has its
  prompt under the click: the click pressed "Take". Every prompt now has `ClickablePrompt` off
  on this screen as it arrives (on a touch screen, where a tap is the only way, it stays on).
  So: E takes, opens, unlocks; the click holds, throws, shoots. While something's held the
  click is its throw, never the gun's.
- **The bag column is narrow: what it's worth and its picture** (`client Career/Bag`, 104 px,
  was 220). No names; with the cursor free (Tab, or the I panel) the slot under the mouse says
  what it is beside it, and a click drops it at your feet (the I panel's DROP request). On
  touch the first tap names it and the second drops it.
- **No zip when loot goes in the bag** (`Loot.onTake`): a quiet hand on it (`CareerGrab` at
  0.3) instead. The zips that are a bag being loaded or unloaded (the trunk, the truck, a
  body searched, the card run) stay.
- **Running shoes go to eight levels and Spring heels are new** (`Shared.Upgrades`, `Career/
  Upgrades.apply`, `client/Controls`). The shoes' top level runs at 36 studs/s, the nitrogen's
  pace with no shoes on (20 x 1.8); levels 1 to 3 are what they were, and the nitrogen's x
  still counts only those three (`Tonic.Shoes`), so it adds nothing to shoes past them. Spring
  heels (`Jump`, six levels, attr `CareerJumpHeight`): 6.5 studs of jump up to the nitrogen's
  19 at the top. Debug: `career legs [n | max | reset | speed=n | jump=n]`.
- **The big one is Career's own** (`Career/Creatures`, the `OWN` table; Night 1's is as it
  was). It has 28 health, twice Night 1's, and it never backs off: a bullet no longer sends it
  running, whoever hurts it or slips out of its sight it comes looking for (45 s), and its home
  moves with it on a chase, so its leash never turns it round. Only a lit house, the truck or a
  car stops it, and a torch in its eyes still rears it up. The first time it's killed it plays
  dead 5 s, gets up at 14 health and is enraged for good (`BigfootEnraged` on the model; it
  rears up and roars 1.6 s, phase `Rage`). Enraged it chases at 28 (13.5 before; a run is 20,
  24.5 at the shoes' third level, 30 and up from their fifth: only the best shoes or the
  nitrogen out-run it), charges at 40 (30 before; still a straight line, side-stepped at a
  run), and calls twice as many: 4-6 a call (2-3 before, +1 for a crew of 3+), with up to 12 of
  its own up solo, +4 a survivor, at most 24 (6, +2, at most 12 before). What it calls is
  always about half grinners and half shades (`BigGrinner`, `BigShade`), both at speed 26 with
  4 health. The grinners are the king's; the shades never come straight (cuts to the side,
  bursts, dead stops: `weave`) and bring nobody when hurt. Where they come out, who they go
  looking for and the director's ceiling are as they were for its creeps; its death calls
  nothing off. Debug: `night bigfoot [down | call | shoot [n]]`. Not yet seen in a live game:
  how 28 and 40 feel, the run cycle at those speeds, the weave near walls. Left as it was, and
  the lead's to decide: after a kill it still walks off and despawns once unseen (`stays`
  would keep it on the rest of the crew).
- **Bushes stand clear of the buildings** (`Neighborhood/Parts.standClear`). Every house got
  two hiding bushes 3.4 studs in front of its wall; a bush is 8 to 13 studs across, so every one
  of them was through the wall and most through a front window. Each bush and weed a house or
  landmark plants is still built where it always was (same seed, same shape), then slid to the
  nearest spot where no leaf ball is within 0.5 studs of anything standing there: the walls out
  to their window sills, the porch and its step, the garage, the deck and the back-door steps
  (`Houses.build` returns these as `solids`), plus the drive, the front walk and a run-down
  lot's couch. The Apartments, the Mansion and the Abandoned house pass their own rectangles.
  A bush with no clear spot within 14 studs, as it stands or turned a quarter, is taken out
  (about 1 in 700, only at run-down lots; `Survivors.insideBush` skips a removed one). The
  apartment block's bushes now stand on the verge between its front wall and the road: there
  isn't room for them on the plot. Checked off line against the real geometry with a stand-in
  random stream (house bushes through their house: 5,382 of 5,382 before, 0 after); not yet
  seen in a live town.
- **The fire staff and the axe take houses apart** (the owner: "the flame rod should also be
  able to destroy houses like the pure oxygen fire balls", "and the axe should be able to
  destory houses too haha"). On a job both go through `Career/Demolish.blast` with `opts.bite`.
  A bolt that strikes anything tears loose what stands within 5 studs of the spot, 6 parts at
  most, the shooter's doing; all staffs share 30 parts a second (burst 48), so one staff held
  down chews steadily and a crew splits the pace (`BITE_*` in `Career/Arms`). The bite is taken
  before the bolt's fire is lit, so the fire lands on what still stands underneath. An axe
  swing that meets no door, boards, glass, safe, car or body, but hits a wall, a roof's edge, a
  fence or furniture, knocks out up to 5 parts within 3 studs at 0.6 of a fireball's force,
  with the door-blow thunk, splinters and Noise "Axe" 90 (`AXE_BITE_*` in `Career/Tools`); its
  only limit is the swing's own pace. A bite differs from a blast: the loot round it isn't
  thrown (only what stood on a piece that went falls), the splintering is heard at most every
  0.3 s, and nothing rumbles down. Demolish's other rules hold inside the bite: wooden doors
  come off, panes break, cameras and speakers break, ground-level flats and parts over 60
  studs never move, and it's all put back at 7 AM. Studio: `career bolt [deg]` (now says
  `Loosened` and the share left), `career staff [seconds]` (holds the trigger for you),
  `career axe`. Not yet seen in a live game: every number, and whether chopped pieces fall
  clear of the hole (debris that's settled is anchored and can't be chopped again).
- **You see yourself at the wheel in third person** (`client/Avatar.seatedSelf`). Your own
  body was hidden whenever you sat, whatever the view; now only with the camera at your head.
- **Space gets you out of a car** (`client/Vehicles/FreeCar`: `FreeCarExit` on Space as well as
  E; the server's "Too fast to get out" held then, and is gone since: see "Jumping out"
  below). The handbrake moved from Space to Left
  Shift (pad A as before); the car's hint line says so. Night 1's own car is as it was.
- **The pale man in the park** (the skinwalker) has no body of its own to upload: its mesh
  was never made (see "let go" above). It wears the pale cave creep's (`EnemyRig.BORROWS`);
  a session started before that change shows the stand-in block.
- **The cursor is there when you're down.** Dead or escaped, the mouse was free but its icon
  was hidden (`client/Controls` shows it only with a menu open); it's now shown in both, so
  "Get back up" and the spectate arrows can be found and clicked.
- **The scooter: Space in mid-air is a trick** (`client Career/Scooter`, action
  `ScooterAirTrick`, Space / the pad's A): the spin Q does, only while the wheels are off the
  ground; on the ground Space is the hop it was. Its speed was not changed: it builds as you
  ride, as before (the "slow" playtest was a session whose movement keys a Studio probe had
  taken over; `tools/studio/README.md` says how not to do that again).
- **A car being hurt shows its health over its roof** (`client/CarHealth`). Any model tagged
  `FreeCar` or `CareerPoliceCar` with the attribute `CarHP` (0..1): each time it drops, a bar
  shows over that car for 6 s, green down to red, seen through walls out to 260 studs. Every
  Career car wears (`Wrecks`: 100 hp, a round is `Damage × Wreck.GunMult`), so every one you can
  blow up has it; a car that's whole and let be shows nothing.
- **The gas station's pumps blow up** (`Career/Pumps`). Each pump is a Model tagged
  `CareerPump`, registered with `Gun.carTarget`, so on a job rounds, fire bolts, napalm globs,
  the flamethrower's stream and fireballs set it off; the bat and the axe do nothing. Not at
  the first hit (the owner, later the same day: "gas station pumps shouldnt explode in one
  bullet, maybe 3 to 5"): each pump takes 3 to 5 of them (`HITS`, its own number picked at its
  first; the stream's ticks count, so fire has it in a quarter second), a hit worth 30 or more
  (a fireball) is enough alone, and it says how it stands in `CarHP`, so the health bar shows
  over it as over a car. A blast within 10 studs (a grenade, a car going up) lights it too, a moment later.
  The explosion is `Grenades.explode` at 2.5 times a grenade, whoever set it off's, with the
  fireball's look on top, a 12-stud pool of burning fuel for a minute, and the canopy and
  islands torn loose by `Career/Demolish`. The pump is left a black, burning husk (attr
  `Blown`) and blows once. The other pumps on the forecourt follow nearest first, 0.25 to 0.6 s
  apart, and a player caught by one blast of the chain is spared by the rest. Every heist's new
  town has new pumps; in a town that's kept, each husk is swapped back for a copy at 7 AM and
  at the next job's start. Debug: `night pump` and `night pump boom`. Not yet seen in a live
  game: where the canopy lands, and the charred look on the stocked model.

- **Police cars' own light bars.** The store's cruiser and the armored truck have a light bar
  of their own on the roof, and `Police.vehicle` stood a second one (a black housing with a red
  and a blue lamp) on top of it. On a body from the store there is now no housing and nothing
  to see of the lamps: `BarRed` and `BarBlue` are still there, 0.4-stud parts at
  Transparency 1 a little over the roof, each with its `Flash` PointLight, so the client's
  flashing (client `Career/Cops`) is unchanged and the red and the blue light fall on the roof
  and the road. The wagon painted black and the primitive builds, which have no bar, keep the
  visible one (`dressUp`'s `ownBar`).
- **Sunrise, then a second of night.** `World.skyStep` put the night's clock and brightness
  back the moment the phase stopped being "Heist", which is 0.8 s before the fade to black
  closes (`FADE_IN`), so the morning went dark under the fade. It now leaves the sky as it
  stands through "Return" and puts the night back at "Base", under the black, where base
  camp's own morning (client `Career/Session`) takes over.
- **Cultists make no sound.** Their call on seeing you, the grunt when struck, the dying gasp
  and the cloth rip of their cut are gone from `defs.Cultist` (no `sounds`, no `voice`): with
  three to five in every group they were on all night. The skinwalker's warning sounds, which
  borrow the same grunt, are as they were.
- **Nitrogen lasts three minutes** a breath (`TONIC.Time` 180, was 60); the shop text and the
  hotbar hint say so.
- **People say more, and are heard.** Two causes for "i dont hear enough npcs saying help".
  First, most lines were never spoken: every `Audio.speak` asked for new text-to-speech, the
  client only gets so many requests, and the console filled with "Failed to load sound: Rate
  limited by the client". A townsperson's line is now made once and kept (`Audio.speak` with
  `Keep`, set by client `Career/People`): the same speech is played again from the start
  through a pitch shifter set to that person's pitch, up to four copies of one line at a time,
  so "Help!" and "What was that?" cost a handful of requests a session however often they are
  said. Their voices also carry further: the emitter has its own fall-off out to 110 studs
  (`VOICE_RANGE`) in place of the default inverse square. Second, they said little:
  a resident now says "Help!" again every 5 s (`HELP_GAP`) for as long as they can see you,
  as the phone comes out and as the call goes through, and "What was that?" every 5 s
  (`WHAT_GAP`, was 9) at what they hear, also while hiding from a shot or a blast they did not
  see; a noise reaches them at all of its radius indoors and 0.65 of it through the walls (was
  0.85 and 0.5). Guards repeat their line every 5 s (was 8), also while they keep watching
  you. Not yet heard in a live game; whether a kept line replays without a new request is from
  the engine reference's own sample, not from a test.
- **The abandoned house comes apart too.** It was the one building `Career/Demolish` left out,
  and its boards only came off for a crowbar, the axe's held chop or five swings that showed
  nothing until the fifth. Now: the axe takes the boards off in three swings
  (`AXE_BOARD_HITS`), each of the first two knocking its share of the planks off where the
  blade landed (`knockPlanks`), and a swing whose line goes through a gap between planks still
  counts as the boards (`boardsAlong`: the ray against the set's box). A fireball tears the
  abandoned house apart like any other (it is indexed with the rest), and takes the boards in
  its radius off as pried (`Tools.blowBoards`); the fire staff's bolts do the same in their
  small radius (`boards = true` on their bite). An axe's bite into plain wall never takes
  boards with it. What is tagged there (the cell's barred door, safes, the boards themselves)
  still never flies. Not yet tried in a live game: what the house's creatures do with the
  walls gone.
- **Houses cave in.** A blast took what was in its radius and left the rest where it was
  built, so a roof stood on air and an upper floor hung over an empty ground floor. After
  anything comes loose, `Career/Demolish` now looks the building over every 0.35 s for what
  has nothing under it (`hanging`: a piece off the ground that no standing, anchored part
  reaching lower than it touches) and drops it, and what stood on that the pass after, so it
  comes down from the hole outwards: 70 parts a pass at most, 14 passes after the last hit,
  only in the box round what last went (`cavePass`, numbers in `CAVE`). Panes and wooden doors
  left in mid-air break and drop with it; loot on a floor that goes falls with it. A blast
  also takes 80 parts (was 60) and reaches a roof plane or an upper floor from 0.7 of its
  radius (was 0.45). Parts longer than 60 studs still never move, so a very long roof can
  outlive its walls. Not yet seen in a live game: how a whole storey coming down looks and
  what it costs the server.
- **Lock picking takes half as long:** 2 s on a wooden door, 4 s on a steel one
  (`PICK_TIME`, `PICK_METAL_TIME`; were 4 and 8).
- **The store's pictures are there before you look** (`client/Nights/Career/StorePics`, used by
  `Session`). Roblox fetches an image only when something showing it is first drawn, and in the
  store most pictures are not drawn: an item's page is hidden until its row is picked, rows
  below the fold of the list are clipped, and the other sections' lists are hidden. So
  `StorePics` loads every picture ahead with `ContentProvider:PreloadAsync`, four at a time in a
  background task, starting when a Career round begins (`GameState.Mode` becomes "Career") and
  again each time the computer opens. The order is the picked row, then the rows either side of
  it going outward (the way the pick last moved first), then the neighbouring sections. While
  the store is on screen a copy of every picture is also drawn out of sight, under a cover of
  the page's colour behind the pages, because a texture preloaded for a hidden label can be
  dropped from memory again and a drawn one is not. The napalm launcher, which has no uploaded
  image, gets the same treatment for its model view. Rows, pages and copies are built once at
  client start and kept for the session (about 50 MB of textures while the store is open,
  nothing pinned while it is closed). Spring heels still has no picture. Checked offline only
  (a stand-in `ContentProvider` under lune); not yet seen in a live game.
- **Down, you stay down till you say so.** `Config.RespawnDelay` is 0: with a life to spare the
  server sets no `RespawnAt` and starts no timer (`Round`), so the body lies where it fell and
  the camera stays on it (or on a friend, Q / E) for as long as the player likes; Space, pad A
  or the button gets them up from `RespawnMin` (3 s) on, as before. The HUD line reads
  "SPACE: get back up when you like · 2 lives left". It holds in every mode; what ends a night
  with someone lying there is the night's own clock, and Career's morning stands everyone up
  at base (`Round.revive`). A number in `RespawnDelay` brings the old timer and countdown back.
  Not yet seen in a live game.
- **Down, nothing offers itself.** While `Status` is "Dead" (lying there with or without a life
  left) or `CareerDowned` is set (shot down and bleeding), every proximity prompt is out of
  reach on that player's screen (`client/Reach`: the trick it already used for prompts outside
  a car, now for all of them), and back the moment they are on their feet. The server refused
  them already; now no "E" shows over a door or a bag beside the body. Not yet seen live.
- **T is the view, F is the light.** T switches first and third person whatever is in hand, with
  no words on the screen (`UI/Hotbar.switchView`; V still does it with its line of text). F is
  the light's key again in every case, with L: the flashlight or headlamp on and off, or the
  gun light's full, low, off with a lit gun in hand. The lobby's controls card and the gun
  light's store text say so. Debug: `career hotbarkey t` and `career hotbarkey f`. Not yet seen
  live.
- **Nobody keeps quiet.** Every person who is not police or a creature now does the same three
  things. Seeing a player they say "Help!" and keep saying it every five seconds or so: house
  people, tenants, the mansion's family, the gas station's clerk, guards (now also as a fight
  starts), and a party's guests, who used to mind only a gun or an axe and now treat any
  stranger as one: the first guest to see a player cries out and the whole party scatters with
  two or three phones out (`Residents.scatter`, reason "stranger" or "weapon"). Someone held at
  gunpoint with their hands up says it too, every seven seconds; the call stays stopped.
  Whoever can see a player also tells the police already out where that player is, every four
  seconds at the most (`kit.point` to `Cops.alarm`: the officers at that building go and look);
  with no police out it does nothing, the phone is for that. Hearing something close without
  seeing who made it they say "What was that?": calm people as before, people already hiding
  now for any noise and not only shots, a guard again at each new noise while he is looking,
  and a party's guests at half a noise's reach over the music. Only a zip-tied captive and
  someone knocked out say nothing. Crouch-walking is still silent and still seen from much
  closer, so sneaking past works as it did. Not yet seen live.
- **The scooter reaches its 50 mph (a second go at "its only going 15mph").** Two things held it
  at a walk. `client/Controls` writes the humanoid's `WalkSpeed` every rendered frame, and the
  ride wrote its own only on `Stepped`; the body rolled at the walk's 12 studs/s all the same.
  And the pace the ride asks for may run only `STALL` (8) ahead of what the body is really
  doing, while the top-up that carries the body to that pace started at 80% of it, which under
  32 studs/s can never be met: 12 + 8 = 20 studs/s, the speedo's 15 mph, for good. Now
  `Controls.pace` (a hook the scooter sets) hands the walk loop the ride's own speed while
  riding; the ride also writes its speed and heading in a render step right after the player
  module's controls (`CareerScooterMove`, Input priority + 1) as well as before physics; and
  the top-up starts at 30% of the pace asked and 6 studs/s at the least (`PUSH_FROM`,
  `PUSH_MIN`), so a body moving at all is carried up at the ride's own acceleration and one
  stopped against something is still left alone. Which of the two it was in the lead's game
  was not measured (nobody rode while the recorder was in); both are closed. Not yet seen live:
  `night career scooter speed` reports the asked and the real speed while riding.
- **Headlights: three lights a car, the far one 80 studs.** Driving, the road lit up a square
  at a time with hard straight edges (seen in screenshots taken while the lead drove). Each car
  carried six spotlights: a wide near pool, a 90-stud cone and a shadowed 150-stud throw on
  each side. Past the distance it draws lights per pixel, the engine lights the world in
  blocks and relights them a few per frame behind a light that moves, so the long, overlapping
  beams always had stale blocks ahead of them. `Vehicles.HeadLayers` is now a near pool on each
  side (120 degrees, 28 studs, no shadows) and one shadowed cone at the middle of the nose (50
  degrees, 80 studs, brightness 6; `FreeCar/Rig` builds a layer marked `one` once, between the
  two lamps). That is half the lights, one shadow map instead of two and about a quarter of
  the volume to relight, with most of the beam inside what is drawn per pixel. It is a
  mitigation chosen from the engine's behaviour, not a measured fix: the look at speed, the
  reach at 46 mph and whether any blockiness is left all need a live drive. Night 1's wagon and
  the police's own cars keep their lights.
- **Jumping out.** Getting out of a car works at any speed. Space, E or X in a rolling car is a
  jump: the player lands beside the door they would normally leave by, keeps 85% of the car's
  velocity, and above 15 mph lands rolling for one to two seconds. It costs no health below 34
  mph and at most 12% flat out, never the last point. The car rolls on with nobody at the
  wheel: no throttle, no handbrake, steering easing straight, slowing by its normal drag, and
  it crashes, runs things down and explodes by the same rules as a driven car (40 mph or more
  into something solid). Until it stops or someone takes the wheel, what it does is credited
  to the player who jumped (`driverOf`). Passengers stay in and can jump the same way. The
  sinking-car rule is unchanged. Numbers are in `Vehicles.Car.Bail`. Studio:
  `night wreck "bail 60"`. A runaway does not engine-brake (`si.runaway` in `Sim.step`: nobody
  lifted off), so it slows at about 4 studs/s² on asphalt instead of 6: left at top speed it
  is still at 40 mph or more for about 2.2 s and 125 studs (83 before). And a car its driver
  left at 40 mph or more goes up on the next solid thing it meets at 60% of that (24 mph,
  `Bail.BlowShare`; `c.jumpSpeed`), so the jump the lead asked for ("jump out going 40 plus and
  the car explodes") ends in a blast for about 350 studs of road, not 125. Known limit: the
  jumper is not spared their own car's blast. Not yet seen live.
- **Made-up seats.** A car whose template has no seats gets four. The front row sits 2.6 to
  4.5 studs behind the front edge of the cabin's glass rather than at the body's middle, with
  a per-model figure in `SEAT_SETBACK` (the armored police SUV: 2.8, which moves its driver
  from 48% to 38% of the way back from the nose, eye inside the window band). The back row is
  22% of the body's length further back. A template's own seats are dropped and remade the
  same way when the driver's seat is outside the body or more than 10% of its length behind
  the middle. The front of every car is -Z. Studio: `night wreck seats`. The armored truck's
  body is a shell with no cab in it, and the client hides parts marked `HideFromInside` from
  riders in first person, but no part in the place carried the mark (checked in the lead's
  running game: none). `Rig.build` now sets it itself, for the models in `SEAT_SETBACK` only:
  every opaque part whose box holds a rider's eye (seat + 2.2). In first person the truck's
  riders see out through its glass with the shell gone; zoomed out, the whole truck again.
  Not yet seen live.
- **Police cars keep clear of every other car, and of people.** A stolen police car is the
  same model handed to FreeCar, not a copy. On the road police cars keep right of the middle,
  so two that meet pass. At a call each takes a spot of its own: the curb if nothing stands
  there or is bound for it, otherwise a car's length and a gap back along the road, otherwise
  across it; a stolen car, the crew's car, a resident's or a wreck counts the same as another
  police car. (Three armored trucks sent to one house 5.5 s apart used to park on one point;
  measured in the lead's game.) A car standing in their lane is gone round where the road is
  wide enough; otherwise they stop short of it, and after a wait pull up where they are rather
  than push through. Going home, the station's lot takes one car at a time (a U-turn, then
  straight back into its bay) while the rest wait on the road. A survivor on foot in a moving
  police car's way is knocked aside (thrown, limp for 1.4 s, 5 health, never the last point,
  once every 2.5 s) and the car keeps going; it stops only for residents, officers and someone
  being cuffed. A police car's remaining health shows as a bar over it when hit (`CarHP` on
  the model, every damage path, rounded down so a first scratch on the SUV's 250 shows).
  Calls that named a player who has since died are called off, the backup after an officer's
  death and the station alarm included. Checked with the real road code run offline on mock
  cars (five to one curb, a stolen car on the spot, wrecks in the lane, five going home): no
  overlap. Not yet seen live. Debug: `night backup [H1]`, `night copcar [hit n | boom]`.
- **Street furniture breaks under a car** (new part `Career/Ram`; FreeCar's `onKnock` hook: a
  night may say that something solid in a car's way gives). A car driven into a street lamp, a
  landmark's lamp post, a mailbox, a street or For Sale or crossing sign, or a trash can at
  more than a crawl (6 mph) knocks it down. The prop comes off its footing and is thrown the
  way the car is going as loose debris, with a crunch; a lamp's light goes out and stays out
  for the rest of the night. The car keeps going: a lamp post takes 40% of its speed and a few
  hit points, a mailbox or sign a tenth, a bin hardly anything, and none of it counts as the
  solid crash that blows a car up. A rolling car with nobody in it breaks them the same. At
  most twelve pieces lie loose at once; older ones are fixed where they came to rest.
  Everything stands again at the next job. About 110 to 120 lamps, 20 mailboxes, 10 signs and
  20 to 25 bins a town (counted from the layout offline). `night prop` counts them;
  `night prop break` breaks the nearest. Known gap: the police's and the residents' lists of
  lit lamps are read once a town, so a lamp knocked down still counts as lit for who is "in
  the dark". Not yet seen live.
- **Creatures and cars.** A car in use has no physical body (the server moves it), so
  creatures used to walk into it. Now walkers treat a slow or standing car as something to go
  round (`Standing` on the model, `Steer`), and a small creature that ends up inside the body
  is pushed out by the nearest side every step, as are bystanders at a standing car. A model
  with no colliding part at all (the armored truck) gets an invisible hull. Who can hurt a
  rider is unchanged: small creatures cannot see or bite someone seated, cultists ring the
  car, Bigfoot watches, the teacher kills within 4.5 studs and pulls the rider out, and guards
  and cops shoot through the car. Not yet seen live.
- **A car breaks the building it hits.** A car driven into a house or landmark at 10 mph or
  more during a job bites out the part it hit (`Demolish.blast` with `bite`): the wall, fence,
  porch post or garage door within reach of its nose comes loose and is thrown inward, more of
  it the faster the car (6 pieces at 10 mph, up to 16 at 37 mph and above). If the piece it
  hit gave, the car loses 55% of its speed and takes ordinary crash damage; if nothing gave,
  it is a wall and the usual crash rules apply. Fast enough to blow up (40 mph or more head
  on, or a runaway's 24), the car does both: the wall is broken and the car goes up against
  it. Windows break as before. The driver, or whoever jumped out, is credited. `night ram`
  reports the last impact. Not yet seen live. (Replaced the same day by the next rule.)
- **Through a building like butter.** The owner: "when i ram through a building with my car,
  it should be like going through butter and i can go in one way and out the other". Going
  6 mph or more (`Wreck.Knock.Wall` 8 studs/s, total speed; was 10 mph against the face),
  nothing of a house or landmark stops a car with someone at the wheel. Each wall costs 5%
  of its speed and 1 hit point (`WallSlow`, `WallWear`; was 55% and crash damage), the bite
  is wider and takes more (reach 2.5 to 4.5 studs past the car's half width, 18 to 40 pieces,
  up to 4 bites a hit, a new hit every 0.2 s), and whatever the bite leaves standing in the
  way is driven through and is solid again 3 s later, once the car is 12 studs clear of it
  (`Ghost`, `GhostClear`, `Ram.solidLater`). A driven car no longer explodes against a
  building at any speed; only a driverless runaway does (its driver jumped at 40 mph or
  more). Two things stay solid: a face the car is only sliding along (under 2 studs/s
  against it, `WallInto`) and anything it lands on, so a ground floor stays ground. Known
  rough edge: a floor or porch slab tall enough for the car's body to meet its side is passed
  through like a wall, so the car rides at lawn height through that floor until it is clear.
  Checked by the linters and the compile check only; not yet seen live.
- **A car is not suspicious.** The owner: "when im driving my car, if its near a security
  guard or cop, they say help, like it shouldnt be suspicious". Guards and residents no
  longer see a player who is seated in a car (`FreeCarSeat`) unless the car is inside their
  building or, for guards, that player is already their enemy (`Guards.perceive`,
  `Residents.sees`). A car's engine, horn and rolling are noise kind "Engine", which guards
  and residents now ignore unless it comes from inside the building; a car hitting something
  is now kind "Crash" (`FreeCar` `noise`), which they still turn to with "What was that?".
  Creatures and the police hear both as before. Police officers have no spoken lines at all
  (`Cops` only plays radio static), so a "Help!" near the station came from a guard or a
  resident. On foot nothing changed: every civilian still calls out. Not yet seen live.
- **No line for a switch you flip yourself.** The owner: "i dont want that text popup when i
  turn my gun flash light on or off, or any in general of that style". Gone: "Gun light: full
  / low / off" on F (`UI/Hotbar` `stepGunLight`) and "Third person view / First person view"
  on V (`Controls`). Kept: lines that tell you something you cannot see (a dead flashlight,
  out of rounds, a purchase, money earned, the police being called).
- **Lights that draw in blocks: Studio's graphics level, not the lamps.** The owner: "the
  lighting mechanic is so bad for the car light and my light ... i can see it rendering block
  by block". Measured in the running game through the Studio bridge: with Studio's quality
  on Automatic the renderer had dropped to a low level (`AutoFRMLevel` 1 to 2) with no shadow
  maps at all (0 shadow draw calls). At those levels `Future` lighting falls back to the
  coarse voxel grid for local lights, which updates a block at a time as a light moves. At
  level 21 the same machine draws real shadows (780 to 860 shadow draw calls) and still
  holds 17 ms a frame in the heist town (worst 18.8 ms) and 16.6 ms at base. So on this Mac
  Studio's Quality Level is now set to 21 (Studio Settings, Rendering, Quality Level; it was
  Automatic). It is a per-machine Studio setting, not part of the place or this repo: set it
  again on any other computer. In the published game each player's own graphics slider
  decides, and nothing in a script can force it. What would let Automatic stay high is a
  cheaper scene: the town has about 600 enabled lights, 245 of them casting shadows (190 are
  house interior lamps), and 23,000 shadow-casting parts. Not done yet. Not confirmed by eye
  yet either: the owner has to say whether the blocks are gone at level 21.
- **Pumps and ramming cars.** A car driven or rolling into a gas pump at 8 mph or more sets it
  off at once, exactly as if it had been shot out (`Pumps.blow`); neighbouring pumps chain as
  usual and the car takes the blast like any car. Ramming another car at 10 mph or more costs
  both at least 6 hit points, more with speed; if that empties the car that was run into, or
  its engine was already dead, it explodes there and then, and the blast reaches the rammer by
  the normal blast rule (about 35 hit points in a tail or side hit, all of it within 9 studs),
  which may set it off too. A car at 5% goes up from a 10 mph ram. Police cruisers and the
  rusty old cars take ram damage the same way; the armored truck has no colliding part for a
  ram to meet. Every blast reaches nearby cars a fraction of a second later (0.15 to 0.35 s),
  so a row of cars goes up one after another and no car explodes twice. `night ram hp [n]`
  and `night ram pump` try both without driving. Not yet seen live.
- **Base camp's parked cars blow up** (`Career/BaseCars`). The three parked cars at base camp
  are live Career cars, not scenery: every weapon that hurts a car in town hurts them, by day,
  the health bar shows over them, and at 100 hp gone they go up as a town car does, thrown,
  with the blast, the burning fuel and a black husk left (13 pistol rounds, 25 from the AK, 9
  blows of the bat, about 5 s of the flamethrower). Nobody can get in: they are locked, have
  no keys and are switched off once parked. They are whole again at a session's start and when
  the crew is back from a job at 7 AM; a bay still on fire gets its car when the fire is out.
  The truck cannot be hurt: at base, a blast or fire that would have blown a car makes it
  bang, rattle, lick flames at the grille for 6 seconds and smoke for 25, and nothing of it
  changes; rounds, the bat and the axe do not count for it. Grenades, molotovs and the
  fireball still cannot be used at base ("Save it for a job."), as before. Studio:
  `night basecar [boom | hit n | reset | truck]`. Checked against stubs offline (55 cases);
  not yet seen live.
- **The rusty old cars blow up with enough shots.** The old cars nobody drives (the Creator
  Store's OldCar, in town yards and by base camp's container, tag `CareerOldCar`) stay scenery
  but take what a car takes (`Career/Wrecks`): 60 hp to a working car's 100, which is 8 pistol
  rounds, 15 from the AK, 38 from the minigun or 5 blows of the bat. Rounds, the bat, the axe,
  bolts, napalm, the flamethrower, blasts and fire all count, and what is left shows in
  `CarHP`, so the health bar appears over them. Out of hp one goes up where it stands (it is
  not thrown) with a car's blast, fuel and burning shell, and is left a black husk (attr
  `Blown`) for the rest of the night. At 7 AM and at a session's start and end each husk is
  swapped for the copy taken as it blew, so base camp's is whole when the crew is back and a
  town's go with the town. `Wrecks.oldCar(inst)` and `Wrecks.hurtOld(inst, amount, by)` are
  the calls for anything that is not a weapon, such as a car driven into one. Studio:
  `career wreck old [boom | hp n | info]`. Checked against stubs offline (58 cases); whether
  the model's parts take a round's ray needs a live shot.
- **The police station's lobby is a hall** (the lead: "right now its like a tiny room ... it
  should be bigger with a few more cops"). The station is a 60 × 52 brick block with its 5-bay
  lot. Its lobby is a public hall, 36 wide and 26 deep (about 900 square studs of floor, 2.4
  times the old room), under its own raised roof: 16 studs to the ceiling where the other
  rooms have 12. The street side is glass: two CarSmash storefront panes, 11 wide each and
  edge to edge, with the glass door hard against their east end and no pier between; the
  ramp, the paved approach and the canopy are as wide as all three, and a car that comes
  through has 16.4 studs of bare floor before it meets the front desk. The desk is a counter
  across the hall from the west wall with an open gate at its east end, the crest and "POLICE"
  on the wall behind it and the locked staff door beside them. West of the glass, behind
  brick, the waiting bay has two facing rows of seats, the wanted board, a vending machine and
  a water cooler. The offices (14 × 26, four desks along the side walls) and the chief's
  office (10 × 26) flank the hall; the corridor, locker room, cells and evidence room are as
  they were. Eight officers are posted (`house.posts`, was 4): two behind the front desk, one
  in the waiting bay, one inside the desk's gate by the staff door, and one each in the
  offices, the corridor by the evidence door, the chief's office and the cell block's walkway.
  Each stands 1.6 or more from any wall, door swing and piece of furniture, and none stands in
  a car's way through the glass. There are 4 cameras (the lobby's hangs in the corner over the
  front door and aims at the hall's middle), 10 windows (2 CarSmash), 9 doors, 6 corners, 2
  inside boxes (the block, and the hall's air above 12), 38 loot spots, and about 580 parts
  and 25 lights without Creator Store models (100 more parts). Checked by running the real
  builder offline: 100 assertions on rooms, doorways, posts, the car's way in and walkability.
  Not yet seen live: the car through each pane, the text signs, the raised roof from the
  street, eight officers standing and pathing, and whether a street lamp or sign can now land
  in front of the wider approach (`Layout` keeps them off the lot's mouth only).

# The split (2026-12-13): the horror game moved out

Until tag `split-base` this repo held two games: the horror game (Night 1, Willow Creek
Elementary) and Career. The horror game now lives in
https://github.com/Valx01P/nightmare-survival-simulator (`roblox-horror` until 2026-12-16).
This repo is Career only, on the same Roblox place and the same saved player data. Career's
rules and numbers did not change. Lint, the compile check and `rojo build` pass. **None of it
has been seen live in Studio yet.**

## Removed (all of it is in the horror repo, and in this repo's history up to `split-base`)

- **Night 1:** `src/server/Nights/Night1/` (Attention, Bigfoot, Car, Classmates, Creeps, Enemies,
  Footlocker, Hazards, Prologue, Radio, Story, init), `src/client/Nights/Night1/` (Car, Kids,
  Radio, init) and `src/shared/Nights/Night1.luau`.
- **Its engine parts:** `src/server/Objectives.luau`; `src/server/Combo.luau` with the client's
  `UI/Combo.luau` (combination locks: only the footlocker had one).
- **Its map:** `src/server/Map/School.luau`, `Woods.luau`, `Camps.luau`, `Hides.luau` and
  `Landmarks.luau`, and the school and woods dressing in `Map/Props.luau`, which keeps the
  lobby's dressing only.
- **Client modules only it used:** `LobbyOmens`, `Crawl`, `Clutter`, `Music`, `Rain`.
- **From `Config`:** `Difficulty.Night1`, the modes' `CarDamages`, `Noise.GeneratorPull`,
  `Noise.FuseInsert` and `Noise.Phone`, every reward but `Participate` and `Escape`,
  `CampRounds`, and the Bigfoot prank (its `Shop` entry and its icon id).
- **From `Sounds`:** `RainLeaves`, `RainRoof`, `RainSplatter`, `ChaseMusic`, `ChaseHit`.
- **Calls:** the client requests `ComboTry` and `Kick`; the debug commands `hide`, `potty`,
  `shed`, `outhouse`, `vent`, `basement` and `where`; `Gun.campRounds`; `Map.isInsideSchool`,
  `Map.resetLoose` and `Map.kickLoose`; `Props.loosen`, `resetLoose` and `kickLoose`.
- **In the lobby:** the MISSING notice for Willow Creek, the smiling face on a beaten night's
  poster, and the treeline omens.

## Moved, because Career uses it

- `Night1/Bigfoot`'s data (`KILL`, `TUNE`, `REAR_ANIM`) is `src/server/Nights/Career/Bigfoot.luau`,
  the same numbers. `Night1/Creeps`'s `KIND` and `def(Game)` are
  `src/server/Nights/Career/Creeps.luau`, the same code. `Career/Creatures` requires both from
  its own folder, inside the same `pcall`s as before.
- The 24 `N1*` sound ids that `Minions`, `Bystanders` and Career play (the door bang, the rat,
  the creep, the grinner, the cave creep, bigfoot, the tree crack) are in
  `src/shared/Sounds.luau` under the same names.
- The terrain's look for the whole place (nine material colours, the water, `Decoration`, and
  the one `Terrain:Clear()` at boot) was set by `Map/Woods`. It is in `src/server/Map/init.luau`
  with the same values, and Career's ground reads it.
- `ReplicatedStorage.LobbyWatcher`, the still teacher that the Jumpscare prank's face is cloned
  from (client `UI/Scares`), was made by `Map/Lobby`. `Map/init` makes it now, so it is there
  whichever lobby gets built.

## What changed for one game

- `Config.Nights = { "Career" }` and `Config.DefaultNight = "Career"`. The night is shown as
  "Night Shift" (was "Night 2") and its `Title` is "Night work"; both are placeholders.
- `Map.build()` builds the lobby only and returns `Map.Lobby` (`Model`, `Center`, `Spawn`,
  `SpawnCFrame`, `Tents`). `Server.Tents` reads `Tents`.
- A party pad opens Career on a fresh save: with one night there is no "Escape ... first" lock.
  If Career's module fails to load, or its map fails to build, there is no other night to fall
  back on: the pads say "Not open yet", `Round` warns `[Round] no night to start`, and everyone
  stays in the lobby.
- A teleport or a debug call that still names `Night1` gets Career (`Config.getDifficulty` and
  `Round` fall back to the default night). Debug `start` with no night starts Career.
- `Monster.spawn` with no profile no longer reads the school: the monster stands at (0, 5, 40)
  with no patrol. Career always passes a profile.
- `Vehicles/FreeCar` sends its own notices (the same `Notify` event `Objectives.notify` sent).
- **Players read "truck" where the code says "tent"**: the lobby's signs, the pad's panel and
  the notices. The identifiers are as they were: `Server.Tents`, the client's `UI/Tents`,
  `GameState.Tents`, the `Tent` attribute, the `TentSet` / `TentStart` / `TentLeave` requests
  and the ids `Tent1` to `Tent4`.
- **The lobby is the truck lobby** (`src/server/Map/TruckLobby.luau`). The owner: "the lobby
  for that one will be like a night time thing where you and your friends would enter inside
  the back of a truck". It is a freight depot's back lot at night, at the old lobby's centre
  (0, 2, 1600): a 92 x 94 asphalt slab inside a chain-link fence with a chained gate, the
  depot's shuttered dock to the north, two sodium lamps, a burn barrel with three crates to
  sit on, then earth, brush, conifers and low hills. Four box trucks stand nose to the depot
  with their roll-up doors open and ramps down, facing the spawn. Each truck is a copy, part
  for part, of the crew's own truck at base camp (`Career/Base.luau` `buildTruck`; `Map` may
  not require a night's modules, so the look is copied, with coplanar faces offset). A truck's
  cargo box is the party pad: walk up the ramp and you are in (five places to stand, as a
  crew is up to five), the dome lamp comes on, the bay sign beside the ramp shows the truck
  and who is in it, and START counts down over the back. LEAVE, or walking back down the
  ramp, puts you out. About 950 parts, 14 lights (6 cast shadows: the two lot lamps and the
  four dome lamps, which are off until someone is inside).
- The campfire lobby (`Map/Lobby.luau`) and its dressing (`Map/Props.luau`) are gone with the
  horror game; the truck lobby dresses itself.
- **Walking out of a party pad works now.** In `server/Tents` the door check ran before the
  leave that marks the door as just used, so walking out put you straight back in on the same
  tick and only LEAVE got you out (true of the canvas tents too). The door now takes nobody
  who has just left it until they are clear of it, as its header always said.
- The results card and the notices say "back to the lobby" (were "back to camp", "the
  campfire", "the main camp"), as base camp's own "Back to the lobby" plate already did.
- Checked offline only: the real builder and the real `server/Tents` run under lune on a mock
  of the Roblox API (about 5,800 assertions: every pad field, slots inside the box, the ramp
  walkable at 24 degrees with no lip, the door clear, exits on the ground, the boundary
  closed, nothing floating or z-fighting, a crew of five joining, a sixth refused, START
  reaching `Round.startParty`).
- Seen in Studio the same day, on a place built from the files alone (`rojo build`, opened as
  a local file, one player): the server comes up with no errors (`[Map] built in 0.01s (1369
  parts)`, Career built in under 2 s); the lot, the lamps, the four trucks and their signs
  draw at night; walking from the spawn to a ramp and up it puts you in that truck's party and
  on a place to stand, with the panel (TRUCK 2, NIGHT SHIFT, the modes, START, LEAVE THE
  TRUCK); walking back down puts you out on the asphalt and leaves you out; START runs the
  countdown and the round begins in the back of the truck at base camp; a job starts; Bigfoot
  and three creeps spawn from their moved data (`Career/Bigfoot`, `Career/Creeps`) and Bigfoot
  calls. Not yet seen: more than one player, a save from before the split loading, the
  results card's way back to the lobby, and whether the "Lobby" colour grade (tuned for a
  campfire in the woods) wants retuning for the lot.
- **The burn barrel's flame stands up** (the owner, the same day: "it'd be great if that barrel
  could have the fire stand up normally and not look like its sideways blowing in the wind").
  A `Fire` burns along its part's +Y. It sat on the embers, a drum (a cylinder turned so its +X
  is up), so it burned sideways. It now has an upright, invisible part of its own (`Flame`) at
  the embers' top. The light and the sparks stay on the embers (the sparks already emitted
  along +X). Moved over in the owner's running game through the bridge to show it; not looked
  at by an agent, since the owner had left for base camp.

## Saved data

Nothing was renamed or dropped in `src/server/Data.luau`. The payload is still `Coins`,
`Escapes`, `Trolls`, `NightsBeaten`, `Gear`, `Ammo`, `Brightness` and `Career`.

- `NightsBeaten` still tops out at 2 (`MAX_NIGHTS_BEATEN = math.max(#Config.Nights, 2)`), so a
  save that holds 2 is not written back as 1. With one night nothing is gated on it.
- Charges of a prank that is no longer sold (Bigfoot) are kept as loaded and written back
  unchanged (`keptTrolls`). They can't be used or seen.

## Left as it is

- `Config.Items.Cutters` and `Fuse`, `Config.Tags`, `Config.Struggle`, the rest of
  `Config.IconImages` and the `Night4` placeholder stay, because Career's debug hotbar, the
  self-test or shared code read them.
- Dead but harmless: the client's `World` and `Atmosphere` still grade a "school" box at the
  origin (nothing is built there); `Monologue` holds Night 1 and Night 4 lines no area triggers;
  the server half of vent crawling is still in `Survivors`; the project file still sets
  `SoundService.AmbientReverb = "Hallway"`.
- "BASE CAMP" (the yard a job starts from) keeps its name.
- **`assets/CreatorStore.rbxm` was not pruned.** With the campfire lobby gone its own
  templates may be unused as well (`LobbyTent`, `PicnicTable`, `Cooler`, `CampChair`,
  `LogBench`, `LogPile`, `BackpackB`: grep each name before deleting). 24 top-level templates
  were already named by no code (StudentDesk, SchoolChair, ChairStack, WasteBasket, WetFloorSign, JanitorCart, MopBucket,
  Bookcase, Books, BookPile, LunchTray, MilkCarton, WaterFountain, BallRack, TVCart, ToyBlocks,
  OfficeChair, ToiletPaper, MusicStand, PaperTowelDispenser, Tent, CollapsedTent, Gravestone,
  GravestoneRIP: 411 instances, about 210 KB). Seven more are unused but generic (PortaPotty,
  ToolShed, CardboardBox, OpenBox, WreckedCar, BrokenFence, WoodSign). Writing the file with
  lune (`roblox.serializeModel`) is not lossless: it leaves every instance and property in
  place but snaps 446 rotations that are almost square to exactly square (385 of them in
  templates the game keeps, by up to 0.154 degrees, in `CFrame`, `PivotOffset`, weld `C0` / `C1`
  and `WeldConstraint.CFrame0`), and it drops the file's `ExplicitAutoJoints` flag. So the file
  is as it was. To prune it, delete the templates in Studio and save the store with
  `tools/studio/rbxm_export.py`, as for any other change to it.

# First playtest after the split (2026-12-13)

The owner played the robbing game alone in Studio and sent these, one after another. Each bullet
says what was seen live and what was not.

## Scooter, blows, the dead, the sky (lead)

- **A scooter trick holds you up while it goes round** (`client Career/Scooter`: `FLOAT`,
  `SINK`, `POP`). The owner: "when we're on the scooter that we can actually do our trick in mid
  air, as i keep falling and breaking my face". A jump is 0.55 s of air and a spin 0.52 s, of
  which 0.82 had to be round at touchdown: started later than about a tenth of a second after
  take-off, it threw you. Now a trick gives a kick up of 10 studs/s as it starts (only if you
  are falling or slower than that: a trick at take-off is no higher a jump) and then you sink
  no faster than 2 studs/s until it is round, for up to 1 s in each time off the ground (a
  flip, or a spin and a whip). Landing mid-trick is no fall any more: it whips the rest of the
  way round and you ride on. The flip no longer needs big air (what is left of the float counts
  toward its 0.55 s). Still thrown: a landing harder than 80 studs/s, and a drop already that
  fast is not caught by a trick. Seen live (a recorded trace of height and speed): a spin
  pressed 0.4 s into a jump held at 6 studs for half a second, then landed riding; an early
  spin, a late flip and a very late tailwhip all landed riding, and the jump's height stayed
  7.5 studs in every case.
- **The bat smacks** (`server/Bystanders` `smack`). The owner: "when we hit an npc with our bat
  it should make like a more smack sound effect". A blow from the bat (the one bonk with no
  impulse) adds the hand slap, pitched down, over the body impact and the thud. Other blows (a
  car, a thrown thing) sound as before.
- **The axe kills** (`server Career/Tools` `hitPerson`). The owner: "if we hit them with our axe
  it should be like a kill instead, not a knockout". Anyone but an officer goes down for good
  through `Bystanders.kill`, the kill a bullet is, so the witnesses, the police and the count see
  it (`Residents`' `onKilled`), and it finishes someone already knocked out. A guard takes the
  blow first so his partners see it (`Guards`' `onBonk`), as with the tonic's bat. Officers
  still take it as wounds.
- **The dead have crosses for eyes and the tongue out** (`server/Bystanders` `deadFace`, called
  from `Bystanders.kill`). The owner: "when they're dead, their eyes will become x's, so players
  can distinguish that difference instead of just thinking they're knocked out, maybe ... their
  tongue out on the side of their mouth". A `SurfaceGui` named `DeadFace` on the front of the
  head draws two crossed bars for each eye, a straight mouth and a pink tongue at its side: no
  picture to upload. These heads are the animated kind with eyes and a mouth in the head's own
  texture, so a patch of the head's colour goes over each first (setting the head's
  `FaceControls` from the server changed nothing). Someone knocked out keeps their own face.
  Seen live, close up, on a resident killed with the axe; a security guard (the axe) and an
  officer (the pistol) got it too, as the owner asked ("ensure cops and security guards get the
  dead face also"): they die through the same `Bystanders.kill`.
- **The town's night sky glows** (`client Career/World`: `SKY_FOG`, `SKY_DECAY`, `SKY_HAZE`).
  The owner: "the ground is dark as it is, but maybe we can make the sky a bit brighter at
  night, like think light pollution, this is a town after all, it would also make it easier to
  see". The street, the woods and indoors now share one brighter air colour and more haze (2.2
  where the street had 0.7), which lights the sky from the horizon up and leaves the tree line
  and the roofs dark against it; the ambient light, the exposure and the density are as they
  were, so the ground is no lighter. The woods' density went from 0.32 to the street's 0.22 so
  that colour is not a mist over the trees. Tried in Studio from the street before choosing:
  haze 1.4 gave a thin band on the horizon only, a warmer colour an olive sky, density 0.35 fog
  over the houses across the road. The lobby's sky is as it was.
- **The cultists keep the slash of their cut; the pale man has no voice** (`server
  Career/Creatures`: `cultBite`, `defs.Skinwalker`). The owner, a second time: "like i said
  before, remove the sound effects the cultists make, its annoying". Their call, grunt, gasp and
  cloth rip went earlier the same day (`1fb2ac3`). A recorder on the client (every `Sound` that
  starts, by name and place) heard nothing in 12 s beside a group that stood and stared, and
  only `N1CreepSlash` once they were set on the player, so the slash was taken out (`7515483`).
  Then the owner: "i mightve been wrong, i dont think it was their slash, so restore that, i
  think it was the pale man's sound effect, like the all white creature, i think it says no when
  you get away maybe?". The slash is back as it was. The pale man (the skinwalker) had a slowed
  male yell when he first saw you (`Alert = "N1CaveDie"`, with `shriek = 120`) and the cult's
  grunt and an inhale among the sounds he makes in the brush: those are out. He keeps the
  rattle in the brush, his bite, his hit and his death. The yell was found by reading his
  definition. Afterwards the recorder ran for 45 s beside one that walked up and stared: no
  voice from him. He did not charge in that time, so the moment he first goes for you was not
  heard.

## Second batch, the same evening (lead + agents)

Each of these was run in Studio by the lead in a test window of its own unless the bullet says
otherwise.

- **Picking a lock is quiet, and Locksmith makes it quick** (agent; `server Career/Tools`
  `pickStart` / `pickStop` / `pickGave`, `shared Career` `pickTime` / `locksmithLevel`, `client
  Career/Carry`). The owner: "the door unlock sound is too loud ... maybe a perk to unlock doors
  faster". The ratchet and the key in the lock are gone: soft ticks (`Click`, volume 0.12 to
  0.17, pitched up) while you hold, and one low click (0.22) when it gives. The hold is 2 s on a
  wooden door, 4 s on steel, 6 s on a car. **Locksmith** is a perk in the store ($300, then
  $800; attribute `CareerLocksmith`, saved as `Career.Locksmith`): level 1 halves the hold,
  level 2 makes it a press. Each player's own client sets their prompt's hold, so a party can
  have different levels. Debug: `night career locksmith 0|1|2`. Seen live: the hold read 2.00 /
  4.00, then 1.00 / 2.00, then 0; at level 1 a 1.4 s hold opened the gas station's staff door,
  and the recorder heard only the ticks and the low click. Not tried: buying it in the store
  and the save.
- **White lines down both edges of every road** (agent; `server Career/Neighborhood`
  `EDGE_LINES_EVERYWHERE`, `Layout.edgeLines`, `EDGE_IN = 0.8`). The owner asked for them and
  may not keep them: set `EDGE_LINES_EVERYWHERE = false` and the roads are exactly as before
  (compared part for part over 200 towns). A town gets 63 to 117 strips. Seen live from above
  at one crossing (the lines stop at each corner and nothing runs across a road's mouth) and at
  a dead end (one line wraps the end of the road, its corners cut). A ring and a curved road
  were not looked at.
- **Bins move, and the bat and the axe smash mailboxes and bins** (agent; `server Career/Ram`,
  `Items.batProp`, the axe's "prop" target in `Tools.swingAxe`). A bin is anchored until a
  walking body touches it, then it is loose (about mass 3, owned by that player's client) and
  goes back to sleep 0.5 s after it stops. A blow sends it flying; a mailbox goes down and stays
  down for the job; the noise is a `Bonk` of 60. Debug: `night prop`. Seen live: walking into a
  yard bin moved it 10 studs and tipped it; the bat put a mailbox down. Not tried: the axe, cars
  and people pushing them.
- **The abandoned house's cellar joist stops at the stairs** (`server
  Career/Neighborhood/Abandoned`). The owner: "there's a wooden beam above where the basement
  stairs lead up to, which looks odd". The joist over the stair now ends at a header across the
  opening. Seen live, before and after.
- **Mash Space to tear free of the cuffs** (agent; `server Career/Cops`, `client Career/Cops`,
  request `{ career = "Cuffs" }`). The owner asked for a way out of an arrest. The cuffs take
  2.5 s to go on (it was 1.2). In that time the screen says BREAK FREE! MASH [SPACE] over a
  bar: 8 presses the first time, 2 more for each time you have already torn free this job and 2
  more for each other officer within 8 studs (two at most). The server counts the presses (12 a
  second at most). Free, the officers near you stand for 1.5 s and nobody cuffs you for 2.5 s.
  You are not held while it goes on, so walking 5 studs away still works. Debug: `night career
  cuff [n | win | reset | state]` (it needs an officer: `night career call`). Seen live: the bar
  on screen; no presses and the arrest went through; ten presses tore free and the next bar
  asked for 10, then 12.
- **The scooter's light is on F: high, medium, off** (`server Career/Scooter` `setLight`,
  `LIGHT_MEDIUM`; attribute `CareerScooterLightLow`). The owner: "the super flash light could
  apply to our scooter, and we could have two modes, high, medium, and the off ... by pressing f
  to toggle". High takes the super flashlight's boost if you own it (twice the range up to 60
  studs, a wider throw, 1.9 times as bright); medium is the plain light for an owner and a
  dimmer, shorter one (0.55 and 0.65) for anyone else. F is the scooter's while you ride, the
  headlamp's again when you get off. Seen live with the perk: throw 3.61 at 52 degrees, then
  1.90 at 40, then off, then high again.
- **Space at a wall kicks off it** (`client Career/Scooter` `wallFace`, `wallKick`, `WALL_*`).
  The owner: "if we're about to make contact with an object and we press space before we get
  smacked then it transitions into a parkour trick or a wall ride and bouce". At 14 studs/s or
  more, a press of Space up to half a second before a wall (or with one close alongside) turns
  the hit into a kick: from the side the heading is thrown back off the wall like a ball, 95%
  of the pace kept, a pop of 38 studs/s up and a spin; straighter at it than about 37 degrees
  off square it is a flip back the way you came at 60% of the pace. Only off something at
  least 2.5 studs high and 2 wide, so a fence's rail is never a wall. Seen live on a test wall:
  at 30 degrees the rider left at the mirror angle at 56 of 59 studs/s and landed riding; head
  on they flipped back at 36 and rode away. With no press the same wall was a slide along it,
  as before.
- **Shift drifts** (`client Career/Scooter` `DRIFT_*`). The owner: "press shift while moving
  and it will drift in your direction, so you can make sharp turns". Held at 12 studs/s or more
  on the ground: the turn is 2.4 times as fast, the heading comes round to the view three times
  as fast, the tail hangs out up to 32 degrees and the pace scrubs off at 12 studs/s each
  second. Seen live at 66 studs/s: a turn of 190 degrees in 0.8 s, against about 85 degrees a
  second without it.
- **Land on a fence and you ride its rail** (`client Career/Scooter` `railUnder`, `GRIND_*`).
  The owner: "by default if you jump on a fence on your scooter, you ride it like a rail". A
  narrow, long, level part under the wheels (a yard fence's top rail is the case) at 8 studs/s
  or more: the heading locks to it, the body is pulled onto its line, sparks come off the deck
  (on the rider's own screen only) and you drop off its end still riding. Seen live on a test
  rail built like a yard fence: landed from a jump at 55 studs/s, rode 52 studs of it and rode
  on off the end. Not tried on a real yard's fence, round a corner post or on a chain-link
  fence.
- **Ridden at from the ground, a window breaks and you go in through it** (`client
  Career/Scooter` `paneAbove`, `throughGlass`, `GLASS_*`). The owner: "i was trying to ride my
  scooter fast and break into a house window, but i couldnt". A ground-floor window's glass
  starts about 4 studs above the ground outside, so the wheels met the wall under it and it was
  a crash. Now at 28 studs/s or more, a wall with a whole window just above it counts as the
  window: the glass breaks (the server, as before), and the rider's own client lifts them to
  the sill and keeps them moving through the opening until the server's throw comes. The first
  build did the lift on the server, which sees the rider a moment late: it put them back 6
  studs and they dropped under the sill, outside. Seen live after the change: the pane broke
  and the rider came to rest 13 studs inside the house. A yard fence in the way is still a
  crash: jump it first.
- **The truck's box has the colour of the ground it stands on** (`client Career/Session`
  `TRUCK_OWN_LIGHT`, `client Areas` `gradeAt`). The owner: "when im in the truck ... the outside
  and inside color changes, and its a weird effect ... ideally the colors would always be like
  the outside one". The box had its own colour grade, by day and by night. It keeps its own
  sound (the room reverb) and takes its colour from the area under it; `TRUCK_OWN_LIGHT = true`
  gives the old look back. Seen live at base by day and in town at night: every lighting value
  the same inside and out.

## Witnesses: who gets a look, a cry or a call (agent + lead)

The owner, over several messages: no police for passing by on the road; being near is not a
call; "what was that" was said over and over; people upstairs knew of you through the floor;
other houses heard a shot in this one; guards came off their property; the party and the gas
station should be open ("unless you get aggressive and start hitting them or shooting around
the area"); and "if an npc says that, they cant say it again for let's say, 2 minutes ... same
with help, unless they got knocked out, and came back to life". One rule now decides it for
residents, tenants, the mansion's family, party guests, the clerk, guards, cameras and, for
passers-by, the police (`server Career/Residents`, the `kit.*` functions from `kit.onRoad` to
`kit.maySay`; `Guards`, `Party`, `Cameras` and `Cops` call them).

- **By sight alone.** Steps, sprinting, doors, blows and engines are not heard. Glass, a shot,
  flame, a blast, a car alarm, an axe and a crash are, only on the property they happen on, and
  only for a look and "What was that?", never a call.
- **The road.** Within 16 studs of a road's centre line, or in a car out of doors, at no crime,
  you are nobody's business, the police included.
- **Homes.** A household cries out and calls only for someone it sees plainly inside or within
  5 studs of the building, or at a crime. On the lawn it is a look. Guards and cameras mind
  their own plot and nobody off it. A tenant minds their own apartment, not the block.
- **A glimpse or plain sight.** Farther than 0.55 of a sight range it is "What was that?";
  nearer it is "Help!", they run, and the phone after 5 s. Violence in sight is plain at any
  range.
- **Floors.** Across floors they need a true line, and see 0.6 as far.
- **A crime in sight**, anywhere: a shot, flame, a blast, a blow or a throw (violence), and for
  10 s after it a broken window, the axe, a cut or pried lock, tying someone; also carrying
  something heavy and being wanted. Not a weapon merely held, a bag, small loot, picking a lock
  or the ATM hack.
- **The party house and the gas station are open to anyone**, in any room, whatever they hold.
  Hit someone there or fire on the property and that place treats you as any house would for
  the rest of the job. Before that the party minds only violence; the gas station also minds
  its glass and locks being broken in front of it, and not what a customer carries or is wanted
  for (the lead's change to the agent's rule, to match the owner's words).
- **Lines.** Each person says each of the two lines once in 120 s (`LINE_COOLDOWN`), whatever
  sets them off again; what they do (run, hide, dial) never waits on it. "What was that?" also
  comes from one person a building in 30 s. "Help!" is free again at once for someone knocked
  down who gets up. Of one building's people three cry "Help!" within 10 s (`HELP_CROWD`); the
  rest of a crowd run without a word (the lead's addition: the party's seventeen guests were a
  wall of it).
- **Left as they were:** car alarms and the ATM's silent alarm still call on their own; the
  police still hear shots and blasts within 120 studs of an officer; officers on a call still
  go after anyone off the road at the scene.
- Debug: `night witness` (what you are to the nearest building, person and guard, and why),
  `night witness reset`, `night lines [studs]` (seconds left on each line for everyone near).
- **Seen live:** on the road the read-out said nobody minds; 8 s beside the clerk in the gas
  station and 7 s among fifteen party guests, nobody spoke or changed state; in a house the
  homeowner cried "Help!" and another resident asked the question, and after leaving for 40 s
  and coming back both timers had kept counting (60 s left) while two others each used their
  own line once; the bat on a party guest scattered the party and the read-out named the
  player violent there. In a second session, with every line an NPC was told to say logged on
  the client: 6 s among the guests with the bat out and 6 s beside the clerk with the pistol out,
  nothing said; the bat on a guest, three "Help!" in 0.3 s and a fourth 2 s later (the one who
  was hit, up again); a shot in the gas station and the read-out named the player violent
  there. **Not seen:** the floors rule, the lawn, guards off their plot, a shot in one house and
  its neighbours, and the police passing a player on the road.

## The teacher and the big one are passive (agent; seen live)

The owner: "maybe bigfoot doesnt agro on you, he just wanders, and if you're dumb enough to
attack him first then he agros and fights, same with murphy" (Murphy is the teacher). Both now
let everyone be until one of the crew hurts them (`server Career/Monsters` `PASSIVE`, `FORGET`;
`server Career/Creatures` `PASSIVE` at the top of the big one's block; `server/Monster` profile
field `passive`, off by default; `server/Minions` optional def hook `prey`).

- **Passive.** The teacher patrols and the big one ambles round its ground. Neither chases,
  catches, bites, comes to a noise or hunts by sight. The teacher calls no grinners, and the
  big one's roar (every 45 to 90 s) brings nothing. The big one still rears at a torch or a car.
- **Provoked** by any damage from a player (a punch, the bat, the axe, bullets, fire, blasts).
  That player is its foe: the fight is the old one, but only foes are attacked, and anyone else
  who hits it becomes a foe too. The teacher calls grinners and the big one calls creeps again,
  onto the nearest foe; what they call is as dangerous to anyone as before.
- **A car that rams either is still thrown, but a ram is not an attack**, because the car never
  hurts them. A crash that blows the car up is one, since that blast belongs to the driver.
- **It ends** when the foe is dead or gone, at once, or after a while out of touch: 45 s for
  the big one (`SEEK_TIME`), 30 s unseen, unheard and unhurt for the teacher (`FORGET`, not
  counted while he is stunned or down). Then it is passive again.
- The big one's kill card reads "It would have let you walk by. You hit it first." It no
  longer leaves for good after a kill.
- Debug: `night career teacher` and `night bigfoot` show PASSIVE or PROVOKED and the foes;
  `night career teacher provoke|calm|go|hit` and `night bigfoot provoke|calm|shoot <n>`.
- **Seen live:** put 25 studs in front of the teacher, he walked on (77, then 115 studs off) and
  the player was untouched; one debug blow and he was PROVOKED, killed the player within 4 s
  and was PASSIVE again. Beside the big one for 18 s at 13 to 21 studs, it roared, nothing came
  and the player was untouched; five rounds into it and it was PROVOKED and on the player. A
  single punch provoked it too. **Not seen:** the time-outs running out, a second player left
  alone, and a car ramming either.

## Bare hands (agent; seen live)

The owner: "if i have a light on 1, and i click 1 again, it should unequip it, so now im bare
handed, and i can knock people out bare handed but it takes 3 hits, instead of the 1 a bat could
do, you can break windows bare handed also, monsters and other enemies take little damage from
punches though".

- **Putting an item away.** The key of the square you are on (or a click or tap on it; on a
  pad, a stop between the last square and the first) puts the item away: the attribute
  `Equipped` becomes `Config.Hands` ("Hands"), which is not an item and has no square. The
  hand's light goes out with the item and comes back with it; the headlamp is not touched; F
  takes the flashlight out as from anything else. Not while both hands hold something heavy.
  With no flashlight in reach the hands are empty, not holding a flashlight that is not there.
- **The punch** (`Config.Punch`): the click, 0.3 s apart (0.45 s with the button held), a
  reach of 5.5 studs (the bat's is 7.5).
- **People.** The third punch within 8 s of the one before is the bat's knockout
  (`Bystanders.punch` into `Bystanders.bonk`): out cold for 15 s. The first two make them flinch
  and count as a blow to everyone watching, so residents cry out, guards fight and officers
  come after you. An officer loses nothing to a flinch and one bat blow's worth to every third
  punch. A friend is laid flat on the third.
- **Creatures and the killable teacher** take a fifth of the bat's damage with a quarter of
  its knock, and turn on whoever did it.
- **Windows** break as under the bat: a house window on one punch, a storefront cracked by
  the first and broken by the second.
- Mailboxes, bins, cars, bodies, doors, safes and boards take nothing.
- Debug: `night career hotbarkey away`, `night career hands [put | punch]`, and the model
  attribute `Punches`.
- **Seen live:** key 1 with the flashlight out emptied the hands and key 1 again took it out;
  the same with the bat on 2; three clicks at a resident 3 studs off read "punched 1 of 3", "2
  of 3", then "out cold"; two punches broke the gas station's front window; one punch took the
  big one from 28.0 to 27.8 and provoked it. **Not seen:** the punch's arm on screen, guards,
  officers, a second player, and the 8 s window running out.

## A bigger gas station, and garages that fit their cars (agent; seen live)

The owner: "making the gas station a bit bigger would be nice"; "for some of the garage homes,
the garage is way too small for the car".

- **The shop is 36 × 22 outside** (was 30 × 18): the sales floor is 35.2 × 14.35 inside (was
  29.2 × 11.35, one and a half times the floor) and the back room 35.2 × 6.35. Four gondolas,
  two banks of coolers, a third stock rack in the back room and a fifth window. The front door,
  the counter, the clerk's post and the staff door are 6 studs further right. The rooms keep
  their names and meaning; loot spots went from 29 to 39 (aisles 25, counter 5, back room 9).
- **Its plot is 76 × 54** (`Layout`'s `SIZES.GasStation`, was 70 × 50). The forecourt is
  unchanged and is measured from the plot's left edge. With the station on County Road 9 the
  house lot beside it takes a farmhouse where a ranch no longer fits (about one town in
  fifteen); the number of houses does not change.
- **Superseded on 2026-12-14** (the next two bullets): the owner asked for the old garage size
  back. `GARAGE_BIG` in `Houses.luau` is now `false`; see "The next morning's notes" below.
- **A ranch home's garage is 22 × 36 with 12.2-high walls** (was 22 × 24 and 9): 21.4 × 35.4
  inside, with a doorway 21.4 × 10.8 (was 7.2 high, and 5.8 under the rolled-up door), sized
  for the pickups (10.6 wide, 9.6 tall, 26.6 long). Before, the door was lower than the SUV,
  the minivan and the pickups, and the garage was shorter inside than a pickup. The door is now
  run back under the ceiling. Only ranch homes have garages.
- **The parked car stands in the garage** (`Career/Parked` `spotCF`, `house.garageBay`). It
  used to stand mid-driveway, 11 studs in front of the door, where a pickup's nose went through
  the head of the doorway. The bench, the shelves and the loot keep 2.5 studs off the biggest
  car's footprint. The garage's roof, gable ends, ceiling and door carry `CarIgnore`, because
  FreeCar finds the ground under a new car from 40 studs up; `Parked` first checks that a new
  car would land on the slab, and otherwise uses the driveway as before.
- Measured offline by the agent over 220 built towns (every car kind inside all 356 garages,
  every loot spot reachable, all three of the station's doors walkable).
- **Seen live:** in a test build that parked a car at every house (a change to the count that
  was not committed), both garage homes had a bronze pickup inside, square, on its tyres, clear
  of the walls and under the doorway's head; the shop's floor measured 38 studs clear end to
  end past the clerk, with the counter, the camera and the gondolas in place. **Not seen:**
  driving a car out of a garage and back in, the staff door and back room, the ATM's place on
  the new wall, and the station at its other two sites.

## Loot models, the safes and the glint (agent; seen live)

The owner: "the items you collect and grab in the game dont look that good or eye catching ...
the safe looks buns also ... having better models for them will help them stand out to players
so they know oh, i can and should steal that", and: "if i dont like it, we may revert it quickly
if need be, so be prepared". The workflow, the gallery and what was rejected are in
`docs/LOOT-MODELS.md`.

- **One switch.** `src/shared/CareerLooks.luau`: `NEW_LOOT_MODELS = false` and every kind of
  loot, every safe and the dark are exactly as they were (run live: 507 loot, none a generated
  mesh, all safes the old box, no glint). `OLD` in the same file turns single things back with
  the switch on: a loot kind's id (`Phone = true`), `TownSafe` (the safes in buildings) or
  `Glint`. All the old builders are still in the code, and each look is its own commit.
- **41 of the 89 kinds have a new look.** 30 are meshes from Studio's own generator (cash,
  wallets, watches, rings, pearls, gold bars, the laptop, the console, the lamp, sneakers and
  more; 254 to 4,928 triangles each; the templates are in `assets/CreatorStore.rbxm` under
  `Loot`, the prompts in `assets/loot/prompts.json`). 11 are better part builds where the
  generator did badly: phone, tablet, smartwatch, earbuds, television, monitor, the three
  paintings (gilt frames with a picture), the mirror and the small carried safe. The other 48
  keep their old looks for now.
- **The safes in buildings** (`server Career/SafeLook`) have a dial, a wheel, hinges, bolts,
  felt and a shelf inside: bottle green in houses, steel in landmarks, black for the mansion's
  vault. They open by blowtorch and by blast as before. A safe in a cellar now clears the earth
  that `Kit.carve` leaves inside it (it buried what spilled, with the old safe too).
- **The glint** (`client Career/Glint`): loot 7 to 32 studs off, in front of the camera and
  lying still, shows a small four-pointed twinkle for half a second every 2 to 6 seconds, sooner
  for dearer things. No text. Four pooled BillboardGuis, one pass every 0.3 s. (Turned up by
  half on 2026-12-14: `MORE`, below.)
- **Tools:** `tools/studio/loot_gallery.py` (every kind on labelled shelves, photographed as
  contact sheets) and `tools/studio/loot_gen.py` (generate or re-roll one kind). The store as it
  was is `backup/creatorstore/CreatorStore.before-loot-20261213-2018.rbxm`.
- **Seen live by the agent:** the house safe opened by a real 7.5 s blowtorch hold, the cellar
  safe by the debug open, the mansion's vault by a blast; a tablet and a lamp taken into the bag
  with their icons; a painting picked up and set down; four things sold on the crate for $816;
  the switch off and four kinds opted out. **By the lead after the merge:** 250 of a town's 485
  loot models carried a generated mesh and all eight safes were the new build. **Not seen:** a
  second player's view, the glint in motion at its final size, the fireball as a blast, and
  performance on a phone.
- **Open for the owner:** keep the glint or not; the safes' three colours or all steel; lit
  phone and tablet screens or dark ones; a second round for the other 48 kinds (about 30 suit
  the generator, about 8 want code builds, 7 store models can stay); and the earth left on the
  mansion's vault floor and the abandoned cellar's outside the patch each safe clears. About 45
  generations (30 kept) are now assets on the owner's Roblox account.

## The next morning's notes (lead, 2026-12-14)

The owner kept playing and sent these one at a time. Each is its own commit and each has one
switch.

- **A bit more light on the ground and trees at night** (`client Career/World`,
  `GROUND_LIGHT = 1.35`). The owner: "you could make the light on the ground just a bit more",
  then "the ground and trees could use just a bit more light on them". It multiplies the
  street's and the woods' ambient and outdoor fill; indoors is unchanged. The grass and the
  pines are dark things to start with: at 1.25 it was hard to tell in a picture, at 1.5 the
  house walls got it too. `1` is the night as it was. Seen live from the street and from a yard
  away from the lamps, before and after.
- **Fog in the distance at night** (same file, `FAR_FOG = 0.22`). The owner: "for the night you
  can add some fog in the distance so players dont see too clearly too far away". It is added
  to the air's density on the street, in the woods and indoors (so the view out of a window is
  the one from the porch); the street's density goes from 0.22 to 0.44. Dawn still lifts it.
  Seen live from the street: the houses across the road are clear, a house 250 studs off is a
  grey shape, the far end of a 500-stud road is gone. At 0.30 nothing much changed; at 0.48 the
  near houses misted over. `0` is the night as it was. Not looked at: the view from indoors,
  and dawn.
- **The scooter bounces off a wall by itself when you are mid-trick in the air** (`client
  Career/Scooter`, `WALL_ON_TRICK = true`, `WALL_ON_PRESS = false`). The owner: "how the bounce
  off walls should work is just, if we're doing a trick in mid air, then it will automatically
  bounce you off the wall". A spin, whip or flip going in the air, or one that came round in
  the last 0.25 s, with a wall in reach, is the kick; the kick's own spin or flip counts, so an
  alley goes wall to wall. The day before's rule, a press of Space timed just before the wall,
  is off: on the ground Space is only the jump again. Both switches are with the wall
  constants; `false` / `true` is the day before. Seen live: head on mid-spin, flipped back at
  0.6 of the pace and rode off; a 30-degree wall mid-spin, off it at 0.95 of the pace and rode
  on; a jump with no trick and no jump at all both still crash. Not tried: wall to wall in an
  alley, a real house wall, a car.
- **The garage is its old size again** (`server Career/Neighborhood/Houses`,
  `GARAGE_BIG = false`). The owner, having seen the big one: "for the big garage house, revert
  the garage size". Only ranch homes have garages and they share one builder, so this is every
  garage: 22 × 24 with 9-high walls, the door a roll in the head of the doorway, no bay. No car
  fits it, so `Career/Parked` stands the car on the driveway as it did before 12-13. One thing
  is not as it was: the driveway spot at a garage home is 3.2 studs further from the garage
  (`Neighborhood/init`, `driveZ`), so the longest pickup's nose stops at the doorway instead of
  two studs through it; its tail is then at the road's shoulder. `GARAGE_BIG = true` is the
  big garage with the car inside. Seen live in a town with a car at every house (a test-only
  setting, not committed): three garages, each 22 × 24, a sedan 3.7 studs clear of the doorway
  and a pickup's nose level with it.
- **More sparkle on loot** (`client Career/Glint`, `MORE = 1.5`). The owner: "i like how
  stealable loot sparkles, if we can increase that a bit more that'd be nice". Each item glints
  1.5 times as often (every 1.3 to 4 s), 12 take turns and 6 show at once (were 8 and 4), the
  star is 0.75 studs at its nearest and reaches 40 studs (were 0.6 and 32). `1` is the day
  before. Seen live in the gas station shop: 35 twinkles began in 12 seconds, six at once.
- **The Studio bridge never swaps one window for another** (`tools/studio/studiod.py`). While
  testing the above, the lead's test script sent "stop the playtest" for a test window that was
  not open yet; the daemon fell back to the first window listed, which was the owner's, and
  stopped their playtest. A named window that is not open is now refused, and so are the calls
  after it. `tools/studio/README.md` has the note.
- **A locked door opens from the side it guards** (`server Search`, the `inside` option of
  `Search.door`; `Neighborhood/Houses` and `LandmarkKit` name the side). The owner: "if we're on
  the inside of a house, the entrace to the house or room we're should be openable ... any
  door, either from a house, a room, etc". A house's outer door guards indoors; a room's door
  guards the room (the study, a shop's back room and office, the station's staff door and
  evidence room, the mansion's study, vault and service gate, each flat of the apartments).
  Standing more than 0.6 studs to that side of the hinge, E unlocks it with the lock's click
  and opens it; it stays unlocked. The lockpick and blowtorch prompts, which normally step
  over "Open" on a locked door, stand aside on that side (`client Career/Carry`, `onInside`).
  A cell door names no side: nobody lets themselves out of a cell. Seen live: a house's front
  door from outside stays locked and from inside opens; 75 doors in the town, 36 locked, every
  locked one has a side. Not tried: an inner door of a shop (the sides were set by reading
  each plan), the blowtorch prompt on a steel door.
- **Indoors keeps the outside's colours** (`client Career/World`, `INDOOR_OWN_LIGHT = false`).
  The owner: "i still dont like that effect of when my camera view is in something considered
  inside, then the colors of the outside view change". A room used to have a grade of its own
  (exposure, tint, saturation, fog), so the yard through a window changed as the camera
  crossed a doorway. Now a room wears the grade of the street or the woods it stands in, and
  only its own dim fill differs (`INDOOR_AMBIENT`, the light on surfaces the sky cannot reach)
  with the indoor dust and eye settings. Read live six studs either side of one door: the
  sky's fill, exposure, fog, haze, tint, saturation and contrast are the same; the fill is the
  one value that moves. `true` is the room's own grade as before.
- **The party yard's fire pit has a flame** (`Neighborhood/init`, `partyYard`). The owner: "the
  party house campfire has no flame". It was embers and a light. Three logs lean together over
  them and a `Fire` burns on an upright part of its own (on the embers, a disc lying on its
  side, the flame would lie sideways). Seen live.
- **Guards shoot on sight** (`server Career/Guards`, `SHOOT_ON_SIGHT = true`). The owner: "i
  changed my mind, security guards should try and shoot you once they realize you're on the
  property, on sight". Whoever a guard sees plainly on the property he guards (in the building
  or on its plot) he fights at once, armed or not; a glimpse from too far to be sure is still
  "What was that?" and a walk over, and off the property he is nobody's business as before.
  He still radios it in after four seconds of having you in sight, now while shooting (before,
  only while watching). `false` is the day before: the pistol for a weapon out close to him or
  violence, and anyone else on the property watched and called in. Seen live in the jewelry
  store: two guards on patrol, the test player let into view, one in "Fight" on them within a
  second and a half and the other on his way; the player was dead about four seconds later.
- **No "E" on loot through a wall** (`shared Nights/Career`, `walled`, `WALLS_STOP_HANDS =
  true`; `client Career/Carry`, the server's `Career/Loot` take and `Career/Handling` grab).
  The owner: "when im outside a house, i'm able to take loot or at least see the e to do so
  from outside the house, which shouldn't work, i mean, maybe if the window was open, but it's
  not". One rule on the screen and on the server: a line from your head to the thing's middle,
  and only a building's own shell stops it (what the builders put in a House_ or Landmark_
  model's Shell, Windows, Doors, Boards and Cellar folders), and of that only what is solid: a
  broken pane and a door off its hinges do not collide, an open door has swung clear.
  Furniture, people, other loot, cars and yard things never count, nor a stair's rail or step.
  On the screen the loot's prompt is out of reach while it is walled (looked at five times a
  second for loot within 12 studs), so there is no "E"; the server refuses the take and the
  grab the same way. A shop's display case counts too: what lies under a whole lid is behind
  glass from every side, so the lid has to be broken or cut first (it was takeable through the
  glass before). `false` is the day before, with the grab's old first-thing-on-the-line check.
  Seen live: outside a house window, loot 3.6 studs away, reach 0 and E does nothing; inside,
  reach 6 and E bags it; the same pane made not solid, as a broken one is, reach 6 from
  outside; a jewelry case, every item under the whole lid reach 0, and 6 once that lid is not
  solid. Not tried: a real broken pane, a shut inner door, an upstairs floor from below.
- **A click takes what the "E" is on** (`client Career/Carry`, `GRAB_ON_PROMPT = true`). The
  owner: "if you see it says e on an object to pick it up, then you can also grab it at that
  point, you dont have to be hovering directly on top of it, as long as it says e you're good
  to go". What the aim dot is on still comes first; with nothing under it, the click picks up
  the loot whose "Take" is on screen, and the hint under the dot says so. Furniture in the way
  no longer stops the server's grab (only a building does, the rule above). Seen live: the dot
  on the window, the "E" on a coin jar beside it, the hint "Click · pick up", the click put the
  jar in hand. `false` is the day before.
- **A full bag carries it, and E throws** (`server Career/Loot`, `FULL_BAG_HOLDS = true`;
  `client Career/Carry`, `E_THROWS = true`). The owner: "if my inventory is full and i press e
  on an object, i just grab and hold it until i press e again to throw it or click and such".
  E on loot with a full bag puts it in your hands, with the bag-full line and "Carry it."
  Holding anything, E throws it as the click does, unless E has something else to do just
  then: a prompt in reach (a door, more loot) gets the press first, and the press that picked
  the thing up never throws it. The hint reads "Click / E · throw". Seen live on open ground
  with a bag at 8/8: E picked a radio up into the hands, E again threw it four studs.
- **Security cameras you can see working** (`client Career/People`, `CAMERA_SCAN = true`,
  `SCAN_CONE = true`; `server Career/Cameras`, `CATCH_BEEP = true`). The owner: "add security
  cameras, to the rich people buildings and tech/clothes/jewelery store, so if you walk by, it
  alerts security guards and they can come and see what triggered it, so they could find you".
  The town already had them (`Career/Cameras`: every shop, the mansion, the rich houses, the
  police station and the gas station; a second in view and the guards are sent), and nobody
  had noticed one. So they are not rebuilt, they are made plain: a working camera throws a red
  light where it looks (its own view, 50° across and 45 studs long, brighter while it has
  someone), carries a faint red haze the shape of that view from the lens out (a camera high on
  a wall, the mansion's at 14 studs, lights nothing on the lawn: the haze shows where it is
  looking from anywhere), and beeps twice at the camera when it sends the guards. Each has its
  switch; all three `false` is the blinking LED alone, as before. Seen live: the red pool on
  the pavement outside the boutique; standing in an outdoor camera's view, "1 seeing someone",
  both guards on their way, one fighting, the test player dead in about six seconds. The beep
  was not listened to.
- **The scooter knocks creatures flat** (`server Career/Scooter`, `SCOOTER_KNOCKS = true`,
  `KNOCK_RAGDOLL = true`; `server Minions`, `Minions.floor`). The owner: "if i crash into
  something with my scooter, they should get hit and rag doll a bit, except for big foot or
  murphy, they are unphased". A crash into a creature at speed (the one that throws you off)
  lands a blow of 1 on it from where you hit, and if it lives it is knocked flat: limp, thrown
  at about half your speed, out of the fight for two and a half seconds (no biting, and hits do
  nothing meanwhile), then up again as hurt as it was and after whoever is nearest. That is
  the engine's second-wind body with a state of its own, "Down", so nothing counts it dead and
  its real second wind is still to come. Bigfoot and the Flesh King are not moved (`UNFAZED`,
  and anything a car cannot move); Murphy is no creature of this kind and was never touched.
  `KNOCK_RAGDOLL = false` is the blow's own knock back and stagger, on its feet;
  `SCOOTER_KNOCKS = false` is the day before. Seen live: a cave creep ridden into at 38 studs/s
  went "Down" for 2.5 seconds, was thrown, got up and gave chase (the throw has been turned
  down a little since); Bigfoot ridden into at 40 studs/s did not change state or move.
- **The cultists take you once** (`server Career/Creatures`, `TAKE_ONCE = true`). The owner:
  "once cultists kidnap you the first time to the abandoned building, they wont for the rest
  of the game if you escaped the house, like exited and broke the boards covering the door".
  Carried to the cell once and off the old house's grounds again, you are never carried back
  for as long as you stay in the server: the cut that would have taken you puts you down
  instead ("Cut down by the cultists"), and the group goes quiet for a minute and leaves you
  lying for a friend to patch up. Alone that is a death, by the game's own rule that the last
  one standing does not get up. Still in the cell or on the grounds, they take you as before.
  `false` is the day before. Seen live, alone: taken to the cell, moved off the grounds,
  provoked; wounded at the first cut, dead at the second a second later, at the same spot and
  not in the cell.
- **You can dance at the party** (`server Career/Party`, `PLAYER_DANCE = true`). The owner
  asked to be able to dance on the dance floor with E. While the music plays the floor has a
  "Dance" prompt (E, from anywhere on it); it starts one of the guests' dances on you and E
  again stops it, as does a step, a jump, leaving the floor, the party's panic or going down.
  Seen live: E on the floor, the dance playing on the test player among the guests, a step and
  it stopped.
- **Play-testing: hot-wiring comes unlocked** (`shared Config`, `TestCareerPerks = { Hotwire =
  1 }`; `server Data`, `testUnlock`). The owner: "since im play testing, give me the car
  unlocked perk by default". Every player gets the listed career perks at the listed level
  while the list is there, marked as test levels so they are never written to the save. Empty
  the table to turn it off. Seen live: `CareerHotwire=1` on the test player. Not tried: the
  hot-wiring itself.
- **A wall between rooms goes to pieces** (`server Career/Demolish`, `WALLS_SHATTER = true`).
  The owner: "when im in a house and i have an axe, or a flame wand or pure oxygen, i expect
  when im inside, i can break walls betweens rooms to move quickly". An inner wall the axe
  took came loose in one slab, slid two studs and was anchored again where it stopped,
  upright and solid. Now a standing wall panel that a blow, a bolt or a fireball takes is
  hidden (till the morning, like the rest) and its chunks are thrown through into the room
  behind, come down and lie there as rubble that is no longer solid: you walk through. After
  the axe, the staff or a car, the ceiling that stood on that wall comes down in chunks the
  same way rather than as one slab across the gap; after a fireball the cave-in is whole
  slabs as before. Three panels a blast at the most; 260 chunks lying about at the most, the
  oldest go. `false` is the slab. Seen live in three houses, three rays from the player
  through where the wall stood: the axe, one blow, the next room open (only that room's own
  furniture on the line); the fire staff, one bolt, all three clear; a fireball, waist and
  head clear and a fallen slab at shin height five studs on.
- **The far trees have a body** (`server Map/Nature`, `FAR_TREES_SOLID = true`). The owner:
  "the trees in the far distance shouldnt look like cardboard cutouts of triangles, they
  should be more like pyramids or low polygon trees". The tree line past the town's edge (and
  the lobby's far row) was one flat card a tree. Each is now a trunk and three square pyramids
  stacked and turned on each other, the top one a little moonlit: 13 parts for 2, 224 trees
  and 2,912 parts round the town where there were 448, still without collisions or shadows.
  `false` is the card. Seen live from 55 studs.
- **The lobby no longer blocks the two ground-floor flats** (`Neighborhood/Apartments`). The
  owner: "for the apartment building, i saw the first two doors at the bottom floor were
  blocked by objects or furniture". The mailboxes hung across 1B's doorway and the bench stood
  across 1A's. Both are further up the lobby's side walls, past the doors; the bench is shorter
  and shallower so the foot of the stairs stays wide.
- **The AK-47's recoil shoves you** (`client/Gun`, `AK_KICK = 30`; `0` is off). The owner: "if
  the ak47 had recoil so if you shot it, you get pushed back a bit, so in theory you could
  shoot at the ground kind of to move up in the air". Every round pushes the shooter 30
  studs/s against the aim, on foot only (not seated, on the scooter, knocked flat, down or
  grabbed), never past 40 studs/s the way it pushes (`AK_KICK_TOP`); with feet on the ground
  0.6 of the level share gets through (`AK_KICK_GROUND`). Aimed more than about 50° below
  level, holding the trigger climbs. Nothing softens the landing: a fall costs what any fall
  costs (`Career/Body`). Seen live: aimed 80° down for a second, 28 studs up; level for a
  second, 3.5 studs back and feet never off the ground. In the builder's own runs: 1.5 s
  straight down, 41 studs up and 54 health on landing; 2 s, the fall kills.
- **In a car, the car takes the bullets** (`server Career/Wounds`, `CAR_TAKES_BULLETS = true`;
  `false` is as it was). The owner: "when you're in a car, you take no damage from gun shots,
  instead your car will take the damage for you and just lose a bit of hp". A round at anyone
  seated in a car, driver or passenger, takes 4 hp off the car (`CAR_BULLET_HP`, of its 100)
  and hurts nobody: no plate spent, no wound, a clank off the bodywork. At 0 the engine is dead
  for good (rounds never blow it up), and a dead car shields nobody: the next round is the
  rider's. The scooter is no car. A cultist's blade is not a gunshot and still cuts someone
  seated. `career shoot [n]` lands n rounds on you as a guard's would. Seen live: 5 rounds
  seated, car 100% to 80%, health unchanged; 20 more, 0% and the engine dead; the next one
  was the player's.
- **What gives way to a car costs it nothing** (`shared/Vehicles`, `SOFT_WEAR = false`; `true`
  is every number as it was). The owner: "if you hit a light pole or sign or male box or
  trashcan with your car ... it should do no damage to the car", "fences included", "and
  monsters too, no damage, and whatever other small objects you can run thru". No wear from:
  lamp posts, signs, mailboxes and bins (they still go down and still cost their share of
  speed); a fence, broken through on a job or run into where it stays a wall (it stops the
  car, takes nothing off it and can't blow it up); a hedge; creatures run down; the body of
  the big one or the teacher (the car is thrown, at any speed, and what it lands on in the
  next 3 s costs nothing); the little things on a lot (one part under 8 studs the longest way
  or no thicker than 1: a sofa, a mattress, bin bags, a gate pier, a sign's legs). Still
  costs: a building's wall (1 hp a hit, paid at the first real wall behind a fence), glass, a
  rich lot's brick wall, trees, rocks, other cars, pumps, people run down, fire and blasts.
  Seen live on master with the walls that go to pieces: a street lamp at 45 studs/s, down and
  the car's hp unchanged; a farmhouse's front wall at 10 studs/s, through it for 1 hp and 14
  chunks lying. Known and not touched: a car the big one throws can fall through the ground
  (it is put back at its last good spot), and a house's basement swallows a car driven in.
- **The houses' fronts have their trim** (`Neighborhood/Houses`, `FACADE = true`, and
  `FACADE_RAILS = true` for the porch railings). The owner asked for a pass over the whole game
  "to ensure it looks good and not too blocky or simplistic"; the ordinary houses were the
  plainest thing in the town: a window was a pane with a head and a sill, a door one slab, the
  porch a floor, a flat roof and two round posts. Now a window has casings down its sides and
  its sash's two bars over the glass (the bars are the pane's own children and are hidden when
  Handling marks it `Broken`, back in the morning); some houses have shutters on a front wall
  whose windows all have the room; a door leaf has two panels (lighter on a dark door, darker
  on a pale one), a front door a brass kick plate and letter slot; every outside doorway has
  casings, every inside doorway and archway a frame through the wall; the porch has square
  posts on a base under a cap, a beam under the roof, a fascia round it and railings (a
  run-down porch keeps the side that still has its post, less a baluster here and there); the
  roofs have rake boards, an eave fascia and a vent in each gable; a sided house has corner
  boards, a two-storey one a belt board at the upstairs floor, a chimney a cap and a flue.
  All of it is trim that nothing collides with and no ray stops on, except the porch's posts
  and its two rails: the rails are solid but out of every ray's way (`CanQuery` off), and a
  body walked at one climbs it like a ladder and drops on the far side in about a second.
  Drawn with dice of its own (`spec.seed + 31`), so `false` is every house as it was. Cost:
  about 2,350 parts over 18 houses (the town went from about 12,900 to 15,200). Seen live:
  four house kinds from the street; a window blown in, both bars gone with the glass and the
  casings standing; up the steps to a front door; into a side rail, over it in a second. A
  lesson from this change: `Enum.Material.CorrugatedMetal` does not exist, the compile check
  passes it, and every house stopped building after its walls; the test script now prints any
  "failed:" line from the console after a rebuild.
- **Creatures keep their bodies out of walls** (`server/Clearance`, new; `Clearance.ON`, and
  `tools/studio/dbg.py walls on|off` flips it in a running game). The owner: "i can see
  monsters and their arms clipping through houses while they see me, not good", then "i still
  see too mch of monsters and their arms clipping thru the wall". An enemy collides at its root
  and torso only, so its arms and legs went a stud and more through a 0.8 wall whenever it
  walked up to one or bit beside one. Every walker now has a measured body (its reach walking
  and its longer reach in a bite) and once a step its box is kept clear of each wall's
  footprint: it slides along, backs off, keeps to the middle of a doorway. A bite's swing
  plays at the share of its reach that fits where it stands; nothing bites, grabs or mauls
  through a wall; spawn spots keep clear of buildings. A porch post is not a wall. Seen live
  on master: 28 creatures brought onto the test player stood against a house's window, 215
  samples of every body part against every Shell, Windows and Doors part: nothing through a
  wall, the glass or a door. Still wrong, and there before this change: a pack that converges
  climbs on itself and some end on the roof with feet or a head half a stud into the roof or a
  ceiling; limbs pass through thin bars (a 0.4 rail outside the apartments, porch railings).
- **They lose whoever goes indoors** (`Career/Creatures`, `INDOORS = true`; `false`: they came
  to the wall or the front door as before). The owner: "for some reason monsters are able to
  see me from inside a house, that shouldnt work, and even if i was, they should lose
  insterest when i am". A quiet noise made indoors is not heard from outside; a loud one, a
  lure or a hit from in there brings a creature to a spot `STANDOFF = 5` studs off the
  building, where it looks about `LINGER = 6` seconds and goes home; a chase ends the same way
  the moment its prey is indoors, the teacher's too. An open door or a broken window changes
  none of it. Seen live on master: a mob chasing and biting the test player outside; the
  player put inside the house; within the next 14 seconds none of them had the player as its
  target and all were walking off.
- **The crew's trucks look like a firm's trucks** (`Map/TruckLook`, new; `TruckLook.ON = true`,
  `false`: the trucks exactly as they were; `TruckLook.NAME` is the lettering, `""` for none).
  Same pass as the house fronts. The box truck, at base and four times in the lobby, was a
  white box on a cab. `TruckLook.detail(put)` is called by both builders (`Career/Base` and
  `Map/TruckLobby`) with their own part maker, so the pieces belong to the truck's model: down
  each side the panel seams, a rust and a navy stripe, the firm's name, amber markers along
  the sill, an under-run rail on two hangers, a rim and hub cap on each outer wheel, the cab
  door's seams, a step and a fender; behind, red and amber lamps on the posts and three red
  markers over the door; in front, grille bars, a visor, indicators, a plate; on top a wind
  deflector on two stays and an upright exhaust behind the cab. The name is the depot's own,
  LATE SHIFT SUPPLY (its sign board and the fence's site already read that). All of it is
  trim: nothing collides with it, no ray or touch finds it, it casts no shadow. About 75
  parts a truck. Seen live: the base truck from the side, the front and behind, and the
  lobby's four from the lot.
- **Loot looks, round two** (agent; `Career/LootLooks`, the same switch as round one:
  `Looks.NEW_LOOT_MODELS` in `shared/CareerLooks`, and `Looks.OLD` to put single kinds back).
  The owner, play-testing: "the silve tea set model sucks, redo that"; "the back of the old
  painting is kind of buggy looking, like there's some clipping going on", "between the frame
  and the wooden back of it"; "the camera drone model is another really bad one lol, a lot of
  them are just too simple looking"; "the cash register, phone and tablet models could also be
  better", "as well as the graphics card, and speaker models". 88 of the 89 kinds now wear a
  new look: 66 generated meshes and 22 builds of parts (713 parts between them), none a
  Creator Store model. The tea set is a build of 72 parts (tray, pot with spout and handle,
  sugar bowl, cream jug) after three generated ones failed; the frames' backing boards sit in
  a rebate 0.04 short of the rails, which ends the flicker on the painting, the fine art, the
  old portrait and the mirror; the drone, the till, the graphics card and the speaker are
  meshes; the phone, the tablet, the smartwatch and the earbuds are rebuilt with lit screens,
  lenses, keys and ports. **The projector is the one left on its old three parts**, because
  the owner named it with the headphones and the camera as "very good"; a generated one is in
  the store, and adding `"Projector"` to `meshes` in `LootLooks/Shops` puts it on. The whole
  account, kind by kind, with what was tried and thrown away, is `docs/LOOT-MODELS.md`. 59
  generations were started on the owner's Roblox account, one was refused by moderation (the
  dress: its prompt was dropped, not reworded, and the dress is a build) and 41 are kept.
  Seen live on master: a town of 17 houses with 474 pieces of 80 kinds, only the two
  projectors on an old look; the tea set, the drone, the till, a phone and a speaker by
  flashlight where they lay; a speaker taken with E. Cost: about 3,400 parts of loot in a
  town where the old looks were a few parts a piece. Not seen: throwing or carrying the new
  ones on master (the agent carried a TV and a painting on its branch), a second player.
- **Detailed furniture and fittings** (agent; `Neighborhood/FurnitureDetail`, new; one switch,
  `DETAILED_FIXTURES` at the top of `Neighborhood/Furniture`, read elsewhere as
  `Furniture.detailed`; `false` brings back every old build). The owner: "just try to make
  every object inside a house, furniture or otherwise, more detailed and polised", and of the
  cultists' cellar "also improve the model of the lamp down there and whatever other assets".
  `FurnitureDetail` holds a detailed build of each of `Furniture`'s pieces (bathroom: toilet,
  tub, vanity with its mirror, mop sink; kitchen: counter with wall cabinets, stove, table,
  chairs; living room: armchair, coffee table, TV stand, bookshelf, end table, floor lamp, rug;
  bedroom: bed, nightstand, dresser, wardrobe, desk; the rest: workbench with a pegboard, shelf
  rack, hutch, washer and dryer, boxes, heater, pool table, buffet), a first set of landmark
  fittings (filing cabinets, benches and cell bunks in the police station and the jewelry
  store) and the abandoned house's cellar (an oil lantern with the old light, a cot, a bucket,
  a shackle on the wall, the boiler, the cell door's ironwork). Footprints, loot spots and
  draws from each room's dice are the old ones. Each piece is one Model with its body as
  primary part, so Demolish takes it as one rigid piece; wall-hung things (mirror, wall
  cabinets, pegboard) are their own Models. All plain parts, no new lights. Cost: the town at
  seed 4242 went from 15,185 to 19,456 parts (+28%), about 0.1 to 0.2 s more to build.
  Not done: the safe, speaker and DJ table (store models); the jewelry store's counter and
  cases; the police front desk, lockers and vending machine; the gas station's shelves and
  counters; the mansion's and the abandoned house's upstairs pieces; the tech shop and the
  boutique. Outdoors the agent noted rocks (flat tilted boxes), hedges (one long box), the
  base camp generator (a yellow box), drums and hay bales (single cylinders).
- **Loot rests on the bed, not over it** (agent; not behind the switch). The owner: "i saw
  like a floating cooler on a bed". A store bed's loot spot was a fixed height over a model
  that is lower: `Parts.bedSpot` now reads the fitted mattress and puts the spot on it, clear
  of the pillows and the duvet; single beds are the built bed (the store bed is only fitted
  at 4.5 wide or more); loot on the store DJ table sits on its top (`Parts.topAt`). Seen live
  by the agent: a bottle standing on the sheet; 577 pieces in a town, none floating over a
  detailed piece.
- **The cellar is dry** (`Neighborhood/Abandoned`, `CELLAR_DRY = true`, `CELLAR_PACK = 4.4`;
  `false`: the hole as it was; the builder is `Kit.pit` in `LandmarkKit`). Found by the
  furniture agent: the cultists' cellar was half full of earth, the cot and the bucket under
  it. Smooth terrain cannot keep a square edge: it rounds off and stands up to a voxel (4
  studs) inside the faces of a hole, and the hole was dug exactly to the cellar's walls.
  Measured in a live town before: terrain under 170 of 198 rays dropped from the ceiling, up
  to 7.8 studs over the floor. Digging wider alone fixes the inside but leaves a ditch along
  the house's east and back walls (the cellar's walls are a stud inside them). So the hole is
  dug 4.4 wider and deeper and the gap is packed with the foundation's stone up to just over
  the ground: the earth rounds off inside the stone, and outside the east and the back wall
  the packing's top shows as a stone footing about 3 studs wide. Its top is 0.1 over the
  ground, under Demolish's "a basement's", so no blast moves it. After: 0 of 198 rays, 0 of
  168 along the walls. The ground still dips a stud or two beside the footing, as it did
  beside the wall before. Not looked at: the mansion's basement, dug the same old way.
- **Kill the Bigfoot and a bigger one comes** (agent; `Career/Creatures`, `BIGGER_ONE = true`
  under `PASSIVE` in the big one's block; `false`: nothing follows the first; `BIGGER.passive`
  makes it wait to be hurt). The owner: "something else that might be fun if you kill the big
  foot in the night, then one twice the size with twice the stats of the original appears, and
  it spawns like armies of the shadow creepers or whatever that are super fast, im talking 6+
  ... and there might be some funny player monologue, like the last one mustve been a baby or
  something haha". The first one killed for good in a heist, a second roars out of the trees
  six seconds on, once a heist: 19.6 studs tall (the first is 9.8), 56 health, a 48 bite and a
  60 charge, chase 17, and it comes for whoever killed the first, not passive. With it come
  shades in waves of six at walk speed 32.5 (a player's run is 20), twelve up at most; they go
  when it dies. Whoever is near thinks one of four lines as it comes out ("...The last one
  must have been a baby.", "Great. The little one had a parent."), and one on its death
  ("Both of them. Nobody is ever going to believe this."). Debug: `night career bigfoot kill`,
  `bigfoot bigger [dist]`, `spawn bigger`. Seen live by the agent, in numbers (see the lesson
  below: creature bodies did not draw): both ways of killing the first bring it; six shades
  three seconds after, a second wave to twelve; it walks to the player, bites, charges at 34
  and its kill runs whole; its death clears its shades in 2.5 s; with the switch off nothing
  came in 16 s. It ignores engine noise (the heist car's idling engine kept calling it to the
  car). Not done: no ground shake as it arrives (it roars, thuds and cracks trees); a player
  flat against a house wall is out of both Bigfoots' bite, since their bodies keep their
  arms' reach off walls (the charge and the shades still reach). Career pays nothing for any
  kill, so there is no reward to see.
- **The big buildings' windows and doors have their trim** (`Neighborhood/LandmarkKit`,
  `Kit.FACADE = true`; `false`: every landmark's walls as they were). The same treatment as
  the houses' fronts, for the apartments, the police station, the mansion and the shops: a
  window in an outside wall has casings down its sides between its sill and head (two windows
  hard by each other share one post) and its sash's bars over the glass (a rail, two in a tall
  window, and an upright every 3.5 studs or so; the pane's own children, hidden while Handling
  marks it `Broken`); a wooden or steel door in an outside wall has casings under its head; a
  wooden door in an inside wall has a frame through the wall, a shade off its leaf.
  Storefront glass, glass doors, cell bars and vault doors are as they were. All trim: nothing
  collides with it, no ray stops on it. About 520 parts over the six landmarks of a town
  (apartments 134 casings and 97 bars, mansion 85 and 103, police 30 and 15). Seen live: the
  apartments', the police station's and the mansion's fronts; an inside door of a flat; a
  police window's bars gone with the `Broken` mark and back when it is cleared.
- **The mansion's basement is dry too** (`Neighborhood/Mansion`, `BASEMENT_DRY = true`,
  `BASEMENT_PACK = 4.4`; `false`: as it was). Dug the cellar's old way, exactly to its walls.
  The packing is all out of sight, under the foundation slab and the terrace's paving.
  Measured live after: terrain under 0 of 580 rays from the ceiling, 0 of 288 along the walls,
  the ground behind the terrace level. There is no measurement from before; a picture of a tea
  set taken in that basement earlier the same night shows earth lying along its wall.
- **Three plain things outdoors** (each its own switch and commit). Woodland rocks
  (`Map/Nature`, `ROCK_FACETS = true`): a lone rock was one tilted box, a slab in the grass;
  three more boxes of the same stone now turn through its middle at odd angles, drawn with
  dice of their own so `false` is the old rock exactly (32 rocks in a town, 96 more parts).
  Base camp's generator (`Career/Base`, `GENERATOR_DETAIL = true`): the yellow box has louvres
  across its back, a radiator grille, two service doors with hinges and handles, three gauges,
  a stop button and switches on its panel, a silencer under the exhaust and a rain cap on it,
  a fuel cap, lifting eyes and fork pockets (about 55 parts, all trim). Hay bales
  (`Neighborhood/init`, `BALE_TWINE = true`): two bands of twine round each. All three seen
  live. Left as they are: hedges (one long leafy box), fences (posts and rails).
- **Studio's login lapsed during the night, and what that changes** (a lesson, 2026-12-14
  about 04:14). Every new Studio launch stopped at Roblox's "Login to continue in Studio"
  dialog; windows already open kept working. Nobody but the owner signs in, so the one test
  window still open was kept and shared, and changed code went into it without a relaunch
  (`tools/studio/hotload.py`: it sets each script's source in the edit view; a script of
  200,000 characters or more needs the script editor's own call, which it uses). In that
  window the creatures' meshes and animations no longer load ("User is not authorized to
  access Asset"), so creature work after 04:14 is proven by state and numbers, not by eye.
- **The dark part of the night sky starts lower** (the owner, 2026-12-14: "the sky could be a
  bit darker, like actually night, maybe some stars a little", then "actually, wait i do see
  the stars, but the dark part of the sky could start a little earlier"). The town's glow
  (2026-12-13, `SKY_FOG`) is the same colour but a lower band: `SKY_LOW = true` in
  `client/Nights/Career/World` takes the haze the three night grades add from 0.5 to 0.28
  (the air's haze 2.20 to 1.98). The haze is a touchy number, tried from one spot looking over
  the town: at 2.20 the glow fills two thirds of the sky you see ahead; 2.05, half; 1.98, the
  lowest third, black with the stars above it; 1.90, a strip over the roofs; 1.60 and under,
  a line on the horizon. Nothing else moved: the far fog (`FAR_FOG`), the light on the ground
  (`GROUND_LIGHT`), the star count, the dawn. `SKY_LOW = false` is the old sky exactly.
- **Hedges have leaves on them** (the look pass, 2026-12-14; `Parts.HEDGE_CLUMPS = true` in
  `Neighborhood/Parts`). A hedge was one clipped box, the plainest thing left out of doors.
  `Parts.hedgeClumps` puts leafy blocks along it (one about every hedge's width), each a
  little off square and a shade off, a little proud of the top and of both faces, so the top
  edge is broken and the faces are facets. The rich yards' side hedges, the park's and the
  landmarks' (`Kit.hedge`) all get them: 16 hedges and 570 blocks in the town looked at. They
  are trim and the hedge's own children: nothing meets them, a car goes through them with the
  hedge, and a blast leaves them as it leaves the hedge (they are named Leaves). Drawn with
  dice of their own, so `false` is the old hedge exactly. Seen live in the park and in a rich
  yard; not driven through. Fences stay posts and rails: a car and a blast knock those apart
  piece by piece, and trim on them would be left standing in the air.
- **Spell book summons defend their summoner** (the owner, 2026-12-14: "also when i summon my
  monsters from my spellbook, they should defend me from and fight other monsters that werent
  summoned by the spellbook"; `DEFEND = true` in `Career/SpellBook`, commit `fe6395e`). The
  summoned ones now also go for any wild creature that is after one of the crew (chasing, or
  a stalker trailing) or that is fighting one of theirs back (`Minions.threats()`). A bite
  takes `FIGHT.bite` (1, a bat's blow) off it with `FIGHT.flinch` (0.35) of a blow's knock;
  the bite that finishes it is the summoner's kill (so killing the Bigfoot this way brings the
  bigger one). The creature turns on the one biting it ahead of whoever it was after and
  bites back with its own bite, a hit per 12 of its damage (`FEUD` in `Minions`: until 6 s
  after the last bite, 45 studs, its leash, or indoors). One that is after nobody they let
  be; never a player, never each other. `false` is as it was: they go for people only and
  nothing bites a creature. Two bugs fixed on the way: a creature killed by another's bite was
  stepped once more in the same tick (its body read "Chase"), and summons could not reach the
  bigger Bigfoot (its root is 11 studs up: they bite at its legs).
  Proven by state and numbers in the test window (seed 172799; the creatures' meshes do not
  load there since the login lapse, so not by eye): calm creeps at 24 studs, the passive
  Bigfoot at 7 and ten staring cultists got 0 bites; 2 summons killed 4 chasing creeps in
  8.3 s and lost one; 6 killed a hall creep and a grinner in 2.9 s; 10 took the first Bigfoot
  through its second wind in 14.3 s, then the bigger one in 19 s losing 6; alone with the
  player they bit nobody; with the switch off 6 stood at heel while the player was bitten 42
  times. Worth knowing: summoning is cheap, so a player with the book can grind the bigger
  one down; halving `FIGHT.bite` doubles every fight. `night career summons` says whether
  DEFEND is on and how many creatures are after someone.
- **Loot that looks like it floats in a signed-out Studio window is on a sofa that didn't
  draw** (a lesson, 2026-12-14). After the login lapse the store's furniture meshes stopped
  drawing in the test window, as the creatures' had (the leather sofa is one mesh,
  `rbxassetid://17314322896`): a smartwatch hung in the air beside an armchair. Measured in
  a town of 472 loot: 24 read as 1.30 studs over the floor with a ray cast down from the
  piece, and all 24 sit inside a store sofa's box at its seat height (the sofa's collision
  is a box, and a ray that starts inside a box does not meet it, so the ray finds the floor).
  Nothing to fix in the game; the earlier report of a box of snacks 4.84 studs over a hall
  floor is the same thing on a tall shelf. To look for real floaters, cast from above the
  piece, or sign in so the meshes draw.
- **Creatures don't pile up** (`CROWD.on = true` in `server/Minions`, commit `0950c1b`; live
  in Studio: `crowd on|off`). A pack chasing someone used to climb itself: one stood at them,
  the next walked into its back and was shoved up it, and so on, until there were creatures
  on each other's heads, on the player's, up a wall and on a roof with their feet in the
  slab (the arms through a roof the owner saw). Now live creatures are in a collision group
  of their own, "Minion", which meets everything as Default does except another creature,
  so one cannot be a step for the next; one standing inside an older one steps out and waits
  its turn (never nearer its target, never through a wall); one up on its target steps off;
  closing in, it makes for a spot short of the target, not their feet. Giants are left out of
  the step-off rule; a body keeps its Ragdoll group and one that gets up is back in "Minion".
  Proven by numbers in the test window (seed 172799, the same pack of 7, the switch thrown
  live in one playtest; no pictures, the creatures' meshes don't draw there): in the open,
  off = feet up to 30.3 studs over the floor, somebody off the floor in 302 of 307 samples,
  a tower of four on the player's head; on = highest 1.5, nobody off the floor, nobody on the
  player, the seven in a ring 2.7 to 3.7 studs out. At a house wall: off = up to 17.2 studs,
  3 samples standing on the roof; on = highest 1.2, none. Bites still land (6 chasers: 61
  bites in 20 s), the wall rule still holds (9 creatures, 220 samples each: nothing through),
  the summons still fight (8 killed 6 in 5.3 s), the bigger Bigfoot and 12 shades put nobody
  on the player's head. One cost: against a wall two creatures overlap a little more often
  than before (pairs within 0.8 studs: 0.41 a sample, 0.14 before), in the open far less
  (0.02 against 1.16). Not replayed: the very roof it was first seen on (House_H12).
- **The scooter's knock still works after the night's creature changes** (checked with
  `crowd` on and off): a cave creep met at 40 studs/s goes down for about 2.5 s, gets up and
  chases again, 2 of 3 health left, and the rider is thrown; a Bigfoot met at 40 to 49 is
  unmoved and unhurt, the rider thrown all the same. A test note: W drives along the camera,
  not the way the character faces, so a creature lined up by the character's facing is missed.
- **Held things are built even when the avatar never loads** (a fix, 2026-12-14,
  `server/Survivors` `setupCharacter`). Found looking for the folded scooter in the hand: in
  the signed-out test window the character had no held model at all, not the flashlight, not
  the bat, none of the 22. `CharacterAdded` comes before the character is put in the world,
  and the flashlight and the props are only built on one that is; what got them built was
  the avatar's own body parts arriving a moment later (the `ChildAdded` for a new hand). With
  no avatar to arrive (Studio signed out; for a player, a day Roblox's avatars fail) nothing
  did, and every hand stayed empty. Now they are built once more when the character is
  placed in the world. Seen: 0 held models before, 22 after, in the lobby; the folded scooter
  hangs from the fist, its front wheel up past the hand in first person. Not seen: the same
  in a signed-in window (there the avatar's arrival rebuilds them as it always did).
- **Seen by eye once the owner signed Studio in again** (2026-12-14 about 06:20; a new test
  window, no asset failures in its console). What had only been measured while signed out:
  loot on the store sofas sits on the seat (a candelabra and sunglasses in the mansion, a
  teddy in a house), nothing floats; the bigger Bigfoot stands twice the height of the heist
  truck with its shades round the player on the ground; eight summons rose and fought the
  shades at its feet, bodies of both left on the road, and nobody stood on anybody; a
  signed-in character has its 22 held models too. The save question Studio asked on closing
  (`heist.rbxl`, `heist-test.rbxl`) has no wrong answer: all code is in git and the map is
  built by code. Both were saved, and `build/heist.rbxl` was then rebuilt from `master` (the
  copy Studio saved is kept beside it as `heist.saved-by-studio-20261214-0617.rbxl`).
- **Lobby trucks: you walk in on your own feet** (`DOOR_TAKES_YOU = false`, `src/server/Tents.luau`).
  The owner: "in the spawn when im walking in to the truck i get teleported inside of it the
  first time, we dont want that". The door part across the opening used to take you from 3.6
  studs out on the ramp and put you on a place inside the box. Now nothing moves you: you
  are in the party when you stand in the box (the `inside` test, as before). A full or
  friends-only truck still puts you back at the foot of the ramp, and SPACE / LEAVE still
  put you out. Seen in my own test window: walked up Tent2's ramp and in, biggest step in
  0.1 s was 1.76 studs (a walk), joined at z 1581.8 (3.4 studs past the door); out, back in
  and out again, no jump either way. `true` is the old way.
- **From the wheel, the outside is as bright as it is on foot** (`SEE_OUT_CLEAR = true`,
  `src/client/Vehicles/FreeCar.luau`, `clearGlass`). The owner: "when i get in a car, the
  outside gets a little darker, it's weird". Only parts of the material Glass were made
  see-through for the driver, and that is the family car's windows alone: the pickups', the
  SUV's, the minivan's and the sedan's are dark plastic or metal panes at transparency 0.5
  to 0.6 (`glass`, `Glass`, `LF_door_glass`...), so the road was seen through a half-dark
  pane; and what was cleared kept a fifth of its tint (0.8). Now every big pane named glass
  or window (not a lamp's cover) and every big Glass part of the car you sit in is fully
  clear on your own screen; everyone outside still sees the tint. Seen: in the bronze pickup
  the five panes read `LocalTransparencyModifier` 0 before and 1 after, and the lamps and the
  truck out of the windscreen are as bright as from the kerb. `false`: the old rule and 0.8.
- **One sky over the whole town** (`ONE_SKY = true`, `src/client/Nights/Career/World.luau`).
  The owner: "the lighting outside isn't always consistent, like it shouldn't be darker in
  the horizon when im in a darker section or whether im in a lighter section or whether im
  inside or outside, it should be consistent, like when im outside under a street lamp or
  something, it looks really good, but when i walk to a dark section in the woods or
  something, suddenly the horizon and sky become slightly darker as well, it's odd and
  inconsistent". The woods had their own grade (exposure 0.22 against the street's 0.36, a
  bluer tint, more far blur, about 0.6 of the fill light), and those are the whole screen's:
  step off the road and the sky, the glow on the horizon and every house behind you dimmed
  within a second. The woods now wear the street's grade whole, as a room has since the
  night before (`INDOOR_OWN_LIGHT`); they keep only what stays round you (the glow at your
  feet, the mist, the dust). The trees are dark because no lamp stands there. Measured in
  the test window: in the woods exposure 0.220, ambient 42, outdoor 88 before; 0.360, 86,
  140 after, the same numbers as on the street. Indoors was checked too: with
  `Lighting.Ambient` at a room's 2.4 and at the street's 11.2 the two pictures of a house,
  its yard and the sky from the road are the same, so going indoors never moved the outside.
  The price: open ground in the woods is about 1.75 times as lit as it was (it now matches
  an unlit yard on the street). `false`: the woods' own grade and its slower dawn.
- **F steps the flashlight and the headlamp: high, medium, off** (`Config.LightSteps = true`,
  `src/shared/Config.luau`; `Hotbar.lightKey`, `Avatar`, `Gun.setLight`). The owner: "i feel
  like my flashlight is too bright inside sometimes, does it not have a toggle between high
  and medium". Only the gun light stepped; the flashlight was on / off. Now F steps any
  light you carry, and medium is the gun light's low for all three (`Config.GunLightLow`:
  the plain bulb at half brightness and three quarters reach, whatever bulb you own; the
  same `GunLightLow` attribute, so a light turned down stays down when you change hands). A
  click with the flashlight in hand is still on / off at the setting it was left at; F from
  off always comes back on high. Seen with the super bulb: high = near 2.25 / spill 2.28 /
  throw 2.09 at 24 / 60 / 60 studs, a pale wall a metre off burnt out white; medium = 0.90 /
  0.60 / 0.55 at 9 / 22 / 45, the same wall and the sofa beyond it both read. Not seen: the
  headlamp's medium, another player's view of it. `false`: only the gun light steps.
- **A guard's torch stops at walls** (`TORCH_SHADOWS = true`, `Career/Guards.luau`; the
  officers' in `Career/Police.luau`, `torch`). The owner: "sometimes i see security guard
  flash light going thru walls". The torch was a SpotLight without shadows, and those stop
  at nothing. Tried with a still copy of a guard, a wall 9 studs ahead of his head and a
  screen 8 studs behind it: without shadows the beam's disc was on both, with shadows on the
  wall alone, and his own head and cap do not block it. Eleven such lights in a heist (nine
  guards, two officers when called). `false`: through walls, as it was.
- **No "to chat" bar** (`default.project.json`: `TextChatService.ChatVersion =
  TextChatService`, `ChatWindowConfiguration` and `ChatInputBarConfiguration` off;
  `HIDE_OLD_CHAT = true` in `src/client/Main.client.luau`). The owner: "there's like this to
  chat display that looks bad on screen". A place built from files starts on Roblox's old
  chat (`LegacyChatService`), and the old chat is a ScreenGui of its own in `PlayerGui`,
  "Chat", with 'To chat click here or press "/" key': the client asked the core chat to hide
  and this one came back by itself. The place now uses the current chat with its window and
  bar off, so that ScreenGui is never made; for a place file saved before the change the
  client switches it off and keeps it off. Seen in a new build: `ChatVersion`
  `TextChatService`, no `PlayerGui.Chat`, the core input bar not visible. **A place file
  built before this keeps the old chat version until it is rebuilt or Rojo syncs the
  service**; the client-side switch covers it meanwhile.
- **The bigger Bigfoot keeps to itself until it is hurt** (`BIGGER.passive = true`,
  `Career/Creatures.luau`). The owner: "big foot shouldnt be spawning enemies unless he's
  provoked, same for murphy". The first Bigfoot and the teacher already wandered and called
  nothing (`PASSIVE` in `Career/Creatures.luau` and in `Career/Monsters.luau`); the bigger one
  hunted from the start and called its shades as it went. Seen in the test window: the first
  one unprovoked for 90 s, "0/6 of its own up" throughout (it reared at the torch once); the
  bigger one for 50 s, "0/12 of its own up", then `night bigfoot provoke` and six shades were
  up within 6 s and it gave chase, `calm` and it was passive again; the teacher walked from
  78 to 433 studs off in 50 s and the creature counts never moved. `false`: it hunts on
  sight, as it did.
- **Where a camera is looking is a perk: Camera sense** (upgrade `Spotter`, $280, in
  `src/shared/Nights/Career.luau`; `SCAN_NEEDS_PERK = true` and `CONE_STOPS = true` in
  `src/client/Nights/Career/People.luau`; `night career spotter [0|1]`). The owner: "i see
  the security cameras have a red light where they scan, ideally they shouldnt, maybe you
  can make that a perk that you can see where they're looking, but also these lights
  shouldnt phase through walls as im seeing them do in the gas station". Without the perk a
  camera is its blinking LED and nothing else. With it you see the red pool of light on what
  it watches and a red haze the shape of its view. The haze was one flat card from the lens,
  and a card stops at nothing: in the gas station it ran on through the back wall. It is now
  a fan of five narrow cards, each cut ten times a second where a ray down its middle meets
  something you cannot see through, so it ends at the shelf, the counter and the wall. (One
  card cut at the nearest of five rays was tried first: a camera turned toward the wall it
  hangs on shrank the whole cone to nothing for half of every sweep.) Measured on the gas
  station's camera: perk 0, light and cone off; perk 1, both on, the five slices 19.8 / 18.9
  / 18.6 / 15.0 / 19.2 studs looking down the shop and 0.5 / 0.7 / 1.3 / 6.3 / 19.8 turned
  toward its own wall; from the lot behind the station, no red. The haze was too thin to
  make out indoors (a tenth opaque at the lens), so with the perk it is a fifth, and two
  fifths while the camera has someone; seen then from across the shop, a red fan from the
  lens down to the counter and the shelf behind it. `SCAN_NEEDS_PERK = false`: everyone sees both;
  `CONE_STOPS = false`: the one card, through walls. The perk is not in
  `Config.TestCareerPerks`: a tester buys it or uses the debug line.
- **People have faces: drawn, in the middle of the head, and they change** (`DRAWN_FACES =
  true`, `src/server/Bystanders.luau`; `Bystanders.setMood`). The owner: "the npcs eyes are
  way too high above their head, it looks goofy, is there any way we can have better npc
  faces". The head every body comes with has its face in its texture: two black dots a third
  of the way down, under the hair, and a line at the chin. That texture now comes off and a
  face is drawn on the front of the head the way the dead's crosses were (frames on a
  SurfaceGui: nothing uploaded, lit as the head is, not drawn past 140 studs): eyes just
  above the middle with whites, an iris and a lid, brows, the shadow under a nose, a mouth.
  Each body has its own from a seed (six eye colours, brown the commonest; brows the colour
  of dyed hair or one of three browns; their tilt; four mouths), and it changes: calm; stern for guards and
  officers (brows down, eyes narrowed); scared (eyes wide, brows up, mouth open) while a
  resident flees, cowers, is held up, tied or knocked over; eyes shut when knocked out;
  crosses and the tongue when dead. Seen in the test window, each by the game's own path: 71
  of 71 bodies with a face at the start of a heist; a house scared and its owner's face
  changed; a guard hit twice with the bat, eyes shut; a homeowner killed by a grenade,
  crosses. What is not right yet: nose to nose, the head's own eye sockets still show as two
  faint ovals on the forehead (they are in its mesh, and a patch of skin colour over them
  showed more than they do). `false`: the head's own face, and the old crosses over it.
- **Walk out of the gas station with its goods and the clerk calls the police**
  (`SHOP_MINDS_THEFT = true`, `Career/Residents.luau`, "Shoplifting"; `Loot.onTaken`). The
  owner: "when i steal from the gas station and walkout the door, they should call the
  cops". The shop is open all night and a customer may go anywhere in it with anything in
  their hands; that stands. What it minds now is its goods leaving unpaid for. Loot taken
  off its floor, into the bag or into your arms, is on you; the moment you are out of the
  building with it, the clerk, if he is on his feet in there and about his night, shouts
  ("Hey! You didn't pay for that!") and dials, as for anyone seen at a crime: the call can
  be stopped as any call can, and the shop is done with you for the night (inside it again
  you are an intruder). The bell on the door tells him, so it does not take his eyes on the
  door. A clerk who is out cold, tied or dead hears nothing: you got away with it and you are
  still a customer. Seen in the test window: $14 of cash taken 9 studs from the clerk, no
  reaction and `night career residents lifted` read "has goods of GasStation"; one step onto
  the forecourt and his phone was up at once, "Someone called the police" and the police
  timer about 8 s later, `witness` read "walked out without paying". And with the
  clerk knocked out first (the bat): a box of batteries carried out, no call, no police unit
  out 10 s later (hitting him had already made the shop done with you, as violence there
  always has). Not tried: goods put back before leaving (they still count as taken).
  `false`: a customer whatever they carry out, as before.
- **With the police after you, nothing else out there is** (`MONSTERS_SHUN_POLICE = true`,
  `Career/Creatures.luau`, "Keeping clear of the police"; the engine's half is "Keeping clear"
  in `src/server/Minions.luau`). The owner: "if you're being chases or engaged with cops,
  monsters shouldn't bother you or attack you, if anything they should be running away or
  avoiding the commotion going on". "The police after you" is the HUD's Wanted: from an
  officer's sight of you until 30 s after his last (`CareerWantedUntil`). While it lasts:
  no creature picks you out (by sight, on your trail, as who it gets up at, or by a call:
  the big one's, the king's packs, a shade's kin), whatever was after you lets go, a bite
  already on its way does nothing and no kill animation starts; everything within 70 studs
  of you runs from you at its chase speed until it is 95 off, and where it got to is its
  home from then, so it does not wander back in; nothing comes to look at a noise made in
  there; no encounter comes out near you (near a crewmate who is not wanted, or not at all);
  the big one and the bigger one let you be (no longer a foe: when the chase is over they
  are not after you) and amble out of the middle of it; cultists after you go back to their
  walk; the teacher neither sees, hears nor takes you. It is over when the Wanted is, and
  whatever was after you leaves you 8 s more. Hitting one while you are wanted does not set
  it on you: it keeps running, and the big ones are not your foe for it afterwards. Not
  covered: a creature held by its own rule that tick (a gnome
  frozen under your eyes, what is dormant in the abandoned house) stays as it is, and
  guards are not police. For another part: `Game.Minions.scare(key, pos, radius?, seconds?)`
  makes any place one they run from (the top police tier's "monsters run when these cops
  are near"), `Game.Minions.shunAt(pos)` asks. Debug: `night career shun [on|off]`.
  Seen in the test window: two creeps on the test player (Chase, 3 studs) dropped it and ran
  to 95 studs with the debug line on, came back at it with the line off, ran again with it
  on; then by the game's own path, officers called to a house saw the player inside it
  (Wanted 30 s), and a creep 5 studs off ran to 95 without ever going for it while a cultist
  70 studs off ran too; the big one, provoked, stayed after the player until the line went
  on, was "after nobody" 4 s later and walked from 30 studs to 105; the teacher, provoked
  and chasing, went back to his patrol. Not tried: a crewmate who is not wanted standing in
  the middle of it (everything near runs from the wanted one all the same), the king's packs,
  the walkers. `false`: as it was.
- **The scooter has one trick key** (`SCOOTER_TRICKS_SIMPLE = true`, `src/shared/Nights/Career.luau`;
  the rule is client `Career/Scooter.luau`, `TRICKS_SIMPLE`, `FLIP_DROP = 3`). The owner: "for
  the skate board tricks, there shouldn't be all these other commands, its just you press space
  while you're already up and you do that one trick, no back flips maybe you could make it so
  you automatically do a backflip if you're jumping from a platform above a certain distance
  off the ground". Space in the air is the spin. A jump that started 3 studs or more above the
  ground under it gives a backflip on the first Space and the spin on the next. Q, Z and R do
  nothing in the air; the shop's line and the hotbar hint say so. Measured in the agent's test
  window: a flat jump tops out at 7.5 to 7.7 studs; a kerb is 0.65 up, a porch floor 1.4, the
  truck's box floor 3.6, a car roof 5.6, a porch roof 10.4, the truck's roof 12.3. Seen there:
  16 flat jumps all spun; off a car roof and the truck's roof, flip then spin; off a 2.8-stud
  platform a spin, off a 3.2-stud one a flip then a spin. Not tried: a pad, touch, the tonic's
  jump, a hillside, another player's view. `false`: Q / Z / R and the old hint.
- **The field by the lay-by is a farm's** (`FIELD_FILLED = true`,
  `Career/Neighborhood/init.luau`; built by `Neighborhood/Field.luau`). The owner: "part of the
  map like next to the truck, there's like a big empty field dude". About 600 parts, 70 to 75
  trees and one light, by the seed: a farm track, a lean-to and its yard, a power line,
  windrows of bales, a hedgerow, and trees on the lawn north of the road. The field is world x
  4420..4700, z 40..320 (with its verge and the north lawn, x 4400..4720, z −110..345). Checked
  by the agent: nothing floating, buried or on the road; a car through the fence keeps all its
  hp, into a bale 75%, a pole 76%, the lean-to 73%. Not done: the base camp's own lawn by the
  truck. `false`: the town part for part as it was.
- **The SWAT car takes twice the wear** (`SWAT_TOUGH = 2`, `Career/Cops.luau`). The owner: "the
  swat police cars should need to take double the hits they currently do to die". The armored
  SUV's hp is 500 where it was 250, through the one place every kind of wear reads it; a
  cruiser's is 100 as it was. Counted by the agent: 63 pistol rounds where it took 32, 5 near
  grenades where it took 3 (the last hit overshoots, so not quite double); a cruiser 13 and 1,
  as before. One stolen keeps it. Not tried: rams, fire, the bat. `1`: 250.
- **An officer pulls you out of a car that stands still** (`PULL_FROM_STILL_CAR = true`,
  `Career/Cops.luau`). The owner: "when im in the car, if im at 0mph, police should be able to
  grab and pull me out of the car, they only cant if its in movement". Once the car has been
  under 1 stud/s for 1 s, an officer who is after you, sees you and has reached the car (7
  studs from you, or 2.5 from its body) has you out: on your feet 2.4 studs from him on his
  side, clear of the car and of walls, his cuffs on at once. A car that is moving is safe, and
  with his cuffs already on, a seat only shakes him off at 9 studs/s or more. Only the police,
  and only once they are after you: someone sitting in a car at no crime is still let pass.
  Seen by the agent: pulled 1.2 to 2.7 s after the car stopped from the driver's side, either
  bumper, the passenger side, between two cars and along a wall, the arrest about 2.5 s on;
  never in 60 s of fast circles nor in 60 s of crawling with stops under half a second; switch
  off, an officer at the door for 25 s did nothing. Not tried: a second player, a car boxed in
  on all four sides. `false`: never out of a car.
- **The police station's lobby is the public's** (`STATION_LOBBY_SAFE = true`,
  `Career/Neighborhood/PoliceStation.luau`; `house.lobby`, read by `Career/Cops.luau` and
  `Career/Cameras.luau`). The owner: "you should be able to go into the police station without
  being attacked, only if you pass the lobby door and go deeper in do they attack you, or if
  you get hostile", and "if i steal inside the lobby they should get aggro". The hall has no
  inner door of its own, so the line is the front desk's back edge and its gate, marked with a
  STAFF ONLY blade and a yellow line on the floor. This side of it, someone who has done
  nothing is a visitor: the officers at their posts, a crew on a call and the station's
  cameras let them be. Past it, as before. Not a visitor: anyone the station's alarm went up
  on (until they are arrested or lose a life), and anyone at a crime by the town's witness
  rule (a shot, something broken, a lock cut or pried, someone hit in the last 10 s, something
  heavy in their arms, wanted, chased). Taking anything that lies in the lobby is the alarm
  (`Loot.onTaken`, the hook the gas station uses). A weapon only drawn is still nothing, as
  decided on 2026-12-13. The agent's choice, open to the owner: the alarm being up does not by
  itself end visits (a calm crewmate, or the same player back from an arrest, is a visitor
  again). Seen by the agent: 73 s calm in the hall with four officers looking on, nothing;
  through the gate, cuffs and the alarm in a tenth of a second; one shot, pursued at once.
  Seen by the lead on the merged tree: "you're a visitor in its lobby" with three officers at
  the desk; the jewelry box taken off the desk, all eight officers after the player and the
  HUD's Wanted within 1.5 s, arrested about 4 s later. Known edge: your own loot dropped
  there and picked up again counts as a theft. Not tried: a torch, an axe or a car through the
  glass; two players. `false`: no line, no sign, and anyone inside is chased.
- **The pouch's counts stand one over another** (`COUNTS_STACKED = true`,
  `src/client/Nights/Career/Bag.luau`). The owner: "on the bottom left of the screen, it says
  grenades smoke bombs, and whatever other quantity you have, change thatso they're stacked
  vertically not horizontally". The line over the lives ("Grenades 9  ·  Smoke bombs 6  ·  …")
  is now a list, one thing to a row (15 px a row, the same small type), its foot where the
  line was and growing upward, in the order the shop lists them. Seen in the test window with
  seven kinds in the pouch: seven rows from Grenades down to 100% Oxygen, clear of the lives
  and the hotbar. `false`: the one line across, as it was.
- **Knocked flat by a blast, you see yourself from outside till you are up** (`LIMP_THIRD =
  true`, `src/client/Avatar.luau`, `limpView`). The owner: "if you get knocked down by a blast,
  it should put you in third person while you're in that limp state, and then once you're out
  of it, put you back in your regular camera view before the blast". Limp is the `Ragdoll`
  attribute; a blast's is one within 1.5 s of the server's `BlastAt` (a grenade, a car or a
  pump going up). The zoom you had is kept, first person or however far back you were, and
  the camera pulls out to 11 studs; while limp the wheel brings it no nearer than 6 and V does
  nothing; on your feet again it goes back to the zoom you had. Not in a seat, not while
  spectating, and a respawn forgets it. `LIMP_BLAST_ONLY = true` keeps it to blasts: a bat, a
  car or a bite that knocks you down leaves the view as it is (`false`: any knock-down). Seen
  in the test window with a debug grenade 10 studs off: from first person the camera's
  distance went 0.5, 11.0 while limp, 0.5 again 1.6 s later; from third person at 8 it went
  8.0, 11.0, 8.0; the picture shows the player face down from behind. Not tried: a blast that
  puts you down for good (the view should stay out until you are helped up), a knock-down that
  is not a blast's, the police's own blasts (not merged yet). `LIMP_THIRD = false`: the view
  stays where it is, as it was.
- **A car into something light is heard at half volume** (`QUIET_LIGHT_CRASH = true`,
  `src/shared/Vehicles.luau`; the client's part is `onEvent` in
  `src/client/Vehicles/FreeCar.luau`). The owner: "the car crash shound effect should be like
  cut by half when we hit like a pole or sign or mailbox or something light, obv if we go into
  a building than that's different and we'd probably want the full sound effect". The server
  says with the crash whether what was hit was light, and the client plays it at half. Read on
  the client by the agent: a lamp post's crash 0.400 before, 0.200 after; a sign's bump 0.800
  and 0.400; a house wall's unchanged. `false`: full volume for everything.
- **Drums, barrels and crates are loose, as a bin is** (`LOOSE_CLUTTER = true`,
  `Career/Ram.luau`). The owner: "ideally the barrels or crate near the truck as well as trash
  cans can be moved over, like so if i hit them with my car it wont do any damage to my car
  either". They are thrown by a car and cost it nothing (the agent: car hp 1.000 after; with
  the switch off a crate took it 100 to 67 and a drum 67 to 19). `false`: walls at a crawl,
  and wear, as before.
- **A car that has gone into a building can always back out** (`BACK_OUT = true`,
  `src/shared/Vehicles.luau`; `Wreck.BackOut`, `BackClear = 25`). The owner: "if i crash into
  a building, ideally i want it so i can back up, i dont see why i would be stuck sometimes".
  What a hit brought down no longer holds a car at a crawl, and inside a building it broke
  into (within 25 studs of the last wall it broke) whatever is in its way gives. The agent's
  count: before, 24 rams, 19 got in, 17 backed out and 2 stuck; on the final code 24 of 24
  backed out 15 studs (median 2.0 s, longest 3.2 s), and 82 back-outs after the `RUN_DOWN`
  fix below with none stuck. Seen by the lead on the merged tree: through a poor house at 22
  mph and out the far wall, then 45 studs back through both holes in 4.5 s on the S key.
  `false`: fallen pieces hold a car at a crawl again.
- **A quicker car: 67 mph flat out** (`CAR_QUICK = true`, `src/shared/Vehicles.luau`). The
  owner: "i feel like the car should accelerate and reach top speed at least twice as fast,
  right now its so slow, i can barely reach 40mph with it haha", "like i should be able to
  reach 60mph in the car". `MaxSpeed` 90 studs/s for 62, `Accel` 35 for 17, the pull fading
  with the fourth power of the speed and not its square, `Brake` 65 for 40; and the body
  follows the sim on a stiff spring (`Car.Follow = 200`, `FreeCar/Rig`), since a rigid align
  moved it no faster than about 72 studs/s whatever the sim said. Measured by the agent from
  a standing start on the long road: 0 to 40 mph in 4.7 s and a top of 46 before; 0 to 40 in
  1.64 s, 0 to 60 in 2.77 s and a top of 67.8 mph after. Steering, reverse, the handbrake and
  every speed the game reads off a car in studs/s (what blows it, what breaks a wall, what
  knocks someone down) are as they were. Not seen by the lead at the wheel (the car's
  `MaxSpeed` read 90 in the test window). `false`: the old numbers and the rigid align.
- **A lamp that comes off a building goes dark** (`LAMPS_OUT = true`, `Career/Demolish.luau`,
  `lightsOut`). The owner: "i just see blinding lights after i rammed thru a house and went
  in, just blinding circles of light, i think its only for houses i rammed thru … maybe its
  from the ceiling or the windows and when i rammed thru they fell on the floor somehow".
  That was it: ceiling lights and porch lamps came off with the wall and lay lit and neon at
  knee height. They go dark as they come off, lens and light both, and the morning puts them
  back. The agent's count over three rams: switch off, 13 lamps off and 13 still lit; on, 13
  off and none lit. `false`: one that falls stays lit where it lies.
- **A car breaks into a building cleanly** (`CLEAN_BREAK = true`, `src/shared/Vehicles.luau`;
  the work is in `Career/Ram.luau`, `Career/Demolish.luau` and server `Vehicles/FreeCar`). The
  owner: "when i try to drive my car into a house, sometimes it doesnt break in as cleanly as
  i expect and some pieces remain, im guessing the foundation, but still, i want a nicer
  breaking experience". What was left before, by the agent's 22 rams on the old code (1 clean):
  a bed, a fridge, a wall's inner band or a shop's display case still standing in the car's
  outline (12), a gap not open to the car's height (6), and the floor: at a poor or a middle
  house the car went through the foundation and sat at lawn height (13 of 13), and at a
  basement house it fell in (3 of 3, blown up once). Now:
  - the hole is the car's own shape on its own line, 1 stud wider each side, 0.3 under and
    2.2 over the roof; a band across it is cut and only that stretch goes, thrown the car's
    way with ragged ends, and the sill, casing, pane, bed, fridge or store models in the box
    go with it (`Knock.HoleParts = 120`, `HoleBites = 8`, in place of the bite's sphere and
    its `Parts` / `Bites` for a car);
  - the floor is never gone through: the body rides over its edge and the wheels climb it,
    and a wheel going up something inside a building the car broke into is no hard landing;
  - a house window goes with its wall and no longer blows a driven car at 40 mph (a
    storefront's pane still does, and a driverless runaway still goes up on anything); a
    shop front is punched once its pane breaks; loot in the way is knocked on ahead; dust
    puffs at the hole.
  Kept: the crawl (at 6 studs/s a wall is a wall), safes, boards, steel doors, searchables,
  the roof and bearing rules. The agent's count on the new code, "clean" meaning through, a
  hole at least 8.9 wide (the car is 8.06 to the eye) and open to its height, nothing left in
  its outline, no crash: 22 of 22 (poor 10, middle 3, basement 3, mansion 2, shop glass and
  side 2, garage side and back 2), holes 10.5 to 18.5 wide, roof counts unchanged; a recheck
  of 8 on the committed code gave 7 clean and the crawl held. Seen by the lead on the merged
  tree: one poor house, square on at 22 mph: a car-shaped gap between the two windows, the
  car up on the floor, through the room and out the far wall, 4 hp of wear, no errors in the
  console. Pictures (before and after, out and in) are the agent's, not kept in the repo. Not
  tried: a garage door (the map has none), other kinds of car, two players. Known: a whole
  house costs 4 to 13 hp (1 a wall, 3 or 4 a person, 1 a window); a safe in the way is still a
  wall; the ground dips 1.8 studs to a basement house's walls and a car leaving noses into
  it. `false`: the old bite, the floor passed through, the window's blast and the landing's
  wear as they were.
- **Someone in a car's way is run down, not a wall** (`RUN_DOWN = true`,
  `src/shared/Vehicles.luau`; read as `Wreck.RunDown` by server `Vehicles/FreeCar`). Not
  asked for: the agent found it testing the break-in, and it has its own commit to be dropped
  by. A bystander's body stopped a car dead in the room it had just broken into (5 rams of
  22) at a crash's cost, and one knocked out behind the tail held a reversing car where it
  stood. Now one on their feet is no wall to a car over 9 studs/s (the speed that knocks them
  flat), so the car goes on through and the rule that always knocked them flat or killed them
  does; and one who is knocked out is driven over until they get up. The agent's count: a
  standing guard at 30 studs/s was a crash and 14 hp, and at 64 the car blew up; after, no
  crash and 3 to 7 hp. A knocked-out guard behind the tail held the car 3 of 3 (0.7 to 1.5
  studs in 4 s); after, backed over 3 of 3 (about 38 studs). Under 9 studs/s someone standing
  is a wall still. `false`: a bystander is a wall at any speed, a knocked-out one too.
- **The rotor pack: a propeller on your back that flies you** (`ROTOR_PACK = true`,
  `src/shared/Nights/Career.luau`, `PACKS.RotorPack`; server `Career/Packs.luau` and
  `Career/PackLooks.luau`, client `Career/Packs.luau` and `Career/Flight.luau`; 2026-12-14). The
  owner: "also another cool thing the player might buy, like the scooter, is a backpack with a
  helicopter propeller and you can use it to fly like the pure oxygen (minus the fireballs), and
  also a jetpack, which would be like the upgraded version and lets you sprint in the sky with
  rocket bursts, you can also crash into homes like you're driving a car with it and whatever
  else", and "give that to us by default for testing". The Whirligig rotor pack is gear like the
  scooter: $3,000 in the store's GEAR list, the line under the scooter's; bought once, saved in
  the same generic store as every tool (no new key in `Data.luau`), the bring box, droppable,
  lost on a job like any tool; testers are handed it by the existing `Data.testUnlock`. It is
  worn on your back, built in code from shaped parts (a harness, a yellow motor box, a mast,
  three blades with orange tips that hang folded down your back when it is off), and it never
  goes into your hands: its hotbar square is a switch (the label reads ROTOR ON with a green
  edge while it runs), and J or a pad's d-pad left does the same. On a job only. Switched on,
  the blades swing out and 1.4 s later your feet leave the ground; then it is the oxygen's
  flight with its own numbers and no fire: 90 studs/s (68 mph) where you look, 45 up (Space)
  and down (C), 0.8 s to full speed, the oxygen's ceiling, for as long as you like. Set down
  and you walk with it idling; a jump takes you up again. Switched off in the air you fall,
  and that fall counts. It goes off by itself in a seat, hidden, grabbed, downed, cuffed, at
  the computer, on 100% oxygen, dead, or out of the heist. A refused switch says nothing: a
  dull click and the square blinks red. The flight itself (`Career/Flight.luau`) is now one
  piece of code that the oxygen and the packs both use; the oxygen flies as it did.
  **The blades turn slowly.** The owner: "dude i should be able to see the propeller blades
  spinning, i dont want to see a blur, its funnier if they spin and its slow or something
  looking". Three solid blades, no disc and no blur: 1.4 turns a second in the air (`Turns`),
  0.5 on your feet (`IdleTurns`), 2.6 s from still up to speed and 4 s back down (`RotorUp`,
  `RotorDown`), with a chop you can count. Every client turns them (a `Motor6D`, as the
  scooter's wheels), and the wearer sees them in first person too.
  **Guns work in the air.** The owner: "with both the jetpack and helicopter backpack, you
  should be able to hold a gun and shoot from the air as well". Nothing in the gun code looked
  at the ground, so nothing there changed; the pack leaves your hands alone and the square
  never takes the place of what you hold.
  **It goes through buildings** (`PACKS_RAM = true`, the same file; `PACK_CRASH`). The owner:
  "actually, make it so you can bust thru buildings with the propeller backpack also LOL".
  Going 70 studs/s (53 mph, `Ram`) or more, a little under flat out, what your body is about
  to meet is asked of the car's own rules through one small entry point (`Ram.knock` in
  `Career/Ram.luau`; `Career/Demolish.luau` is untouched): a building's wall, pitched roof or
  door breaks with Demolish's bite, sized to your body and not to the blades; lamps, mailboxes,
  signs, bins, barrels, crates, fences, hedges and the little things in a yard go down; a pane
  breaks; a person or another player is knocked flat and thrown on, and a creature takes the
  scooter's blow (never Bigfoot or the Flesh King). A wall costs you a fifth of your speed,
  0.3 s carried on wobbling, and 2 hp at 90 studs/s (never the last hp); light things a tenth
  (a lamp post the car's 40%) and no hp; somebody a fifth and 0.15 s. Two walls close together
  leave you under 70, so the third thing stops you until you are back up to speed. What the
  car's rules call a wall still (a tree, a rock, a safe) stops you for nothing, and so does a
  floor, a flat roof or a footing. What the bite leaves standing or throws loose in your way,
  and the body of whoever you knocked, let you through for 0.6 s on your own screen only, the
  way a car simply drives through them.
  Seen by the agent in the test window: the square and J switch it on and off; 1.4 s to
  lift-off; 45 studs/s up and 90 flat out inside a second; a landing from flight cost nothing
  and a switch-off 32 studs up cost 13 hp; the rotor measured at 1.38 turns a second in the
  air, with pictures a second and a half apart showing the blades at different angles, still
  turning after the switch-off and folded down the back a few seconds later. Shots from a hover, counted by the server: pistol
  and rifle, first and third person, at the ground and at a roof edge level with the player,
  all ended within 0.02 studs of the crosshair; cultists below were hit 3 times in 4 with the
  pistol and killed with the rifle; the gun light, the bat, the axe, the flamethrower, the fire
  staff and a grenade all worked with the pack still on. Flown at 90 into the walls of six
  houses: through each, a hole a body wide and more, 2 hp; a street lamp down and 40% of the
  speed gone; a yard fence down for a tenth; a cultist floored at 74; three residents knocked
  flat, each just inside the wall they stood behind. Nosed up to a wall at 21 studs/s and
  held against it: stopped, nothing broke. The store shows the line at $3,000 with the pack's
  own picture, and the order took the balance from $10,000 to $7,000. The oxygen, after the
  move to the shared flight: lift-off, 110 studs/s, 55 up and down, a fireball. Shot by a
  guard in the air the player flew on; killed or cuffed, the pack went off. Not tried: a
  second player's view of the blades or of a crash, the sounds by ear, a reload with a gun
  that is not the tester's endless one, touch and a gamepad, a real server's latency (a slow
  connection will feel a wall's leftovers as a bump), a dive through a roof or a pane. Tried
  later the same day, with the jetpack's commit: a mailbox stopped the flyer dead (its post
  gave, its box did not), and low along a street the look-ahead saw the road before the
  mailbox; both are fixed for both packs (the jetpack's entry below), and after it the rotor
  pack went through a bin and then a mailbox at 90 studs/s, nosing down, for a tenth each and
  no stop. Known edges: indoors at under 70 the furniture stops you, as it would on foot; a
  shot fired at full speed starts from where the server has your head, a rule the guns
  already had; your own crash's rubble stays walk-through on your own screen. `ROTOR_PACK =
  false`: no gear line, nothing handed to testers, no square, nothing on a back, and J does
  nothing (seen: a clean start, no errors). `PACKS_RAM = false`: a pack breaks nothing and
  knocks nobody; whatever you fly into stops you (seen: 90 studs/s into a wall, stopped,
  nothing broken, no hp lost). Debug: `night career pack [rotor]` (yours, and brought), `pack
  take`, `pack on [rotor]` and `pack off` (as the square does), `pack fly [rotor]` (on now,
  anywhere in a session), `pack info` (the numbers, why it last went off, and the last six
  things you flew into with what each cost).
- **The jetpack: two rockets on your back, and Sprint in the air lights them** (`JETPACK = true`,
  `src/shared/Nights/Career.luau`, `PACKS.Jetpack`; the rotor pack's four files, server
  `Career/Packs.luau` and `Career/PackLooks.luau`, client `Career/Packs.luau` and
  `Career/Flight.luau`; 2026-12-14). The owner: "and also a jetpack, which would be like the
  upgraded version and lets you sprint in the sky with rocket bursts, you can also crash into
  homes like you're driving a car with it and whatever else", then "give that to us by default for
  testing" and "with both the jetpack and helicopter backpack, you should be able to hold a gun
  and shoot from the air as well". The Bottle Rocket jetpack is the rotor pack's upgrade and is
  the same kind of thing: gear in the store's GEAR list, the line under the rotor pack's, $6,500
  (the scooter is $750, the rotor pack $3,000); bought once, saved in the same generic store as
  every tool (no new key in `Data.luau`), the bring box, lost on a job like any tool; testers are
  handed it by the existing `Data.testUnlock`. It is worn on your back, built in code from shaped
  parts (two red rockets with cream noses, bands and fins, flared nozzles, an alloy tank with a
  gauge between them), and its hotbar square is a switch (JET ON with a green edge while it runs);
  J or a pad's d-pad left does the same. With both packs brought the jetpack is the one on your
  back and the one J switches; each square switches its own pack and puts that one on your back.
  On a job only. Switched on, a small blue pilot flame burns under each rocket and 0.6 s later
  your feet leave the ground; then it is the oxygen's flight at the oxygen's own speeds and no
  fire: 110 studs/s (83 mph) where you look, 55 up (Space) and down (C), 0.55 s to full speed, the
  oxygen's ceiling, for as long as you like, with whatever you hold still in your hands. Set down
  and you walk with it idling; switched off in the air you fall, and that fall counts. It goes off
  by itself in the same cases as the rotor pack.
  **The air sprint.** Hold Sprint while it is flying you (Shift, a pad's left stick pressed, the
  Run button on touch) and the rockets light: 180 studs/s (135 mph, `Boost`) where you look,
  forward held or not, reached in 0.3 s, with long orange flames, smoke, a glow, the nozzles'
  throats lit, a hiss that becomes a roar and a thump as they catch. A full tank burns for 3 s
  (`Fuel`). Let go, or run dry, and they are out and you are back to 110. The tank starts to fill
  0.8 s after a burn and takes 6 s from empty (`RefillWait`, `Refill`); a new burn needs 0.5 s of
  fuel in it (`FuelMin`), so Sprint held on a dry tank fires half-second bursts about 2.3 s apart.
  The tank that counts is the server's (player attributes `CareerPackBoost` and `CareerPackFuel`;
  the wearer's client counts along for the feel and is put right by it), and switching the pack
  off and on again fills nothing. A small amber bar at the top of the speed panel is the tank, red
  when there is too little in it for a burn; the panel reads Rockets while they burn and its hint
  line says "Shift: rockets". No text pops up. Lit, it is heard from 130 studs (80 unlit). On your
  feet with the pack idling, Sprint is the ordinary sprint. You can shoot during a burn.
  **It goes through things as the rotor pack does** (`PACKS_RAM`, the same rules, the same costs,
  the same one entry point `Ram.knock`; nothing more was changed in `Career/Ram.luau`, and
  `Career/Demolish.luau` is untouched): going 85 studs/s (64 mph, `Ram`) or more. A wall is a
  fifth of your speed, 0.3 s carried on and 2.5 hp for each 100 studs/s, rounded down (2 hp unlit,
  4 hp lit, never the last hp), so unlit one wall leaves you at 88 and still going through whoever
  stands behind it, and lit 180 becomes 144, then 115, then 92: three things in a row before the
  fourth stops you. Lamps, mailboxes, signs, bins, fences and people are as for the rotor pack.
  Two things changed for both packs with this commit. A lamp, a mailbox or a bin that goes down
  now lets you through whole: before, its post gave and its box stopped you dead. And the
  look-ahead looks past the ground or a ceiling met at a glance (`PACK_CRASH.Skim = 0.4`: nosing
  down 24 degrees at the most) and remembers for half a second what it has looked past: before,
  low along a street it saw the road, the kerb and the knocked mailbox's pieces first and never
  got to the bin behind them.
  Seen by the agent in the test window. A tester starts a job owning and bringing both packs with
  the jetpack on their back, squares 8 ROTOR PACK and 9 JETPACK. Timed: 55 studs/s up; 110 flat
  out inside 0.55 s; with Sprint from a standstill 180 inside 0.3 s; a full tank burned for 3.0 to
  3.1 s and the speed was back to 110 within 0.4 s; the tank filled at half a second of fuel a
  second, dry to full in about 6 s after the 0.8 s wait; Sprint held for 9 s gave a 3 s burn and
  then half-second burns about 2.3 s apart; on foot with the pack idling Sprint gave the ordinary
  20 studs/s and no rockets. Pictures show the pack from behind and from the side, the pilot
  flames, and the long flames and smoke with the panel at 135 MPH, Rockets, and the bar part used.
  Flown unlit at 110 into a house: the wall for 2 hp and down to 88, then the homeowner behind it
  knocked flat at 88. Lit: through a roof space at 180 (144 after the roof, 115 after the chimney,
  out the far side, 7 hp in all); through a wall at 180, the homeowner at 144 and a refrigerator
  at 115, out the far side at 92; an officer knocked flat. A street lamp went down for 40% of the
  speed, full speed again 0.3 s later; a mailbox and a bin for a tenth each and no stop, unlit at
  110 and lit at 180, low along the street; a sign and a yard fence the same, unlit. Four pistol
  shots fired at 180 studs/s with the rockets lit each ended within 0.02 studs of the crosshair's
  line. Switched off 54 studs up: hit the ground at 126 studs/s and went down (Fell). In the
  store, without the tester's ownership: the line "Bottle Rocket jetpack $6,500 · Yours till it's
  lost" under the rotor pack with the pack's own picture, and the order took the balance from
  $10,000 to $3,500. No console errors from the packs in any run.
  Not tried: a second player's view of the flames or of a burn (one client only), the sounds by
  ear, touch and a gamepad (they come through the game's own Sprint binding; not pressed), a real
  server's latency (the wearer's own count of the tank against the server's, and a wall's
  leftovers felt as a bump), a creature or a pane at rocket speed, a purchase kept from one
  session to the next (the test place saves nothing). Known edges: the server takes a crash at no
  more than the best speed it saw of you in the last second plus 14, so something hit in the first
  half second of a burn counts at less than 180 (seen: a lamp at 110, an officer at 112); a fence
  and the wall behind it within 0.2 s are one hit by the car's own rule, so the wall is free
  (seen: a whole house crossed at 110 for one kitchen worktop); the low footing under a house is a
  slab and stops you, so go in above the floor (seen); a wall met slower than 85 stops you and
  costs nothing.
  `JETPACK = false`: no gear line, nothing handed to testers, no square, nothing on a back, no
  rockets; the rotor pack is as it was, and Sprint held does nothing to it (seen: a clean start,
  no jetpack attribute or instance anywhere, the rotor pack flown at 90 through a bin and a
  mailbox). `ROTOR_PACK = false` with the jetpack on leaves the jetpack alone in the list, the
  line under the scooter's (seen: a clean start). `PACKS_RAM = false`: the jetpack breaks nothing
  either (seen: 180 studs/s into a wall, stopped, nothing broken, no hp lost). Debug, beside the
  rotor pack's: `night career pack [jet]`, `pack on jet`, `pack fly jet`, `pack fuel [seconds]`
  (the tank of the jetpack that is on, full by default), and `pack info` now gives the rockets'
  numbers, whether they are lit, the fuel and how many times they were lit this flight. From
  `tools/studio/dbg.py` the words after `pack` go in quotes as one argument: `pack "fuel 0"`.
- **Both packs on the merged tree** (lead, 2026-12-14). The packs were built before the car's
  clean break-in (`CLEAN_BREAK`) changed what `Ram`'s `onKnock` does, and `Ram.knock` asks
  that same question with the flyer's body in the car's place, so this is the check that the
  two agree. In the lead's test window, the tester's kit: both packs owned and brought. The
  rotor pack on, hovering: three solid blades with orange tips on a mast over the head, at a
  different angle in each of two pictures, no blur. Flown at a middle house's wall from 45
  studs off: through at 79 studs/s (a fifth of the speed, 1 hp), through the far side at 73
  (1 hp), back at 89 a second later; the hole is a tall gap a body wide between the two
  windows, not the car's. The jetpack on, Sprint held on a climb: 110 inside the first
  second, 180 for about 3 s, 110 again. No errors in the console. Not tried by the lead: a
  gun in the air, the store's lines, the jetpack through a wall, a lamp or a person in the
  way (the agent's, above).
- **The police come in tiers** (`POLICE_TIERS = true`, `Career/CopTiers.luau`, a helper of
  `Career/Cops`; built by an agent, the first twelve commits merged by the lead on
  2026-12-14). The owner: "swat police all have rifles some have automatic rifles, regular
  cops only have pistols, some might have a rifle, and then super swat police who are jacked
  and even more armored will have miniguns and some will have flame throwers, napalm, and
  grenades they throw at you, they dont deal any damage to each other … accuracy however
  doesnt improve among cops, as we dont want players to get killed too fast". The response
  climbs as the crew keeps beating it (the rules for it starting over are the next batch's,
  `TIER_RESET`, not merged yet):
  1. **Patrol**: a cruiser of two, pistols, one in four a rifle (`PATROL_RIFLE = 0.25`), 3 hp.
  2. **SWAT**: once any officer has died. An SUV of four, every one a rifle, two of them
     automatic and fired in bursts of three (`SWAT_AUTO = 0.5`), 10 hp.
  3. **Super SWAT**: once four SWAT officers have died (`SUPER_AFTER = 4`). An SUV of four,
     bigger than anyone (×1.18) in full plate, 12 points of it that a round takes its gun's
     own damage off (six pistol rounds, twelve of the AK's; a grenade close by 8). Two
     miniguns (a volley of 14 after a wind-up that is heard), a flamethrower or every other
     truck a napalm launcher, a grenadier with an automatic rifle. 16 studs/s after you (SWAT
     14, a sprint 20), sight ×1.5. They fight as a unit: the miniguns pin from the front 30
     studs off and step behind cover between volleys, the other two go round one each side.
     At most two such units out at once (`HEAVY_OUT = 2`). The helicopter comes with them.
  4. **Elite** (`ELITE_TIER = true`): once four Super SWAT officers have died and a
     helicopter has been shot down. The Super SWAT's weapons in gunmetal plate lit pale blue,
     14 points; 25 studs/s (quicker than a sprint, not than a player on the nitrogen's 36);
     two lives (down 4 s venting cold, then up with 10 more); a sidestep of 7 studs when a
     round lands; half the crew's grenades that come to rest within 9 studs of one are thrown
     back, lit red, after a 0.45 s tell; a smoke can between them and you every 22 s to come
     in under; places worked out for where you are going, 1.2 s ahead; and every creature
     within 60 studs of one drops whoever it was after and runs (`Minions.scare`).
  5. **Prism** (`PRISM_TIER = true`, `Career/Prism.luau`): once four elite officers have
     died. See below.
  What a tier changes is its weapons and how it fights, never its aim: every officer of every
  tier rolls the patrolman's chance (0.30 a round at someone standing still; SWAT rolled 0.36
  before), a burst's or a volley's rounds each roll a share of it, and once a police round
  has landed on someone no other can for half a second (`HIT_GRACE`). The agent's bench (30
  studs off a player who stands still): a patrol pair lands 0.43 rounds a second, a SWAT
  truck's four 0.76, a Super SWAT truck's four 0.44 to 0.55 with a grenade every ten seconds
  or so, an elite truck's four 0.40 to 0.49. A tier's first unit is not announced on the
  notify bar (`TIER_ANNOUNCE = false`: the owner wants no popups of that style). Seen by the
  lead, as a smoke test only: the merged tree starts a heist, `career tier` reads tier 1,
  `career tier 5` brought the five-officer unit in about 40 s with no errors in the console,
  and it killed a standing test player in about half a minute; the weapons one by one and
  the pace against a player who moves are the agent's own. Debug: `night career tier [n]`
  (force a tier and send its unit at you), `tierstats`, `squad`, `killcop`, `bench`, `ff`,
  `fear`, `throwback`, `nade`. `POLICE_TIERS = false`: the police exactly as they were (two
  patrolmen with pistols, then SUVs of four with rifles).
- **The police helicopter** (`HELICOPTER = true`, `Career/Helicopter.luau` and client
  `Career/Helicopter.luau`). The owner: "they also have a police helicopter that will shine a
  light on you, so your location is always revealed unless you take it down, even if you're
  in a car or something … the helicopter just reveals your location, they dont attack you".
  Called once the response reaches tier 3 with someone wanted: in the air 10 s later from 520
  studs off, it circles 55 studs over the wanted (30 round them), its searchlight on one of
  them, 12 s each of several. While it is on station the wanted time cannot run out, every
  officer after you walks to where you are and not where he last saw you, a unit too far off
  drives nearer, and another car is sent every 25 s if nobody is on their way; it is still an
  officer's own eyes that let him fire, and it never attacks. The crew's weapons bring it
  down as they do a police car (`HELI_HP = 300`: about seventy-five of the AK's rounds, thirty
  fire bolts; it is high and moving, so count on twice that); it smokes from half, spins down
  3.4 s and goes up where it lands, a blast and fire that hurt a player under it and no
  officer. Another is called 150 s after one goes down, three a night at the most; with
  nobody wanted for 45 s it flies off. The body is built from parts (no store asset); its
  sound is a stand-in (the generator's loop pitched up), a real rotor loop being the owner's
  to pick. Not announced on the notify bar (`HELI_ANNOUNCE = false`). Debug: `night career
  heli [call|here|hit <n>|shoot <gun>|down|off]`. `false`: none comes.
- **Shot down, it comes down on open ground** (`HELI_CRASH_CLEAR = true`,
  `Career/Helicopter.luau`). The owner: "ideally when the helicopter crashes, it crashes on
  the ground, not falls on an object". Where it lands is picked as it is hit: the nearest
  open ground within 98 studs (a street, a yard, a field; never a roof, a car, a tree, a
  fence or water) with 13 studs clear round the spot and no more than 3 of slope, and it is
  steered there over what is between. `false`: a way ahead of it, onto whatever is there.
- **The elite's Tesla gun** (`TESLA = true`, `Career/Tesla.luau`; bolts drawn by client
  `Career/Energy`). The owner: "some tesla gun that shoots lighting, and only the most
  advanced cops have access to this as well, and it randomly makes electrical bolts in
  multiple directions, making it wildely unpredictable, and hard to dodge, and long
  reaching, and it can stun you as well as do damage". One officer of an elite truck carries
  it in place of the second minigun; no lower tier has one. A shot every 5 to 7 s from up to
  70 studs: the coil whines and flares 0.8 s (the tell), then five bolts leave at once, each
  anywhere within 40 degrees either side of his aim, turning 22 degrees at two knees on its
  way out to 100 studs or the first wall. A bolt that passes within 3 studs of you with
  nothing solid between takes 6% of your health and holds you 0.8 s where you stand (no
  steps, no jump), once a shot however many touch you, and no hold starts within 3 s of the
  last one's end. The hold is shown, not said: the screen flashes blue-white and hums, and
  sparks crawl over the body. It passes officers, police cars and creatures. `false`: nobody
  carries one.
- **Plasma grenades for the top tiers** (`PLASMA = true`, `Career/CopTiers.luau`). The owner:
  "they can throw plasma grenades as well that are like regular grenades, but twice as strong
  and twice the effective range". The grenadiers of tiers 4 and 5 throw these in place of the
  plain one: the same throw, fuse and roll, lit green, the blast's share of your health twice
  the police grenade's (0.7 of it at its middle for 0.35) and every radius twice (24 studs'
  reach for 12). No officer or police car is hurt by it. `false`: the plain grenade.
- **Tier 5, the Prism unit** (`PRISM_TIER = true`, `Career/Prism.luau`). The owner: "there
  should be a tier 5 police as well, these guys have crazy scattering laser and plasma
  weapons, as well as other energy weapons, diffused, defracted, and these guys dont stay
  still waiting to get shot, they actively move around you firing, and at least one of them
  will be a melee attacker who is fast and has some electric lance … these are the most elite
  and high hp ones". An SUV of five in pale plate lit magenta, 20 points of it (the most of
  any tier), the elite's defences, one life. By seat: the prism laser (a sight line on you
  0.5 s, then a beam that breaks half way into six rays fanned 22 degrees either side, each
  rolling 0.6 of the patrolman's chance for 5% of your health); the plasma caster (three
  green bolts at 55 studs/s that you can step out of, 7% at the middle of a 6-stud burst,
  and the plasma grenades); the electric lance (he runs you down at 30 studs/s, the head
  flares 0.4 s, then 8% and a 1.2 s hold, and off round you 5 to 7 s before the next); the
  Tesla gun or every other truck the napalm; a minigun. Nobody stands to fire: each runs a
  ring of his own round you (14 to 32 studs by weapon) at 17 studs/s, changing sides every 4
  to 9 s. The agent's bench (30 studs, 90 s, a standing player): the minigun 0.19 rounds
  landed a second, 25 of 150 rays landed, 20 of 20 caster volleys caught, 11 Tesla touches.
  The rocket launcher, the plasma bomb launcher and the laser minigun asked for since are the
  next batch's. `false`: the response stops at the elite.
- **Tiers 3 and up never cuff or arrest** (`HEAVY_NO_ARREST = true`, `Career/CopTiers.luau`,
  `noCuffs`). The owner: "cops level 3 and above dont try and arrest you, they shoot to
  kill", and asked about the downed: "well they leave you downed, i just meant that they
  dont arrest you, cops level 1 and 2 should try to arrest and cuff you if they get close
  enough". A tier 3+ officer skips the cuffs and the pull from a still car, fires from as
  close as 2 studs, and drops a target who is down: no cuffs and no more rounds; with nobody
  they came for on their feet the unit goes back to its truck and away. Tiers 1 and 2 cuff
  as ever. Seen by the agent: a Super SWAT truck on a standing player, then the player put
  down: all four heading back within 4 s, no round after, the truck gone by 28 s, the player
  bled out un-cuffed; a tier 1 patrol arrested a standing player 4 s after it arrived.
  `false`: every tier cuffs.
- **The Prism unit's field** (`PRISM_FIELD = true`, `Career/Prism.luau`, `FIELD_CHANCE =
  0.5`). The owner: "the level 5 cops have like energy force fields, so when you attack them
  with any attack they have a 50% chance to take any damage … we might see a glow of the
  shield, like it was just activated for a second". One roll a hit (a blast is one hit):
  half are stopped whole and nothing comes off his plate. A stopped hit shows a pale shell
  round him for a second with a ripple toward where it came from and a ring of sound, no
  words; one that gets through shows nothing. Stopped, not sent back; it stops the damage,
  not the fall. The agent's count: 202 hits rolled, 101 stopped; to kill one, every round a
  hit, 25 of the pistol's (10 without the field), about 40 of the rifle's (20). `false`: no
  field.
- **Flame-retardant suits from tier 3** (`FLAME_SUITS = true`, `Career/CopTiers.luau`,
  `SUIT_SHARE = 0.25`). The owner: "cops at level 3 and above have flame retardant suits so
  if you hit them with fire attacks maybe it could mention that". Fire on a tier 3+ officer
  (the flamethrower, the napalm, a molotov's ground, the fire staff's bolt) takes a quarter
  of what it took, and the first time your fire reaches one in a heist you are told once on
  the thought line, not the notify bar: "Fire barely touches them. Those suits don't burn."
  Tiers 1 and 2 burn as they did. The agent's count, 5 s of the flamethrower across a Super
  SWAT truck's officers: suits off 12 to 9 each, on 12 to 11.25. Open to the owner: the
  quarter, or none at all. `false`: fire on them as before.
- **Nothing of the police's hurts, moves or blinds the police** (`POLICE_NO_SELF_HARM =
  true`, `Career/CopTiers.luau`). The owner: "no cops can hurt each other or push each other
  over with their attacks, grenade blasts, and so on". Their blasts, fire, bolts, rays and
  lance already looked for players only. Added: a cloud from an officer's own can no longer
  cuts an officer's round to a fifth (the crew's cans still do), and a police car that goes
  up is the police's own blast to the officers and police cars within 14 studs of it. The
  crew's own attacks do what they did. The agent's count (`career ff`: a police blast at
  each one's feet, 3 s of fire, a stream, a glob, on 12 officers and 5 cars): hp 80 to 80,
  none dead or knocked down, none moved, cars 900 to 900; their truck blown up with four
  elite 7 studs off, all on their feet. `false`: as before.
- **The police helicopter at half the volume** (`HELI_LOUD = 0.5`, beside its two sound loops
  in `Career/Helicopter.luau`'s `build`). The owner: "make the helicopter less noisy, like 50%
  less noisy". Read as the police helicopter (the rotor pack's motor is far quieter, 0.16 to
  your own ears, and is untouched). Its rotor loop goes 1.6 to 0.8 and its turbine 0.35 to
  0.175; how far it carries is as it was. Seen in the test window: one called with `career
  heli here`, its two sounds reading 0.800 and 0.175. `1`: as loud as it was.
- **A flying pack is on your back only while it is switched on** (`WORN_ONLY_ON = true`,
  server `Career/Packs.luau`). The owner: "for some reason, my character has the jetpack on
  by default even when not actually equipped, but its on the avatar, weird". It was by
  design (the pack you bring rode on your back the whole job, the jetpack when you bring
  both); now its square or J puts it on your back and starts it, and off takes it off again.
  With none on you to see, the player attribute `CareerPackPick` tells your client which
  pack J means (the one you last switched on, else the better one), as before. Seen in the
  test window, the tester's kit: nothing on the back at the heist's start; J: the jetpack on
  the back and lifting off; J: off and gone; the rotor pack switched on and off the same
  way, and J after that the rotor pack again. `false`: the pack you bring is on your back
  the whole job, on or off.
- **The tiers start over when the crew gets away, and tier 5 beaten locks the night to tier
  5** (`TIER_RESET = true`, `Career/CopTiers.luau`; second batch of the agent's commits,
  merged by the lead 2026-12-14). The owner: "if they're killed, then there's no more cops
  that spawn until you cause trouble again and someone calls 911, but then once you do that,
  only the level 5 cops will be sent after you for the rest of the night … if you were at say
  level 3, and then you ran away and evaded the cops, then the next time the cops are called
  it will restart at 1, if you were being attacked by level 5 and somehow evaded them as well
  and didnt beat them all, then you will also restart at level 1". The response is one thing
  for the whole crew. Up: every officer killed calls backup at the tier the dead have made.
  Evaded: with nobody on the HUD's Wanted, every unit that has had 30 s at its scene goes
  home at once (`EVADE_LOOK`); when the last has left with an officer alive, the dead are
  counted from nought and the next call brings a cruiser (the pool gets two cars more each
  time). Tier 5 beaten: every officer of the response's tier 5 units dead (two such units at
  the most, `LAST_STAND`) and none on its way: nobody is sent, not the backup, not a
  helicopter, and for 20 s no call at all is answered; the next call and every one after it
  that night is answered by tier 5, and nothing starts the tiers over again. Seen by the
  lead on the merged tree: a tier 5 unit forced on a standing test player; with the player
  down the unit went home and `career tier` read "evaded: the last of 1 units left, 7
  officers home alive: the tiers start over", tier 1 again. Note that being shot down counts
  as getting away (the Wanted is off someone who is down): open to the owner. Debug: `career
  police` says the tier and why, the lock and the response; `career tier 0|lock|unlock`,
  `career earn <n>`. `false`: the tier only ever climbs.
- **Tier 5's rocket officer** (`PRISM_ROCKET = true`, `Career/Launchers.luau`). The owner:
  "level 5 cops may also have one person with a rocket launcher, this one tries to stay far
  away and aim carefully". Half the units bring one (`ROCKET_CHANCE = 0.5`), a sixth officer.
  He holds 60 studs off, backs away when you come nearer than 45 and steps round for a clear
  line. He stands 2.2 s with a red sight line on you, a glint on your chest and a rising
  tone, no words; then the rocket leaves for where you stood at 55 studs/s, a thing in the
  air you can run from; 9 s between. The blast is the police's own: 0.6 of your health at
  its middle over 15 studs. Seen by the lead: forced on (`career rocket on`), one aim, one
  rocket, which went off 10 studs from a standing test player. `false`: no unit has one.
- **Tier 5's plasma bomb launcher** (`PRISM_BOMB = true`, `Career/Launchers.luau`). The
  owner: "as they load up the gun the area around them starts to glow green … takes like 5
  seconds for them to charge it, but when they do, it's a devastating explosion with a huge
  aoe and it releases green plasma residual fires in the area it striked that linger for a
  minute and can burn you twice as bad as regular fire … that's if the main blast didnt take
  you out", and "the green glow around the office should start glowing and increasing the
  area while it charges fully … a huge green electric like explosion, maybe if you could have
  some green electrical bolts coming out also, and then green fire, maybe it could spread
  slowly over two times the area of the blast". Four units in ten bring one (`BOMB_CHANCE =
  0.4`), rolled apart from the rocket officer. The charge is 5 s: a green light and dome
  round him that grow steadily, bolts off the gun's cell, a climbing tone, no words. A
  knock-down, his death or 1.5 s out of his sight ends it; a hit that only takes plate does
  not. The bomb is lobbed at where you stand as it leaves. The blast: 1.2 of your health at
  the middle falling evenly to 0.15 at 32 studs, green shells, a ring and bolts; no officer,
  police car or wall is hurt. Then green fire: from 1.5 s on it runs out over the blast's
  ground, creeps on to twice its area (45 studs) by 27 s and is out 60 s after the blast,
  burning a player on foot at twice the game's fire (20 hp/s). Seen by the lead: forced on
  (`career bomb on`), one charge of 5.03 s, one bomb, 81% of a standing test player's health,
  and the picture shows the player down in a field of green fire seen from outside (the
  blast's third-person view works with it). `false`: no unit has one.
- **Laser guns for the top tiers** (`LASER_MINIGUN`, `LASER_RIFLE`, `LASER_RED`, all `true`,
  `Career/Lasers.luau`). The owner: "for cops level 5, instead of a mini gun cop, they might
  have a laser mini gun, which does more damage and also can set you on fire very briefly,
  cops level 4 might just have a regular laser auto rifle, but not a minigun laser", and "i
  was thinking the laser rifle lasers would be red … and for the laser mini gun for the level
  5 cops it would also be red". Half the tier 5 units' minigun officers carry the laser
  minigun: it fires and lands exactly as often as the minigun (the same row), the round that
  wounds takes 5% of your health more, and one time in three you are alight 1.5 s (15 hp).
  Half the elite units' riflemen carry the laser auto rifle: the automatic rifle's row, 3%
  more to the round that wounds, never a burn. Their bolts and lit parts are red (255, 36,
  30); the prism laser's rays and the plasma are as they were. Debug: `career laser [on|off|
  chance|hit|burn|rifleon|rifleoff]`. Each `false`: that gun is never carried; `LASER_RED =
  false`: amber, as they first were.
- **A health bar over whoever is being hurt** (`HP_BARS = true`, `src/client/HealthBars.luau`;
  the numbers come from `src/server/HpBar.luau`). The owner: "if i shoot at a helicopter, it
  should have hp, just like a car so i can take it down, when i shoot at cops they should
  also have an hp bar, security too, and monsters, tho i might revert that if i dont like the
  hp bars, but add them for now, maybe make it some flag so its a quick revert". The police
  helicopter always had health (300, shot down by the crew's guns as a police car is); what
  it lacked was anything to show it. Now the car's bar (client `CarHealth`, as it was) has a
  twin for the rest: an officer (`Career/Cops`' `hurt`), a security guard (`Career/Guards`),
  a creature of any kind (`server/Minions`), the teacher (`server/Monster`) and the police
  helicopter (its own `Hp` / `MaxHp`). Whoever keeps a thing's health says the share left on
  its model (tag and attribute `HpBar`, 0 to 1) as it drops; each drop shows a bar over its
  head for 5 s, green down to red, 64 px for a body and 130 for the helicopter, gone 1.2 s
  after the blow that kills. Nothing over one that is whole; no words; everyone sees it; and
  it is not drawn through walls, so it gives nobody's place away (the car's bar is). A hit a
  tier 5 officer's field stops moves nothing. Seen in the test window: the helicopter hit
  for 100 of 300, a bar at 0.67 and then 0.43; a Super SWAT officer after four pistol rounds
  (12 points to 4) a bar at 0.34, yellow, over his helmet; a creep after one round 0.34 and
  after the second 0. Not tried: a guard (one round kills him, so his bar is only the empty
  one for a moment), the teacher, a creature healing while its bar is up, a second player's
  view. `HP_BARS = false`: none of these bars; the cars keep theirs.
- **The police station has a ready room, a stair to its roof and a helipad with a helicopter on
  it** (`STATION_ROOF = true`, `Career/Neighborhood/PoliceStation.luau`; the helicopter is
  `Career/Chopper.luau`, a new part). The owner: "great, now it'd also be cool if the police
  station had some more room in the back with stairs that go up to the room, and there's a
  helicopter on the roof, and somewhere in the police station there's a key to it, so you can
  rob the helicopter and fly it around, if you crash it into a building tho it explodes, once
  you steal the helicopter for the first time, it now becomes an available starter vehicle for
  your missions like the car and it'll be next to it, like the brown car i mean that we drive
  at spawn and it'll be in the base camp also, but not rideable there". This bullet is the
  first of four: the room, the stair, the roof and the helicopter standing on it. (Read as:
  the stair goes from the new room up to the roof.) Behind the locker room the building grows
  a ready room, 26 by 13 studs under the same 12-stud ceiling, through a 4.6-stud arch at the
  end of the aisle between the locker room's benches (READY ROOM over it). In it: a briefing
  table and four chairs under a whiteboard with the duty roster, a key board (ten pegs, tags
  on seven), a sofa and a coffee table under the east window, three flight helmets on a shelf
  over two filing cabinets, a rack and boxes under the stair. Two more windows, the blue band
  and the parapet carried on round it. The stair is concrete, 16 steps of 0.8 up and 1.1
  along, 3 wide, along the back wall from the north-west corner (HELIPAD on the wall at its
  foot), a steel stringer and a balustrade on its open side (an unseen wall behind the rail,
  so nobody steps off the side) and a handrail on the wall. It goes up through the roof into
  a brick stair housing whose roof slopes up with it (2.2 studs over the roof at the low end,
  8.4 over the landing). The roof door is in the housing's south wall: it opens freely from
  the stair's side and is locked from the roof's (the house key's lock, as the station's
  back door: a lockpick, a torch, an axe). On the roof, 13.8 over the ground: the helipad
  behind the hall's higher roof, 24 by 24 and 0.3 high, a yellow ring 19 across, a white H,
  eight green edge lights (the four corners lit), two floods on 7-stud masts, a windsock at
  the back corner by the lot, two yellow lines from the roof door to the pad, two condensers
  and two vent stacks on the west side, and a fifth camera on the housing that minds the pad.
  The station's helicopter stands on the pad from the heist's start, nose to the lot, shut
  down: the police helicopter's body (`Helicopter.build`, now exported; nothing else in that
  file changed), with its own name, no police tag, its searchlight's loose parts gone, its
  lights out, and unseen solid boxes on the cabin, the boom, the fin and the skids, so you
  can't walk through it. The roof is the station to the police and the cameras (two more
  boxes in `house.inside`, 12 studs of air over the roof, without the tag the client reads as
  "indoors"); with the switch on the roof's parapets are solid, where they were only looks.
  Nothing existing moved: the eight posts, the four cameras, every door and every loot spot
  are where they were (the new furniture draws on the building's random numbers after every
  old room has), and the back wall's lamp slid 14 studs east to the middle of what is left of
  that wall. Counted in the agent's window at town seed 845029: with the switch off the
  station is 813 parts, 25 lights, 33 prompts, 1051 descendants and the same hash of every
  part's name, size, place, colour and material as on master; with it on, 1156 parts, 35
  lights, 38 prompts, 1454 descendants (the town 28493 parts and 401 lights, from 28150 and
  391), and the helicopter another 50 parts. Seen there: the test player walked from the
  locker room's aisle through the arch, across the room, up the 16 steps to the landing,
  opened the roof door with one press of E from inside and walked out across the roof onto
  the pad; tried from the roof's side in a fresh heist the door was locked (a 2 s hold of E
  did nothing; a 5 s hold picked it, the lockpick's 4 s); standing on the pad, the police debug line read "station
  alarm up, you're inside, past the lobby", one camera of the station's five was seeing
  someone and a car was called; the eight officers stood at their posts in the next heist;
  back at base the pad is empty, and the next town has one helicopter on its pad again.
  Debug: `night career chopper state` (where it stands) and `night career chopper roof` (puts
  you on the roof by the pad). Not tried: whether officers find their way up the stair after
  someone on the roof (they have no route for it, so expect them to gather under it and
  shoot when they can see you), a car driven through the new walls, a fireball taking the
  stair housing apart, a second player. `false`: no room, no stair, nothing on the roof, no
  helicopter, the parapets looks only and the lamp back where it was: the station part for
  part as it was.
- **The station's helicopter has a key, and can be stolen and flown (2026-12-14).** Switch
  `HELI_STEAL` in `src/shared/Nights/Career.luau` (its numbers are `Shared.Chopper` beside it;
  the work is `src/server/Nights/Career/Chopper.luau` and `src/client/Nights/Career/Chopper.luau`).
  The owner: "there's a helicopter on the roof, and somewhere in the police station there's a
  key to it, so you can rob the helicopter and fly it around, if you crash it into a building
  tho it explodes". **The key**: one a night, in one of five places past the staff line, picked
  by the town's seed (`house.heli.keys` in `PoliceStation.luau`): the key board in the ready
  room, a desk in the offices, the chief's desk, the table in the evidence room, a bench in the
  locker room. A brass key on a steel ring with a blue fob; "Take" with E from 5 studs, never
  through a wall (the loot's rule, on the server and on the screen). It is an item like any
  other (`Key_CareerHeli`, HELI KEY on the hotbar, its hint on the hint line), so there is no
  second inventory. Whoever holds it and leaves the game puts it back where it lay; the truck
  takes it back at seven. **The doors**: four, a prompt each (reach 7). Locked, the pilot's
  door and the others read "Try the door": without the key, the lock's rattle and the locked
  car's line ("It's locked. It needs the helicopter key."); with it, the key stays in the lock
  and the helicopter is open to the whole crew for the night: "Fly" at the pilot's door, "Get
  in" at the co-pilot's and the two cabin doors. The first time someone takes the pilot's seat
  the station's alarm goes up the way a camera raises it (`Cops.alarm`: the station hunts,
  a car is called). **Flying**: the server flies it (one body the server owns, as the cars and
  the police helicopter are, so everyone sees the same thing and what it hits is decided in one
  place; the pilot's keys go up as `Drive` requests) and each screen spins the rotors, blurs the
  disc, runs the engine's sound and blinks the lamps for itself. W / S nose first and tail first
  (110 and 35 studs a second, 1.3 s to full speed), A / D turn (92 degrees a second; it turns
  on the spot), SPACE up 45, C or CTRL down 35, E out; a pad's stick, triggers and X do the
  same. The rotors take 3 s to run up before it will lift and 4 s to run down once it is landed
  and empty. Let go and it stops and hangs where it is. Over anything under its skids it holds
  4 studs off unless you press down, and the last 12 studs down are slowed, so a landing is
  soft. The ceiling is the oxygen flight's (500 over the ground, slowing over the last 30) and
  so are the town's edges (60 studs in from the town's box it is pushed back, 1.5 a stud). The
  camera sits behind it as in a car, pulled out to 46 (18 to 90 on the wheel) and turning with
  it; a small panel bottom right has the speed, the height, the hull and the keys. Riders are
  seated as a car's are and get out with E (a passenger with SPACE too), put beside their own
  door. **What it meets** (the cabin, the tail boom and the inner 20 by 20 of the rotor are
  swept; the rotor's outer third and people, creatures and small loose things are flown
  through): a building's own walls, roof, doors or panes at 30 studs a second or more and it
  explodes; slower, or anything else solid (a tree, a pole, a fence, a car, a rock), it is
  stopped and takes 1.2 hp for every stud a second over 10; the ground or a floor under the
  skids at 45 or more along it and it explodes, 10 to 45 is half that wear, under 10 is a
  landing. 100 hp, smoke from 50, and at 0 it goes up wherever it is. **Guns**: a player's
  round does its car damage (the gun's Damage times 4, so 13 pistol rounds), a blast what it
  does to a car; police rounds go for the people in it, as they do for anyone they can see.
  **Going up**: everyone aboard is put out beside it, then the game's own explosion (2.2 of a
  grenade's, a car's) with nobody spared, five patches of fire on the ground under it and the
  wreck burning for a minute; it falls where it was and stays, charred, for the night. **Out
  in the air**: E works there too and you fall, as from anything; the helicopter slows, sinks
  at 12 studs a second and lands itself (slipping off a lamp post or a tree its rotor comes
  down on). Seen in the agent's window: the key in each of its five places across six towns,
  and taken from the bench with a real press of E; from behind the key board's wall, 2.6 studs off, no prompt;
  the door without the key (the line, still locked) and with it; lift-off 3 s after sitting
  down; 110 studs a second held level for 4 s with W; a half turn in 2 s; SPACE to 500 over
  the ground and no higher; W held at the west edge left it 12 studs past the town's box and
  letting go brought it back 60 inside; landings on a road, a lawn and the station's pad with
  the hull at 100; a house wall at 20 a second: stopped, hull 88; the same wall at 92: the
  explosion, the wall's window out, fire, the test player thrown clear with 56 of 100; a power
  pole at 55: stopped, hull 46 and smoking; the ground at 30: hull down 12; thirteen pistol
  rounds from 31 studs: smoke after the seventh, the explosion on the thirteenth; out at 77
  studs up: the fall killed the test player and the helicopter landed itself in the station's
  lot; the station's alarm with nobody seen by a camera ("station alarm up", one car called);
  back at base no helicopter and no key, and a new one on the pad next heist. Debug, with the
  two above: `night career chopper key` / `nokey` (give or take the key), `where` (to the
  key), `sit <seat>`, `hold f,t,u,secs` (the stick held for you), `hp <n>`, `boom`. Not
  tried: two players in it at once (seats 2 to 4 were only sat in alone), a pad or a phone,
  a real network between the pilot and the server (Studio has none: expect the stick to feel
  a ping late), a police car ramming it, a grenade under it, the police helicopter's rounds
  on its riders. `false`: no key, no item, no doors, no seats, nothing to fly: the helicopter
  of the bullet above, standing on its pad.
- **Stolen once, the helicopter is a starter vehicle (2026-12-14).** Switch `HELI_STEAL` in
  `src/shared/Nights/Career.luau` again (the work is in `src/server/Nights/Career/Chopper.luau`;
  the save is `src/server/Data.luau`). The owner: "once you steal the helicopter for the first
  time, it now becomes an available starter vehicle for your missions like the car and it'll be
  next to it, like the brown car i mean that we drive at spawn". **Whose it is**: the pilot's,
  the first time the station's helicopter is 14 studs from where it stood on the pad (flat or
  up) with them at the stick. Passengers on that flight do not get it. It is the player
  attribute `CareerHeli`, saved as one new key in the Career record, `Heli = true`, written
  only when it is true; a record without it loads as before and nothing in it is renamed or
  dropped. The flight panel says "Yours now: by the car next job" for 8 s; there is no other
  word about it. **Next to the car**: from the next heist on, if anyone in the crew has it
  (one member is enough, and anyone in the crew may fly it), one stands 24 studs to the car's
  left, nose the car's way, its rotor 3 studs clear of the car and 6 of the road. If that
  ground is taken (not level, a road, or anything solid within the rotor's reach or along the
  tail) seven other places round the car are tried in turn. No key, no lock, no alarm: "Fly"
  at the pilot's door. **Two in a town**: the station's own is still on its roof every night,
  locked, its key in the building and its alarm on it, and both can be in the air at once.
  **Its hold**: a car's trunk (`Storage.attachCar`: 20 slots, "Load bag" with E and "Take
  out" with G at a hatch under the boom behind the cabin, and "Unload car" at the truck). The
  station's opens when its lock does. What is in the hold stays in a wreck's and can be taken
  out of it. Seen in the agent's window: a fresh player's state read "not yours to start with
  yet"; lifted 6 studs off the pad it was still not theirs, flown 48 studs off it was
  (`CareerHeli` true, the panel's line); back at base and out again, a second helicopter stood
  at 24 studs from the car in each of five towns (seeds 14, 11, 845029, 12, 20) with the
  first still locked on the roof; walked up to it with no key in the hotbar, "Fly / Pilot's
  door", one press of E, lift-off, 110 studs a second, and the station stayed quiet; a full
  bag of 8 loaded into the hold with E at the hatch (the prompt read "Car trunk 0/20");
  dived into open ground at 110: it went up, the test player had 55 of 100 left, the 8 things
  were still in the wreck's hold; `chopper lock` and the next heist had none beside the car.
  Debug: `night career chopper unlock` / `lock` (yours or not, from the next heist), and
  `state` now says whose it is, what the next save will write (`Career.Heli`) and where each
  of the two stands. Not tried: the save itself (a place opened from a file in Studio has no
  data store, so every playtest began with it locked: the three lines in `Data.luau` were
  read, not run against a store); a second player (a crewmate's unlock, a passenger not
  getting it); "Unload car" with the hatch within 12 studs of the truck's back; a town where
  the first place by the car is taken. Left as it reads: the hold's prompts and the "The
  car's full" line say car, because they are the trunk's own. `false`: nothing beside the
  car, nothing granted; a `Heli` already in a save is kept and written back untouched.
- **And it stands in base camp, to look at (2026-12-14).** Switch `HELI_STEAL` in
  `src/shared/Nights/Career.luau` again (`showAtBase` in `src/server/Nights/Career/Chopper.luau`).
  The owner: "it'll be in the base camp also, but not rideable there". Once anyone at base has
  the helicopter (the bullet above), the same body stands in the yard's parking row, in the
  open lane between the sedan and the muscle car, nose to the fence as the cars are, 5 studs
  the muscle car's way of the middle so its rotor clears the row's lamp post. It is put there
  the moment someone comes by it, when the crew is back from a job and at a session's start,
  and taken away when nobody at base has it. It is scenery: 50 anchored parts, solid to walk
  into, with no seat, no door, no prompt, no tag, no sound, no light and no health, and it is
  not one of the helicopters the game steps, so nothing flies it, shoots it down or blows it
  up, and it can hurt nobody (the yard's rule: nothing new there that can). Seen in the
  agent's window: `chopper unlock` at base and it stood there at once, between the two cars,
  by day; standing at its pilot's door there was no prompt in reach and E did nothing; four
  pistol rounds into it from 7 studs changed nothing; out on a job and back and it was still
  there (with the starter one by the car and the station's on its roof meanwhile); `chopper
  lock` and it was gone. Not tried: a grenade or a burning base car beside it (it has
  nothing that answers either), a second player, a session's very first seconds for a saved
  unlock (Studio has no saves; it is put up again 5 s into a session for that). For the
  owner: it stands in the lane in front of the yard's gate, which never opens; the other
  roomy place is the yellow box in front of the garage doors. `false`: nothing in the yard.
- **The stolen helicopter publishes its health for the health bars (2026-12-14).** Under
  `HELI_STEAL` (`src/shared/Nights/Career.luau`), in `fit`, `hurt` and `explode` of
  `src/server/Nights/Career/Chopper.luau`. The owner, of the bars: "if i shoot at a helicopter,
  it should have hp, just like a car so i can take it down". A helicopter that can be flown
  (the station's and the crew's own, not the one in base camp) carries the tag `HpBar` and a
  number attribute `HpBar`, the share of its 100 hp left, set whenever it loses any (a round,
  a blast, a bump, a hard landing) and 0 when it goes up. It does not carry the car's `CarHP`
  or the `FreeCar` tag, so the car's own bar is not the one it gets. The bar itself is the
  client's `HealthBars`, which is not on this branch: nothing shows here. Seen in the agent's
  window: 1 at the heist's start, 0.7 after 30 hp off it, 0 on the wreck. `false`: no tag, no
  attribute.
- **The police helicopter first comes at tier 4** (`HELI_TIER = 4`, `Career/Helicopter.luau`).
  The owner: "maybe, like level 4, the helicopter appears". It came with the Super SWAT
  (tier 3); now it is called once the response reaches the elite. With no helicopter in the
  air at tier 3 there is none to shoot down first, so the elite roll out once four Super SWAT
  (or heavier) officers are dead (`ELITE_AFTER`, `Career/CopTiers.luau`). `HELI_TIER = 3`:
  it comes with the Super SWAT and the elite again need one shot down, both as they were.
- **At tier 5 the helicopter is a gunship** (`HELI_GUNSHIP = true`, `Career/Helicopter.luau`).
  The owner: "at level 5 the helicopter appears, but maybe it also tries shooting at you, so
  maybe the police copter on the roof is one of the gun variants". From tier 5 the helicopter
  that is called carries a stub wing and a gun pod each side (`build(at, { guns = true })`:
  `GunPodL` and `GunPodR`, each with an Attachment `Muzzle`); a plain one already in the air
  turns away and the gunship is called 4 s later. It does all the spotter does. Its first
  pass is 6 s after it arrives, then one every 9 to 13 s: a tell of 1.6 s (its searchlight
  turns red, two red sight lines from the pods to the ground where the player stands at that
  moment, a red disc there that tightens, a climbing tone; no text), then ten red bolts
  0.12 s apart walked along 16 studs of ground through that mark. The mark does not follow
  the player ("accuracy however doesnt improve among cops": at a walk you are out from under
  it before the first bolt). A bolt takes 4% of max health off a player on foot within 3
  studs of where it lands; no officer, police car, bystander or glass is touched, nobody in a
  seat is fired on, and it holds its fire while anything is between its pods and them.
  Debug: `night career heli gunhere` (one hung in front of you, to look at), `gunship` (one
  called that hunts), `pass`. `false`: the helicopter at every tier is the plain spotter.
- **The helicopter by tier and the station's helicopter on the merged tree (lead,
  2026-12-14).** The two commits above and the first five of the stolen helicopter's
  (`STATION_ROOF`, `HELI_STEAL`) went onto master together. One overlap, in
  `src/shared/Nights/Career.luau`: the flying packs wrap the item table and its order
  (`packItems`, `packOrder`) and the helicopter's key adds to both, so the key now sits
  inside those wrappers, last in the order. The four checks passed (178 files). Seen in the
  lead's window: the helicopter on the station's pad; with the debug key, in the pilot's
  seat, the rotors ran up and four seconds of forward and up took it 432 studs off and 194
  over the ground at 110 studs a second, the panel read "Yours now: by the car next job" and
  the state line "yours to start with", "one stands in base camp"; nine seconds of down
  landed it with the hull at 100, and a real press of E put the test player out and the
  rotors ran down. The gunship hung in front of the test player had both pods and their
  muzzles; called for real with the test player wanted and standing on a lawn it was on
  station 6 s after its call and in 14 s had made one pass of nine bolts, three of which
  caught the test player for 4% each; with the test player 194 studs up in the stolen
  helicopter and not wanted it came, lit nobody and left. The console was clean. Two things
  to know: with both flying packs on page 2 of the hotbar (ten squares) the HELI KEY is
  alone on a third page while you hold it; and `night career dry on` (police rounds counted,
  not felt) does not cover the gunship's bolts. Not tried on the merged tree: the key found
  on foot, a crash, the starter helicopter beside the car on the next job, the one in base
  camp, the health bar over it, a second player.
- **The stolen helicopter is the armed one: two gun pods the pilot fires (2026-12-14).** Switch
  `CHOPPER_GUNS` in `src/shared/Nights/Career.luau` (every number in `Chopper.Guns` there; the
  pods, the fire and the heat in `src/server/Nights/Career/Chopper.luau`, the fire button, the
  aim and what is seen in `src/client/Nights/Career/Chopper.luau`). The owner: "maybe the
  police copter on the roof is one of the gun variants". The helicopter on the station's roof,
  the crew's own beside their car and the one in base camp each carry a pod under either side
  of the cabin: parts `GunPodL` and `GunPodR`, straight under the model, each with an
  Attachment `Muzzle` at its barrels' end (body frame ±4.3, −2.75, −4.7), turned as the body
  is (its look is the nose's). Twelve parts in all (a stub, the pod, a collar and three
  barrels a side), put on in `arm` after `Helicopter.build` returns and only if the body has
  no `GunPodL`. Whoever is at the stick fires them: the left mouse button, a pad's right
  trigger (up and down move to RB and LB on an armed one), a "Fire" button on a touch screen.
  Held, with the rotors up: a volley every 0.08 s, one round from each muzzle (25 rounds a
  second) toward the point the middle of the pilot's view is on, no further than 70° off the
  nose any way (past that the rounds go to the edge of the arc), each up to 2° off its line,
  260 studs. The pilot's view is lifted a fifth of its distance so its middle is clear of
  the helicopter, and a ring marks where the rounds will go (the view's middle; the arc's
  edge if that is past it; what stands between the pods and there, a roof's edge under it).
  A round is the game's own: `Gun.cast` finds what it meets and `Gun.resolve` (now exported,
  one line) lands it with the pod's gun, which has the minigun's numbers, so nothing is taken
  a new way: a creature 0.4 (0.8 in the head), a car, a police car or the police helicopter
  1.6 (0.4 × `Vehicles.Wreck.GunMult`), an officer without plate all he has, a plated one 0.4
  off his plate (0.8 the helmet), a pane broken, a crew mate knocked flat, never the
  helicopter itself or anyone in it. A plated officer's `CopTiers.armor` read the gun in the
  shooter's hands, which for a pilot is whatever they hold: it now takes `Gun.mounted` first
  (set while a pod's round lands), the one line changed there. Heard as gunfire, 560 studs,
  every 0.25 s. Heat: 4 s of fire (100 rounds) and the pods shut with a clunk, 3 s till they
  are cold and open again; a shorter burst cools at the same pace; the panel grows a row
  (GUNS, the heat, "CLICK fire") and says "Guns too hot: cooling". Everyone sees a volley as
  two red streaks, a flash at each muzzle and a spark where a round struck, with the rifle's
  report pitched down. Passengers keep what they had (their click is still the hotbar's). The
  one in base camp has the pods and nothing else: no seat, no attribute, nothing that fires.
  Seen in the agent's window: the pods on all three; 100 rounds in 3.93 s (24.9 a second),
  shut at 3.90 s, open again 3.0 s later, 202 rounds over a 12 s hold; a real left click at
  the stick fired them and did not switch the flashlight in hand, and from a back seat the
  same click switched the flashlight and fired nothing; two patrol officers 105 studs off,
  one round each and both were dead; a tier 3 officer (plate 12) 108 studs off took 4.8 from
  10 rounds and 6.4 from the next 14 (0.4 and 0.8 each) with a flashlight in the pilot's
  hand, and 1.2 from 2 rounds with a pistol in it (the pistol's own round is 2); about 10 to
  14 of 26 rounds a second landed on him at that range; a cruiser 66 studs off went from 100
  to 77.6 on 14 rounds; the police helicopter from 300 to 280.8 on 12; a cultist died inside
  23 rounds; a tier 5 officer (plate 20, the field) 105 studs off went 20, 14, 9.6, 4.4 over
  three 2 s bursts, 68 rounds on him, his field stopping 35 and letting 33 through (15.6
  off his plate); the widest round 71.7° off the nose. The arc was 45° at first: the police
  helicopter holds 50 studs over whoever it is after and about 30 off, 60° up from a
  helicopter it is after, and the pods never bore on it, so it is 70°. Debug: `night career
  chopper guns` (heat, and what the rounds since the last `fire` struck), `chopper "fire
  <secs> [ahead | officer [kind] | head [kind] | car | heli | creature]"` (the server holds
  the trigger, aimed at the nearest of that kind the pods can bear on), `chopper "trigger
  <secs>"` (the pilot's own client holds its fire button: the view's aim). Not tried: a pad
  and a touch screen (the bindings are written, not pressed); a second player (their view of
  the streaks, a crew mate or a passenger in the line of fire); a resident or the teacher
  hit; a pane; a tier 4 officer's second life (it sits in the same `armor` the plate does);
  what the gunfire's noise brings; lag. For the owner: the
  arc (70°), the heat (4 s on, 3 s off) and the lifted view (`View = 0.2`; 0 puts it back)
  are the numbers to try. `false`: no pods on any of them, no fire button, the pilot's view
  and a pad's triggers as they were; `Gun.resolve` and `Gun.mounted` stay, unused.
- **The stolen helicopter's pods are the police gunship's own** (`PODS_AS_GUNSHIP = true`,
  server `Career/Chopper.luau`; lead, 2026-12-14). The owner: "maybe the police copter on the
  roof is one of the gun variants". The armed helicopter above was built with its own pods
  under the belly, before the tier 5 gunship's body was on the same tree. Now its body is
  asked for with the gunship's (`Helicopter.build(at, { guns = true })`: a stub wing each
  side, the pod at its end, the red lens, unlit till it is flown), so the one you steal looks
  like the one that hunts you; the pilot's guns read `GunPodL`, `GunPodR` and each `Muzzle`
  as before, and every number of the guns is unchanged. Seen in the lead's window: the
  station's helicopter with two pods of the gunship's size, two stub wings and none of the
  belly's parts; two seconds of the trigger in the air gave 50 rounds (24.8 a second) as two
  red streaks from the wings' pods, with the aim ring and the GUNS row on the panel; aimed at
  an officer 88 degrees off the nose the rounds went to the arc's edge, 71.5 degrees; the
  console was clean. Not tried: a hit on an officer, a car or the police helicopter from
  these pods (the muzzles sit 2 studs further out each side than the belly's), a real click,
  the starter helicopter and the one in base camp, a second player. `false`: the belly pods,
  as they were first built.
- **The arsenal: a player's own of the police's top-tier weapons, on a third hotbar page**
  (`ARSENAL = true`, `src/shared/Nights/Career.luau`; the work is server and client
  `Career/Arsenal.luau`; 2026-12-14). The owner: "also all the new cop weapons we just added,
  the player should be able to unlock and use them also, so lowkey, we might ahve a page 3
  haha". Read as: bought on the base computer like any weapon, a tester has all nine from the
  start, and they are the hotbar's third page. Each gun is a row of numbers (`ARSENAL_GUNS`)
  that goes in through the game's own paths: sold on the WEAPONS page, owned through the
  existing `Gear` record and the grenade through `Career.Counts` (no key added, renamed or
  dropped in `src/server/Data.luau`), brought or left by its "Bring tonight" box. Ammunition
  is the minigun's kind: a cell of its own, full again at each job's start, nothing to buy.
  The gun in the hand is the police's own model of it (`Armed.model`), and its shots are
  drawn by the clients' code for the police's. An empty cell is the dry click's sound and
  nothing else. The nine, with the store's price:
  Tesla gun $4,000 (0.6 s charge, five bolts over 40 degrees either side to 55 studs, 4 a
  cell, 24 a job; a person is floored, a creature staggers);
  prism laser $3,200 (an 18-stud beam that breaks into six rays of 45; 8 a cell, 64 a job);
  plasma caster $3,600 (three green bolts a volley to 105 studs, 6-stud bursts; 4 a cell, 40
  a job);
  electric lance $2,600 (9 studs' reach, 0.25 s charge; 10 a cell, 100 a job; a person is
  floored);
  rocket launcher $5,500 (one loaded, 3.2 s to load, 8 a job, 285 studs);
  plasma bomb launcher $9,000 (2.5 s charge, where the police's is 5, and moving more than 5
  studs calls the charge off and gives the bomb back; 6 s to load, 3 a job; a 26-stud blast
  and green fire to 38);
  laser minigun $4,800 (two bolts every 0.07 s after 0.6 s of spin, 800 a job, 200 studs;
  about one bolt in eight burns for 1.5 s);
  laser auto rifle $2,400 (a bolt every 0.11 s held, 40 a cell, 400 a job, 260 studs);
  plasma grenades $600 for two, four at most (the GEAR page, after the molotovs; twice the
  grenade's blast). The Tesla gun and the lance do not touch crewmates; a blast (rocket,
  bomb, plasma grenade) hurts whoever is in it, the thrower too, as the grenade does.
  **The hotbar**: the arsenal's items go after everything else in the night's order, so a
  tester's twenty squares come first and the nine are page 3; an item whose id starts `Key_`
  at the end of the order stays behind them, so the HELI KEY is square 0 of page 3 while it
  is carried and no longer a page of its own. Nothing in `UI/Hotbar.luau` changed. Measured
  in the agent's window against a tier 3 officer (plate 12): Tesla 1 each and floored (four
  standing together), prism 1 a ray (6 at 25 studs, 3 up close with the whole beam), caster
  3 a burst, lance 5 and floored, laser minigun 1 a tick, laser rifle 1.25 a bolt, a rocket
  8 close and 3 far by the plate's blast rule, one bomb 3 to 11.25 each on eight. Against
  the police helicopter's 300: rifle 5, minigun 4 a tick, Tesla 12, prism 24, a caster
  volley 60, a rocket 150. A tier 5 unit was cleanly measured only for the laser rifle (1.25
  a bolt when the field lets it through). The player's own bomb at 23 studs killed the test
  player. Debug: `night career arsenal` (what is yours, each cell, what was fired and what
  it struck), `give`, `cells`, `numbers`, `near`, `fires`, and `"fire <id> [officer | person
  | creature | car | copcar | heli] [studs]"`. Not tried: a pad or a phone, a second player
  (what a crewmate sees and takes), saving across sessions, the crimes and noise these make
  (they ride the existing paths), the plasma grenade against anything. `false`: no row, no
  store line, nothing in any kit or on any hotbar, the part `Career/Arsenal` is not loaded.
- **The arsenal's casings dressed for the hand** (`ARSENAL_DRESS = true`,
  `src/shared/Nights/Career.luau`). A look, its own commit: rounded tops, a ribbed rail,
  small lights, and red bars between the laser minigun's fins, on the model a player holds.
  `false`: the police's model exactly.
- **The arsenal on the merged tree (lead, 2026-12-14).** The eleven commits went onto master
  without a conflict (the lines they share with the helicopter's pods, `Gun.resolve` and
  `Gun.mounted`, were written the same on both sides); the four checks passed (180 files).
  Seen in the lead's window: a fresh tester had all eight guns with full cells and four
  plasma grenades; page 3 of 3 was PLASMA, TESLA, PRISM, CASTER, LANCE, ROCKET, P-BOMB,
  L-MINIGUN, L-RIFLE, and with the helicopter's key on the test player HELI KEY was square
  0 of the same page; key 9 and two seconds of the real trigger put out 18 red bolts (40
  down to 22 in the cell). Against a tier 3 officer one rifle bolt left his bar at 0.895
  (1.25 of 12) and then, with the rifle still in the hand, one lance strike took 5 (to
  0.48): the plate reads the weapon that struck, not the one held (`Gun.mounted` through
  `CopTiers.armor`, which the agent's branch could not try). The Tesla gun, the prism laser,
  the caster, the laser minigun and the rocket launcher each fired at an officer with no
  script error. Not tried on the merged tree: the bomb launcher, the plasma grenade, the
  store, a second player. The console's only complaints were two store assets that fail to
  load (`203785492`, `1961206238`), which it also printed before these commits.
- **Tiers 3 and 4 keep moving** (`HEAVY_MOBILE = true`, `Career/CopTiers.luau`; 2026-12-14).
  The owner: "cops level 3 and above shouldnt just be standing by shooting you, they should
  be moving around or have combat strategies as they know you're hostile and they want to
  make it harder for themselves to get attacked by you or get killed as a group and they
  ideally want to flank you and whatever else". What the Super SWAT and the elite now do:
  the pinners (minigun, napalm) weave about their place, 13 degrees either side over 7 s and
  5 studs nearer and further, and fire on the move; they still duck behind cover between
  volleys (1.8 s) and come out where the weave has got to. A flanker who is round keeps
  sweeping from your side to your back (160 degrees round) and back. No two of a unit come
  within 9 studs of each other ("get killed as a group"). An officer with a player's live
  grenade within 15 studs runs from it (the elite only once one of them has had his chance
  to throw it back). At 35% of his plate an officer falls back 16 studs for 6 s, once, still
  firing. One who has lost sight of you goes in to where you were and circles it (7 studs
  off, 3 s) and does not wait at his place. One walking at something he cannot pass for
  1.2 s steps 6 studs round it. Tiers 3 to 5 walk at once out of the truck, where they stood
  2 to 3 s beside it. Not changed: the flamethrower stands for the 2.1 s of his spray; aim,
  rate of fire and damage ("accuracy however doesnt improve among cops"); tier 5, which
  already moved in rings, its launcher officers far off by the owner's word. Measured in the
  agent's window over 90 s a run, the longest any pursuing officer stayed within 2 studs of
  one spot: tier 3 against a standing player 52 to 74 s before and 2.9 s after, against a
  walking one 11.0 and 2.2; tier 4 standing 11 to 44 s and 2.4, walking 8.8 and 2.0. A
  minigun officer walked 129 to 162 studs in 90 s before and 631 to 654 after. Rounds landed
  a second stayed where they were (tier 3: 0.43 to 0.49 before, 0.37 after; tier 4: 0.31 to
  0.38 and 0.26). Two grenades at an officer's feet: "officers ran from them 26 ticks"; one
  shot down to 4 of 12 was 17 studs off and 32 studs off 1.5 s later. Not seen live there:
  the elite waiting for a thrown-back grenade before running. `false`: the tactics as they
  were.
- **`night career dry on` covers the gunship's bolts** (no switch: the debug hook only).
  Police rounds counted, not felt, now includes them: in the agent's window 30 bolts, 12 on
  the test player, no health lost; with it off the next pass's four took 4% each.
- **Tiers 3 and 4 moving, on the merged tree (lead, 2026-12-14).** Both commits went onto
  master without a conflict; the four checks passed (180 files). Seen in the lead's window
  with a tier 3 unit after a standing test player, sampled every half second for 24 s: the
  four officers walked 181, 157, 144 and 127 studs, and the longest any of them stayed
  within 2 studs of one spot was 2.0 s (the others 0.5, 1.0 and 1.5); `tierstats` over 77 s
  read 279 rounds, 16 landed (0.21 a second), "officers who stepped round something 2",
  six sprays; the console had no script error. Not tried on the merged tree: tier 4, a
  grenade at their feet, the fall-back, the switch off.
- **How long a lone player on foot lasts against each tier (the agent's trials, for the
  owner to weigh).** Walking a 16-stud circle (no sprint), 100 hp, timed from the unit's
  first attack: tier 1: 1.1, 3.3 and 4.2 s; tier 2: 1.6 and 6.3 s; tier 3: 3.9, 4.0 and
  8.6 s; tier 4: 2.5, 8.5 and 9.3 s; tier 5: 7.4, 9.2 and 10.4 s. Two or three trials each.
  It is the wound rule that ends it, the same at every tier (`Wounds.luau`: the first police
  round wounds to 35%, a lone player's second kills; `BASE.Police 0.30`), not anything a
  tier adds; sprinting cuts a round's chance by 30%, which the walking test player did not
  have. Nothing was tuned.
- **Open ends from the police tiers, not acted on.** `Career/CopTiers.luau` has 195 of
  Luau's 200 top-level locals: the next additions there need a table or a new module. Tiers
  1 and 2 still stand 2 to 3 s beside their car after getting out (the humanoid's
  `FallingDown` state). Under `POLICE_NO_SELF_HARM` a police car's wreck no longer kills the
  officers round it. Never run live in the off position: `ELITE_TIER`, `TESLA`, `PLASMA`,
  `PRISM_TIER`, `PRISM_FIELD`, `HEAVY_NO_ARREST`, `POLICE_NO_SELF_HARM`, `TIER_RESET`,
  `PRISM_ROCKET`, `PRISM_BOMB`, `LASER_MINIGUN`, `LASER_RIFLE`, `LASER_RED`, `HELI_GUNSHIP`,
  `HELI_TIER = 3`. The police's rotor loop, electric crack, coil whine, laser zap, rocket
  motor, energy blast and gunship gun are stand-in sounds.
- **Playtesting, the arsenal's guns never run out and never reload** (`ARSENAL_ENDLESS =
  true`, beside `Config.endless` in `src/shared/Config.luau`; lead, 2026-12-14). The owner:
  "give me infinite ammo for each of the new guns", then "i also dont want a reload for the
  guns". The rule that already made a tester's pistol endless (`Config.endless`: the player
  attribute `TestAmmo`, set for anyone in Studio and the game's owner) now also covers a gun
  with an `Arsenal` row, so `Config.magRounds` gives it no magazine: no cell to change, no
  load between rockets or bombs, a shot every `Cooldown` (and `Charge`). A player who is not
  a tester keeps the cells, the per-job totals and the reloads. Seen in the lead's window:
  page 3 read TESLA, PRISM, CASTER, LANCE, ROCKET, P-BOMB, L-MINIGUN and L-RIFLE each with
  the endless mark; five seconds of the real trigger on the laser rifle gave 43 bolts with
  no pause (its cell holds 40); four seconds on the rocket launcher gave four rockets, one a
  second, where it took 3.2 s to load each; two bombs left the bomb launcher with only its
  charge and cooldown between them; every cell's count was untouched and the console was
  clean. Not changed: the plasma grenades are counted as the other grenades are (4), the
  minigun keeps its belt of 1200, and the hint lines still say "R: change the cell". Not
  tried: the Tesla gun, the prism laser, the caster, the lance and the laser minigun under
  the real trigger with the switch on; a player who is not a tester. `false`: the arsenal's
  guns keep to their cells, as they did.
- **The arsenal's guns fire twice as fast** (`ARSENAL_RATE = 2`, after the rows of
  `ARSENAL_GUNS` in `src/shared/Nights/Career.luau`; lead, 2026-12-14). The owner: "also
  ideally, we want the fire rate up on these". Every row's `Cooldown`, `Hold` (the button
  held down) and `Charge` are divided by it; the laser minigun, which already fires a tick
  every 0.07 s, puts out that many times the bolts a tick (`Pellets` 2 to 4). Its 0.6 s
  spin-up and what a shot does are as they were, and the police's own of these weapons have
  their own numbers. Now: Tesla gun a discharge every 0.75 s after 0.3 s of charge (1.5 and
  0.6), prism laser 0.3 s (0.6), caster a volley every 0.55 s (1.1), lance 0.45 s after
  0.125 s (0.9 and 0.25), rocket launcher 0.5 s (1), bomb launcher 1.6 s after 1.25 s of
  charge (3.2 and 2.5), laser rifle 0.055 s (0.11). For everyone, not only testers; a player
  who is not one spends his cells that much sooner. Measured in the lead's window with the
  real trigger held 4 s each (endless ammunition on): laser rifle 60 bolts (15 a second; it
  was 9), rockets 8, Tesla 6 discharges, prism 14 shots (84 rays), caster 8 volleys (24
  bursts), lance 9 strikes, laser minigun 168 bolts; the bomb launcher held 5 s charged,
  threw and set off 4 bombs; the console was clean. Not tried: any of them against a target
  at the new rate, the weight of 15 to 40 shots a second from several players at once. `1`:
  every rate as it was first built (the numbers in the rows).
- **The plasma bomb launcher charges on the move** (`BOMB_CHARGE_MOVING = true`,
  `src/shared/Nights/Career.luau`; lead, 2026-12-14). The owner: "also i should be able to
  charge the plasma bomb while i move, assuming i cant now". It could not: 5 studs from where
  the charge began called it off and gave the bomb back (the row's `ChargeLeash`). With the
  switch on the row has no leash, its store line and hint no longer say to stand still, the
  green round you goes with you (the charge's stand-in keeps its root on the player's, and
  client `Career/Energy`'s `bombCharge` keeps the dome round that root; an officer's stays
  where he stands, as before), and the bomb leaves from where you are, at where you look, as
  the charge ends. Seen in the lead's window: one click while walking, the test player 32
  studs on by the end, read "PlasmaBomb charges 1, plasma bombs 1, plasma bombs gone off 1"
  and no charge called off; the picture mid-charge is green all round the moving player; the
  console was clean. Not tried: charging in a car, on the scooter or in the air with a pack,
  a second player's view of it, the switch off. `false`: 5 studs and it is called off, the
  bomb kept, as it was first built.
- **The plasma bomb launcher charges only while the button is held** (`BOMB_CHARGE_HOLD =
  true`, `src/shared/Nights/Career.luau`; lead, 2026-12-14). The owner: "when you're
  preaparing to shoot the plasma bomb launcher, you should have to hold the click, and if
  you release before then, the attack doesnt launch, it just stops". The row carries
  `ChargeHold`; while such a charge runs the client watches the use button (the mouse, a
  pad's trigger, the touch button) and, let go more than 0.05 s before the end, tells the
  server, which calls the charge off: the green goes out on every screen, no bomb, the bomb
  kept (to one who is not a tester: back in the cell). Held through, the bomb is thrown as
  before; held on, the next charge starts at the gun's cooldown. The hint reads "Hold
  click: charge, on the move if you like, then a bomb where you look · let go early: called
  off". Seen in the lead's window (the charge is 1.25 s): a tap: one charge, called off, no
  bomb; held 0.8 s: called off, no bomb; held 1.5 s: one bomb; held 4.5 s: three charges,
  three bombs; the console was clean. To know: the click's cooldown (1.6 s) still counts
  from the click, so a charge called off cannot be begun again before that. Not tried: a
  pad or a phone, a second player's view of the green going out, the switch off. `false`:
  one click charges and throws by itself, as it was.
- **A player's grenade, rocket and plasma bomb tear houses apart** (`GRENADES_DEMOLISH =
  true`, `src/server/Nights/Career/Grenades.luau`; lead, 2026-12-14). The owner: "also the
  grenades should explode houses and stuff like furniture", then "the plasma bomb launcher
  can also destroy houses" and "the rocket launcher should destroy houses". Till now only
  the fireball, the fire staff, the axe and a car broke a building; a grenade's blast broke
  glass and safes and left the walls standing. `Grenades.explode` takes `opts.demolish`
  and calls `Demolish.blast` there: walls to pieces, furniture flung, doors off their
  hinges, boards off with the wall they are on (a grenade left boards alone before), what
  is left hanging coming down, all of it back at 7 AM. The numbers are `WRECK` beside the
  switch: 10 studs round a hand grenade and 70 parts at the most; a wider blast
  (`opts.scale`) that many times more of both, up to a fireball's 20 studs and 110 parts;
  everyone's blasts together 240 parts a second and 180 at once (the fireball's own
  budget), a blast with fewer than 8 left of that tearing nothing. Who passes it: the hand
  grenade, and server `Career/Arsenal`'s plasma grenade, rocket and plasma bomb. Who does
  not: the police's own blasts (`opts.police`), a car, a pump or a helicopter going up
  (the fireball and the pump still tear at buildings their own way). New debug: `career
  grenade throw` (one thrown the way you face, the request's own path: the bridge has no
  mouse button to let go of), and `career grenade boom` now says how many parts it tore.
  Seen in the lead's window: a blast set off at a small house's front wall tore 50 parts
  loose (at the first cap of 50): the wall between the windows in pieces, the porch down,
  the fridge, the TV stand and the coffee table flung, the front door off (picture); a
  hand grenade really thrown went in through the window and off inside: 12 wall pieces
  (3 to rubble), the counter, the stove and the wall cabinet out on the lawn, the porch
  roof down (picture), grenades 9 to 8; one rocket from 49 studs took the front off a
  two-storey house on both floors: 20 wall pieces, the porch, the dresser, the counter,
  17 windows (picture); one plasma bomb from 42 studs: 19 wall pieces, the bed, the
  toilet, the vanity, the counter; eight rockets in a 4 s hold at the big house: seven
  more blasts, 336 parts moved, never more than 30 in the air when read, the server at
  18.2 ms a frame over those 9 s (worst 59 ms, 3 frames over 50 ms); the console was clean
  throughout. Not tried: the plasma grenade (its throw needs the mouse let go; its call is
  the same one line), a second player, the morning's putting back after a grenade, the
  switch off. `false`: a blast leaves the building standing, as it did.
- **A rocket's blast is twice a hand grenade's** (`ROCKET_BLAST = 2`,
  `src/shared/Nights/Career.luau`; lead, 2026-12-14). The owner: "also the rocket launcher
  should destroy houses and have a bigger aoe attack, otherwise it's just a glorified
  grenade". The row's `BlastScale` was 1.25. At 2 every reach of the blast doubles on a
  hand grenade's: creatures within 28 studs, people dead within 14 and knocked flat within
  28, glass within 32, and the one who fired it within 24 of it; and with the entry above
  it gets the widest share of a building (20 studs, 110 parts). The store line reads "a
  blast twice as wide as a grenade's that takes the wall with it" and the hint "keep well
  back". Seen in the lead's window in the checks above (the test player, 49 studs off,
  took nothing). Not tried: its blast on creatures or officers at the new size, or on the
  one who fired it close in. `1.25`: as it was.
- **The police's grenades, rocket and plasma bomb tear houses apart too** (`POLICE_DEMOLISH =
  true`, `src/server/Nights/Career/Grenades.luau`, under `GRENADES_DEMOLISH`; lead,
  2026-12-14). Offered the police's grenades wrecking the house you hide in, the owner:
  "great idea, high level cops can blow up your hiding spots haha". Every blast of the
  police's own goes through `CopTiers.blast` (`opts.police`): a tier 3 grenadier's grenade,
  tier 4's plasma grenade, a tier 5 officer's grenade thrown back, and the Prism unit's
  rocket and plasma bomb. With the switch on such a blast calls `Demolish.blast` as a
  player's does, the same share for its width (a plain grenade 10 studs and 70 parts, the
  plasma grenade and the bomb 20 studs and 110), out of a budget of the police's own
  (`WRECK.police`, 120 parts a second and at once) so theirs never eats into the
  players'. It is still nobody's blast: no officer hurt, nobody called. Their helicopter
  coming down is left out (`Career/Helicopter` passes `demolish = false`: a thing going
  up, as a car is). Seen in the lead's window: the police grenade's blast set off 8 studs
  from the test player inside a small house (`career nade "plain 8"`): 8 wall pieces (3 to
  rubble), the armchair, the counter, the bed, the nightstand and the front door, nothing
  left standing within 10 studs; then a real tier 3 unit against the test player stood
  inside another house for 160 s: its grenadier threw one grenade, which came down in the
  yard and took two pieces of trim and a yard sofa (17 to 26 studs from the test player);
  the console was clean. To know: in those 160 s the grenadier threw once, so against
  someone out of sight indoors the police's grenades are rare; that is how they throw,
  unchanged. Not tried: tier 4's plasma grenade thrown for real, tier 5's rocket and bomb
  on a house, the switch off. `false`: the police's blasts leave buildings standing, as
  they did.
- **The arsenal's shots break up** (`ARSENAL_SPLIT = true`, `src/shared/Nights/Career.luau`;
  the arsenal agent, merged by the lead, 2026-12-14). The owner: "also it'd be cool of the
  plasma guns when shot split into smaller parts or something crazy, or lasers split into
  multiple other beams". Server `Career/ArsenalSplit` (new) is handed each shot where it
  ends, by the code its parent lands through; the numbers are `ARSENAL_SPLITS` in the
  shared file. What breaks into what: the prism laser's every ray into 2 beams of 20
  studs; the plasma caster's every bolt into 4 shards that fly 10 to 14 studs; the plasma
  bomb into a ring of 6 bomblets that arc out 14 to 18 studs and go off 0.85 to 1.25 s
  later as smaller green blasts (8 studs to a player, no fire after them); the plasma
  grenade into 4 charges the same way (its blast is now one function, `plasmaBlast`); the
  Tesla gun's every bolt into 3 arcs of 18 studs to what stands near where it struck. A
  fragment's row is its parent's with `Fragment = true` and a share of the damage. Every
  bomblet and charge is a blast of the player's own, so it tears at buildings too
  (`GRENADES_DEMOLISH`, out of the same budget). The agent's numbers, in its own window:
  one fragment takes 0.5 (prism), 1 (caster shard, Tesla arc) off a creature or a tier 3
  officer's plate; a bomblet takes 8 off plate within 8 studs; a prism shot at four tier 3
  officers took 9 points in all against 6 with the switch off, a caster volley 29 against
  23, a bomb at eight officers 3 to 10 each; a bomblet 5 studs from the thrower took 13%
  of health and knocked them flat, at 9.5 studs nothing; held 5 s, the server's own time
  a frame stayed under 0.9 ms for every weapon (0.36 idle), and no beam or ribbon was
  dropped at the pools' caps (120 beams, 1800 ribbons). Seen in the lead's window on the
  merged tree: one bomb read "plasma bomblets 6, plasma bombs gone off 7" and the ring's
  streaks show leaving the blast (picture); 2 s holds read prism 7 shots, 42 rays, 40
  fragments; caster 4 volleys, 48 shards; Tesla 3 discharges, 63 arcs, 19 side bolts; the
  bomb's held charge still worked (a second charge begun and called off when the button
  came up); the console was clean. To know (the agent's): a blast has no size to cars,
  pumps or the helicopter, so a bomblet is a whole grenade to a car within 9 studs; arcs
  floor people as bolts do; residents and officers without plate die of a fragment as of
  any round. Not tried: a second player, fragments on glass, the helicopter, pumps or
  residents, the thrower running into the bomblets' ring. `false`: every shot lands as one,
  as it did.
- **The laser rifle and the laser minigun do not split** (`SPLIT_LASERS = false`, beside
  `ARSENAL_SPLIT`; the arsenal agent, 2026-12-14). They did at first (3 and 2 red beams a
  bolt). The owner: "also the lasers like the laser rifle and machine gun, those shouldnt
  split on impact, everything else is fine though". The fork code is kept behind the
  switch. Seen in the lead's window on the merged tree: 2 s holds read "LaserMinigun bolts
  72, LaserRifle bolts 30" and no laser fragments. `true`: they fork again.
- **The Tesla gun gone wild** (`TESLA_WILD = true`, `src/shared/Nights/Career.luau`,
  numbers `TESLA_WILDER`; the arsenal agent, 2026-12-14). The owner: "the tesla coil gun
  should also go crazier and have longer range and break apart into multiple parts like
  the caster as well". Range 110 studs (was 55), 7 bolts a discharge (5) over a 56 degree
  fan (40), each up to 15 degrees off its even place and kinked in 6 stretches (3); about
  8 short side bolts a discharge off the kinks; a muzzle flash and crack 1.7 times an
  officer's; and, with `ARSENAL_SPLIT`, the 3 arcs a bolt above. Still one strike a target
  a discharge. Drawn by a new client module, `Career/ArsenalTesla`. The agent's numbers:
  one discharge at a cluster of creatures 25 to 34 studs off struck 15 of 15 and 10 of 10
  (5 of 8 with both switches off); eight tier 3 officers standing together all struck (3
  by bolts, 5 by arcs). Seen in the lead's window: the discharge fills the view ahead with
  kinked white bolts (picture). Not tried: a strike beyond 55 studs, the switch on with
  the split off or the reverse. `false`: 55 studs, 5 bolts, as it was.
- **The Tesla gun taps bolts and charges its discharge** (`TESLA_TAP = true`,
  `src/shared/Nights/Career.luau`, numbers `TESLA_TAPS`; lead, 2026-12-14). The owner: "also
  the tesla gun should shoot lighting bolts regularly and faster, but if charged, by holding
  the click and releasing it, then it releases the multi-shot one like we have now". Till
  now every click charged a beat (0.3 s) and threw the whole discharge, and a held button
  repeated it every 0.75 s. Now: a click throws one bolt down your aim at once (the row's
  `Tap` laid over it and run through the same `tesla`: 1 bolt, 1.5 degrees of scatter, 5
  stretches with gentle knees so it gets where it is aimed, a side bolt off a knee 3 times
  in 10, its 3 arcs where it strikes, a smaller flash, crack and kick), as fast as you
  click down to 0.2 s apart. Keep the button down after the click and, 0.18 s on, the
  client tells the server (`hold`): the coil's blue builds for everyone over the rest of
  `ChargeUp` (0.8 s) and stands full. Let go once it is full and the client asks for the
  discharge (`burst`, with where you are looking then): the whole wild one, as it was; let
  go sooner (`release`) and the blue goes out with nothing more. Held, it does not repeat
  (`Hold = math.huge`): the hold is the charge. The server holds a discharge to 0.8 s after
  the click that began it, less 0.15 s for the wire, with the gun still in hand. To one
  who is not a tester the cell is 12 bolts now (4 discharges before) and 72 a job (24),
  and a discharge takes 3 more than the click's own one (`Gun.spend`, new in
  `src/server/Gun.luau`); short of them it clicks dry. Seen in the lead's window: taps
  read one "tesla bolts" each (5 of 5 when read one at a time) and no discharge; held
  0.4 s: one bolt, no discharge; held 1.2 s: one bolt and "tesla discharges held for 1";
  held 3 s: one bolt and one discharge at the letting go, none while held; the picture
  mid-hold has the coil white-blue and the truck beside the test player lit blue; the
  console was clean. To know: every bolt floors a person as a discharge's does, so tapped
  at one target it holds them down. Not tried: a real mouse or a pad, the cell's counting
  for one who is not a tester (the lead's test player has endless cells), a second
  player's view of the glow, the brawl, the switch off. `false`: every click charges and
  throws the whole discharge and a held button repeats it, as it was.
- **Town brawl: the crew against each other in the empty town** (`PVP = true`,
  `src/shared/Nights/Career.luau`, numbers `BRAWL`; the PvP agent, merged by the lead,
  2026-12-14). The owner: "also it'd be funny to add a pvp mode, where players can just
  fight each other on the town map", "in pvp mode, each player will have access to all the
  weapons and stuff, each with infinite ammo", "i also dont want a reload for the guns".
  A second card on the truck's job board, TOWN BRAWL / START THE BRAWL, takes the party to
  the same town with nothing in it (`Shared.Brawl.Skip`: no loot, residents, party,
  guards, cameras, police, parked cars, station helicopter, ATM or creatures; the teacher
  put away; the store computer shut). Server `Career/Brawl` (new) and client
  `Career/Brawl` (new). A free-for-all: health 100, every hit through one function and one
  table (`BRAWL.Hit`, `BRAWL.Blast`); under 1 health you lie limp 5 s, the kill goes to
  whoever did it, and you are back at a spawn point no living rival can see, protected 3 s
  or till you attack. Everyone is lent every gun, tool, pack and bottle at its cap for the
  brawl (the save record held and every attribute put back after; nothing saved, no
  money, no night counted), every gun endless with no magazine and no reload (one early
  `return true` in `Config.endless` on the player attribute `Brawl`). Rivals carry the
  `HpBar` tag. It ends at the kill count or at 7 AM with one line on the fade. With the
  switch off the board has one card and server `Career/Brawl` is not loaded. The agent's
  checks, in its own window with a stand-in rival: the town's counts in a brawl all 0 and
  all back in the next ordinary job of the same session; a kill, the 5 s on the ground,
  the return 982 to 1446 studs from the rival, the 3 s of protection; both endings; the
  loan and the save record unchanged after; its table of what each weapon takes is in
  commit `c06c384`'s body. Seen in the lead's window on the merged tree: a brawl started
  from the debug hook with 87 spawn points, the scoreboard (picture), a kill on the
  stand-in counted, then an ordinary job in the same session with 5 police cars, 481
  pieces of loot and 24 creatures back and no `Brawl` attribute left; the console was
  clean. Not tried by anyone: a second real player (bodies as others see them, several
  rows of the scoreboard, late joiners, leaving mid-brawl), the engine's own click on the
  card's arrows, pack and scooter rams. To know: an input the agent did not send moved its
  test player in two of its sessions (unexplained).
- **The brawl's scoreboard** (`BRAWL_BOARD = true`, `src/client/Nights/Career/Brawl.luau`;
  the PvP agent, 2026-12-14). Top left: TOWN BRAWL, the count, each fighter's kills and
  deaths, the leader marked gold, your own row lighter, and HEALTH n, PROTECTED or DOWN n
  under it. No popup text. `false`: no scoreboard, the brawl unchanged.
- **The host picks the brawl's count** (`Shared.Brawl.Targets`, the same file; the PvP
  agent, 2026-12-14). The owner: "also in the brawl mode, you should be able to choose
  best of how many wins". The brawl counts kills, so the card has FIRST TO 3 / 5 / 10 /
  15 / 20 / 30 (10 to begin with) with an arrow each side; only the host's choice counts,
  anything off the list is 10, and it cannot change mid-match. The scoreboard shows it.
  The agent's checks: both ends of the list, 7 and 999 asked for (10), a first-to-3 and a
  first-to-15 played to the end. `nil`: no chooser, always first to 10.
- **In a brawl a fragment takes its share** (lead, 2026-12-14, on the merged tree). With
  the arsenal's split shots and the Tesla gun's click merged beside the brawl, a fragment
  hit a rival as hard as its parent and a bomblet as a whole plasma bomb. Now a fragment's
  hit and a shard's burst are its row's `Share` of the weapon's (`Brawl.shot`,
  `Brawl.splash`'s new last argument), a bomblet and a cluster charge have their own rows
  in `BRAWL.Blast` (60 and 50 at the middle, nothing at the rim), and the Tesla gun's one
  bolt for a click is `BRAWL.Tap` (half) of a discharge's 34. Seen in the lead's window on
  the stand-in: one Tesla click 100 to 83; a bomblet's blast 2 studs off 83 to 23; a
  cluster charge's then felled it. Not tried: a shard's burst or a prism fragment on a
  rival, the held discharge in a brawl.
- **A countdown over whoever is knocked out** (`KO_TIMERS = true`,
  `src/client/WakeTimers.luau`; lead, 2026-12-14, commit `01c49a5`). The owner: "when an
  npc is knocked out, there should be a timer like number count down of when they'll wake
  back up". `src/server/Bystanders.luau` marks anyone out cold for 3 s or more
  (`WAKE_SHOWN`) with the tag `WakeTimer` and the attributes `WakeAt` (the server's clock)
  and `WakeFor`, where it schedules the getting-up, and takes them off when they stir or
  are killed; that covers residents, clerks and guards (15 s) and an elite officer's 4 s
  between his two lives. A first bat blow (2 s) and an ordinary officer's stagger (1.4 to
  1.8 s) show nothing. The client draws the whole seconds left over the body with a thin
  line that runs out, white, then amber and red in the last 3 s; walls hide it, as they do
  the health bars. Debug: `career residents ko` and `career residents shove`. Seen in the
  lead's window: 15 of 15 on the server and "15" on screen, down through 3 (amber) and 1
  (red), gone at 0 with the resident up; a shove showed none (picture). Not tried: a guard,
  a clerk or an elite officer (expected from the code, which they share, not seen), a
  second player's view, someone shot while out, a tied person coming round.
  `false`: no countdown.
- **The Tesla gun's held discharge grows out of the muzzle** (`TESLA_GROW = true` and
  `TESLA_GROWS = 300` studs a second, `src/shared/Nights/Career.luau`; lead, 2026-12-14,
  commit `2cac130`). The owner: "when you charge the tesla gun like click hold, the
  electric burst should be increasing as from the point its shot, so like it spreads out
  from where it was fired". Read as: the lightning starts at the coil and spreads outward
  instead of all of it appearing at once. The server sends the row's `Grow` with the
  discharge and with its fork arcs; `src/client/Nights/Career/ArsenalTesla.luau` shows a
  piece of lightning once the front has reached it, makes the bolts up to 1.9 times wider
  at 110 studs, strikes the part already out again every 0.09 s, and ends with one whole
  strike that fades. A discharge that reaches 110 studs takes about 0.37 s to be all out.
  What it strikes is struck at once, as before; a click's single bolt is whole at once.
  Debug: workspace attribute `ArsenalTeslaSlow`. Seen in the lead's window: lit ribbons a
  frame rising 29 to 910 over about 27 frames, 986 made, none dropped at the 1800 cap,
  32 ms of drawing in 55 render steps, slow-motion pictures of the fan part-way out.
  Not tried: a real mouse, a second player's view, the brawl, the switch off. `false`:
  the whole discharge seen at once, as it was.
- **The testing switches** (`src/shared/Config.luau`; the economy agent, 2026-12-14,
  commit `5e0337b`). The owner: "add a flag for our testing here, that gives us
  everything unlocked with infinite ammo, and then a flag that gives us 100k in money,
  and then a flag that starts the game normally, which is the toggle with the everything
  unlocked". `Config.TestUnlock = true`: a tester has everything, endless ammo, no
  reloads; `false` starts the game normally for a tester too. `Config.TestCoins = 100000`
  (was 10000): a tester's coins at the least; `0` is off. `Config.TestFresh = true` (new):
  with `TestUnlock` off a Studio session is a brand-new player's and the tester's real
  record is neither read nor written. To play a normal start: `TestUnlock = false` and
  `TestCoins = 0`, then Play. Committed as `true` / `100000`: the owner is testing with
  everything on.
- **A normal start: the flashlight and $200** (`Config.BareStart = true`,
  `Config.StartingCoins`, the same file; the economy agent, commit `5b86502`). The owner:
  "when a player starts, they really only have the flashlight and 200 bucks, so they can
  buy a bat". A new player has the flashlight and $200; the bat is $150 at the truck's
  computer. "No bat" is the record's existing `Career.Lost.Bat`, so no key was added, and
  a record that exists keeps its bat and its coins. `false`: $60, the flashlight and the
  bat, as before.
- **The price ladder** (`Economy.PRICES = true`, `src/shared/Economy.luau`, new; the
  economy agent, commit `461354a`). The owner: "the energy weapons are the most expensive
  along with the jetpack, helicopter backpack, pure oxygen, fire staff, napalm, minigun,
  and whatever else ... the axe should also be a bit pricey ... we want to make players
  really grind for the good stuff". Every price is one table in that file, laid over the
  rows at load; each row keeps its old number as `Was` / `was`. Set against what a job
  pays, counted from the loot in two towns (about $110,000 of loot in a town): about
  $1,500 for a new player, $6,000 mid game, $25,000 geared; these are sums, not played.
  Guns: pistol 1,200, AK-47 7,500, flamethrower 9,000, napalm 30,000, fire staff 40,000,
  minigun 45,000, laser rifle 48,000, lance 52,000, prism 64,000, caster 72,000, Tesla
  80,000, laser minigun 96,000, rocket 110,000, plasma bomb 180,000. Gear: bat 150,
  crowbar 400, lockpick 600, window cutter 700, skimmer 2,000, blowtorch 2,500, axe 4,000,
  scooter 5,000, spell book 18,000, rotor pack 60,000, jetpack 130,000. Packs: zip ties
  100, smoke 300, medkit 300, grenades 450, molotovs 500, nitrogen 2,000, plasma grenades
  4,000, oxygen 25,000. Upgrades, gun lights and pranks are in the file. The whole
  one-time shop is about $1,272,000 (was about $97,000). `false`: every price as it was.
- **Rounds are bought and every gun reloads** (`Economy.AMMO = true`,
  `Economy.JOB_REFILL = false`, the same file; the economy agent, commit `dfd6be9`). The
  owner: "each gun you can buy ammo, dependent on the fire rate of the gun, let's be
  somewhat generous" and "in the regular mode, players will eventually need to reload
  there gun after an amount of use". One rule (`Economy.arm`): a gun's sustained rounds a
  minute with the trigger held, its reload counted; a box is 20 seconds of that in whole
  magazines and costs 1% of the gun's price; the most carried is what its belt or cell
  held, or two boxes. The six guns with no magazine got one (AK-47 30, flamethrower 100,
  napalm 6, minigun 300, fire staff 20, laser minigun 400). A job's start no longer
  refills for nothing; a gun with less than one magazine left is topped up to one
  (`JOB_REFILL = true` brings the free refill back). What is left is saved in a new key,
  `Career.Rounds`; nothing in `Data.luau` was renamed or dropped, and a record without it
  starts every gun full. The store has an ammo row a gun once it is owned. A tester
  (`TestUnlock`) and a fighter in the town brawl never run out and never reload, as
  before (the owner: "in the pvp brawl, players already have everything unlocked and have
  infinite ammo so they can go ham"). Debug: `night career econ [record | reload | new |
  prices | ammo | rounds | restock | buy <Kind> <Id>]`; `reload` and `new` refuse in a
  session that is saved to the data store (lead, commit `57b10e5`). `AMMO = false`: the
  guns exactly as they were.
- **Economy: what was seen and what was not** (2026-12-14). The agent, in its own
  window: a normal start with $200 and the flashlight; the bat bought 200 to 50; eleven
  guns fired dry and reloaded with the counts right; the store's ammo rows; the record
  through JSON and back the same; a brawl from a normal start with 27 things lent, every
  gun endless, coins and record untouched and nothing left after; every new switch off
  with 0 of 57 prices different from the old. The lead, on the merged tree: a normal
  start read $200 and the flashlight only (picture); a pistol refused at $200; the bat
  200 to 50; pistol 1,200, AK-47 7,500, Tesla 80,000 and axe 4,000 taken off 300,000; the
  AK-47 run from 30 to 0 and reloaded 30 of 210 to 30 of 180; AK ammo 31 rounds for $20
  to its cap of 240; the Tesla gun 12, a click 11, a charged discharge 7, another 3, a
  third refused with 2 left, 11 rounds for $184; then as committed, a tester with
  $100,000, everything in the kit and every gun endless after a 2 s hold; the console
  clean both times. Not tried by anyone: a real data store across two sessions (a local
  file has none), two players, a gun lost on a job and bought again, income by play.
- **Tier 1 and 2 officers carry a taser** (`POLICE_TASERS = true`,
  `src/shared/Nights/Career.luau`, above `HELI_STEAL`; the taser agent, 2026-12-14, commit
  `f59de8f`). The owner: "level one and two cops should also have tasers that they can
  switch to at close range to stun you so they can cuff you". Server
  `Career/Taser.luau` (new; every number at its top), client `Career/Taser.luau` (new),
  a part-built yellow-and-black model in `Armed.luau`, hooked into `CopTiers.luau` with
  no new top-level local. The one he is after on foot, in sight and within 13 studs: gun
  away, taser out (back to the gun past 17 studs or 1.2 s out of sight). A 0.8 s tell (a
  red aim line and a rising crackle, no words), then two wires up to 15 studs. Whether it
  lands is a patrolman's own hit roll, the same for both tiers (0.39 standing or walking
  up close, 0.27 sprinting); a wall between is a miss, and a miss lies on the ground. 6
  to 8 s between his shots. A hit: limp and twitching 3 s with sparks, no health lost,
  weapons out of use; tased, the cuffs close in 1.2 s with no Space struggle (`LIMP`);
  nobody there in 3 s and they get up; 6 s after a stun no taser can stun them again. An
  officer with the taser out fires no rounds, and no tier 1 or 2 officer shoots someone
  tased. Seated, on the scooter or flying a pack: he keeps the gun. Tier 3 and up: none.
  `career dry on` counts it and stuns nobody. Debug: `night career taser [reset | on |
  off | who | stun | grace | draw | holster | fire <studs> hit|miss]`. `false`: the
  police exactly as they were.
- **Tasers: what was measured** (the taser agent's own window, one player, 2026-12-14).
  Seconds from the police's first move to arrested or dead, medians, tasers off then on:
  tier 1 walking 3.2 then 9.2, sprinting 6.2 then 16.4; tier 2 walking 2.0 then 7.0,
  sprinting 6.5 then 5.9; standing about 3 either way. Small samples with a wide spread.
  Of 20 moving trials with tasers on, 10 ended in an arrest after a stun and 10 shot
  dead; of 14 with them off, all 14 shot dead: an officer holding the taser is not
  shooting. Over 24 trials: 50 tells, 48 fired, 11 landed (23%), 11 stuns, all 11 ended
  in cuffs. Seen in the lead's window on the merged tree: 8 officers carrying one; a
  debug shot from 8 studs landed, the player limp 3 s at 100 of 100 health and up again
  with the grace running (picture); a real tier 1 unit drew one, gave its tell and
  missed, and the standing player was then shot by the others; the console was clean.
  Not tried by anyone: a second player, a player in a car, on the scooter or flying (by
  the code only), a station trespasser who is not wanted, a gamepad.
- **An arrest holds health at 0 until the death is seen** (the taser agent, commit
  `bbc239a`, outside its brief). Seen once while timing: a wounded player's arrest ran to
  its end, in the car and unseen, but they stayed alive at 1 health, because the
  character's own once-a-second regeneration lifted the 0 before the death registered.
  `arrest()` in `Cops.luau` now sets health to 0 each frame for up to 30 frames, until
  the player is no longer Alive. The race could not be forced through a real arrest; the
  fix rests on setting health to 0 and lifting it in the same frame on a test player,
  which gave no death.
- **A car drives through a hedge** (`Hedges.THROUGH = true`,
  `src/server/Nights/Career/Hedges.luau`, new; hooked at the top of `Ram.luau`'s knock;
  2026-12-15, commit `d253ed4`). The owner: "for some reason we cant run the car thru a
  bush fence LOL, fix that". Before: a sedan at 40 studs/s into the park's hedge stopped
  dead and bounced back. Now the car's own width is cut out of the hedge (the piece hit is
  retired, copies stand for the two ends, the leaf blocks over the gap go), it loses a
  tenth of its speed and no health, and bits, a pale green puff and a rustle mark it. The
  gap stays for the job and is put back when the town is. Seen in the lead's window: the
  park's four hedges at 30 to 40 studs/s (39 to 36 studs/s through, an 11 stud gap, hp
  unchanged), a crawl at about 5 studs/s (still cut), a rich yard's tall hedge, a
  landmark's two driveway hedges; console clean. Not tried: a real player driving, a
  diagonal, a police car, a second player's view, the switch off, a job restarted on the
  same town. `false`: a hedge stops a car, as it did.
- **The helicopter backpack at half volume** (`ROTOR_VOLUME = 0.5`,
  `src/client/Nights/Career/Packs.luau`; commit `9edeb5f`). The owner: "if you can cut the
  helicopter backpack audio noise by 50% that would be great". Its motor and its chop,
  your own and other players'; the jetpack is untouched. Read live on the wearer: motor
  0.080 (was 0.16), chop 0.069 to 0.086 (was 0.14 to 0.2). `1`: as it was.
- **Both helicopters at a fifth of their volume** (`Loud = 0.2` in the `CHOPPER` table,
  `src/shared/Nights/Career.luau`; commits `9edeb5f`, `f7824c9`). The owner: "the
  helicopter should also be less loud like 50% less loud", then "actually maybe let's lower
  the helicopter volume by 80% haha, so loud ... like the running engine sound". Found on
  the way: the day before's halving was the server's and only reached the police's
  helicopter; the one you fly had its loops set by its pilot's client every frame at full
  volume (`src/client/Nights/Career/Chopper.luau`). Both read the one number now. Read live
  at `0.5` in the pilot's seat, rotors at 100%: 0.80 and 0.175 (were 1.6 and 0.35); at
  `0.2` not read again (0.32 and 0.07 by the arithmetic). `1`: as loud as they were built.
- **Both miniguns fire faster and wider** (`MINIGUN_FAST = true`, `src/shared/Config.luau`;
  `LASER_MINIGUN_FAST = true`, `src/shared/Nights/Career.luau`; commit `67f684b`). The
  owner: "i like the laser rifle firerate, so increase the miniguns firerate to higher and
  more direction, bigger spread", "i meant the laser minigun should be faster than the
  laser rifle", "likewise the regular minigun should be faster than the ak47". Each fires
  every 0.04 s (was 0.07); spread 7 degrees for the minigun (was 4.5), 5 for the laser one
  (was 3); belts and drums grown so a belt lasts as long as it did (minigun 2000 rounds,
  500 a drum, were 1200 and 300; laser minigun 1300 bolts, 650 a cell, were 800 and 400).
  A held trigger fires on whole frames, so measured at 60 frames a second: minigun 20.1
  ticks a second (40.6 rounds), laser minigun about 20.6 (about 83 bolts), laser rifle 15,
  AK-47 8.6. A hit in the brawl is worth what it was, so both are stronger there. Not
  tried: regular-mode drums in a normal start, the laser minigun's spread measured, the
  switches off. `false` each: as built.
- **Testers have 100 lives, shown as five hearts and "+95x"** (`Config.TestLives = 100`,
  `src/shared/Config.luau`, read only with `TestUnlock` on; `HEARTS_SHOWN = 5`,
  `src/client/UI/HUD.luau`; `Upgrades.lives` in `Career/Upgrades.luau`; commit `d207e70`).
  The owner: "ensure there are upgrades to give you more hp if not already, and for the
  purpose of testing, give me like 100 hp, just give me like 5 hearts showing visibly, and
  then a +95x". The upgrade was there already: "Second chance", one more life each of two
  levels ($2,500, $8,000). With more lives than five the HUD draws five hearts and the rest
  as a number. Seen live: Lives 100 of 100, the HUD reading five hearts then +95x
  (picture), 99 after a death. `TestLives = 0`: a tester has a player's lives.
- **The countdown hangs over the body, and zip ties hold a minute and a half**
  (`OVER_BODY_ON`, `TIE_TIMERS` in `src/client/WakeTimers.luau`; `TIES_LAST = true`,
  `LAST = 90` in `src/server/Nights/Career/ZipTies.luau`; commit `a6da457`). The owner: "the
  timer for when they're knocked out should float above their body, not their head on the
  ground, also when we ziptie them there should also be a timer, zip ties should only last
  a minute and a half". The number hangs 3 studs over the chest, straight up in the world
  however they lie, and comes down to sit under a counter or a low ceiling over them (found
  live: a guard slumped under a counter's edge had his number inside the counter). A tied
  person carries the same countdown (1:30 down, amber then red in the last ten seconds);
  tied and out cold at once, it is the tie's that shows. When it runs out the bands come
  off and they get up: a resident hides again and dials if you are still there, a guard is
  hostile to whoever tied him, looks about with his pistol out and radios it in. They can
  be tied again with another tie. Seen live on a guard: 1:30 on tying, the count to 0, then
  Fight and a police car called; a resident's number over the chest at 3.00 studs. Not
  tried: a resident through a whole 90 seconds, two players' views, someone knocked out at
  the moment the tie gives (by the code they are free once they stir). Debug: `night career
  ties near` (ties the nearest who can be, no tie spent), `ties soon` (every tie gives in
  5 s). `TIES_LAST = false`: tied for the rest of the heist, no countdown.
- **A security guard takes two rounds, or one to the head** (`TWO_ROUNDS = true`,
  `src/server/Nights/Career/Guards.luau`; commit `73287bc`). The owner: "security guards
  die in like a bullet, make it like two bullets, unless it's a headshot". Out cold or
  tied, one still does it. Seen live with the pistol: one in the chest, 1 of 2 left and he
  fights; a second, dead; one to the head of a guard at 2 of 2, dead. `false`: one round
  anywhere.
- **Guards call the police as they fight** (`CALL.On = true`, the same file and commit). The
  owner: "it seems like security guards arent calling the cops, they should be trying to
  call the cops while engaging you in fire". The call was there, after 4 seconds with you in
  his sight, at once and with nothing to show for it while his pistol was up; a guard that
  dies to one round never got there. Now 0.8 s into a fight one guard of the building keys
  his radio (its static, louder, and the mic on his shoulder lit red) while he goes on
  shooting, and 2.6 s later the call is through; put him down first and it is not, and a
  partner starts his own from nothing. Seen live: Fight, the mic lit 0.9 s on, dark 2.8 s
  after that and one police unit called; a guard shot in the head mid-call, his mic dark
  and no unit called. Not tried: two guards handing the call over. `false`: as it was.
- **The police tier stands after an escape** (`CopTiers.TIER_KEEPS = true`,
  `src/server/Nights/Career/CopTiers.luau`; commit `99da5b8`). The owner: "i changed my
  mind, if you attacked police, and then they killed you or you got away, the response
  level you last encountered them, will be the same you encounter them again, so you can
  only raise it throughout the night". Evading still sends the units home, but the dead
  stay counted, so the next call is answered at the tier the last one ended at. Seen live:
  one officer dead (tier 2), the units gone home ("the tier stands at 2"), the next call
  answered by the SWAT truck of four. `false`: evaded, the tiers start over at 1, as on
  2026-12-14.
- **Once provoked, the police come in 5 to 15 seconds** (`CopTiers.QUICK`, the same file,
  hooked in `Cops.dispatch` and `unitTick`; the same commit). The owner: "if you've already
  aggroed police once in the night, then the response time of cops coming falls to 15 sec
  instead of 30, and then if you kill all the cops on you, the next wave of cops shouldnt
  take more than 15 seconds to get to you", then "all response times of back up cops,
  should be based on how far you are to the police station, fastest being 15 sec, slowest
  being 5 sec", read as 5 seconds at the station's door and 15 at the far end of town.
  Until an officer has been after someone that night (anyone on the HUD's Wanted, or an
  officer dead) a call is answered as before. After that every car called (a 911, a guard,
  backup) has that many seconds from the call to pulling up: a fifth of it before it
  moves, the drive sped up to fit the rest (never over 320 studs/s, never slower than its
  own 40), and at most 3 s waiting for a car turning in the station's lot (was up to 25).
  Timed live, one town: before, a call moved at 10.0 s and arrived at 17.6 s; after, 6.6 s
  to a place near the station (due 6.5) and 9.5 s to one farther off (due 9.5), the cars
  at 79 to 132 studs/s. Not tried: the farthest house of a town (15 s), a town with no
  station, several cars leaving at once. Debug: `night career call911 [house]` places a
  real call and says which response it got. `QUICK.ON = false`: as it always was.
- **The chop spot's drums stand clear of the lamp** (`CHOP_PROPS_CLEAR = true`,
  `src/server/Nights/Career/Parked.luau`; commit `ca67c9a`). The owner: "next to our truck
  there are like two barrels, one of them is like stuck in the lightpole, it looks off, fix
  that". In some towns the lay-by's lamp stands on the tarp's edge where a drum went. Each
  drum and the crate now takes its own place if nothing solid is in it, else the nearest
  free one along that edge. Seen live in the town that had it: the barrel 2.6 studs along,
  touching nothing (picture). `false`: each on its own place whatever stands there.
- **The scooter's tricks chain** (`SCOOTER_TRICK_CHAIN = true`, `src/shared/Nights/Career.luau`;
  the client's and server's `Career/Scooter.luau`; agent, commits `00bdf3e` to `3b0fbfa`). The
  owner: "when i press space while jumped on my scooter, that should count as doing a trick,
  and any jump i hit while doing that should cause the transition to the other trick". Read
  as: Space pressed again while a trick is still going round goes straight into the other
  one (spin into backflip, backflip into spin), and a press in the first moments off the
  ground counts where it used to be lost. Seen live by the lead: three presses 0.32 s apart
  in one jump gave spin, flip, spin, three tricks counted. Not built, the other readings:
  riding off a ramp mid-trick, or a bounce off a wall, switching the trick. Not tried: a
  wall met head-on mid-chain, a gamepad or touch, two players. Debug: `night career scooter
  "press air 0.1 space 0.32 space"`. `false`: a press mid-trick does nothing, as before.
- **The scooter is ridden at base camp too** (`SCOOTER_AT_BASE = true`, the same files; commit
  `11de5fb`). The owner: "you should be able to use your scooter at base camp". The same
  hotbar square, jumps and tricks as on a job. At base a crash still throws you but takes
  no health, a crew mate ridden into is not knocked down and nothing hears it; E at the job
  board, the truck's computer, the truck leaving and the way back to the lobby take you off
  it first. Seen live by the lead: a hotbar click at base mounted it and it rode the yard's
  planks, console clean. Not tried: the helicopter at base, the sell lever while riding, a
  brawl started from base. To give base the job's rules, drop the two `gentle()` checks in
  the server's `throwOff` and `onHit`. `false`: a click at base says it's for the job.
- **Creatures let a flying player be** (`MONSTERS_IGNORE_FLYERS = true`,
  `src/server/Nights/Career/Creatures.luau`, asked by `Minions`, `Monster` and `Monsters`;
  agent, commit `af1602a`). The owner: "if im flying in the air, monsters should lose
  interest, obviously cops wouldnt because they can shoot in the air though". Someone with
  12 studs of air under their feet (`FLY_HEIGHT`) for 1.5 seconds (`FLY_DELAY`) is out of
  reach: whatever was after them lets go and nothing new picks them up, till they are lower
  again, when they are seen and heard as anyone is. A jump is not flying. The police, the
  guards and anyone with a gun are unchanged. The agent timed every kind (creeps, the
  grinner, the big one and what it calls, cultists, the teacher) giving up 1.6 to 2.2 s
  after the lift. Seen live by the lead: a creep biting the test player gave up 1.7 s after
  a lift to 24 studs on the rotor pack, stood idle 5 studs under them for 12 s, and went
  for them 0.1 s after they were put down. Not tried: the jetpack, oxygen flight, the
  bigger one's longer reach, two players. Debug: `night career aloft [on | off]`. `false`:
  as it was.
- **The big one is alone till it's provoked** (`BIGFOOT_ALONE_TILL_PROVOKED = true`, the same
  file; commit `1086109`). The owner: "BIG FOOT DOES NOT SPAWN MONSTERS BEFORE PROVOKED (IE
  ATTACKED FIRST), SO HE SHOULDNT HAVE A POSY OF GRINNERS AROUND HIM TO JUMP ME". What the
  agent found: he never called anything unprovoked; the posse was his own from an earlier
  fight, which stayed out all night after he calmed down and went for whoever walked up
  (6 idle by him, 27 bites in 35 s). Now the moment he is calm his own walk back into the
  trees, and nothing else the night puts out comes out within 60 studs of a calm one
  (`ALONE_CLEAR`; what is out already may still wander past). The next blow, he calls
  afresh. Seen live by the lead: unprovoked 0 of his own for 20 s at 25 studs; provoked, a
  grinner and a shade called in 15 s; calmed, both gone within 5 s and none for the next
  40 s. Not tried: two players, a real spawn landing inside the 60 studs (the agent's
  counter stayed 0). Debug: `night bigfoot near [studs]`, `night bigfoot crowd [studs]`.
  `false`: what he called stays out all night.
- **Each place's loot suits the place** (`LOOT_REALISTIC = true`, `src/shared/Nights/Career.luau`;
  the tables and rules in `src/server/Nights/Career/LootPlaces.luau`, the looks of the 14 new
  kinds in `LootLooks/Goods.luau`, hooks in `Loot.luau` and the shops' builders; agent,
  commits `6f95a25` and `a61c63a`). The owner: "why does the gas station just have money on
  the shelves". What the audit found: shop shelves drew from one mix, a quarter of it cash,
  and each shop's register was decoration; homes drew a fifth of their picks from any room.
  Now a shop's shelves hold goods (the gas station: snacks, batteries, motor oil, phone
  chargers, jumper cables, socket sets, drinks in the cooler, gift cards at the counter),
  the money is in the register (which is now the loot, always there), on a back-room desk
  or in a safe (the gas station gets a small one), each boutique display and tech table
  stocks its own kind, the jewelry cases hold only jewelry, the police station holds police
  gear (radios, handcuffs, body armor, riot helmets, two riot shields) and evidence, and a
  home's things stay in their rooms (money only on a nightstand, dresser, desk, vanity or
  shelf; TVs on TV stands). What each place pays stays within about 10% of before over
  three towns (the whole town +0.7%; one rich house came out +29% in one town, not chased).
  No cigarettes or lottery tickets: the no regulated content rule (2026-12-12) stands. Seen
  live by the lead in one town: the gas station's 30 pieces were goods on the shelves and
  cooler, gift cards and a burner phone at the counter, the till ($97) at the register, a
  phone and a wallet on the back desk, one safe, and no cash on a shelf; console clean. The
  agent bagged the new kinds with E, carried a riot shield and sold eight pieces. Not
  tried: the mansion, abandoned house and apartments walked (audit numbers only), a shop
  safe opened live, two players, residents reacting in homes. Recommended, not built: a
  locked police armoury, dressing for the gas station's plain shelf slabs, money in drawers.
  Debug: `night career loot "audit [<id or kind>]"`. `false`: the old mix, to the dollar.
- **Doors shove nobody** (`DOORS_NO_SHOVE = true`, `src/server/Motion.luau`, read by
  `src/server/Search.luau` as `Motion.NO_SHOVE`; agent, commit `d992fb3`). The owner: "make
  indoor rooms a big bigger so im not always pushed by inside doors when i open them". The
  cause was not the rooms: every client swings the leaf itself, an anchored solid slab moving
  through whoever stands in its arc. Now a hinged leaf (a door, a safe's door) collides with
  nothing from the moment it moves and is solid again once it is at rest with nobody in it,
  and a door opens away from whoever opens it when the far side is clear (63 of 68 doors
  can; the rest open as built, through the opener). It can be seen, shot and hit throughout.
  The agent measured 2.5 to 4.7 studs of shove before and 0.00 after on about fifty doors
  and four safes. Seen live by the lead: a study door, a front door, the gas station's staff
  door, the tech shop's stock room and two of the abandoned house's doors, each from both
  sides, 0.00 opening and shutting; the study door the old way, 4.15. Not tried: a door
  broken mid-swing then reset (offline test only), real network latency, two players. An
  officer opening a door should pass its own position to `state.set(true, from)`. Debug:
  `night career shove ["<house>:<n>" | list | off | on]` (`RoomCheck.luau`). `false`: every
  hinge as it was.
- **Two rooms a bit bigger** (`Kit.ROOMS_ROOMIER = true`,
  `src/server/Nights/Career/Neighborhood/LandmarkKit.luau`, read by `GasStation.luau` and
  `Apartments.luau`; commit `bea1825`). Every room of every building was measured wall to
  wall (`night career rooms [tight]`); only two were tight. The gas station's back room goes
  from 6.35 to 7.1 studs deep (the sales floor gives 0.75) and the flats' bathrooms from 6.5
  to 7.5 wide (the bedroom gives 1). The flats' furniture is rolled from the block's own
  fixed dice, so with the switch on what stands in the flats, and which upstairs flats are
  locked, differ from before; nothing outside the block moves. Left, with reasons: the
  police roof stair landing (4.8 by 3.4, the officers' stairwell), the mansion's cellar
  table by the vault door, the abandoned house's landing rail. `false`: the same town, part
  for part (checked by census on one seed).
- **Mopeds** (`MOPEDS = true`, `src/shared/Nights/Career.luau`; the server's and client's
  `Career/Moped.luau`, the look in `MopedLook.luau`, hooks in `FreeCar`, `Gun`, `Avatar`,
  `Loot`, `Data`; agent, commits `bb5f09c` to `e3bb8d9`). The owner: "we should have like
  mopeds in the game around houses sometimes, that you can steal, if you crash into a house
  with it, it will do very minimal damage to the house, alternatively it is a heavy object,
  so you can take it and sell it, or you can just drive it if you have the perk to unlock
  it, and then you can ride it around sort of like a car and you can shoot from it, like do
  drive bys while riding it". Two or three stand by houses in each town, beside a car or the
  house. One is heavy loot (size L, $450; it needs Heavy lifting or the nitrogen, as every
  large thing does) or, with the perk "Two wheels" (upgrade `Rider`, $3,000, given to
  testers), a vehicle on the car's keys: 60 studs/s on the road, 39 off it, half a car's
  noise. A wall never gives to it: the hit leaves a scuff, and at 22 studs/s or more throws
  the rider (12 to 36% health, never the last). Guns fire from both seats. Ride a town's
  moped 30 studs and it is yours (`Career.Moped = true`, a new saved key; none renamed or
  dropped): from then one in your colour stands by the crew's car each job, and anyone in
  the crew may ride that one. Seen live by the lead: two in the town; ridden by the debug
  `ride` and pushed, the unlock set after 30 studs; into a house wall at 49 studs/s the
  shell kept all 167 parts, the rider was thrown and lost 28%; into the park hedge at 50 it
  cut through as a car does (the hedge change of this date) with the rider still on. The
  agent's numbers cover speed, braking, shooting from the saddle (0 to 1.5 degrees off the
  view), carry and sale as a new player, the perk and the save. Not tried: a second player
  (a real passenger; how others see a rider's gun), a real data store across two sessions,
  getting off at speed, gamepad and touch. Nothing makes taking one a crime yet. Known: the
  shop card shows a name and no picture; the flashlight looks large in first person on the
  saddle; a police officer killed a wanted test rider within seconds (not looked into).
  Debug: `night career moped [state | houses | goto <n> | ride | push <studs/s> | …]`.
  `false`: none of it runs (an unlock already saved is kept).
- **A police car stops for someone who just killed an officer** (`POLICE_INTERCEPT = true`,
  `src/server/Nights/Career/Intercept.luau`, hooked in `Cops.luau` as `Cops.Intercept`; agent,
  commit `a4dbbdb`). The owner asked that cops who see a recent cop killer stop their car and
  get out. A driving car's crew were not bodies and saw nobody. Now a car on a call or going
  home whose crew sees (80 studs, scaled by the light) someone with an officer's death in the
  last 75 s brakes hard, stops about 18 studs short and the crew gets out there. Someone
  passing at over 30 studs/s is not stopped for. The agent's runs: 8 of 8 stopped with the
  rule on (1.4 to 2.2 s from first sight), 4 of 4 drove past with it off, a kill 80 s old
  was driven past. Not re-run by the lead. Not tried: a killer in a vehicle, several
  players. Debug: `night career intercept [on | off | kill [s] | forget | log]`. `false`: a
  car drives to where it was sent, whoever it passes.
- **The police shoot the creatures they see** (`COPS_ATTACK_MONSTERS = true`,
  `src/server/Nights/Career/CopMonsters.luau`, as `Cops.VsMonsters`; commit `6313ce6`). The
  owner: "if any cops see a monster they should attack it". An officer on his feet shoots a
  creature 35 studs in front of him or 12 any way: 1 damage a round that lands, a round
  every 1.4 s, no better aim at higher tiers, no friendly fire. The agent saw creeps dead in
  2 to 8 s, a grinner in 9 s, the big one in 42 s. Seen live by the lead: with nothing
  staged, officers at a scene killed a shade that came by (17 rounds, 6 landed). Not tried:
  the heavy tiers' weapons on creatures, the king, the skinwalker. Debug: `night career
  copmonsters [on | off | reset]`. `false`: they ignore each other, as before. (This
  replaces what this file said earlier about the police and creatures leaving each other
  be.)
- **An attack on the police is answered at once** (`COPS_ANSWER_ATTACKS = true`,
  `src/server/Nights/Career/CopAnswer.luau`, as `Cops.Answer`, with `Gun.landed` in
  `src/server/Gun.luau`; commit `a9bb603`). The owner: "if you shoot any police car that
  will cause the police to engage you, if you throw any explosive devices like a grenade in
  the police station, that will aggro them, and if im shooting a cop car that's being driven
  cops should instantly stop and come out, like why would the police response by 30 seconds
  if im attack them right now", and "why me shooting at the police station takes officers 45
  seconds to arrive, it's stupid, that should be an instant response". A police car hit by
  a player, a round that comes down at the station, a blast or fire at the station and an
  officer hit: whoever did it is wanted that instant, the officers within 120 studs (and
  the station's, if it is theirs) go for them, a driving car that is hit stops and its crew
  gets out, and an officer with a line to the shot within 130 studs fires back at once. The
  station's officers could never leave the building before (shut doors, and no officer
  opens one): rallied, they now open the front, back, staff, office and cell block doors,
  which stay open and unlocked for the rest of the job (`N.BREAK_OUT`; the evidence room,
  the cells and the roof door stay shut). The agent's times at the station: before, no
  officer moved and the arrest came at 30 to 44 s; after, wanted and all eight sent at
  0.1 s, the first out of the building in 9 to 12 s. A driving car: before, it drove on to
  its call; after, stopped with its crew out in 1.5 s. Seen live by the lead: four rounds at
  the station from 100 studs, wanted at once and all eight after the shooter; a car leaving
  the lot hit at 77 studs, stopped in 0.9 s, its crew out. Known: two of the eight posted
  officers still find no way out; a shooter who stands still unlit in the dark is found
  only within about 15 studs. Not tried: fire at the station, a real thrown grenade inside
  it, an attacker inside the station, a car in its lot's Wait hit, several players. Debug:
  `night career answer [on | off | reset | log | where | shoot station|car|cop [n]]`.
  `false`: a hit car only loses hp and the station's officers keep to their grounds.
- **The car an attack calls is quick too** (`CopTiers.QUICK.AT_ONCE = true`,
  `src/server/Nights/Career/CopTiers.luau`; lead, commit `36c30ae`). The quick response of
  this date woke up on a tick after someone was wanted, so the one car called in the same
  breath as the attack still took the usual time. Timed live, four rounds at the station
  from 100 studs: before, that car left the lot at about 12 s; after, it was on the road at
  2 s and its crew out at the shooter by 6 s. `false`: that one car keeps the usual times.
- **Click puts down, right-click throws, and the throw is a lob** (`Carry.CLICK_DROPS = true`
  and `Carry.LOB = true`, `src/shared/CareerCarry.luau`; `Handling.luau` and the client's
  `Carry.luau`; agent, commits `7906962` and `43166a5`). The owner asked for left click to
  drop and right click to throw, and a gentler throw, "like you're throwing a fat rock". A
  pure swap: click / E / R2 / the touch Use button put a held thing down; right-click / R /
  L2 throw (the touch button reads "Throw"). The lob leaves slower (a small thing 46
  studs/s, was 58; a rock 54, was 80) with a little loft and almost no roll: a toaster's
  first strike is about where it was (12 studs) but it rests at 12, not 36. A thing put
  down no longer flies off the truck's ramp (its speed is capped till it lies still). Seen
  live by the lead: a toaster at rest 12.2 studs the new way and 35.7 the old way, a rock
  14.6; a click put a held purse down, a right-click threw it. Not tried: gamepad, touch,
  two players, molotovs and thrown weapons (untouched). Debug: `night career lob "<id>
  [degrees] [old]"`, `hotbarkey rclick`. `false` and `false`: click throws flat, as before.
- **The truck's load is what lies in its box, and a BAG chip** (`Truck.PHYSICAL = true`,
  `src/shared/CareerTruck.luau`; `TruckLoad.luau`, the client's `BagBar.luau`, hooks in
  `Storage`, `Hotbar`, `Controls`; commits `9dc495f`, `6cd2ffe`, `ae59d3e`, `2a67115`). The
  owner asked for loot to go into the truck one piece at a time and a B button for the bag.
  A thing counts as loaded while it lies in the cargo box with nobody holding it (thrown
  in, or carried in and put down); knocked out, it stops counting. The "Unload bag" and
  "Unload car" prompts are gone. A BAG chip sits right of the PAGE chip: a tap of B (d-pad
  right; a tap on the chip) turns the hotbar into the bag's page, each square a thing and
  its value, and picking one puts it in your hands; holding B still winds the flashlight. A
  thing taken from under others lets them come down. Seen live by the lead: nine things in
  the box counted "$580"; the chip read 8/8 with a full bag, its page showed the eight
  things, and square 1 put a wallet in the hands. Not tried: two players, gamepad, touch,
  the car trunk to the truck with a real car. Debug: `night career truck [load <n> | put |
  drop | snap | diff | out | tocrate]`, `hotbarkey bag`. `false`: a thing let go in the box
  is counted and gone, with the Unload prompts, as before.
- **The load rides home in the box** (`Truck.RIDES_HOME = true`, the same file; `TruckLoad`,
  hooks in `Base` and `Session`; commits `3339941`, `a555bcc`). The owner: "when i come back
  to base camp from a heist, all the loot should be in my truck, in the same way that i
  placed it, and ensure it isnt floating in the truck when i return". The same models stay
  where they lay, anchored, and move with the truck on every move, out to the next job as
  well with whatever was not sold; anything hanging in the air is set down by its whole
  box, and a crew spot with loot on it is swapped for a clear one. Seen live by the lead:
  nine things, eight unmoved (0.002 studs at most) and a gold bar left 2.5 studs up set
  down on the floor; all nine still in the box and counted on the next job. Money is
  unchanged (the agent sold the same load for the same three ways). Not tried: two players,
  the town brawl at 7 AM, selling by carrying each thing to the crate by hand. `false`
  (needs PHYSICAL): the haul is heaped behind the ramp at base, as before.
- **The helicopter is steered by the view, as the rotor pack** (`LookFly = true` in the
  `CHOPPER` table, `src/shared/Nights/Career.luau`; the server's and the client's
  `Career/Chopper.luau`; agent, commits `d1d6848` and `0cf76d0`). The owner: "also i know
  how to go higher on the airplane, but not lower, maybe make it like flying the helicopter
  backpack". W flies along the line the view looks down: look below level and it comes
  down that line, look above and it climbs, a look within 3 degrees of level flies level.
  A and D slide it sideways (35 studs/s) and the nose follows the view; Space is up, C or
  Left Ctrl down (they were before as well: the hint now says so), Left Alt held keeps the
  line while the view looks elsewhere. Asked down near the ground it slows along the
  ground too. The card's hint reads "W where you look · Space up · C down · E out". Seen
  live by the lead with real keys: Space 3 s took it from 21 to 144 studs up; W with the
  view level held 144 at 110 studs/s; W with the view 20 degrees down sank at 32 studs/s
  while going 105 along; D slid it 51 studs with the nose unmoved; C set it down; the view
  turned right round and W flew it back the other way. The agent flew the switch off with
  real keys: W S fly, A D turn, the view steers nothing. Not tried: a gamepad, touch, a
  second player in a seat, cargo in flight, the ceiling and the town's edge. `false`: W S
  fly and A D turn, as before.
- **The helicopter flies through the neighbourhood's unseen walls** (`passes`, the
  server's `Career/Chopper.luau`; agent, commit `66e6d83`; no switch: drop the nine lines
  to have the walls solid to it again). The four `Boundary` walls that keep people on foot
  in are unseen and reach 70 studs up; the helicopter's own casts met them, so one came
  down into a wall nobody can see and lost 76 of its 100. A flight is kept in by the
  town's own box, which reaches past them, and over 70 studs it crossed them already. Seen
  live by the lead: 45 studs up at 110 studs/s through where the west wall stands, nothing
  taken off it. As before, a helicopter set down outside the walls leaves whoever gets out
  outside them.
- **People in the rooms of far buildings cast no shadow on your screen**
  (`FAR_PEOPLE_CAST_NO_SHADOW = true`, `src/client/Nights/Career/Cull.luau`; agent,
  commits `2aae034`, with the measuring tools in `5b62ce5` and `88662d6`: `night career
  perf [seconds]`, `tools/perf/`). The owner: "also sometimes, the game is just a bit
  laggy when we're inside buildings so if there's any clever optimizations we can make,
  that'd be great, max players in a single game would be 4 of course". What was found
  (seed 424242, standing still): in a room the shadow maps are most of what is drawn,
  about 1,200 draw calls and 1.4 to 1.9 million triangles a frame against a few hundred
  draw calls for the picture. About 70% of that is the building's own lamps, each drawing
  its whole shadow map again every frame while anything moves within its reach (a resident
  breathing two rooms away); a quarter is the moon's map, which covers everyone in town.
  Scripts are small (under 1 ms a frame on each side). This change takes only the people
  in the rooms of buildings over 110 studs from the camera out of the shadow maps, on this
  client only, and puts them back inside 80; nobody is hidden and nothing goes to the
  server. Seen live by the lead: at the truck 492 and 486 shadow draw calls with it held
  off, 356 and 361 with it on (0.77 to 0.50 million triangles); in a room of the rich
  house 1,260 and 1,295 off, 1,228 and 1,238 on, so indoors, where the owner feels it, it
  does next to nothing. 70 people held shadowless, every one in a room of a far building,
  none outdoors or near, all put back with the script's attribute `Off` set; the room's
  picture is the same either way. Render time did not move. Not shipped because they
  change the look: loot and small meshes casting no shadow indoors (the agent measured 35%
  fewer shadow draw calls and half the triangles with every mesh within 120 studs not
  casting), far buildings' lamps without shadows (their light would come through walls).
  Not measurable here: a real frame rate and GPU time (a test window runs in the
  background at 15 frames a second, among five other Studio windows on one Mac, which the
  agent measured to add a quarter to a third to render time on their own). `false`: the
  module does nothing.
- **A heist crew is four** (`Config.MaxPartySize = 4` and `Config.NightPartySize = {
  Career = 4 }`, `src/shared/Config.luau`; lead, commit `30a7ae3`). From the same sentence
  of the owner's: "max players in a single game would be 4 of course". It was five since
  2026-12-11 ("alone or with up to 4 friends"); put 5 back in both lines for that. Seen
  live: each lobby truck holds `MaxPlayers = 4` and the lobby's line reads "Walk into a
  truck to start a night (up to 4)". The trucks keep five places to stand. The agent's
  `Players.MaxPlayers = 4` in the project file was left out: the lobby is the same place,
  so it would hold four people in all, and a published place's limit is set in the Creator
  Hub, not by the file. Not tried: a fifth player turned away (it takes five clients).
- **Two ride in the helicopter** (`RIDERS = 2`, the server's `Career/Chopper.luau`; lead,
  commit `850238d`). The owner: "in the helicopter up to two players can ride at a time, in a
  car, up to 4 typically, on a moped, only two". It had four seats (the pilot's, one
  beside it, two in the cabin behind); now the pilot's and the co-pilot's, with their two
  doors. A car's four and a moped's two were so already and are unchanged. Seen live by
  the lead: the helicopter holds two seats and two doors, a fourth seat asked for gives
  the second, and it flies from the pilot's seat as before; the three cars in town at the
  start hold four seats each and both mopeds two. Not tried: two real players in it.
  `RIDERS = 4`: the two cabin seats and their doors are back.
- **Police reach you indoors** (`COPS_INDOORS = true`, `src/server/Nights/Career/CopsIndoor.luau`;
  hooks in `Cops`, `CopAnswer`, `Steer`, `Monster`, `Residents`, `Neighborhood/Houses`; agent,
  commits `ef997b4` and `d03ff17`). The owner: "it seems to me the police dont know how to
  navigate indoor spaces as they'd get stuck or wouldnt enter the buildings im in or would
  have trouble doing so" and "if you're inside a building, cops should be able to get to
  you, any kind of building". An officer after someone in a building now walks a path:
  through the doorways (opening a shut door, unlocking a locked one he has the key to,
  kicking in one he has not, pulling the boards off a boarded one), up and down the stairs,
  to the floor and the room the player is on. Nobody is moved by a jump of position. Their
  aim is no better than it was. Seen live by the lead (town seed 7, four officers set down
  at the curb): a ranch bedroom with every door shut reached in 7 s; a farmhouse's upstairs
  with the house locked, 16 s; a third-floor flat, 22 s; the gas station's back room, 12 s;
  the same locked farmhouse with the switch off, never (nearest 11 studs in 40 s). The
  agent reached eleven more rooms (the mansion's master bedroom and cellar, the jewelry
  office, the rich house's locked study, the abandoned cellar). Known gaps: the far end of
  the abandoned house's attic is not reached (under 4 studs of headroom on the way);
  officers at the abandoned house stop to shoot its creatures first (`COPS_ATTACK_MONSTERS`),
  one run 50 s; a door an officer opened stays open. With this on, the station's officers
  let themselves out through its doors when it is attacked, and `BREAK_OUT` throws none
  open: 4 test rounds from 90 studs, six of the seven living posted officers outside by
  8 s. Not tried: the boutique, the tech shop, another seed, the chief's office officer
  getting out, two players. Debug: `night career cops "indoor [on | off | stats | houses |
  rooms | go | doors | stage | run | result | log]"`. `false`: officers steer straight at
  you, as before.
- **Police arms and guns stay out of walls** (`COPS_OFF_WALLS = true`,
  `src/server/Nights/Career/CopsWalls.luau`; `Armed.luau` holds the gun in for guards too;
  agent, commit `ddfe8e2`). The owner: "also in the police station, i still see arms and
  guns going through walls". An officer stops short of a wall, holds his gun in at his
  chest when one is right in front of him, and does not aim at somebody he cannot see.
  The agent's count in the station, the same scene before and after: a gun through a wall
  in 120 samples of parts before, 1 after (1.6 studs, at the chief's office wall); what is
  left is furniture (a foot past a bench, an arm over the front desk). The lead looked at
  the agent's before and after pictures of the chief's office: a pistol and two hands
  through the white wall before, a clean wall after with the officer's pistol at his
  chest. Not checked by the lead in a window of its own. `false`: as before.
- **Slap, scare and fart are out of the game** (`Config.LobbyPranks = false`,
  `src/shared/Config.luau`; `Trolls`, `Items`, `Upgrades`, `Economy`, the client's
  `Session`; agent, commit `19b995d`). The owner: "also in the game lobby, remove the slap,
  scare and fart, those are vestigial". Off, the lobby's hotbar has no prank squares and
  the truck computer no PRANKS tab (it keeps UPGRADES, GEAR, WEAPONS); the rows are kept as
  `Config.Pranks`. A save that holds prank charges keeps them unused, and a client asking
  to buy one gets nothing. Seen live by the lead: the lobby's squares are LIGHT, then
  PISTOL $1,200, AK-47 $1,500, FLAMER $9,000, NAPALM $30,000, GUN LIGHT $500, SUPER LIGHT
  $1,200. `true`: the three pranks, their prices and the tab are back.
- **Hearts are bought: a job starts with one, up to five** (`Economy.HEARTS_FROM_ONE =
  true`, `src/shared/Economy.luau`; `Upgrades.lives`; agent, commit `566e367`). The owner:
  "ensure that you can buy hp, starting from 1 hp, to the max of 5hp, like in the game, you
  start with 1 hp for regular players, but for now we're in the test mode". A regular
  player starts every job with one heart; the upgrade Second chance has four levels, for
  the second to the fifth heart: $2,500, $8,000, $25,000, $75,000. Testers keep 100
  (`Config.TestLives`). A save with level 1 or 2 keeps it. Easy / Medium / Hard no longer
  set the hearts in Career (they were 3 / 2 / 1); the truck's panel shows the mode names
  without hearts. Seen live by the lead, as a regular player (`night career econ new`):
  1 heart, then 2, 3, 4, 5 as each level was bought, the cash down by those four prices,
  a fifth order answered "max", five hearts on the HUD. The agent saw going down take one
  heart and the morning give them back. Not tried: Medium and Hard, two players. `false`:
  the mode's 3 / 2 / 1 plus two levels ($2,500, $8,000), as before.
- **Price audit: three prices moved** (`Economy.PRICE_AUDIT = true`, the same file, table
  `AUDIT`; agent, commit `ac3b27f`). The owner: "set standard prices for each weapon and
  upgrade and to buy bullets and whatever else such that the more op items will cost way
  more ... of course we'd want to make it a bit grindy", and "but that's just so the game
  isn't broken or you dont get OP too fast". Every gun's damage a second was read from the
  game's own rows (`night career econ power`) and set against its price; the 2026-12-14
  table held but for three: the AK-47 $7,500 to $1,500 (9 damage a second firing against
  the pistol's 15: it is the weaker gun since rounds are bought), the electric lance
  $52,000 to $30,000 (dearer than the laser rifle and the minigun, weaker than either),
  the laser minigun $96,000 to $150,000 (priced before it was made faster: 50 a second,
  over twice any other gun). Their rounds follow by the 1% rule. What a job pays was
  re-measured with the re-stocked loot: about $1,500 new, $6,000 mid, $25,000 geared still
  hold. Everything a player can own for good comes to about $1.4 million. Seen live by the
  lead: the laser minigun refused at $91,000 in hand, the AK-47 bought for $1,500, the
  lance for $30,000. Left for the owner: the AK-47 could be made stronger instead
  (`Damage` 1 to 2) and keep $7,500; the helicopter, cars and mopeds have no price (they
  are stolen); creatures drop $1 to $12. `false`: the 2026-12-14 numbers exactly.
- **Robux for cash when an order is refused for lack of it** (`Config.RobuxOffers = true`
  and `Config.CoinPacks`, `src/shared/Config.luau`; `Trolls.getCoins`,
  `Trolls.processReceipt`, `Data`'s new key `Purchases`; the client's `Confirm` and
  `Session`; agent, commit `18d6c18`). The owner: "if they dont have the in-game funds,
  maybe we can give them the option to buy it in robux for a fair amount, bullets, guns,
  upgrades, and wahtever else". Where a store says "Not enough cash." it offers the
  smallest pack that covers what is missing: a button "GET $2,500 · 25 Robux" on the
  lobby's card, GET CASH at the truck computer's till. Bought, the cash lands and the
  order that was refused is placed again by the same code. Six packs: $2,500, $6,000,
  $15,000, $40,000, $90,000, $200,000, suggested at 25, 49, 99, 249, 499, 999 Robux (the
  price shown is whatever Roblox says the product costs). Every `ProductId` is 0, so
  nothing about Robux shows anywhere until the owner makes the six Developer Products in
  the Creator Hub and pastes their ids in, smallest first. A receipt pays once: the
  purchase id goes into the player's record with the cash in one save, and Roblox is told
  it is granted only when that save went through. A keyboard key never opens a purchase
  prompt; a click, a tap or a gamepad's A does. Seen live by the lead, with a stand-in
  sale and a fake receipt through the real handler (`night career econ "robux sale"`,
  `econ "robux <pack> <id>"`): $200 and a pistol asked for showed the card with GET
  $2,500; the receipt took the cash from $200 to $1,500 with the pistol bought; the same
  receipt again changed nothing. Not testable until products exist: Roblox's own prompt,
  its price read, its call of the handler, a real data-store save. Not tried: two
  players, touch, a declined prompt. `Config.RobuxOffers = false`: no offer anywhere
  (receipts are still honoured).
- **The owner's prices** (`Economy.PRICES_OWNER = true`, table `OWNER`,
  `src/shared/Economy.luau`; lead, commit `d2baa8c`). The owner, with the list of every
  weapon in hand: "okay the player starts with say 200 dollars, they can buy a bat for
  150, the 9mm costs 10k, the ak47 costs 25k, flamethrower 50k, napalm launcher, 70k,
  electric lance, 30k, fire staff 120k, minigun 50k, laser auto rifle, 70k, laser minigun,
  80k, prism laser 60k, plasma caster 60k, tesla gun 70k, rocket launcher 90k, plasma bomb
  launcher 100k, jetpack is 120k, helicopter backpack is 80k, fire axe is 8k, spell book
  is 40k, pure oxygen is 15k, the nitrogen is 5k, and uh, everything else is about about
  fair", "under the assumption that a good player could make like 25k a night". Those
  twenty are laid over the tables and over the audit's three; the starting $200, the
  bat's $150 and every other price stand. A box of rounds is still 1% of its gun's
  price, so the boxes moved with them: the pistol's $100, the AK-47's $250, the
  flamethrower's and the minigun's $500, the fire staff's $1,200. Seen live by the
  lead: a new player's lobby squares read PISTOL $10,000, AK-47 $25,000, FLAMER
  $50,000, NAPALM $70,000, and `night career econ prices` and `econ ammo` list all
  twenty and the boxes at those numbers. `false`: the audit's numbers.
- **The laser minigun is $90,000** (the same table; lead, commit `dad22d6`). Told it does over
  twice any other gun and sat under the rocket launcher at $80,000, the owner: "fine
  update the laser minigun to be worth 90k than". Its box of rounds follows ($900).
  Checked by the four checks only, not looked at in a window. The owner also settled, for
  the Robux prices to come: seven of them and no more (24, 49, 99, 199, 299, 399, 499:
  "actually, nothing should be 999 robux, 499 would be the most, instead add a 399 one"),
  about 200 cash a Robux rounded down to one of the seven ("yeh lowkey those are good
  prices lol"), and the cheapest things keep a Robux button at 24 ("nah dont hide the
  cheap items at 24, some players like myself dont mind wasting a quarter LOL").
- **Weapons and gear can't be dropped; only loot can** (`GEAR_FOREVER = true`,
  `src/shared/Nights/Career.luau`; lead, commit `7d5bf63`). The owner, on what a Robux
  price would mean if a bought thing could change hands: "also players cant sell their
  weapons, they buy it, and unlock it forever, so they can buy two 99 robux items, sell
  them each for 50k and dupe the system to get a 100k item", then "actually, just make it
  so they cant drop the weapons or gear in the game", "only loot should be droppable".
  `Shared.droppable()` now answers no for everything in the kit: the I panel has no DROP
  on a kit row, X does nothing with a tool in hand, and the server's `dropGear` refuses.
  Two backstops under the same switch (server `Career/Storage`): gear found lying out at
  7 AM goes back to its owner's kit, and nobody can pick up gear that has an owner.
  Seen live by the lead: `night career drop Crowbar`, `drop Pistol`, `drop held` and the
  X key all left "out: none"; `drop "loot 1"` still dropped a wallet (bag 7 to 6);
  `drop settle` with nothing out left the kit whole; console clean. Not exercised: gear
  actually lying out at 7 AM, the "That's someone else's." refusal with two players, an
  order laid out at base and picked up. `false`: gear drops and is lost as before.
- **B trades the loot and the items' places** (`SWAP_WITH_HOTBAR = true`,
  `src/client/Nights/Career/Bag.luau`; `UI/Hotbar` gains `onSide`, `items`, `press`; lead,
  commit `d953e50`). The owner: "ensure that you have that b switcher, like the q page
  turned, so a user can switch their inventory to show the loot on the right of the
  screen,so they switch spots, that way a user can access the item loot they picked up
  with 1-0 keys". B already turned the hotbar's squares over to the bag (`BagBar`, keys 1
  to 0 take a thing into your hands); what was missing was the other half: the column on
  the right kept showing the same loot. Now, while the bag has the squares, the column
  holds what the squares held: the items on the hotbar's page, a name and a picture a
  row, under ITEMS (ITEMS 1/3 with more than a page). B again, or Q, and both go back.
  With the cursor free a click on an item's row is its square's press (in your hands, or
  put away). Seen live by the lead with a full bag: before B the column read BAG 8/8 $233
  and the squares LIGHT, BAT, PISTOL…; after B the squares read $54, $25, $22… and the
  column ITEMS 1/3 with LIGHT, BAT, PISTOL, AK-47, FLAMER, NAPALM, MINIGUN, FIRE STAFF,
  AXE, GRENADE, every name fitting its row; key 1 took the phone out (7 of 8); B again
  put the loot back in the column (BAG 7/8 $179); console clean. Not exercised: the
  click on an item's row (no mouse in the test harness), touch, a pad. `false`: the
  column is the loot's always.
- **Footnote: giving our own models and scripts away on the Creator Store — looked into, then
  shelved by the owner** (2026-12-15; nothing was uploaded or listed). The owner: "i wanna
  give back to the community, so for all the assets we made and have in the game, like the
  creeps, gnomes, etc, and whatever, murphy, bigfoot, etc, you can upload them and list them
  for free in the creator store", "and whatever other nice scripts we made, like the flash
  light lighting"; then, told what follows: "actually, yeah forget about the give away,
  since this is a moderation risk, i'll do more research on my own to see if similar things
  have been uploaded before i decide", "but let's keep it in the footnotes in case i do
  decide and we come back to this". What was found, for when it comes back:
  - *What is ours.* In `assets/CreatorStore.rbxm`: the 67 loot props, the Shade, the Cultist
    and the napalm launcher (Roblox Studio's own mesh generator); the teacher, Bigfoot, the
    gnome, the cave, pale cave, hall and forest creeps, the ghost kid, the bat, the rat, the
    pistol and the rifle (Hunyuan3D 2.1, from images). Every mesh and texture in them is in
    the owner's own inventory (read in Studio). Everything else in that file, the `Career`
    props, the cars, the trees, the tool shed, carries another creator's asset id and is not
    ours to list.
  - *What gave the owner pause.* The Hunyuan3D 2.1 licence claims no rights in outputs but
    says they must not be distributed in the EU, the UK or South Korea, and the Creator
    Store is worldwide. The teacher is a realistic human figure: listable only if the face
    is no real person's. Several creeps and the ghost kid are bare-bodied, which a public
    listing's moderation may reject, at a cost to the account. The 70 Roblox-generated
    models have none of these.
  - *The route.* Studio's `AssetService:CreateAssetAsync` answers "not available yet" in
    this Studio. The Studio bridge's `open_cloud_invoke` can upload a `.rbxm` (Open Cloud
    Assets API, `POST /assets/v1/assets`, `model/x-rbxm`) and list it free
    (`POST /cloud/v2/creator-store-products`, `published = true`, a USD base price of 0),
    as the signed-in creator, once the owner grants it in Studio (Assistant Settings → MCP
    Permissions): the scopes `asset:read`, `asset:write`, `creator-store-product:read`,
    `creator-store-product:write`, and the folder the files are in. None was granted. The
    store allows a verified account 200 models in 30 days, and bars scripts that load
    remote code or are obfuscated.
  - *What is kept.* Branch `give` (on GitHub, not merged): `tools/studio/give.py`
    (`stage`, `check`, `upload`, `list`, `status`) and `assets/give/manifest.json` (82
    models with store names and descriptions; the 12 Hunyuan ones marked to wait for the
    owner). `stage` and `check` were run: 82 files written by Studio, each read back as one
    root with no scripts, the props looked at in a grid. `upload` and `list` have never
    run. A standalone flashlight kit was started and stopped before any of it was written.
- **Police tiers 3 to 5 carry what the owner listed, and a response is two vehicles**
  (`src/server/Nights/Career/Squads.luau`, new; fields `Squads.LOADOUTS_V2`,
  `SUPER_THROWS`, `LANCER_SWITCH`, `SMOKE_SCREEN`, `PAIRS`, each `true`, and the locals
  `SAME_AS_ONE`, `MORE_CARS`; agent *tiers*, commits `c58f861`, `326dbda`, `c50ea75`,
  `4621456`, `42f6c19`, `ab400c3`, `b6a8eea`). The owner: "also im not seeing any of the
  level 3 cops using any flame throwers, napalm … level 4 cops can only use laser rifles,
  miniguns, prism guns, casters and they can of course also throw grenades and molotovs,
  one of their tactics tho is throwing a lot of smoke bombs so they can mask their area and
  attack you from within it … level 5 cops use tesla guns, rocket launchers, laser
  miniguns, and plasma bomb launchers, they can also throw plasma grenades and these groups
  have at least two very fast member in each group that uses an electric lance but if they
  cant reach you with it, they'll switch to a prism or caster … each cop response unit
  comes with about 8 members, so an armored truck might carry 4, so two armored trucks per
  response level, of course level 1 would only have like two police cars or so, with two
  cops in each"; and, on the first table: "i didnt say tier 3 is only flame throwers and
  napalm launchers, i said they can also throw molotovs, and use ak47s and miniguns … we
  want to guarantee at least one officer in tier 3 has a flame thrower, and another a
  napalm, like all the weapons i listed they could have for every tier, we want at least
  one officer with it out of the 8". The rule now: every weapon on a tier's list is carried
  by at least one of a response's eight and the other seats are drawn from the list. Tier
  3: flamethrower, napalm launcher, AK, minigun, the riflemen throwing molotovs. Tier 4:
  laser rifle, minigun, prism laser, plasma caster, grenades and molotovs, and smoke they
  fight from inside. Tier 5: Tesla gun, rocket launcher, laser minigun, plasma bomb
  launcher, three seats a truck, the fourth a lancer who falls back on a prism laser or a
  caster. The lance's stun was already there (1.2 s, `LANCE_STUN` in `Prism.luau`).
  Seen live by the lead: `night career squads "sample <tier> <seed>"` twice a tier, every
  list complete; a tier 3 call brought two trucks of four in 40 s, [AK, napalm, minigun,
  flamethrower] and [AK, AK, minigun, minigun], and fire on the ground round the player;
  a tier 4 call [prism, caster, minigun, laser rifle] and [prism, prism, caster, laser
  rifle] with 5 smoke clouds up; a tier 5 call [rocket, Tesla, bomb, lancer/prism] and
  [laser minigun, Tesla, bomb, lancer/caster]; eight tier 3 officers sent after the
  player into the ranch's shut bedroom saw them in 2.1 s and closed to 3 to 5 studs with
  no teleports (one stood stuck 5 s); console clean throughout. The test player, with a
  million health, nine plates and police rounds switched off, was still killed by sixteen
  tier 3 and 4 officers together, and again within 30 s of the tier 5 call. Any one field
  `false`: that part as it was on 2026-12-15 before the file. Left for the owner to weigh
  (the agent's list): tier 5 always has a plasma bomb launcher and a rocket launcher, and
  a bomb takes 110% of full health at its centre, against "accuracy however doesnt improve
  among cops, as we dont want players to get killed too fast"; tier 3's flame stream is
  kept at 6 health a second with no floor fire (`FLAME_BURN`, `FLAME_FLOOR`; 12 and floor
  fire were measured much deadlier); tier 4's smoke is close to a whiteout (`SMOKE_MOST
  6`, `SMOKE_GAP 5`); sixteen heavy officers can be out at once (`HEAVY_PAIRS 2`); a tier 5
  truck that comes alone has two lancers and five officers.
- **Two buy buttons, cash and Robux, on everything the store sells** (`Config.RobuxBuy =
  true`, `Config.RobuxProducts`, `Config.RobuxStudioStandIn`, `src/shared/Config.luau`;
  `Economy.RobuxPoints`; agent *econ*, commit `7c6e045`). The owner: "well there should be
  a button on the website to buy with either robux or cash, if you press enter and have
  enough cash it buys it, otherwise gives you the buy with roblox option, but you could
  also just click a button to buy for the cash or with roblox". Every row at the truck
  computer and the lobby's buy card has the cash price and, beside it in green, the Robux
  price; Enter (E on the lobby card) pays cash when there is enough and opens the Robux
  purchase when there is not. The Robux prices, final: seven and no more, 12, 24, 49, 99,
  199, 299, 399 ("actually, you're right, 4.99 is really expensive, let's add a 12 tier,
  and push everything down a tier, so 3.99 will be the max price for anything", "that way
  the lower prices encourage players to buy more"; this replaces the 24 to 499 recorded
  above). A thing's Robux price follows its cash price: 399 from $100,000, 299 from
  $80,000, 199 from $60,000, 99 from $40,000, 49 from $20,000, 24 from $10,000, 12 under
  that. One Developer Product a price: an order is written to the player's record when the
  prompt opens and delivered when Roblox's receipt for that price arrives; a receipt with
  nothing to deliver pays cash instead. Until the products exist every `ProductId` is 0 and
  a thing has its cash button alone, except in Studio, where a stand-in delivers without
  spending anything. The GET CASH offer is not shown while this is on (its code is kept).
  **For the owner to do:** in the Creator Hub make seven Developer Products priced 12, 24,
  49, 99, 199, 299, 399 Robux (generic names such as "Supply order 12": Roblox's prompt
  shows the product's name), paste each id into the row of that price in
  `Config.RobuxProducts`, publish. Seen live by the lead as a brand-new player with $200:
  the till's pistol page read "$9,800 short" with a dimmed $10,000 and a green 24 Robux;
  Enter delivered the pistol with the cash unchanged; in the lobby the card had $10,000,
  24 Robux and NO, the real E key delivered the pistol with $5,200 unchanged, and with
  $30,200 Enter bought the AK-47 for cash ($5,200 left); console clean. Not testable
  yet: a real product, Roblox's prompt, a real receipt and data-store save. `false`: the
  store as it was, GET CASH included.
- **Rounds in bulk: ×1, ×10, ×100** (`Economy.BULK_ROUNDS = true`, `Economy.Bulk`,
  `Economy.ReserveBoxes`, `src/shared/Economy.luau`; agent *econ*, commit `271c92f`). The
  owner: "and when buying bullets, make it so players can multiply the amount they're
  buying by 10x, so by default you buy a certain amount, but you can press some thing to
  increase the amount you wanna buy by 10x, up to 2 times, so you can see how much it'd
  cost … it'd be nice if a player but more in bulk, we give them some extra bullets". A
  rounds row has three cells, ×1 ×10 ×100 (click one, or X steps round), and the row shows
  what that buys and costs: ten boxes come with 10% more free, a hundred with 20%. A gun
  still carries what it carried; the rest waits in the truck (saved as `Career.Reserve`,
  a new key inside the existing `Career` record, nothing renamed or dropped) and fills
  the gun in the lobby, at base, at a job's start and at the truck's computer, not out in
  town. Seen live by the lead: the pistol's row at ×1 "84 rounds · 0 in the truck" $100
  and 12 Robux; ×10 with Enter took $1,000 and put 924 in the truck; ×100 read "8,400
  rounds +1,680 free", $10,000, 24 Robux, and Enter while $5,900 short delivered 10,080
  with the cash unchanged. The agent's own choices, for the owner to overturn: the truck
  holds at most 1,000 boxes a gun (the row reads "Reserve full"); ×1 is always a whole
  box; X at the computer is the amount's key; pranks have no Robux button. `false`: one
  box an order, no reserve.
- **The store says "Kept for good"** on gear and guns while `GEAR_FOREVER` is on (lead,
  commit `e6e611e`): it said "Yours till it's lost", which is no longer so. Seen on the
  gear and weapons pages. And the one part of the B swap not exercised above now is: with
  the bag on the squares and the cursor free, a click on the AK-47's row in the column
  put the AK in the hands and left the loot on the squares.
- **Indoor lag, by what the player sees: tried twice, nothing shipped** (agent *perf*; no
  commit). The owner: "if you can optimize this based on what players are actually seeing
  or some smart heuristics or whatever, that'd be good … if not, then, well look for a
  solution in the future, but not for now". Holding still the people the camera cannot
  see cut the shadow work by 85% in a plain house with nobody walking, and by 1 to 4% in
  the police station, the gas station and a guarded house: guards, officers and sweeping
  camera heads, which the client cannot hold, keep the lamps redrawing. Putting out the
  lamps that light nothing in view cut it by 40% and 29% in two houses (3% at the
  station, 10% at the gas station), but an audit along walked routes found a lit patch
  missing in view in up to 9% of frames upstairs (through doorways and down the
  stairwell), so it was not kept. What a later try needs: which lamps can light what is
  seen from each room, taken from the builders' own room and doorway data
  (`Houses.luau`, `LandmarkKit`) and not sampled at run time; failing that, never put out
  a lamp on the camera's own storey; and the audit run to zero before anyone looks.
- **The standing summary: `docs/WORKING.md`** (lead, 2026-12-15; the owner: "we've done a
  lot of things, ensure that a proper and concise documentation of our preferences and
  techniques is being maintained accordingly", "and maintained"). One short file in two
  parts: the owner's standing preferences (how to work with them, how the game should
  feel, money, limits on content), and the techniques (the lead and the agents in side
  worktrees, merging, test windows, a switch and a debug command per feature, where each
  thing is written down, the traps that cost time). It is kept current by rule: `CLAUDE.md`
  now says a stated preference or a changed technique updates it in the same push as this
  file's bullet, and what no longer holds is removed. The test-window launcher that lived
  only in a scratch folder is in the repo as `tools/studio/qa.sh <tree> <name>
  [edit|close]` (the window's id goes to `<tree>/build/<name>.id`); run once from the repo:
  it built the tree, opened its own window, started a heist (`"Phase":"Heist"`), and
  `close` shut that window and no other. `tools/studio/README.md` lists it, with the mouse
  actions the Studio bridge takes.
- **The revive fee** (`Economy.REVIVE_FEE = true`, `src/shared/Economy.luau`; new
  `src/server/Nights/Career/Revive.luau`; agent *econ*, checked live by the lead, 2026-12-15;
  the owner: "and maybe if a player dies, and runs out of lives or everyone dies, they can pay
  some revive fee as well"). Out of hearts on a job, the down screen shows two buttons where
  GET BACK UP stands: cash and Robux. Space, Enter or a pad's A pays cash when there is enough,
  otherwise it opens the Robux purchase; neither works for the first 3 s after the fall. The
  fee is `ReviveFee = 5000` for a player's first paid revive of a job and `ReviveGrowth = 2`
  times the one before after that ($5,000, $10,000, $20,000, no cap; 12, 24, 49, 99, 299, then
  399 Robux), and it starts again at the next job. They stand up in the back of the truck with
  `ReviveHearts = 1`. When the whole crew is out the truck no longer leaves at once: it waits
  `ReviveWait = 20` seconds, counted down on the down screen ("Out of hearts · the truck leaves
  in N"), and up to `ReviveBuyWait = 30` more while a Robux purchase is open. The server
  decides everything: the client only asks, a burst of requests charges once, and a receipt
  that arrives late or for an earlier revive is paid out in cash. Testers (100 hearts) and the
  brawl are never offered it. Off: the bare out screen and the truck leaving 3 s after the
  last fall, as before. Seen by the lead with the real Space key: out with $200,000, "GET BACK
  UP $5,000 SPACE" and "12 ROBUX", paid, up in the truck with 1 heart and $195,000, still on
  the job; out again with $5,000 against $10,000, Space took the Robux stand-in, cash
  unchanged. Not seen: two players, a real Robux prompt (the products are not made yet), a
  pad, touch.
- **What happens to the bag** (three switches in `src/shared/Economy.luau`, all true; the
  owner: "reviving shouldnt make you drop and lose all your loot, it should stay in your
  inventory, but if say you're player with other people and then you die, and its 7am, you
  should lose all the loot you picked up in your inventory since you were dead, other players
  should bring back whatever they had in their inventory"). `DOWN_KEEPS_BAG`: going down,
  getting up on a heart, an arrest and a paid revive leave the bag as it is (before, every fall
  spilled it at the body). `BAG_RIDES_HOME`: at 7 AM what is in the bags of players who are up
  comes home and is heaped behind the truck with its load, to carry to the crate (before, every
  bag was emptied at 7 AM, on your feet or not: "8 left out there"). `OUT_AT_SEVEN_LOSES_BAG`:
  a player who is out of hearts when the truck leaves, at 7 AM or because everyone is out,
  loses their bag and is told so at base. Down with a heart to spare still counts as up. The
  truck's own load always comes home. Seen by the lead: a heart fall and both paid revives
  kept 8 things ($300); on my feet at 7 AM those 8 were at base and the bag was empty; out at 7
  AM with 8 things ($219), nothing was added at base. Console clean. Not seen: an arrest with
  the bag kept, two players (one bag lost while another comes home). Open for the owner: Space
  pays with no confirm step; with the bag kept, a downed player's loot is no longer on the
  ground for the crew; quitting mid-job and the cult's cell still drop it.
- **The teacher ("Murphy") is out of the game** (`Config.Teacher = false`,
  `src/shared/Config.luau`; lead, 2026-12-15; the owner, getting ready to publish for a test
  with friends: "you can probably just remove murphy entirely from the game, he's rare
  anyways, and he probably wouldn't pass a check, leave all the other monsters tho"). A job now
  has no monster of the engine's: `Monster.spawn` builds nothing for a profile with `none`,
  which `Career/Monsters.profile` and `Career/init`'s fallback return; `Career/Monsters` never
  rolls for him; the lobby no longer keeps a still copy of him in
  `ReplicatedStorage.LobbyWatcher` (it was there for the old jumpscare prank). His model,
  `Monsters.Teacher` (223 instances), is out of `assets/CreatorStore.rbxm`, written by Studio
  from the lead's own Edit window; the file before is
  `backup/creatorstore/CreatorStore.before-no-teacher-20261215-1323.rbxm`. Compared by lune:
  the listing differs by that one model, and all 1,737 other parts are where they were (0
  moved). Every other creature is as it was. `true` needs the model put back first. Seen live:
  a job with no monster body in the world, no `LobbyWatcher`, an empty `CreatorStore.Monsters`;
  `career teacher` answers "the teacher is not in the game"; 20 dead and the clock past 1 AM
  brought nobody; guns, a grenade, a spawned grinner, 7 AM, a second job on the new town and the
  brawl command with a clean console. What still holds him: the old store files in
  `backup/creatorstore/` and his source files (`assets/monster/`), which are in the repo and not
  in the game.
- **Publishing for a test with friends** (2026-12-15; the owner: "if you can i think you can
  just publish the game for testing also, so i can try it out with friends"). The lead cannot
  publish: the Studio bridge's `save_place` "Never publishes", it has no publish tool, and its
  Open Cloud call uploads asset files only, not a place. So the owner publishes: open Place1 in
  Studio, **Connect** in the Rojo plugin (that also takes the teacher's model out of the place's
  store), then File, Publish to Roblox; who may join and the server size are set on the Creator
  Dashboard. What a live server does differently, read in the code: the debug hook
  (`GigglesDebug`) exists only in Studio; a tester is anyone in Studio and, on a live server,
  only the game's owner (`server/Data.luau`), so the owner has everything unlocked, $100,000 and
  100 hearts there while friends start with the flashlight and $200 (`Config.TestUnlock = false`
  makes the owner a regular player too); with no Developer Products made (`ProductId = 0`) no
  Robux button is shown at all (`Config.robuxOffer`), so everything is cash; saves are real.
- **The game's name: Thief Crew Simulator** (lead, 2026-12-15; the owner: "well ideally rename
  the project or the game, Thief Simulator"). "Thief Simulator" as written is the title of an
  existing burglary game series (Noble Muffins / PlayWay, 2018, a sequel in 2023, a third in the
  works) and of several Roblox games, so the lead asked before applying it and offered three
  names of our own; the owner picked "Thief Crew Simulator". It is in `README.md`, `CLAUDE.md`
  and the Rojo project's `name` (`default.project.json`). Nothing in the game shows a title, so
  no code changed; the lobby's depot sign still reads NIGHT WORK, the mode is still `Career`,
  and file names such as `build/heist.rbxl` keep the old working title because the Studio
  helpers and the owner's window go by them. The owner also chose to rename the GitHub
  repository: `Valx01P/roblox-place1` is now `Valx01P/thief-crew-simulator` (GitHub redirects
  the old address; a clone elsewhere keeps working and can be pointed at the new one with `git
  remote set-url origin https://github.com/Valx01P/thief-crew-simulator`). The name on Roblox
  itself is the owner's to set, on the Creator Dashboard or when publishing. The folder on disk
  is unchanged.
- **Night lighting, a switch in every room** (new `src/server/Nights/Career/RoomLights.luau`;
  agent *lights*, checked live by the lead, 2026-12-15; the owner: "by default, only the gas
  station is lit up at night, the apartment hallways (since in an apartment the halls are
  shared space) and the police station are all lit up ... but all other houses will have their
  lights turned off, since people are trying to sleep, except for the party house, and each
  house will have a light switch in each room, they will all be off by default, if an npc is up
  and moving they'll turn on the light and see what's going on, every place will have lights,
  except the abandoned house ... the jewelery/tech/clothes shop will always have lights off,
  since it's night and they're closed", and then "porch lamps and closed signs stay lit,
  officers searching a house turn on the lights in a room if its not turned on and they're in
  it, the fire exit of the apartment is locked from the outside, open from the inside, a dark
  room should make it like 50% harder to see you, the descruction mechanics lgtm"). Six
  switches at the top of the file, each off restoring what was there before:
  - `NIGHT_LIGHTS`: the builders declare rooms (`RoomLights.begin / room / door / finish`) and
    one registry owns every room's lamps. Lit with no plates: the gas station, the police
    station, the apartment block's hall on every floor. Lit with plates: the party house. Dark
    with plates: homes, hood and rich homes, the mansion, garages, apartment units, the tech,
    jewellery and clothes shops. The abandoned house: nothing. Porch lamps, shop signs, canopy
    lamps, floods and street lights are not in the registry and stay as they were.
  - `SWITCHES`: a wall plate (rocker, two screws, an amber dot that glows while the room is
    dark) beside a doorway inside each room; E flips it with the switch click, no text. One
    plate works every lamp in its room. The server wants the player on the room's side of the
    wall.
  - `PEOPLE`: a resident who is on edge, fleeing or coming back puts the light on where they
    are, and it goes off again 60 s after the last of them was up (`PEOPLE_OFF_AFTER`); a guard
    does the same when alerted, not on patrol; an officer on foot in a dark room turns it on
    0.6 s later and it stays on.
  - `TRUE_LIT` and `DARK_ROOM_SIGHT = 0.5`: indoors only the room's own light counts as lit,
    and a dark room halves how far anyone sees a player. Same room, lit / dark: a resident 22 /
    11 standing, 10 / 5 crouched; a guard 24 / 12 and 16.8 / 8.4; an officer 24 / 12 and 10.8 /
    5.4. With the flashlight on the dark hides nobody (22, 27.6, 30 either way).
  - `APARTMENT_OPEN`: the lobby door has no key, and in the shared hall a player is nothing to
    the block's people, guards and cameras; inside a unit the usual cry and call. The fire exit
    keeps its key from outside and opens from inside, as every latched door already did.
  - What falls: a plate on a wall that goes is gone and its room can no longer be switched by
    anyone; a fixture that comes down stays dark for good (`LAMPS_OUT`, as before).
  Debug: `night career lights [state | list <id> | on|off <id> | all on|off | default | room
  <id> <n> | here | near | audit | sight | noise]`. Seen by the lead on the merged tree: the
  defaults per kind as above (apartment 4 of 28 rooms on, gas 2 of 2, police 4 of 4, party 4
  of 4, every home, the mansion and the tech shop dark), 161 plates and every one "ok" in the
  audit; the real E key at a living-room plate turned it on ("ON by player") and off again; in
  that dark room a resident sees a standing player at 11 studs; a crash on the plot put two
  residents' rooms "ON by person"; 27 s standing in the apartment's ground-floor hall, "to its
  people: nothing (in the block's shared hall)", nobody wanted; after a blast at a ground-floor
  wall five plates read GONE, E on a surviving plate whose lamp had fallen gave "ON (no
  light)" with the lamp still dark, E on a basement plate lit its standing lamp; console clean.
  The agent's measurements: within 80 studs of the camera the lamps casting shadows fell from 7
  to 2 in a house, 25 to 12 in the apartment hall and 10 to 2 in a shop, shadow-map draw calls
  by 40 to 55%, but the render time per frame did not measurably change (4.7 to 8.2 ms either
  way, frames capped at 16.7 ms). The cost: about 1,100 more parts (the plates), and a pass
  twice a second of 0.7 to 1.7 ms, with rare spikes (14 and 57 ms seen) whose cause was not
  found. Not seen: two players, a car through a wall with a plate, fire, the officers and
  guards by the lead (the agent saw both). Open for the owner: the fire exit stays unlocked
  from outside once opened from inside; a few plates sit 8 to 18 studs from their doorway
  where cabinets take the wall; officers light any dark room they walk into, shops and units
  included; cameras see less in a dark room by the old rule but do not get the 50%.
- **The orbital strike** (`ORBITAL_STRIKE = true` in `src/shared/Nights/Career.luau`, its
  numbers in `ORBIT` beside it, the prices in `Economy.Orbit`; new
  `src/server/Nights/Career/Orbit.luau` and `src/client/Nights/Career/Orbit.luau`; agent
  *orbit*, 2026-12-15). The owner: "another weapon you can add to game, is an orbit strike, so
  its like one of those hand switches you hold with like a big red button and antenna, and
  while holding it, you see a vertical dashed line where you're aiming, so it can go on top of
  objects in the game, and when you confirm your selection and press, in 3 seconds, a massive
  building level explosion comes down and destroys it, like a mega bomb, so you buy the
  controllers, and each orbital strike "ammo" costs 10k each, the controller itself costs
  50k", then: "okay nevermind, make the orbital strike beacon cost like 2k instead of 10k
  each".
  - The controller is a one-hand trigger box: a red button under a flipped-up yellow guard, a
    telescopic aerial with a lit red tip, a small screen. $50,000 on the WEAPONS page, kept
    for good as every weapon; it comes with one beacon.
  - With it out, a red dashed line runs from the sky to the top of whatever the crosshair is
    on, with a ring as wide as the blast (45 studs). A click calls the strike there; 3 seconds
    later it lands. Aimed at the sky, or within 70 studs of base camp, the line turns to the
    "can't" look and nothing is called or spent.
  - The blast is a grenade's at 45 studs instead of 12 (people, creatures, glass, safes, the
    police called), cars, police cars, pumps and the helicopter within 45 studs are hurt
    (`CarDamage = 900` at the middle), and the building is torn down in 7 waves 0.12 s apart.
    It hurts the caller and the crew too.
  - A beacon is one strike: $2,000, sold on the rounds rows (×10 is 11 for $20,000, ×100 is
    120 for $200,000). The controller carries 5; the rest wait in the truck. In Robux: the
    controller 99, a beacon 12, ten 49, a hundred 399. Two calls are at least 1.5 s apart; in
    the town brawl it is endless with 30 s between calls.
  - `false` on the switch: no row, no store line, nothing in a kit or on a hotbar, and neither
    Orbit module runs.
  Debug: `night career orbit [state | give | strikes <n> | fire | at <x> <z> | aim |
  numbers]`. Seen by the lead on the merged tree (four checks pass, 214 files): as a tester
  the square reads "ORBITAL ∞" (page 3, key 0); the controller in the hand, the dashed line
  down to a house's roof ridge and the ring on the lawn; aimed over the roof into the sky,
  no call; aimed at the roof, "coming: 1 at (4147.0, 23.9, -46.8)", then "3.001 s from the
  call to the blast · blast 7.6 ms · torn loose 640: 173 in 20.4 ms, 180 in 6.1 ms, 174 in
  8.1 ms, 113 in 8.3 ms", the server's heartbeat 61.2 before and 59.9 after, and the house a
  heap of rubble under a smoke column; every room of it "plate GONE" with its lamps down, and
  three rooms next door lit by their people and off again a minute later. As a new regular
  player: a beacon without the controller refused; the controller $60,200 to $10,200 with one
  beacon in it; a beacon $10,200 to $8,200; ×10 with $8,200 "broke"; four more to $200; the
  square "ORBITAL 1", a strike called and landed (3.002 s), "ORBITAL 0", and the next press
  called nothing. Console: no script error; "Failed to load sound : Rate limited by the
  client" twice after the strikes (Roblox's own limit on sounds loaded at once, no id given;
  which sound was dropped is not known).
  The agent's measurements: the apartment block takes two strikes (1,600 parts that can move;
  the first takes its middle and top floors) and dipped to 41 frames a second for 14 s; a
  strike on the mansion stalled the server 134 ms once; a strike on the truck throws its loot
  out, not destroyed. Not seen by the lead: the Robux buttons, ×100, the brawl, cars or the
  helicopter hit, anyone killed by it, the apartments and the mansion, the refusal near base
  camp, two players, and how it sounds (nobody has heard the volumes). Open for the owner:
  one press calls it, with no second confirm; no thumb is modelled on the button (it read as
  a white block on the arm); `Share = 4` kills the caller within about 35 of the 45 studs in
  the open and 17 behind a wall; with the switch turned off a save would drop the controller
  and its beacons (reasoned from the code, not tested).
- **A switch for the police music** (`MUSIC_SWITCH = true` in
  `src/client/Nights/Career/Heat.luau`; lead, 2026-12-15). The owner: "also have an option to
  turn off the police music, like that you can click on it, maybe on the top left or
  something, idk, or bottom right, yeah, bottom right would be good". While a player is in the
  career mode a chip stands in the bottom right corner of the screen, in the look of the
  hotbar's chips: the key's cap (M), "MUSIC", and ON or OFF (OFF in red). A click on it (Tab
  frees the mouse, as for any button in play) or the M key turns the chase music off and back
  on. Off, the music fades out if it is playing and does not start; the radio crackle and the
  two lines under the clock are unchanged. The choice is each player's own and is saved with
  their data: player attribute `PoliceMusicOff`, the record's `PoliceMusicOff` (written only
  while it is off, so older records are untouched), Request `PoliceMusic`. While the scooter's
  or a pack's gauge has that corner, the chip stands above it; on a touch screen it is under
  the money instead. `false` on the switch: no chip, no key, the music plays for everyone.
  Seen by the lead: wanted, the cue playing at 0.25; the real M key, the chip "OFF", the
  attribute true, the cue fading and gone 4 s later; wanted again while off, no cue; M again,
  "ON" and the cue back at 0.25; Tab and then a click on the chip, "OFF", and `econ record`
  holding `"PoliceMusicOff":true` (no key at all while it is on); on the scooter the chip at
  y 477 to 541 over the gauge at 549 to 637; console clean. Not seen: a click with the mouse
  locked does nothing by design (Tab first), the touch layout, the packs' gauge (the same code
  as the scooter's), a save written to a real data store and read back (a local place has
  none), two players.
- **Hearts are lives and never more than the mode's; health is its own bar** (agent *hp*,
  2026-12-15). The owner: "also my mistake, when i said 95 hearts, I THOUGHT THAT WAS THE HP
  BRO, like how many bullets and whatever damage you take, no, you cant buy more than 3 lives
  per the game, you can buy more hp, and whatnot, like i thought the hearts were the hp, as i
  dont see a healthbar for us, in any case i was referring to give us a hugge healthbar so i
  dont die instantly, max lives will only ever be three, and that's on easy mode, medium 2,
  hard 1". This corrects two earlier entries built on that mix-up (`Config.TestLives = 100`
  with the HUD's "+95x", and `Economy.HEARTS_FROM_ONE`'s five hearts).
  - `Economy.LIVES_MODE_CAP = true` (`src/shared/Economy.luau`): nobody has more hearts on a
    job than the truck's mode gives, Easy 3, Medium 2, Hard 1. A regular player still starts
    with 1 and buys Second chance, which now has two levels ($2,500, $8,000): hearts are the
    smaller of 1 + its level and the mode's. On Hard it adds none, and its store row says so.
    A record holding level 3 or 4 keeps its number and reads as the top. A tester has the
    mode's full count without buying. The truck's panel reads "MODE · max hearts" and draws
    each mode's hearts again; the HUD draws at most three. `false`: the rule before it (five
    hearts by buying, a tester's 100, "+95x").
  - `Config.TestHealth = 2000` (`src/shared/Config.luau`): with `TestUnlock` on, a tester's
    body in Career has 2,000 health on every fresh body, and the Health upgrade's 25 a level
    goes on top. 0 or nil: 100 like anyone. Not applied in the town brawl.
  - `TEST_BAR_ROUNDS = true`, `TEST_ROUND = 50` (`src/server/Nights/Career/Wounds.luau`): a
    police or guard round was never health (the first wounds, the second downs, whatever the
    bar), so 2,000 health alone stopped two rounds like 100 does. On a tester's bar a round
    now costs 50 health and nothing else while more than 50 is left. A regular player's body
    is unchanged: two rounds. `false`: a round is the same for everyone.
  - `HEALTH_BAR = true` (`src/client/UI/HUD.luau`): a thin red bar under the hearts, bottom
    left, with the number at its right end and a paler piece for what was just lost. 96 px at
    100 health, 12 px more a Health level, 200 px at the most. Shown while up in Career (job
    and base); hidden when down, spectating, in the lobby and in the town brawl. `false`: no
    bar.
  - The Health upgrade is now named "More health" in the store ("More HP: 25 more health a
    level on your health bar. 100 to start, 175 at the top."); its id, saved key and prices
    are as they were.
  - Two fixes found on the way: health now comes down with MaxHealth when it drops (it read
    "2000 / 100"), and a death by a round holds health at 0 until it is taken (once, the
    body's own regeneration lifted it first and the player stood there shot and alive).
  Debug: `night career econ hearts` (it also deals the hearts again). Seen by the lead on the
  merged tree (four checks pass, 214 files): a tester on Easy "a job starts with 3 · tonight
  3 of 3 · health 2000 / 2000", three hearts and the bar on the HUD; five rounds, "Bar ×5 ·
  health 1750 / 2000" and "1750" on the bar; three more rounds at low health, dead, Lives 2
  of 3, the real Space key, alive at 2025 / 2025; as a regular player 1 heart and 100 / 100,
  Second chance bought twice (3 hearts) and a third buy "max", More health bought (125 / 125),
  one round "Wounded ×1 · health 44 / 125"; the police music chip still in its corner; console
  clean. The agent saw also Medium (2) and Hard (1) for a tester and a regular player, the cap
  holding a bought level, the store rows and the truck panel, the bar refilling, a bleed-out,
  each switch off (in pairs), and real police fire on Hard at tier 3: 2000 down to 1365 in a
  minute, never downed.
  What a 2,000 bar does not help against (the agent's reading of the code, not played): any
  damage taken as a share of MaxHealth (grenades 0.35 to 0.7, a rocket 0.6, the plasma bomb
  and the orbital strike at their middle, car and pump blasts 0.7, tesla, prism, caster,
  lance, the gunship, the lasers), and what is not health at all (an arrest at tiers 1 and 2,
  the taser, drowning in a sunk car, bleeding out, the cultists' cell). It does help against
  plain amounts: fire, falls, bites and charges.
  Not seen: a live server, two players (a crew revive, a down that is not a death), narrow
  screens, the Robux path, each switch off alone. Open for the owner: whether the mode should
  give its hearts outright instead of 1 plus what is bought (the lead's reading of "you cant
  buy more than 3 lives"); whether rounds should take health for regular players too (today
  two rounds down anyone, and body armor is what stops them, so the health bar does not count
  bullets for a regular player); the bar is slim (5 px); under real fire the health fell
  faster than the landed rounds explain and the cause was not found; the hearts still show in
  the town brawl; a tester now has three lives at most, so a tester can meet the revive fee;
  Second chance can still be bought to level 2 while on Medium, where only its first counts.
- **2026-12-16. Robux prices one more step down: 299 is the most.** The owner: "also i
  changed my mind, instead of making the most expensive items in the game cost 399, make them
  cost 299, and everything goes down a tier, if something is already at bottom robux price
  tier, it stays at that cheap price, this encourages players even more to spend haha".
  `Economy.RobuxPoints` (`src/shared/Economy.luau`) is now six rows: $100,000 and over 299,
  $80,000 199, $60,000 99, $40,000 49, $20,000 24, and everything under $20,000 is 12. The
  switch is `Economy.ROBUX_TOP_299` beside it; off is the mapping of 2026-12-15 (kept as
  `ROBUX_POINTS_399`). The cash prices did not move. Nothing costs 399 now, so its row in
  `Config.RobuxProducts` needs no Developer Product: six to create, not seven. The revive fee
  in Robux follows the same rule: 12, 12, 24, 49, 199, then 299. One number the lead chose: a
  12 receipt with no order on record now pays $10,000 in cash (it was $5,000 when 12 covered
  things under $10,000; it covers things under $20,000 now).
  Seen by the lead (four checks pass, 214 files; own test window): `night career econ "robux
  prices"` listed every thing, "12 Robux: 99 things · 24 Robux: 6 things · 49 Robux: 6 things ·
  99 Robux: 10 things · 199 Robux: 5 things · 299 Robux: 6 things · 399 Robux: 0 things ·
  every price has a row in Config.RobuxProducts" (the fire staff, the plasma bomb and the
  jetpack 299; the rocket launcher and the rotor pack 199; the AK-47 24; the pistol 12). As a
  new player through Studio's stand-in receipt: the fire staff ordered at 299 and paid, the
  pistol at 12, the rocket launcher at 199, each "PurchaseGranted" with the cash untouched,
  and a gun already owned "not on Robux sale"; a 299 receipt with no order paid $100,000 and a
  12 receipt $10,000. Console clean. Not seen: a real Robux purchase (no products exist yet),
  the store's cards on screen, the switch off.
- **2026-12-16. The scooter: Shift held is 60 mph.** The owner: "also if you press shift while
  riding the scooter, you should be able to reach 60mph, its like the run for the scooter".
  With Shift held (the stick's click on a pad) the most it does is 80 studs/s, 60 on the
  speedo, where it was 67 and 50; let go and it eases back to 50. The camera opens a touch
  wider past 50 (83 at 60). Nothing is spent on it (no stamina). The switch is
  `SCOOTER_BOOST` in `src/shared/Nights/Career.luau`; the numbers are `BOOST` / `BOOST_TOP` in
  `src/client/Nights/Career/Scooter.luau`. The server already took a rider's word up to its
  `TOP × 1.2` (80.4), so it needed only a comment.
  The lead's call: Shift was already the drift ("press shift while moving and it will drift in
  your direction, so you can make sharp turns"), and it still is. One key now does both: 60
  on the straight, and held in a turn it drifts, from the higher pace. The hint on the hotbar
  and on the speedo reads "Shift: faster, in a turn a drift".
  Seen by the lead (four checks pass, 214 files; own test window, a 600 stud straight of the
  county road): throttle alone "now 50 mph … asking 67.0, doing 67.0 studs/s on Asphalt ×1.00",
  with Shift "now 60 mph … asking 80.0, doing 80.0 studs/s", Shift let go "now 50 mph", "best
  this ride 60 mph (80.0 studs/s)", "0 to 50 mph in 2.1 s"; the speedo's "60 MPH" and both
  hints in a picture; console clean. The throttle and Shift were held by the test's hand
  (`night career scooter "press gas 3.4 shift 2.6 unshift 2.4 let"`, new with this), because
  in Studio 0.751 the movement keys sent through the bridge no longer move a player. Not
  seen: the drift with the boost (it needs the steering keys), a real Shift key, a gamepad, a
  phone (it has no drift button and so no boost), soft ground, two players.
- **2026-12-16. Scooter tricks one after another keep you up.** The owner: "also make it so if
  a player perpetually spams the scooter tricks in midair they can stay in air indefinitely,
  just because its funny". Every trick started in the air now has its own second of being
  held up and its own kick up (`TRICK_SPAM`, `SPAM_POP`, in
  `src/client/Nights/Career/Scooter.luau`); before, a whole time off the ground shared one
  second and only the first trick kicked. Off: as it was.
  The lead's call: the kicks stop 6 studs over where the first trick began (`SPAM_RISE`), so
  it stays up and bobs there instead of climbing without end. Without that it climbed 1.5
  studs a second for as long as Space was pressed (seen: 12 to 47 studs in 24 s, then a fall
  too hard to ride out and a throw). `SPAM_RISE = math.huge` is that again.
  Seen by the lead (own test window, the real Space key tapped every 0.15 s for 22 s): up from
  12.7 to 17.1 studs in the first 3 s, then between 17.0 and 17.7 for the next 20 s, and when
  the taps stopped back on the road and still riding ("last: on", "tricks 81"); console
  clean. Not seen: off a roof, at speed, a wall kick in the middle of it, what other players
  see, the switch off.
- **2026-12-16. The dodge roll.** The owner: "okay one other feature that would be cool, is if
  a player, when they press space to jump, and then they press space again, they go into a
  dodge roll animation, and they cant be hit in this state and they quickly move forward in
  whatever direction they were going to complete the dodge". Built by an agent on the branch
  `dodge` (four commits), checked and merged by the lead.
  - **The press** (`src/client/Dodge.luau`): on foot and in the air from a real jump, a second
    press of Space (a pad's A, a phone's jump button tapped again) rolls. It never takes the
    key from anything else: with a pack switched on Space is still the pack's, on the scooter
    it is still the trick, and the struggle, the cars and getting back up keep it.
  - **The burst**: 36 studs/s easing to a walk over half a second, about 15 studs, the way you
    were steering, else the way you were moving, else the way you face. It stops at anything
    solid and carries through the landing.
  - **Can't be hit** (`src/server/Dodge.luau`, `Game.Dodge`): the client asks and the server
    opens a window of `Config.Dodge.Time` (0.5 s), then a cooldown of 1 s before the next.
    Every hit asks `Dodge.refuse` first: rounds (`Wounds.shot` answers "Dodged"), blasts,
    fire, the taser and stuns, bites, charges, grabs, knocks, the brawl's own health; an
    invisible `DodgeField` on the body stops any bare `TakeDamage` left over. Falls, bleeding
    out and drowning are not hits and still count.
  - **Seen by everyone** (`src/client/Avatar.luau`): a tucked forward turn on the joints, from
    the player attribute `Rolls`; your own camera never turns, the eye dips. A quiet whoosh
    (the bat's swing at 0.16), no text.
  - The switch is `Config.DodgeRoll` and the numbers `Config.Dodge`, in
    `src/shared/Config.luau`. Debug: `night career dodge [state | "roll [seconds]" | numbers |
    "raw [hp]" | "hold <0..1> [seconds]"]`.
  The calls made (the lead's design and the agent's): a cooldown of 1 s; no stamina cost;
  it needs a real jump (stepping off an edge and pressing Space is not a roll); wounded
  players may roll; no roll crouched, carrying heavy loot, seated, riding, flying, down,
  held, hidden or in a lobby truck; an arrest already under way cannot be rolled out of
  (Space is the struggle there), but a roll already going refuses the cuffs.
  Seen by the lead on the merged tree (four checks pass, 216 files; own test window, the real
  Space key): a double press on open road, "Rolls 1 -> 2 · rose 4.59 studs · travelled 15.78
  studs flat (moving from 0.97s to 1.50s) · DodgeField seen on the body true"; a single press
  a plain jump, 0 studs; toward the truck it stopped at the wheel after 10.3 studs; three
  rounds fired during a real roll "Dodged ×3 · health 2000 / 2000" and three after it "Bar ×3
  · health 1850 / 2000"; with the window held open `dodge "raw 50"` "health 1850 → 1850
  (nothing)" and `fall 3` still "-15 health"; on the scooter a double press was a jump and a
  trick, `Rolls` unchanged; console clean. The look from outside is from the agent's
  pictures (the lead's own outside camera did not catch the body): the body turned over in
  the air, tucked, boots up at half the turn.
  The agent saw also: the cooldown refusing a second roll 0.4 s after the first and allowing
  one 2.3 s after; a pack switched on keeping Space; crouched, downed and scooter refusals;
  the taser, a tesla stun and a grenade refused with the window open and landing with it
  closed; a death in the window leaving no field behind; the switch off (a double press is one
  jump).
  Not seen: two players (what another client sees of the turn), a live server (there the
  window opens a ping later than the press), a phone, a gamepad, the lobby, bites, grabs,
  the gunship and the town brawl's hits (the same one-line check, not forced). Known and
  left: the server cannot see whether the player was really in the air, so a cheating client
  could be unhittable for about 0.5 s in every 1.5; rolling on every cooldown while
  sprinting averages about 23.5 studs/s against a run's 20; `tierstats` still counts a
  dodged round as a hit; Bigfoot's charge plays out at a roller and its maul does nothing.
- **2026-12-16. The roll's key is Tab.** The owner, once the roll was in: "oksy, just make the
  roll mechanic be if you press the tab icon, not if you jump while already in the air, that
  way you can roll without doing that", then "tab key i mean". Tab rolls now, standing on the
  ground or in the air, with no jump before it; from a crouch you stand into it. A second
  press of Space in the air is nothing again. `Config.DodgeOnJump` (`src/shared/Config.luau`,
  `false` now) is the switch: `true` is the second press of jump, as it was. The key is
  `Config.Dodge.Key`; the press is in `src/client/Dodge.luau` (`try(true)`, `KEY_STATES`).
  The lead's calls: Tab was the key that frees the mouse pointer for clicking (the music chip,
  say), so that moved to the key over Tab, the backquote (`Config.Dodge.CursorKey`,
  `src/client/Controls.luau`); a phone gets a Roll button left of Crouch; a gamepad has no
  button to spare and keeps A pressed again in the air.
  Seen by the lead (four checks pass, 216 files; own test window, real keys): Tab standing,
  "Rolls nil -> 1 · rose 0.00 studs · travelled 15.89 studs flat"; Space twice, "Rolls 1 -> 1
  · rose 4.58 studs · travelled 0.00 studs flat"; Space then Tab in the air, "Rolls 1 -> 2 ·
  travelled 16.27 studs"; crouched then Tab, "Rolls 2 -> 3 · travelled 15.77 studs"; three
  rounds during a Tab roll "Dodged ×3 · health 2000 / 2000", after it "Bar ×3"; Tab on the
  scooter no roll; the backquote freed the pointer and locked it again and Tab left it alone;
  the turn on the ground in the outside view (V) in pictures, held at 0.3 and 0.55 and in a
  real roll; console clean. Not seen: the phone's button, a gamepad, two players, the ground
  roll from the side (whether a big hat dips into the ground at the bottom of the turn).
- **2026-12-16. The monster mask.** The owner: "also add another wearable item to the game, a
  monster mask, when you were this, all monsters are passive to you and wont attack unless
  you attack first, it should only cost like 2k or something, cheap, you can wear it at all
  times in your inventory like how you attach the jetpack or helicopter, you can give it the
  card skimmers spot". Built by an agent on the branch `mask`, checked and merged by the lead
  (one conflict with the dodge roll in `Minions.luau`'s `bite`: both checks kept).
  - **Gear** `MonsterMask`, $2,000, bought once and kept; a tester has it. Its hotbar square is
    where the skimmer's was (page 2, key 0) and is a switch like a pack's: MASK, MASK ON.
  - **Worn** (`src/server/Nights/Career/Mask.luau`, `MaskLooks.luau`, client `Mask.luau`): a
    red lacquered monster face built in code (brow, ember eyes, snout, tusks, two ringed
    horns), welded to the head and scaled to it; everyone sees it; the wearer's own view never
    does. It stays on with anything in hand, with a pack on the back, through a death and from
    job to job; it comes off only when it is not on you (left at base, dropped, a brawl).
  - **What it does**: one rule, `Creatures.letsBe(model, player)` (`Creatures.luau`, the block
    "The monster mask"), asked by every hunter: the minions' sight, trail, bite and beam, the
    big one, the king's packs, the shades, the walkers, the old house, the lure. A masked
    player is let be by all of them until that player hurts one. That one, and what its
    blow brings out with it, is then theirs for the rest of its life: taking the mask off and
    on forgives nothing.
  - The switch is `MONSTER_MASK` in `src/shared/Nights/Career.luau`. Debug: `night career mask
    [state | on | off]`.
  The calls made (the lead's brief and the agent's): the cultists are people, not monsters
  (`MASK_CULTISTS = false` in `Creatures.luau` is the line to flip; they leave everyone alone
  till hit anyway); putting the mask on in the middle of a chase makes the chaser let go; the
  mask stays on through a death, where a pack switches off.
  Seen by the lead on the merged tree (four checks pass, 219 files; own test window): the
  square on page 2 "9 JETPACK · 0 MASK" and no skimmer on any page; the real 0 key, "0 MASK
  ON", the model on the head; a grinner that had just knocked the unmasked player down stood
  "Idle · PASSIVE: the mask's on and they haven't hurt it" for 24 s, with the mask off went
  "Stalk" then "Chase" and bit (1968 / 2000), and with it on again went "Idle" and walked off;
  three creeps, a shade and a skinwalker passive for 18 s; one pistol shot into one creep,
  "Hurt · NOT passive: they hurt it", and standing beside all three that one "Chase" and a
  bite (1989 / 2000) while the two others at 2 to 6 studs stayed "Idle · PASSIVE"; a Tab roll
  with the mask on; console clean. The look is from the agent's pictures (the face from the
  front, and from 12 studs in the night's own light: it reads as a mask).
  The agent saw also every other kind masked and unmasked (called, hall, gnome, shade kin,
  the king and its pack, Bigfoot and the bigger one, the old house's nine), the store's row
  and a new player buying it ($2,700 to $700), the jetpack with it, a death and getting up
  with it still on, and the switch off.
  Not seen: two players (one masked and one not near the same monster, what another client
  sees), a live server, avatars other than the tester's and three plain bodies (big hair, a
  large head piece), the mask dropped and picked up by someone else, a gamepad, a phone.
- **2026-12-16. The card skimmer is a perk, not an item.** The owner, in the same message:
  "you can give it the card skimmers spot, since i dont like having that as an item, instead
  that should just be like a perk and if you have it unlocked you can crack credit cards". The
  skimmer keeps its id, its price ($2,000), its need (Hacking 1) and its saved key
  (`Career.Tools.Skimmer`), so a player who owns it still does; it has no hotbar square and
  the store lists it under UPGRADES, after Hacking. The switch is `SKIMMER_PERK` in
  `src/shared/Nights/Career.luau`: off, the hotbar tool and its click, as it was.
  The agent's call, for the owner to overrule: there is no key at all. On a job, with a card
  in the bag that your Hacking level runs, standing still for a second starts it ("Running
  the debit card: stand still.", the same four seconds and chirps), the best card first, the
  next a second later; walking off stops it and it starts again when you stand; a hit stops
  it for four seconds. The catch: it chirps (7 studs) whenever you stand still with a card
  to run. The ATM's "Run a card" is as it was. Numbers: `HACKING.SkimStill`, `RunTime`
  (shared `Career.luau`) and the constants at the top of `src/server/Nights/Career/Hacker.luau`.
  Debug: `night career skim state`.
  Seen by the lead (own test window, four cards from `night career cards`): Hacking 0, "a
  card above your level", nothing ran in 6 s; with creeps biting, a run started and was
  stopped each time; away from them at Hacking 3, standing still, the black card to "Cash
  $1670", then the platinum to $720, the gold to $330 and the debit to $120, about 4 s each;
  the four stacks in the bag's column in a picture; console clean. The agent saw also the
  store's rows, the perk bought with the store's own keys, "locked" without Hacking, an old
  record that owns the skimmer keeping it, the cash paid out at base (+$2,480), and the
  switch off. Not seen: saves on a live server, two players. Left as it was: a tester is
  handed the skimmer but not Hacking, so a tester's perk does nothing till Hacking is bought.
- **2026-12-16. The lobby holds the flashlight and the bat, nothing else.** The owner: "now
  just ensure in the spawn, you only have the flashlight and bat, no other loot in your
  inventory, like before you enter a game with friends". Before, the lobby's hotbar showed
  every gun and perk a player owned and a dimmed square to buy each of the others. Now, while
  a player's `Status` is `Lobby`, only the flashlight and the bat are on the hotbar and in
  reach; what they own is on them again at base camp, where the store is. The server holds to
  it too: `Items.has` refuses anything else in the lobby, and `Gun.buy` and `Gun.buyPerk`
  answer "The store is at base camp." The switch is `Config.LobbyBare` in
  `src/shared/Config.luau` (`Config.lobbyBare`, `Config.lobbyBars`; read by
  `src/client/UI/Hotbar.luau`, `src/server/Items.luau`, `src/server/Gun.luau` and
  `Config.gearOnSale`): off, the lobby's hotbar as it was.
  The lead's call, for the owner to overrule: the bat is in the lobby only when it is theirs.
  A new player still starts with the flashlight and $200 and buys the bat ($150 at the
  store), as the owner asked on 2026-12-14 (`Config.BareStart`), so a brand-new player's
  lobby hotbar is the flashlight alone.
  Seen by the lead (own test window): a new player in the lobby with LIGHT alone and $200; a
  gun and a perk asked for from the lobby by request, both refused with the line above and
  the cash unchanged; on a job the bat, a pistol, the gun light and a crowbar bought, LIGHT,
  BAT and PISTOL on the hotbar; back with `Status` `Lobby`, LIGHT and BAT only, the pistol
  asked for by request and refused, 2 drew the bat; on the next job the pistol back on the
  hotbar with its rounds; a session holding every weapon in the game, in the lobby, LIGHT and
  BAT only; console clean. Not seen: the walk back through the HEAD HOME sign end to end
  (the test's own debug commands overlapped; the rule reads `Status`, which that path sets),
  two players, a gamepad, a phone, the switch off.
- **2026-12-16. The owner plays as a regular player, and their record is kept.** The owner:
  "also ensure what you unlock and whatever persists even once you leave the game, like your
  unlocks and whatever, should be easy to track, and now that we're done testing the game,
  just set it up so i have the default starting player configs, and none of the unlocks so i
  can start testing the game if it's balanced and fair on my own, so start and set my stuff
  like a regular player, and of course save whatever i buy and whatnot, i'll be testing this
  for a bit and i dont want my progress overwritten if we can do that, since i'll need a long
  play for this". In `src/shared/Config.luau` and `src/server/Data.luau`:
  - The testing switches are off: `Config.TestUnlock = false`, `Config.TestCoins = 0`,
    `Config.TestFresh = false`. Nobody is handed anything, in Studio or live; a Studio session
    of the place on Roblox reads and writes the player's own record, as a live server does.
    `TestHealth`, `TestLives` and `TestCareerPerks` are never read with `TestUnlock` off.
  - Saving was already there and is unchanged: a record is written when a player leaves, every
    150 s, at shutdown and after each purchase, and only for a player whose record was read.
    Each save now also writes `SavedAt` (a new key; none renamed or dropped).
  - `Config.TestNeverSaved`: a session that `TestUnlock` or `TestCoins` hands anything to is
    read and never written. Before, such a session was saved with the test coins in it. So a
    switch turned on again, by anyone, cannot put test money in a real record.
  - `Config.OwnerFreshStart`: the first time the game's owner joins a session that is saved,
    a record from the testing days (one with no `SavedAt`) is copied to its own key
    (`u<id>_before_fresh_start`) and they start as a new player: $200, the flashlight,
    nothing bought; brightness, the music setting and Robux receipts come along. If the copy
    can't be written, nothing is reset and that session is not saved, so the next join tries
    again. A record with `SavedAt` is never touched, so it happens once. Nobody else's record
    is read by it.
  - `Config.SaveNotice`: each player has an attribute `SaveState` ("saved", or "not saved:
    <why>"), the Output window has a `[Data]` line saying the same, and a session that is
    not saved says so once on the screen for 12 s (`src/client/Main.client.luau`; `HUD.notify`
    takes a time). A saved session shows nothing.
  - A test window no longer depends on the switches: `night career econ tester` (Studio's
    debug hook; `Data.debugTester`, the attribute `TestTester` read by `isTester` in
    `src/server/Nights/Career/Upgrades.luau`) makes that one session a tester's, with every
    weapon, endless rounds, $100,000 (`Config.TestCoinsHook`) and the 2,000 health bar. It is
    refused in a session that is saved. `QA_TESTER=1 sh tools/studio/qa.sh ...` runs it.
  What a local Studio file cannot do: it has no data store, so nothing in it is ever saved
  (it says so on the screen). Progress is kept in the place on Roblox (README: open Place1)
  with Studio Access to API Services on in Game Settings, Security, and on a live server.
  Seen by the lead (own test window, a local file): a new player, $200, flashlight, health
  100, "a regular player", `SaveState` "not saved: this place has no data store (a local
  file). Open the place from Roblox to keep progress" and the same line on the screen in a
  picture; `econ reload` after buying a bat, a pistol, the gun light and a crowbar, "came
  back the same"; `econ tester`, "a tester", 2000 / 2000 health, $100,000, every gun endless.
  The load and save code run against a stand-in data store, patched into the test window
  only and removed again (the two files byte-identical after): the owner over an old record
  (250,000 coins, three guns, no `SavedAt`) started with $200 and no bat, the old record
  under its own key, brightness, music setting and a receipt kept, and after buying the bat
  the record written held 50 coins, the bat and `SavedAt`; the owner over a record with
  `SavedAt` (777 coins, a pistol) loaded it as it was and wrote no copy; somebody else over
  the old record kept all of it; the owner with no record started new and the first save
  had `SavedAt`; with the copy made to fail, the old record in hand, "not saved", and no
  write; with `TestUnlock` and `TestCoins` on over a real record, a tester's kit, a purchase
  made, and no write at all. Console clean.
  Not seen by anyone: a real data store (the place on Roblox with API access, or a live
  server), two sessions in a row on one, two players.
- **2026-12-16. The two repos' names on GitHub.** The owner: "ensure that on our github, the
  thief crew simulator game is named accordingly, and the place1 or whatever we have it on
  github that holds the horror game, make sure that one is named nightmare survival simulator
  or something, ensure the repos are named correctly as im sure they're two distinct ones".
  They are two repos. This one was already `Valx01P/thief-crew-simulator` (public). The
  horror game's, `Valx01P/roblox-horror` (private), is now
  `Valx01P/nightmare-survival-simulator`, still private; GitHub redirects both old
  addresses (`roblox-place1`, `roblox-horror`). Each repo's description on GitHub names the
  other by its new name, and the pointers in `CLAUDE.md`, `README.md`, `docs/NIGHTS.md`, the
  top of this file, the split section and two code comments were changed to match. The
  folders on disk keep their names (`roblox-place1`, `roblox-horror`): the Studio helpers,
  the sync server and the open windows go by them. In the horror repo the game's working
  title on screen is still "Lights Out" (`Config.GameName` there); only the repo was renamed.
- **2026-12-16. Cover pictures for the game's page.** The owner: "make some clean cover of the
  game, some third person action scene, maybe while im on a scooter, or we have a gun or there
  are cops, whatever, or you can start up our runpod gpus and maybe use them to make some cool
  image cover ideas, roblox style ... put that in a folder in our downloads for cover ideas".
  Nothing in the game changed. Eight pictures of the game itself were taken in the lead's own
  test window (a tester's session, third person, the HUD off, `tools/studio/cover_cam.luau`,
  new): the scooter jumping over a police roadblock (two framings), the scooter with a police
  truck behind it, a rifle standoff with a police line (two angles), Bigfoot beside the
  player, the crew's truck with its box open, the scooter in the air by a house. They are
  staged, and the owner was told how: the roadblock is a real response's three SUVs and four
  officers copied where they stood, held still and lined up, their light bars switched on by
  hand; the jump is in low gravity; Bigfoot was spawned and paused; the exposure was raised.
  The finished covers are those captures cropped to 1920x1080 with a light colour grade, five
  of them with the game's name drawn on, and three 512x512 icons cut from them. Concept
  pictures were made as well, by an image model on a GPU rented a few minutes at a time: they are
  not pictures of the game, and the owner was told Roblox expects a thumbnail to show the
  real experience. All of it is in a folder in the owner's Downloads on the machine it was
  made on (`thief-crew-simulator-cover-ideas`, with a README), not in this repo. Seen by the lead:
  every picture kept. Nothing was uploaded to Roblox: choosing and uploading is the owner's.
  How to take such pictures again is in `docs/WORKING.md` (Cover pictures).
- **2026-12-16. After the first night with a friend: hearts, health, prices, sound, the bag's
  keys, first person.** The owner, playing the published game with a friend, sent these while
  playing. Each is a switch or a number; the lead tried each in its own test window as a
  brand-new regular player on Easy.
  - **Hearts are the truck's mode's, on every job.** "my friend, even tho we scheduled on easy
    mode, wasn't able to revive after being downed for the night, he should have 3 revives",
    "it says out of hearts for me, you should have 3 hearts if on easy mode, each is a life if
    you die", "the 3 hearts in easy mode is per rural town, not the entire game".
    `Economy.HEARTS_FROM_ONE` is now `false` (`src/shared/Economy.luau`; `LIVES_MODE_CAP` stays
    on): Easy 3, Medium 2, Hard 1 for everyone, nothing bought. Second chance adds none, so it
    is not sold (`unsold` on its row in `src/shared/Nights/Career.luau`: no row in the store,
    and server `Upgrades.price` answers nil); a level a record holds stays in the record. Every
    job starts with the mode's hearts again (server `Career/Session.startHeist`), as coming
    home already gave them back. Seen: a new player on Easy has `Lives` 3 of 3; set to 1 at
    base camp, the next job started at 3 of 3. `true` restores the 2026-12-15 rule.
  - **A wound heals once you are let be.** "it'd be nice if player health slowly regenerated
    if they're not in combat", "the player hp bar is separate and slowly recovers when not in
    combat, perks can upgrade its recovery speed". Until now the first round through held
    health at 35% until a medkit. `WOUND_HEALS` (server `Career/Wounds`): 10 s (`WOUND_REST`)
    after the last round that reached them and the last health they lost, the hold comes off:
    health climbs at the body's own 1% of max a second, the Recovery upgrade's rate on top
    (server `Career/Body` reads the new player attribute `CareerHealing`), and at full the
    wound is gone. Harm before then puts the hold back where the health stands. The downed
    still bleed. Seen: held at 35 for 10 s, then 36, 38, 40 ... a point a second; 5 damage
    while healing held it for 10 s more; at 100 `CareerWounded` cleared. `false`: as it was.
  - **The scooter is $50.** "make it so a user can start with a scooter for 50 bucks, so they
    can buy a scooter and a bat". `Economy`'s `GEAR.Scooter` 5000 → 50. Seen: a new player's
    $200 bought the scooter and the bat ($150) through the store's own orders, $0 left.
  - **The chase music and the party's music are half as loud.** "cut the party music and
    police music by 50%". `MUSIC_VOL` 0.25 → 0.125 (client `Career/Heat`), `MUSIC_VOLUME` 1.1 →
    0.55 (client `Career/People`). Not listened to: the numbers are what the sounds are played
    at.
  - **The bag's keys mark; X takes out.** "when we have the b to the bag, and we select an
    item with the 1-0, then it shouldnt drop them, but if we press uhh, some key, it should
    drop it, like some generic key". `KEYS_SELECT` (client `Career/BagBar`; `select` and
    `markBadge` on a hotbar side, client `UI/Hotbar`): with the bag on the squares a key 1 to 0
    marks its square (gold, "X DROP" in its corner; the key again unmarks it) and nothing
    leaves the bag. X, the key that already drops the gear in your hands, takes the marked
    thing out into your hands to be set down or thrown, and the mark stays for the next one.
    A click or a tap on a square still takes it out at once, and a pad is as it was. Seen: 2
    marked the purse, 8 of 8 still in the bag; X put it in the hands, 7 of 8, the mark on the
    same square. `false`: a key takes its thing out at once, as it was.
  - **First person: your chest and legs are not drawn.** "in first person we dont want to see
    our own body". `FIRST_PERSON_BODY = "arms"` (client `Avatar`): on your own screen only
    your arms and hands show, with what they hold, the rule a moped's saddle already had;
    `"none"` hides the arms too (what you hold then floats), `"all"` is how it was. Seen: in
    first person the torso, the legs and the feet read hidden and both arms shown, the
    flashlight in the hand. Not looked at: a pack or armour worn on the body from first person.
  - Judgement calls for the owner to overrule: the drop key is X; arms stay visible in first
    person; a wound waits 10 s; Second chance is taken out of the store rather than refunded
    (nobody's record is changed).
- **2026-12-16. Pictures for Locksmith, Camera sense, Two wheels (and Spring heels).** The
  owner: "we're missing the realistic images for locksmith, camera sense, and two wheels".
  Those three upgrades, and Spring heels, have no entry in `Config.IconImages`, so their store
  rows show the name. Four pictures in the look of the others (the object alone on near
  black, 512x512) are in `assets/icons/`: `CareerLocksmith.png` (a brass padlock, a pick and a
  key), `CareerSpotter.png` (a security camera with a red beam), `CareerRider.png` (a small
  green moped), `CareerJump.png` (worn boots). Made by an image model on a GPU rented for a
  few minutes, then darkened to the others' background. **Not in the game yet:** a picture
  shows only once it is an Image on Roblox and its id is in `Config.IconImages` and
  `assets/icons/asset_ids.json`. Studio's bridge has the upload scopes for this experience but
  no approved upload folder, and creating assets on the owner's account needs the owner's
  go-ahead, so nothing was uploaded.
- **2026-12-16. Taken by the cultists, you keep your loot.** The owner: "also if you get
  kidnapped by the cultists, you shouldnt lose your loot". Until now the whole bag spilled out
  where they took you (`Storage.dropBag`) and you woke in the cell with none.
  `TAKEN_KEEPS_BAG` (server `Career/Creatures`): the bag goes to the cell with you, untouched,
  as going down already leaves it. Seen in the lead's test window: a full bag of 8, `night
  career cell take`, the player in the cell with 8 of 8. `false`: as it was.
- **2026-12-16. E does not put down what you carry.** The owner: "also make it so you cant
  press e to drop stuff, as that can be annoying if someone is picking up and dropping stuff".
  E picked a thing up and, pressed again, set it down, so two quick presses at a prompt left
  it on the floor. `E_THROWS = false` (client `Career/Carry`): with something in your hands E
  is only the prompts' key; the click (R2, the Use button) sets it down and right-click / R
  throws it, and the hint under the aim dot reads "Click · put down     Right-click / R ·
  throw". Seen in the lead's test window: a wallet in the hands, E pressed twice, the wallet
  still held; one click, the wallet on the ground 2.7 studs away; the console clean. `true`:
  E does what the click does, as it did.
- **2026-12-16. Dodge rolls chain.** The owner: "also make it so you can spam the dodge rolls,
  no delay". A roll had a 1 s wait after it, and a press made during a roll was dropped.
  `Config.DodgeSpam = true` (`src/shared/Config.luau`): no wait; a press made while you roll
  (Tab, a phone's Roll button, a pad's A in the air) is kept and starts the next roll in the
  step the first ends in, the way you are steering then; the server takes the ask for the
  next roll in the last `Dodge.ChainSlack` (0.2 s) of the one before, closes that one and
  opens the next, so the network's jitter never refuses a chained roll and two never run at
  once. Seen in the lead's test window: 20 taps of Tab in 3 s, twice: 16 rolls asked, 16
  granted, none refused; three in a row covered 50 studs in 1.6 s at 20 to 46 studs/s with
  no stop between (the dip is each roll's ease down to a walk), until a fence stopped it;
  the console clean. Nothing lands during a roll, so rolling without a stop is being
  untouchable for as long: the owner's call, and it holds in a brawl too. Not tried: two
  players, a real connection's lag, a pad, a phone. `false`: the 1 s cooldown, as it was.
- **2026-12-16. Where everyone is: marks, a minimap, a big map on M.** The owner: "in brawl
  mode we should have some indicator where the other players are, same with regular mode, so
  if a teammate dies we know where to go to pick them up, maybe you can add a mini map or map
  as well by pressing m that also shows where other players are at too and a mini map hud,
  some ideas", then "also make it so you can go to the truck and see a marker for that".
  Built by a background agent (`Config.PlayerMarks`, `TruckMark`, `MiniMap`, `BigMap` in
  `src/shared/Config.luau`; client `Career/Crew`, `Career/Map`, server `Career/TownMap`):
  - A mark over every other player with the distance in metres (3 studs a metre): crew pale
    blue; down a red cross with a pulsing ring and the bleed-out countdown; dead a grey x; out
    of hearts the x and "OUT"; rivals in a brawl red. One out of view is an arrow at the
    screen's edge. A standing crew mate within 16 studs has no mark; a fallen one always
    has. Marks show through walls. The truck has its own ("TRUCK · 26 m") on a regular job.
  - The minimap, top left, north up, your arrow turning with the view: 180 studs each way (90
    at base camp), the town's roads and buildings drawn once a town from the layout plan,
    far marks held at its edge. Under the brawl's board in a brawl.
  - M (a pad's View, a click or tap on the minimap) opens the big map: the town's roads with
    their names, the buildings, everyone and the truck, a legend. M again closes it. **The
    police music moved from M to N** (the chip shows the key).
  - Seen in the lead's test window: the minimap and its M chip; the big map open with the
    road names and my arrow, closed again on M; N turned the music's chip to OFF; 70 studs
    from the truck, "TRUCK · 26 m" as an arrow at the screen's edge and a stand-in crew mate's
    mark with "10 m" over it and its dot on the minimap; in a brawl the minimap under the
    board and a red arrow "415 m" for the rival. Console clean. The agent's stand-in
    (`night career map "standin <studs>|up|down|dead|out|off"`, Studio only) showed the down,
    dead and out marks. Not tried: a real second player, a pad, a phone, a small window.
    Each switch `false`: that part gone, and with `BigMap` off M is the music's again.
- **2026-12-16. Every control on screen, under the minimap.** The owner: "also ensure all the
  game controls are shown below the map on the top left, so players know them, so players
  wont miss the tab to dodge roll, and stuff like that, it shouldn't just be before they
  start a game with friends in the lobby or whatever, so it shouldnt show where it says
  night shift either, since it'll just be on the top left of the screen below the mini map".
  `Config.ControlsList` (client `UI/KeyList`): two quiet columns under the minimap, the key in
  gold and what it does in grey, on a half see-through shade (without one the small text was
  lost over lit ground). The rows follow what you are doing: on foot, in a car, on the
  scooter, in the helicopter, with a pack; job-only rows go at base camp. It moves beside the
  corner's panels when under them would reach the hearts. A pad shows its buttons; a phone
  has no list (its buttons are on screen). The lobby's grey lines and the controls line on
  the NIGHT SHIFT card are gone: this is the one list, `KeyList.KEYS`, and every new key goes
  there. Seen by the lead: the list on a job, in a brawl (beside the board) and with the map
  open; "Tab roll · spam it", "M map", "N chase music", "1-0 then X bag: mark · take out".
  The agent saw the lobby, base camp, the scooter's rows and the card without its line. Not
  tried: a pad, a phone, the car's and helicopter's rows live. `false`: the lobby's lines and
  the card's line, no list in play.
- **2026-12-16. No friendly fire; in a brawl your own blast spares you.** The owner: "also in
  brawl mode your attacks shouldnt kill you, and in regular mode, turn off friendly fire, we
  shouldnt have that, especially since both players start with bats". Built by a background
  agent: one gate, `Harm.spares(by, victim, how)` in `src/server/Harm.luau`, asked wherever a
  player's doing reaches a player (the bat and the fists, rounds, the axe, every blast, the
  plasma burst, a scooter, pack or car into someone, the riders of a car a mate blew up).
  `NO_FRIENDLY_FIRE`: outside the brawl nothing of a crew mate's hurts or floors you (your
  own blast still does); `LOBBY_TOO`: the lobby as well; `RAMS_TOO`: a mate's car shoves you
  aside without laying you flat; `BRAWL_SPARES_OWN`: in a brawl your own blast does nothing
  to you (rivals' still do). Seen by the lead: on a job my own grenade at 10 studs took 100
  to 89 health; counted as a mate's (`night career harm "mate on"`, Studio only), the same
  blast took nothing; in a brawl my grenade 4 studs away felled the stand-in (a kill for me)
  and left me at 100; the stand-in's blow then took 100 to 70. Console clean. **Not tried:
  anything between two real players** (a bat, a punch, a gun or an axe on a mate, a vehicle
  into one): those rest on the one gate. Each switch `false`: as it was.
  - "also when i died with my scooter i couldnt use it again", "like ever since i got killed
    in brawl mode, i cant click anything, it's weird": **not reproduced, nothing changed.**
    The agent died and fell fourteen ways (on the scooter, in a car, in third person, as the
    brawl ended, on a regular job after a brawl) and clicks, the scooter and the store worked
    after each. Weak points found by reading, unproven: with the mouse pointer freed (the key
    over Tab) the hotbar ignores every click until Status next turns Alive, which a brawl's
    fall never does; a fighter felled while hidden keeps `Hidden`; a body that fails to load
    on getting up leaves Status Dead. Needs the owner's next sighting: what was on screen,
    and whether the pointer was showing.
- **2026-12-16. The grenade looks like a grenade.** The owner: "also update the grenade
  model, it sucks, it's too simple looking". It was a ball with a stub and a strip.
  `GRENADE_DETAIL` (server `Career/Grenades`): the round body with a seam, a yellow marking
  band and a dark one, a plug underneath, the fuse on top (collar, body, striker cap), and in
  the hand the safety lever bent over the top and down the side, the pin and its pull ring;
  thrown, the pin is pulled and the lever gone. Built from parts, no new asset. **Found on
  the way:** in the air it had always been a bare ball. The pieces were welded on before the
  ball was stood at its start, and a `WeldConstraint` made off the map holds the gap its
  parts have when they reach it, so the pieces stayed thousands of studs away; the smoke
  bomb's cap and the molotov's rag the same. Each is now stood at its start first. Seen by
  the lead: the one in the hand from both sides (picture), and a thrown one 0.2 s into its
  flight with every piece in its place on the ball (before the fix: 4,344 studs off);
  console clean. Not looked at: the smoke bomb and the bottle in flight (the same fix).
  `false`: the old look.
- **2026-12-16. End the night early: at the truck's board, or from a menu wherever you stand.**
  The owner: "also add a way to reset the night", "also you can end the night early if you
  want by going to the truck and leaving on the bulletin board", and later "also so players
  dont have to go to the truck to end the night, make it so there's some way or thing they
  can click to see the options, so they can end the night from some menu pop up". (A friend
  out of hearts on a first night could do nothing until 7 AM.) Built by a background agent
  in server and client `Career/Session`:
  - `END_EARLY`: on a job the board in the truck reads "End the night" (E held 0.6 s).
    Whoever is on their feet is asked once, "END THE NIGHT?" with what comes home and what is
    lost (HEAD HOME / NOT YET). HEAD HOME gives the whole crew the 8-second notice that
    picking a job gives ("Heading home in 7" where the clock is, who did it in the feed); the
    board then reads "Call it off" and anyone on their feet stops it. Nobody does: the truck
    goes home by the 7 AM way, nothing of its own: the load and the bags of whoever is up
    come home, whoever is out of hearts loses their bag, everyone is on their feet at base
    camp with their hearts back, and the board picks the next job. Anyone in the crew may
    ask, not only the host: the host may be the one lying out there.
  - `END_MENU`: a MENU chip in the bottom right corner (a click, a tap, **P**, a pad's
    Select) opens a small pop-up, END THE NIGHT / KEEP PLAYING. It asks the same question and
    gives the same notice, with no walk to the board, and during the notice anyone stops it
    from the menu too. So one of several can't take the rest home on a misclick: two presses
    to ask, then a notice everybody sees and anybody stops; and whoever's notice somebody
    else called off waits 20 seconds before asking again. Someone down or out of hearts is
    told that somebody on their feet has to call it. In a town brawl the menu ends the brawl
    (the board stays off there). P has its row in the controls list.
  - Seen in the lead's test window: the MENU chip and "P menu · end the night" in the list;
    P opened the pop-up; END THE NIGHT asked the question; HEAD HOME, 120 studs from the
    truck with a full bag: "Heading home in 7", "The truck heads home in 8 seconds. The board
    or the menu calls it off.", then base camp, 3 of 3 hearts, on my feet, no chip at base.
    Console clean. The agent saw the board's prompt, the calling off and the wait after it.
    Not tried by the lead: the board's own prompt, a brawl ended from the menu, two players,
    a pad or a phone, the switches off. `END_MENU = false`: the board only; `END_EARLY =
    false`: neither, the board on a job as it was.
- **2026-12-16. The knock-out and zip-tie countdown: large, at one height over the floor.**
  The owner: "when an npc is zip tied or knocked out with a bat, the time they are knocked
  out, the number, should be floating directly above them in a more obvious way, like on
  their body", and after the first try: "I STILL DONT LIKE KNOCK OUT NUMBER TIME FOR THE NPCS
  / ZIP TIE TIME, IT JUST HOVERS ABOVE THEIR HEADS AND THAT LOOKS FINE UNTIL THEY'RE ON THE
  GROUND AND THE MODAL IS ON THE FLOOR WITH THEM AND PLAYERS CANT SEE IT, IT SHOULD ALWAYS
  HAVE A FIXED HEIGHT ABOVE NPCS AND NOT MOVE EVEN IF THEY'RE ON THE GROUND", "or whatever
  makes sense there". Built by the same agent, `BIG_TIMERS` in client `WakeTimers`: the
  count is a dark plate 3.4 by 1.75 studs with the number and the line that runs out, and it
  belongs to no part of the body. Its middle is 6.5 studs straight up from the floor under
  them (the floor they are on: a stair, a bed, an upstairs floor), where it would be over
  the head of someone standing, and the same place whether they stand, sit tied or lie flat.
  It never tilts, sinks or swings with a body that falls, and follows them if they are
  moved. Up close it is made smaller so it is never a wall across the screen, far off larger
  so it still reads; under a low ceiling it comes down to hang beneath it. Seen by the lead:
  a resident knocked out on a bedroom floor with "15" on its plate well above them, at
  standing head height (picture); the agent's pictures of one tied, one upstairs and one
  outdoors. Console clean. `false`: the small number over the body, as it was.
  - The agent's own addition, `STAGGER_SHOWN` in `src/server/Bystanders.luau`: a bat's first
    blow only knocks someone over (a resident 2.4 s, a guard 2 s), and that fall carried no
    number. A fall of 2 seconds or more now shows its count. `math.huge`: as it was.
- **2026-12-16. The field: the ladder is climbed, and there is loot.** The owner: "also the
  ladder in the scare crow field has no collision, it'd be nice if there was some loot there
  as well though", "instead of just an empty field". Built by a background agent:
  - `LADDER_CLIMBS` (server `Career/Neighborhood/Field`, client `Career/Ladders`): the
    lean-to's ladder leans on the roof's edge with its rails standing over it, and a player
    climbs it onto the roof and down again. The ladder you see is still trim; each player's
    own screen stands an unseen truss where the server marks it, so only players climb it:
    no creature, officer or resident meets it, paths ignore it and a car goes through it as
    before. `false`: the old ladder, walked through.
  - `FIELD_LOOT` (the same file; `Career/LootPlaces`' Farm rules, `Career/Loot`'s
    `TIER.Farm`): eleven spots, each filled nine times in ten: a cash box always and maybe a
    tool on the roof, farm things on the bales, the tyre and the floor of the lean-to, one
    thing each on the hay trailer, by the old car, at the scarecrow's foot and under the
    lone tree. About ten pieces and $850, what an ordinary home holds, a third of it the
    box. With the ladder off nothing is laid on the roof. `false`: an empty field.
  - Seen by the lead: `night career loot "audit Field"`: 11 spots, expected 10 pieces $855,
    lying 10 pieces $866; the lean-to by day with the ladder, loot on the bales and a cooler
    on the trailer (picture); a climb from the ground (y 4.8) to the roof (y 16.6) in 2.1 s,
    with a drill lying up there; a cooler taken with E, into the bag, the audit then 9
    pieces $835. Console clean. The agent's notes: the climb slips now and then on the lean
    (14 degrees) and catches again; which things lie in the spots is not the same from one
    run of a seed to the next (the spots are). Not tried: a pad or a phone on the ladder.
- **2026-12-16. Guns shoot from the scooter.** The owner: "also add it so you can shoot guns
  on a scooter". Built by a background agent, `SCOOTER_GUNS` in `src/shared/Nights/Career.luau`
  (server and client `Career/Scooter`, client `Avatar` and `UI/Hotbar`). The only thing that
  stopped it was the server's rule that anything but the scooter in hand folds it. Riding,
  pick a gun of yours on the hotbar and the ride goes on: both hands hold the gun, a click
  fires where you look, A and D still steer, and the scooter stops turning to follow the
  view, so you ride one way and shoot another. Space, the tricks, Shift and the headlight
  are what they were. The gun's square again, or the scooter's, puts the hands back on the
  bars; a click then folds it as always. Only guns: the bat, the flashlight, tools and
  throwables still fold it. Getting on still takes the scooter in hand. The list under the
  minimap has its row ("1-0 a gun: shoot · again: bars").
  - Seen by the lead: on the scooter with the pistol drawn, still riding; three shots at a
    wall left a bullet hole at the crosshair (picture); in the open, 180 studs ridden at up
    to 61 studs/s (44 mph on its gauge) firing twice on the way, health untouched; the
    pistol's key again: scooter in hand, still riding; a click: folded. Console clean. The
    agent fired six guns from it with their rounds counted, jumped and spun with the pistol
    out, and took pictures in first and third person.
  - Not tried: A and D with a gun out by real keys, a reload while riding, a second player's
    view of it, a pad, a phone, R6 bodies, a rocket's blast beside the rider, the switch off
    in a running game. `false`: as it was.
  - Found on the way and fixed by the lead: the MENU chip (the night's end, above) sat under
    the scooter's speed panel. It now stands clear of the scooter's and the packs' gauges,
    beside the music's chip (seen: the chip above the panel).
- **2026-12-16. Nitro sneakers.** The owner: "add some sneakers that let you run super fast in
  the game and jump super fast, like pure nitrogen". Built by the same agent,
  `NITRO_SNEAKERS` in the same file (client `Controls`, server `Career/Body` and
  `Career/Upgrades`, `Shared.Economy`): gear bought once at the store for $100,000 and kept
  for good, with a "Bring tonight" box. No hotbar square and no key: worn whenever brought,
  at base camp too. Your legs are the nitrogen's all night: a run of 36 studs/s (20 plain)
  and a jump of 19 studs (4.5 plain). Only the legs: none of the rest of a breath of
  nitrogen, and a run still spends stamina. With the Running shoes the run reaches 44; the
  Spring heels add nothing to the jump. A landing from 22 studs or less takes no health in
  them, so their own jump never hurts on the flat. On the scooter the pace and the jump stay
  the scooter's. The agent's calls, each easy to change: the price; no model on the feet
  and no picture yet; and **left at base in a town brawl**, where every tool is lent to
  everyone and a pair can't be taken off (two lines under the gear entry undo that).
  - Seen by the lead as a tester: "nitro sneakers on"; a run by real keys topped 36.0
    studs/s; a jump in the open rose 19.17 studs and took no health; in a brawl "left at
    base", 20.0 and 4.5; on again after it. The agent bought a pair at the store screen as
    a regular player ($150,000 to $50,000), unticked and ticked the box, and reloaded the
    record with the pair in it.
  - Not tried: a real save (a local place has none), the switch off, a pad, a phone. A
    tester's window now starts on nitro legs: `night career legs nosneakers` takes them off.
    `false`: no sneakers; a record that holds a pair keeps it, but a save made while it is
    off does not write it out again, so turn it off only before anyone has bought one.
- **2026-12-16. The town brawl by night or by day.** The owner: "also in brawl mode, players
  should be able to fight in night or day time, right now it's night by default". Built by a
  background agent, `BRAWL_DAY` in `src/shared/Nights/Career.luau` (server `Career/Brawl` and
  `Career/Session`, client `Career/Session` and `Career/World`): the host picks NIGHT or DAY
  on the brawl's card, beside the count. A day brawl is the same match in daylight for
  everyone in it: the sun up (it stays at early afternoon), a blue sky, no night fog, every
  lamp out of doors and every shop sign off, and farmland past the town's edge for whoever
  flies. It lasts exactly as long: the job's own clock is untouched and shown twelve hours
  on, 11 AM to 7 PM. Everything is put back under the fade home. The goal line now gives
  the count the host picked (it always said "first to 10").
  - Seen by the lead: DAY picked at base camp, the brawl started: "11:06 AM", the town in
    sunlight (picture), 446 lamps and lenses out; after the brawl 0 out and base camp as
    ever. The agent compared a night brawl and a regular job before and after: the same
    pictures and the same lights. Console clean.
  - Not tried: a guest who is not the host (their arrows hidden, their ask refused: read
    only), two players, lower graphics levels. `false`: no choice, every brawl at night.
- **2026-12-16. Five guns for the brawl alone, the napalm minigun among them.** The owner:
  "also brawl mode is way more fun in mid air, so if you can add some more guns in brawl mode
  only that shoot everywhere in 3d dimensions or have really high spread or fire right or
  cool visual effects, some energy, explosive, ballistic, which would make air battles
  between pvp players more fun", and "ensure you're adding really fun brawl mode only
  weapons, infinite ammo of course like the rest, for like fast paced high velocity battles
  in the air, ground, and such, that's really visually stunning and fun", "and that there is
  a napalm minigun, the goal of these new weapons is high fire rate, and spread so they are
  actually feasible in a fast moving air battle and can actually hit their mark sometimes,
  and look visually spectacular as well". Built by a background agent, `BRAWL_AIR_GUNS` in
  `src/shared/CareerBrawlGuns.luau` (server `Career/BrawlGuns` and `BrawlGunLooks`, client
  `Career/BrawlGuns`). In every fighter's hands while a brawl is on and nowhere else: never
  sold, saved or handed to a tester. Endless rounds, no reload, hold to fire, and none can
  hurt its owner. On the hotbar's third and fourth pages:
  - FLAK (explosive, red): 5 shells a second that burst beside the first rival within 10
    studs, on a wall, or at the end of their flight.
  - SCATTER (ballistic, green): 80 rounds a second in an 8 degree cone.
  - NOVA (energy, violet): bolts in every direction, for close work (90 studs).
  - SEEKER (energy, cyan): orbs that turn after the nearest rival and arc to two more.
  - NAPALM MG (fire, orange): six turning barrels, about 29 burning rounds a second after a
    short spin-up; a rival hit burns, and a round on the ground leaves a patch that burns
    rivals in it for 3 seconds (8 patches a fighter at most).
  - The agent measured each on a stand-in flown past at 110 studs/s: at 40 studs between 24
    and 55 health a second landed, the seeker and the napalm still landing at 100 studs.
    With 20 stand-in shooters the frame rate went from 26 to 24.
  - Seen by the lead, in a day brawl, each held on a stand-in 3.5 studs ahead: the napalm
    minigun, 74 rounds, 21 on it, 8 burns, a patch, the stand-in down and the kill mine
    (picture); the nova 100 to 10; the seeker finished it (6 orbs); the flak 100 to 54; the
    scatter finished it (104 rounds). Three kills, my health 100 throughout; after the
    brawl none of the five left on me. Console clean.
  - Not tried: a second real player (how another's gun looks and sounds), lag, the sound by
    ear, the seeker's arc to a second rival, the switch off. `false`: the brawl as it was.
- **2026-12-16. The brawl's broom and carpet.** The owner: "you can also make it so they can
  ride a broomstick or flying carpet and fight from that in the air, another flying craft,
  but only for brawl mode, just fun". Built by a background agent, `BRAWL_RIDES` in
  `src/shared/BrawlRides.luau` (server and client `Career/BrawlRides`): two squares lent to
  every fighter while a brawl is on (BROOM and CARPET, the last two of the hotbar's second
  page). The square gets you on and off; E gets off too. You fly where you look, Space up, C
  down, Shift faster, and what you hold stays in your hands, so every weapon fires from it.
  The broom is the fast one (150 studs/s, 210 with Shift) and rams a rival at speed for 30;
  the carpet is steadier (105, 140). Neither can be destroyed, and both hover when you let
  go. Their keys are in the list under the minimap while you ride.
  - Seen by the lead in a day brawl: the broom's square, "ON BROOM", 89 studs risen and 292
    flown at up to 182 studs/s by real keys; the napalm minigun fired from it (26 rounds)
    with the ride going on; E: off. The carpet rose 54 studs; its square again: off.
  - To know: getting off in the air is a fall. The lead's first step off the carpet, 54
    studs up, was a death. Not tried: the broom's ram, two players, a pad, a phone.
    `false`: no such squares.
- **2026-12-16. A car, a moped and an attack helicopter from the brawl's hotbar.** The owner:
  "players in brawl mode should also be able to spawn the generic brown car (max one existing
  at a time per player, but infinitely respawns if destroyed), a moped, and attack
  helicopter, it will be an inventory item that they can click and use, these will have more
  hp than the regular versions". Built by the same agent, `BRAWL_GARAGE` in
  `src/shared/BrawlGarage.luau` (server and client `Career/BrawlGarage`; small openings in
  `Career/Moped`, `Career/Chopper` and `Career/Arsenal`): three squares at the start of the
  third page, CAR, MOPED and HELI. The first press stands yours in front of you; a later
  press brings it to you with the health it has; destroyed, the next press stands a fresh
  one. One of each a fighter. Health: the car 300 (a job's 100), the moped 200 (a job's
  can't be destroyed), the helicopter 300 (a job's 100), olive, with nose guns on the click
  and **rockets on R** (the pilot's, one every 1.2 s). A car at speed takes 40 off a rival,
  a moped 20. A vehicle that goes up puts its riders out first, then its blast is the
  destroyer's. Anyone may get into anyone's. All of it is gone when the brawl ends.
  - Seen by the lead: on a regular job the squares refused ("not a fighter in a town
    brawl"); in a brawl the car stood at 300, took three 100-point hits, went up, and the
    next press stood a fresh one at 300; the moped stood at 200; the helicopter stood at
    300, lifted 91 studs on Space, flew 276 studs by real W at up to 89 studs/s and fired a
    rocket on R (picture: the trail from its pod); after the brawl no vehicle and no square
    left. Console clean after the fixes below.
  - To know: the helicopter needs a clearing about 36 studs across and level. Elsewhere the
    press is refused ("no room for it here"); a survey of the town found room at about half
    of the ground points. Not tried by the lead: driving the car and the moped by real
    keys, the nose guns by a real click, a ram, two players (taking another's vehicle, the
    credit for one destroyed with someone in it), a pad, a phone. `false`: no such squares.
  - **Found on the way, in every helicopter, and fixed by the lead:**
    - `src/client/CarGrass.luau` took the whole Workspace for "the car" whenever you sat in
      a seat that stands in the open while any car or moped stood anywhere: the Workspace
      is a Model too. Its box is the whole map, so every 0.12 s of a helicopter's flight
      raised "Region is too large" after measuring every part there is. It now stops at
      the Workspace. Seen: 5 drive seats in the world, 276 studs flown, no error.
    - The list under the minimap showed the car's keys in a helicopter (the helicopter
      carries the vehicle mark too). It asks for the helicopter first now (seen: "W / S
      nose · tail first … R rocket (a brawl's)").
    - The music's chip and the MENU chip were under the car's and the helicopter's gauges.
      One rule now lifts both clear of whichever gauge shows (client `Career/Heat`'s
      `cornerRaise`; seen over the helicopter's panel).
- **2026-12-16. Turrets you drop in a brawl.** The owner: "and maybe make it so they can drop
  turrets that float in the air where dropped and shoot at the other player until they're
  destroyed, as many as they want, and they can be laser turrets, machine gun turrets, plasma
  scattering turrets, fire turrets, whatever". Built by a background agent, `BRAWL_TURRETS`
  in `src/shared/BrawlTurrets.luau` (server and client `Career/Turrets`, shapes in
  `BrawlTurretLooks`; `Career/Brawl` learns that a turret can be hit): four squares at the
  end of the hotbar, T-LASER, T-GUN, T-PLASMA and T-FIRE. Take one in hand and click: it
  hangs in the air where you are, arms in 0.7 s, and fires at rivals it can see until it is
  destroyed or the match ends. Walls are cover; a rival just back on their feet is left
  alone; a dodge roll slips its rounds. Each has its own health (60 to 90) and any weapon
  wears it down; your own rounds pass through your own. Kills are the dropper's.
  - Laser: a beam that burns harder the longer it holds (5 to 15 a second), 150 studs.
  - Gun: 11 rounds a second, 135 studs. Plasma: fans of 7 bolts every 1.15 s, 115 studs.
  - Fire: a jet, 28 a second, 50 studs.
  - **"as many as they want" has a ceiling: 10 a fighter** (40 with four), the agent's call
    for the server's sake; the next drop retires that fighter's oldest. With 40 firing the
    agent measured the server's step at 0.47 ms and the frame unchanged. The number is one
    line (`T.Cap`).
  - Seen by the lead, a stand-in 14 studs off in the open, one turret each time: the gun
    felled it inside 4 seconds, the laser took 100 to 32 in 5, the plasma and the fire
    felled it; three kills mine, my health 100. One dropped with the stand-in inside the
    boarded house did nothing: no line to it. After the brawl: no turret, no square.
    Console clean.
  - Not tried by the lead: shooting a rival's turret down (the agent did, with sixteen
    weapons), a turret against someone flying, two players, the sounds by ear.
    `false`: no turrets.
  - The agent also fixed, in its own commit, a crash older than the turrets: the prism
    laser's split failed ("Character is not a valid member of Model") when a ray struck a
    brawl's stand-in (`Career/ArsenalSplit`).
- **2026-12-16. Where the brawl's things are on the hotbar** (as a fighter with everything,
  five pages on Q): page 2: 9 BROOM, 0 CARPET. Page 3: 1 CAR, 2 MOPED, 3 HELI. Page 4: 4
  FLAK, 5 SCATTER, 6 NOVA, 7 SEEKER, 8 NAPALM MG, 9 T-LASER, 0 T-GUN. Page 5: 1 T-PLASMA, 2
  T-FIRE. Seen by the lead with all of it merged.
- **2026-12-16. Hauling: a trunk of 100, a drop-off bay, the bag at base camp, the car that
  comes back.** Five things the owner asked for in one go, built by a background agent, each
  a switch in `src/shared/CareerHaul.luau` (new server `Career/Stack` and `Career/Layby`;
  changes in `Career/Storage`, `TruckLoad`, `Base`, `Session`, `Loot`, `Wrecks`):
  - `DROP_OFF`. "if you drive the car, then you can just put as much as you want in it, like
    up to 100 items, and then you can park the car in the drop off zone near the truck and it
    automatically unloads them all". A trunk holds 100 (it was 20; every trunk, not only the
    crew's car). A marked bay stands beside the truck (14 by 28 studs, checked for flat free
    ground in three towns). A car that stops in it for a second is emptied into the truck:
    the things are stood in rows along the truck's wall with the aisle clear, counted on
    the clock's line, with one line saying what went over and what it is worth. Driving
    through it without stopping unloads nothing. What the truck's stack has no room for is
    still counted and comes home. No bay in a brawl.
  - `BASE_BAG`. "also in the base camp, you should be able to pick up items in your
    inventory so you can step in the drop off box and drop them all". At base camp E bags a
    thing as on a job (a big thing is still carried), the bag's page and list work there,
    and the sell crate has a gate in its west wall with a plank ramp: a step in empties the
    whole bag into the crate for the lever to sell.
  - `BAG_ON_YOU`. "and whatever items you had in your inventory bag from the heist persist
    in that bag also, so you can drop them off at base camp, even if you didnt make it to
    the truck with them, because they were on your character". The bag comes home on you,
    still in the bag (it used to be heaped behind the truck). A bag still full at the next
    job stays full, and what was in it before a town brawl is still there after. **Kept as
    it was:** someone out of hearts when the truck leaves still loses the bag
    (`OUT_AT_SEVEN_LOSES_BAG`, the owner's earlier rule).
  - `CAR_COMES_BACK`. "also make it so the car the player vehicles, when they explode, they
    just respawn near the truck, and the car doesnt lose all its loot, that way some smart
    players can just use that as a hack to quickly transport loot LOL". The crew's own car
    that blows up is back 4 seconds later by the truck with everything in its trunk, on a
    spot clear of the bay, the road and any fire (the agent found the new car catching fire
    from the old wreck, and fixed it). Only the crew's car: a stolen or police car that goes
    up is still gone with its trunk spilt, since bringing back a car that can be sold would
    be money from nothing.
  - `TRUNK_COMES_HOME`. "also when the night ends, all the loot in the player's brown car
    doesn't dissappear". When the truck leaves, whatever is in the crew's car's trunk comes
    home wherever the car stood, and is stood on the pad behind the truck's ramp with the
    rest of the haul (on the ground in rows now, not hung in the air in layers).
  - Seen by the lead in one run: 30 things ($910) put in the trunk and the car set in the
    bay: trunk 0 of 100, the truck 30 things, $910. Ten more with the car outside the bay,
    the car blown up: back 4.0 s later with 10 of 10 ($381). Then the night ended **from
    the menu** (P, END THE NIGHT, HEAD HOME) with the bag full: at base camp the bag still
    8 of 8 ($352), and 50 things worth $1,676 standing there, the truck's $1,295 and the
    trunk's $381 to the dollar. A walk through the crate's gate: bag 0 of 8, the crate 8 to
    sell, $352; sold. E on a thing on the pad: into the bag. Console clean.
  - Not tried: two players or two cars in the bay, a car really driven in by the keys (it
    was set down and pushed by debug), the lever pulled by hand, a stolen car's trunk of
    100, a player out of hearts at 7 AM with a bag. Each switch `false`: that part as it
    was.
- **2026-12-16. A throw that leaves the hand on the press, and an arc that shows where it
  lands.** The owner: "also make the throwing mechanic smoother, like it feels a little
  delayed or not smooth, and ideally we can see the trajectory it's going to throw". Two
  switches in `src/shared/CareerCarry.luau`, each its own commit (work by an agent in its own
  worktree, checked again by the lead).
  - `Carry.SMOOTH`. What the delay was: the press only asked the server. The thing hung in
    the hand for the round trip, snapped 0.3 to 0.5 studs to where the server let go of it,
    then stood still for 4 to 11 frames while its physics passed from the holder's machine to
    the server. Now the holder's machine, which already had the thing's physics while it was
    held, throws it on the press and flies it until it lies still. The agent's numbers in
    Studio, a toaster at 46 studs/s: first movement 124 to 187 ms after the press before, 19
    to 53 ms now (the next drawn frame); in flight after 283 to 434 ms before, on that same
    frame now; frames standing still 4 to 11 before, none now. With the server holding
    requests 300 ms, as a slow connection would: 741 ms before, 38 ms now. How far a throw
    goes is unchanged.
  - The server still decides. It refuses what it refused; it traces the throw's path itself
    and takes the thing back if it leaves that path (5 studs of room, 15 past or aside, 5
    seconds at most); it breaks the windows, makes the thud and its noise, counts what lies
    in the truck and anchors the thing at rest. A thrower's machine that lies about its own
    speed gets the old throw, thrown by the server. The agent tried four cheats from the
    client (a false speed of 150 studs/s, a fling at 300, holding the thing level in the
    air, a false jump): each was refused or taken back.
  - `Carry.ARC`. While something is in your hands a faint arc runs from it to where it would
    first come down, with a ring there: the grenade's arc and ring, fainter, traced with the
    throw's own numbers. It is there the whole time a thing is held, so the throw stays one
    press with nothing added before it; only the holder sees it. What you hold is half
    see-through on your own screen (`Carry.Arc.See`; 0 is solid), since it otherwise hides
    its own arc. The agent's numbers: the thing first struck 0.05 to 0.83 studs from the
    arc's end on open ground and came to rest 0.3 to 2.4 studs from the ring; into the truck
    1.1 to 1.4 studs off, since the arc does not know the cargo box slows things. The arc
    costs 0.07 ms a frame.
  - Seen by the lead on the merged code, with the haul's changes under it: a phone taken out
    of the bag showed the arc and the ring on the ground; right-click and R each threw it
    ("thrown at 46.0 studs/s, on its thrower's machine", a thud 0.11 s later, the server's
    again once it lay still); E left a held thing in the hands and a click set it down
    without a throw. From the truck's ramp the ring lay on the cargo floor, and the thrown
    earbuds were counted: "1 in the box, $49 · truck says 1, $49". At base camp, from the
    top of the sell crate's wall, the ring lay in the crate and the thrown wallet was
    counted: "crate: 1 to sell, $25". Console clean.
  - Not tried: what a second player sees of a throw, a real online connection (only a
    held-back server was simulated), a gamepad or a touch screen, rocks and a knock-out by a
    rock, a hit on a guard, a camera or a speaker (only a resident was hit), a far throw on a
    very slow connection (the 18-stud "too far from the holder" rule could drop the thing
    first). `night career flown` says what became of the last throw; `flown off`, `flown "arc
    off"` and `flown "lag <ms>"` switch things for a session. Either switch `false`: that
    part as it was.
- **2026-12-16. Drop boxes: a perk that puts boxes along a job's roads, emptied into the
  truck every 15 seconds.** The owner: "you can also add a perk that adds indestructible drop
  boxes spread somewhat evenly across the neighborhood, that lets you unload your loot into
  them by dropping it in, and they count the loot as stored for the night as if it was in the
  truck every 15 seconds, so loot placed in every 15 seconds dissappears, it will be in the
  truck when you go back to base camp, these are placed on the side of the road were
  reasonable, not too near the truck". One switch, `Haul.DROP_BOXES` in
  `src/shared/CareerHaul.luau`, with its numbers in `Haul.Boxes` (work by an agent in its own
  worktree, checked again by the lead).
  - The perk is "Drop boxes", one level, $6,000, the last row of the Upgrades tab at the
    truck's computer. If anyone in the crew owns it the boxes stand for the whole crew, and
    they come up within a second when it is bought in the middle of a job. It is saved as
    the other upgrades are (`Career.DropBoxes`, no new key in `src/server/Data.luau`).
  - Up to 10 boxes a town, at least 150 studs from each other and 180 from the truck, chosen
    by which buildings are worst served. Each stands beside a road, 12.8 studs from its
    centre line where the carriageway ends at 11, never within 28 studs of a junction, 10 of
    a driveway's mouth or 16 of a front door. The agent's numbers over eight towns: 10 boxes
    in seven and 9 in one, the nearest two 154 to 193 studs apart, the nearest to the truck
    192 to 276; with the boxes the worst-off building is 148 to 173 studs from a box or the
    truck, against 900 to 1,012 from the truck alone.
  - Loot goes in three ways: E at a box unloads the whole bag; a thing in the hands let go
    at a box is dropped in; a thing thrown at one, or left lying against it, is in it. Loot
    only, never dropped gear, and nothing comes back out. One clock runs every box, with a
    row of five lamps on each counting it up; on the beat whatever is in the boxes stands in
    the truck's cargo box and counts on the clock's "Truck $..." line. What is still in a
    box when the truck leaves goes home with it.
  - A box can't be broken or moved. The agent's numbers: a grenade and a fireball 2.6 studs
    off, 0 parts loose and 0.000 studs moved; the crew's car pushed into three boxes at 40,
    70 and 90 studs/s, the box unmoved and the car unharmed (a car is stopped as by a kerb).
  - Each box is lit and signed, a green diamond on the minimap and on the big map, with DROP
    BOX in the map's key. The crew is told the boxes are out 9 seconds into a job, once the
    title card has gone. None in a town brawl.
  - Seen by the lead on the merged code, as a tester on a job: before buying, no boxes
    ("nobody in the crew has it"); bought by debug, $100,000 to $94,000, and 10 boxes stood,
    the nearest two 174 studs apart and the nearest to the truck 196. E held at a box: bag 8
    to 0, the box 8 things, $233; at the next take the truck 8 things, $233. A thing thrown
    from 5.8 studs ("thrown at 46.0 studs/s, on its thrower's machine"): the box 1, $16, then
    the truck 9, $249. A second bag: the truck 16, $532. A third bag in the box and the
    night ended from the menu before its take: at base camp 24 things worth $828 stood by
    the truck, the truck's $532 and the box's $296 to the dollar. Ten diamonds and DROP BOX
    in the key on the big map. Console clean but for an old line about an asset's type.
  - Not tried: two or more players (a crew sharing one member's perk, someone joining in the
    middle of a job), a gamepad or a touch screen, a live server's save, the Robux order, a
    car, moped or scooter really driven into a box, a rocket or a plasma bomb on one, a
    large two-handed thing let go at one. The store's row has a text tile, no picture.
    `night career boxes [sites | check | beat | go <n> [studs]]` reads and works them in a
    test. The switch `false`: no boxes and the perk isn't sold; a record that holds it keeps
    it.
- **2026-12-17. A brawl on your own has targets: the testing flag `Config.TestBrawlTargets`.**
  The owner: "since im testing now with no friends, can you make it so i can enter brawl mode
  still so i can see the weapons and test it out", then "just make it a testing flag or
  something so in the future it's easy to switch to".
  - One player could already start the brawl: the board's TOWN BRAWL card asks for nobody
    else. Seen by the lead as a lone regular player with $200: E at the job board, PICK A JOB,
    START THE BRAWL, and the town with the whole kit on five hotbar pages. What was missing
    was anything to hit: no rival for a round, a blast, a turret or a seeker to find.
  - The flag is one line in `src/shared/Config.luau`, beside the other testing switches, and
    is on. While a brawl has one player in it and they are a tester (anyone in Studio, the
    game's owner on a live server), three targets stand out there for them: the block figures
    the brawl's own tests use, each a fighter in every table, so every weapon and every turret
    takes them as it takes a rival. They never move or fight back. The numbers are
    `BRAWL.Practice` in `src/shared/Nights/Career.luau`; the code is the practice part of
    `src/server/Nights/Career/Brawl.luau`.
  - They stand 16, 30 and 46 studs in front of where you look, 4 seconds after you arrive
    (you are held still under the fade for 3.4, and only then does your body turn to the
    camera: stood sooner, they were 45 degrees to one side). One that falls is back 3 seconds
    later where it stood, with no protection. One left more than 160 studs behind is moved to
    open ground near you, so they keep up with a car, a broom or the helicopter.
  - Their falls count on the board, but the count ends nothing while they are out: the brawl
    runs to 7 AM (a day one's 7 PM) or until it is ended from the menu (P). The line at the
    start says so. A second player turning up ends it: the targets go, the score starts again
    at nothing and the count is the count. Alone again, they are back.
    (The line was seen 9 seconds after arriving: "Nobody else is in this brawl, so targets
    are out to shoot at. It runs till 7 AM, or end it from the menu (P).")
  - Unlike `TestUnlock`, `TestCoins` and `TestFresh` it hands out nothing and touches no
    record, so it can stay on in what is pushed. Another player alone in a brawl on a live
    server still gets the empty town.
  - Seen by the lead: the brawl started alone both by the card's real click and by debug,
    "3 targets: Target 1 16 away | Target 2 30 away | Target 3 46 away", all three in the
    picture straight ahead, on the board and red on the minimap. Five pistol rounds took
    Target 1 from 100 to down; 3 seconds later it stood again. Ten grenade blasts more: 11
    falls, 11 kills against a count of 10, and the brawl still on. The player set down 260
    studs away: within 2.6 seconds the three were 16, 30 and 46 studs off again. `brawl
    "practice off"`: no targets and "the count ends it at 10"; on again: back. Ended from the
    menu (P, END THE BRAWL, HEAD HOME): base camp, no figure left in the world, no brawl
    attribute on the player, health 100. Console clean but for an old line about an asset's
    type.
  - Not tried: on a live server (the owner check there is the one `Data.load` uses), a second
    player arriving in the middle, a turret or the brawl's own guns on a target with the flag
    (they were tried on the same figure on 2026-12-16), a target placed while the player
    flies. The board still reads FIRST TO 10 while the count ends nothing.
    `Config.TestBrawlTargets = false`: a brawl on your own is the empty town, as it was.
- **2026-12-17. The store lists everything from the cheapest to the dearest
  (`Config.StoreByPrice`).** The owner: "and another thing a player mentioned to me is in the
  computer, the price of items should be listed from smallest to greatest, which is a good
  idea", "for all the gear, weapons, whatever". One switch in `src/shared/Config.luau`; the
  ordering is `byPrice` in `src/client/Nights/Career/Session.luau`.
  - Every list at the truck's computer runs from its cheapest row to its dearest, two of a
    price in the list's own order. UPGRADES by a row's first level (a perk's gear, the card
    skimmer, by its own price). GEAR by its price, a pack's for what comes in packs. WEAPONS
    is one list of the guns, the gun lights and the rows of rounds, a row of rounds by one
    box's price, so the rounds and the lights come before the guns. PRANKS, if they are ever
    back, by their cheapest pack.
  - A row's place is fixed while the computer is on. An upgrade is placed by its first
    level, not by the level it sells next, so a row never moves from under a second click;
    the cost is that an upgrade bought up a few levels shows a higher price than its
    neighbours. Only what the store shows is ordered: the lists themselves, the hotbar and
    every save are as they were.
  - Seen by the lead, read off the rows as laid out. A regular player: UPGRADES $300, $300,
    $400, $400, $500, $600, $800, $900, $1,000, $1,200, $1,500, $1,500, $1,500, the card
    skimmer (locked), $2,500, $3,000, $6,000. GEAR from the flashlight and the scooter at
    $50 up to the jetpack at $120,000. A tester, who owns every gun: WEAPONS from "9mm Pistol
    ammo $100" through the lights and the other rounds to the guns, $10,000 to the fire
    staff's $120,000. The second row picked by the keys and ordered: "Order placed · AK-47
    ammo", 120 rounds in the truck. Console clean but for an old line about an asset's type.
  - Not tried: a gamepad or a touch screen, the pranks' list (there are none), a Robux
    order. `Config.StoreByPrice = false`: every list in its own order, as it was.
- **2026-12-17. A brawl fighter has three times the health (`BRAWL_HEALTH_X`).** The owner:
  "also in brawl mode, players should have like three times the hp they normally do, so matches
  dont end too quickly". One multiplier beside `BRAWL_DAY` in `src/shared/Nights/Career.luau`:
  `BRAWL.Health` is 100 times it, 300.
  - What each weapon takes (`BRAWL.Hit`, `BRAWL.Blast`) is unchanged, so everything takes three
    times as long: a pistol fifteen rounds where it took five, a grenade at your feet a third of
    the bar. The targets of a brawl on your own have the same 300. A job's health is untouched.
  - Seen by the lead in a brawl alone: `brawl state` gave the player and all three targets
    "300 of 300", and the board read HEALTH 300.
  - Not tried: a full fight to a fall at 300. `BRAWL_HEALTH_X = 1`: 100 again, as it was.
- **2026-12-17. A brawl on your own says so on the board (`Practice.OnBoard`).** The owner:
  "also just put the instructions below the town brawl modal with the number of targets".
  - Under the health bar the brawl's board carries, for as long as the targets are out: "On
    your own: 3 targets to shoot at. It runs till 7 AM, or end it from the menu (P)." (7 PM by
    day; the number is the server's, GameState `BrawlPractice`). The board is that much taller
    and the list of keys stands under it. The notice that used to pop up 9 seconds in is gone:
    the board has it the whole time.
  - Seen by the lead: the three lines under HEALTH 300, the board 264 by 216. `brawl "practice
    off"`: the lines gone, the board 98 tall; on again: back. A fresh brawl watched for 40
    seconds: the old notice never showed. Console clean but for an old line about an asset.
  - Not tried: a day brawl's wording on the screen, a second player arriving.
    `OnBoard = false` under `Practice` in `src/shared/Nights/Career.luau`: the board as it
    was and the notice back.
- **2026-12-17. The minimap stands in the bottom right corner, MENU and MUSIC to its left
  (`Config.MiniMapCorner`).** The owner: "and move the minimap to the bottom right, move the p
  and n buttons to be to the left of it or somethin".
  - On a keyboard-and-mouse screen the minimap is in the corner itself and the two chips (P
    MENU, N MUSIC) are to its left: on its foot, level with the hotbar's squares, where a full
    hotbar page leaves them room, otherwise level with its top, over the hotbar's row. While a
    speedometer or a pack's gauge has the corner, the minimap and the chips stand over it. The
    bag's column on the right edge ends above the minimap (its slots thin to fit). The list of
    keys has the top left corner to itself, under a brawl's board. A touch screen is as it was:
    its own buttons have that corner.
  - Who stands where is one small module, `src/client/UI/Corner.luau`; the minimap
    (`Career/Map`), the chips (`Career/Heat`, `Career/Session`), the bag (`Career/Bag`) and the
    list of keys (`UI/KeyList`) ask it.
  - Seen by the lead at 1529 by 719: on a job the minimap at the corner, MENU and MUSIC
    beside it 24 px clear of the hotbar, the bag's column ending 24 px above it; riding the
    scooter and flying a pack, the gauge in the corner, the minimap over it, the chips to the
    minimap's left, the bag's eight slots thinned to end above it; in a brawl the same with the
    board and the keys on the left.
  - Not tried: a narrower window (where the chips go level with the minimap's top), a touch
    screen, a gamepad, the car's and the helicopter's gauges. `Config.MiniMapCorner = false`:
    the minimap top left with the keys under it and the chips in the corner, as it was.
- **2026-12-17. What is in your hand says one line, just over the hotbar (`HINT_OVER_BAR`).**
  The owner: "also when i click turret, it gives me some instruction text, other items do that
  too, like the scooter, i dont really like where that instruction text appears, it should
  appear just above the main inventory ui, and the instruction text should always be one line
  for every weapon".
  - Before: the line stood beside the charge meter in the bottom left corner, and over a full
    hotbar it was lifted to float from the bar's left end; the scooter's ran to some 190
    letters, across most of the screen. Now it is one line centred just over the hotbar, never
    wrapped: its letters come down from 15 px to 9 to fit a narrow screen, and past that it is
    cut. The flashlight's own word (its keys, a low or dead battery) is that same line. "Hidden"
    and "Crouching" stand one line higher while it shows. A click with something that has no
    use of its own lights the line for a moment and no longer puts a second copy in the middle
    of the screen.
  - Every line was shortened to fit at full size: the scooter ("Click: ride · again: fold it ·
    Space: jump · Shift: faster · F: light"; its tricks are in the list of keys while you
    ride), the four turrets, the brawl's car, moped and helicopter, the broom and the carpet,
    the packs, the mask, the medkit, the oxygen, the plasma grenade, the orbital beacon. A gun,
    the bat or the axe in hand still says nothing (2026-12-13).
  - Seen by the lead: the laser turret in hand, "Click: drop a laser turret · its beam burns
    hotter as it holds", 15 px, one line, 6 px over the hotbar and centred on it; the scooter's
    line the same; the flashlight's "Click / F: flashlight on · F again: medium" there too.
  - Not tried: the click that lights the line, a low battery's wording, a narrow screen.
    `HINT_OVER_BAR = false` in `src/client/UI/HUD.luau`: the place by the charge meter and the
    click's notice, as they were (the shorter wording stays).
- **2026-12-17. The hotbar pages back as well as on (`Config.HotbarPageBack`).** The owner:
  "also it'd be cool if there was instead of a switch page button, a page forward and back".
  - Two chips at the bar's end where the one PAGE chip was: BACK (Z) and NEXT (Q, with the
    count). A key or a click each; both go round past the ends. Each is 40 px wide where the
    one was 52, so the bar still ends short of the speedometer. Z was free on foot.
  - Seen by the lead with the real keys and the mouse: Q 1/3, 2/3, 3/3, 1/3; Z 1/3 to 3/3 to
    2/3; a click on BACK 2/3 to 1/3, on NEXT 1/3 to 2/3. The list of keys reads "1–0 · Z / Q
    items · page back / next".
  - Not tried: a gamepad (the bumpers are as they were), a touch screen.
    `Config.HotbarPageBack = false`: the one PAGE chip and Q, as it was.
- **2026-12-17. R takes back all your turrets of the kind in hand (`TURRET_RECALL`).** The
  owner: "also a player should be able to press something to remove all their turrets for a
  given kind, like recall them, in case they wanna quickly remove them". An agent's work on the
  branch `turrets`, checked again by the lead; the switch is in `src/shared/BrawlTurrets.luau`.
  - In a town brawl, with one of the four turret squares in hand, R (a pad's left trigger)
    takes back every turret of that kind that is yours, at one press. The server does it, and
    only for the square it knows is in your hands: each goes by the end every turret takes, so
    the count toward the ten is right at once and a new one can be dropped straight away.
    Nobody scores, nothing is said in words: a disc and a line in the kind's colour close on
    each spot, with one sound. Rounds already in the air fly on. With none out, nothing.
  - R stays what it was wherever something else has it: the brawl helicopter's rocket, the
    throw of a carried thing. With anything but a turret square in hand it is passed on.
  - The square's line over the hotbar says it ("Click: drop a laser turret · R: take back all
    of this kind") and the list of keys has a row in a brawl only ("a turret: take its kind
    back": a new kind of row, `brawl`, for a key that is only a brawl's).
  - Seen by the lead with the real keys: three gun turrets and two laser turrets dropped by
    clicks, "you: Gun 3, Laser 2, Total 5"; R with the laser square in hand, "Kind Laser, By
    you, Removed 2", "you: Total 3, Gun 3"; a click at once, "Laser 1"; R with a gun in hand,
    nothing gone. The row in the list in a brawl, and not at base camp or on a job. Console
    clean. The agent's own run, among others: ten out at the cap all taken back and one
    dropped at once; a stand-in's turrets of the same kind left alone; requests sent by hand
    for another square or with no brawl on refused; the switch off, no key, no row.
  - Judgement calls: one press and no hold (a slip costs a few clicks); only the kind in hand,
    no key for all kinds; none from the helicopter's seat or while down; everyone sees the
    turrets go; no touch button.
  - Not tried: a second real player, a real gamepad, by ear, a live server. The turrets'
    reach is as it was (laser 150 studs, gun 135, plasma 115, fire 50).
    `TURRET_RECALL = false`: no key, no row, the squares' lines as they were.
- **2026-12-17. The broom and the carpet run with Shift and go through things (`RIDE_RUN`,
  `RIDE_RAM`).** The owner: "also the carpet and broomstick should have a shift run mode for
  the air to go faster and they both should also break thru houses and whatever else like the
  jetpack and rotor pack do". An agent's work on the branch `rides`, checked again by the
  lead; both switches are in `src/shared/BrawlRides.luau`, a commit each.
  - Shift was already faster on both (broom 150 to 210 studs/s, carpet 105 to 140) but nothing
    showed it. Now it is a run you feel: broom 245, carpet 170, the view widens with the speed
    (70 degrees up to 84), the air past you is louder and higher, and everyone sees the
    rider's sparks. The squares' lines say "Shift: faster".
  - Flown fast enough (broom 115 studs/s or more, carpet 80), a ride goes through what a pack
    goes through, at a pack's cost: a house's wall, window, door, porch rail, a fence, a lamp
    post, a pitched roof, a hedge (a wall: 20% of the speed kept from you, 0.3 s carried on,
    2 to 4 health). The packs' own code does it, shared now, so the four behave alike. Too
    slow, or into the truck's steel, a flat ceiling slab or a tree's trunk, a ride stops as
    before. The broom's blow on a rival is as it was.
  - Seen by the lead with the real keys, a tester alone in a brawl. The test view is fixed 30
    degrees down, so level flight is W with Space held, at that share of the speed: the broom
    130 studs/s, and 217 with Shift (the view at 79 degrees, back to 70 after); "a building
    (Roof) at 130 studs/s: 20% of the speed, 0.30 s carried on, 3 hp" and on out the far side.
    The carpet 91, and 150 with Shift (view 80); "something light (Pier) at 91", "a building
    (PorchRail) at 91 ... 2 hp", "a building (Wall) at 82 ... 2 hp", through house H1 and out.
    The jetpack after the change, 95 studs/s through house H15: "a building (Wall) at 95",
    "a building (Wall) at 87", 2 hp each. Console clean.
  - The agent's own run, not repeated by the lead: fences, lamp posts, hedges, doors and
    windows on both rides; what stops them (above); the rotor pack; each ride with both
    switches off (210 and 140 again, nothing gives).
  - Judgement calls: the two speeds; the thresholds (a share of flat out, as a pack's is); a
    carpet into a rival lands a pack's blow; a dive into a roof takes the whole roof and a
    safe just behind a broken wall is passed through (as the packs do).
  - Not tried: a second real player (the carpet's blow, the sparks seen by another), the full
    245 and 170 with a level view, by ear, each switch alone, a gamepad, a live server.
    `RIDE_RUN = false`: 210 and 140, no wider view. `RIDE_RAM = false`: a ride stops at
    everything, as it did.
- **2026-12-17. A Shift run lights the ride (`RIDE_BLAZE`), and the turrets stay as they
  are.** The owner, of the run pushed earlier that day: "well ideally when you press shift
  there's like some effect for the broom or carpet, like how the jetpack actually has its
  rockets turn on and such". The lead's own change; the switch is in
  `src/shared/BrawlRides.luau`, its own commit.
  - While Sprint is held, for everyone who can see the rider: the broom's straw head glows hot
    and a rocket's flame streams out of its tail, with smoke left behind and an orange streak;
    the carpet's gold border and middle light up and stardust pours off its back edge between
    two ribbons. A burst of the ride's sparks and a thump at the press, and a stronger light.
  - For the rider alone, the air streaks past: thin lines from ahead, round the middle of the
    view and never in it. The game starts in first person, where the tail is behind you and
    none of the rest can be seen, so this is what a rider sees of their own run.
  - Seen by the lead with the real keys in a brawl. The broom, Shift held at 217 studs/s:
    "blaze emitters 10 (on 10), wakes 1 (on 1), hot parts 18 (neon 18), boost true"; let go,
    all off and the straw its own colour again. The carpet: "hot parts 28 (neon 28)", off
    again on release. Pictures in first person (the lines round the view on both rides) and
    third person (the glowing head and flame; the lit border). Console clean.
  - What went wrong on the way: the first streak was a white sheet two studs wide (narrower
    and orange now); the light whited out a pale shirt (turned down); lines put on the ride
    itself did not draw in first person (they are on a part in the camera).
  - Not tried: seen from another player's screen, by ear, by day, a gamepad, a slow machine.
    `RIDE_BLAZE = false`: a run shows as the few more sparks it did.
  - The turrets: asked whether they should get the brawl guns' longer reach and faster fire,
    the owner said "nah, turrets are fine as is, no need to change them, they're really good
    haha". Nothing of theirs changes.
- **2026-12-17. The brawl's host picks the time of day and the weather (`BRAWL_WEATHER`,
  `WIND_PUSH`).** The owner: "it'd also be cool, if for the brawl mode before it starts, you
  can customize if you want the map to be night, day, noon, foggy, rainy, thunderstorm, or
  hurricane, or something cool like that, so like you could have a night time rainy hurricane
  battle for instance and that would just be epic". An agent's work on the branch `weather`,
  checked again by the lead. `BRAWL_WEATHER` is in `src/shared/Nights/Career.luau` beside
  `BRAWL_DAY`; `WIND_PUSH` is in `src/shared/BrawlWeather.luau`, its own commit; every
  number is in that file.
  - The brawl's card on the job board has two more rows under FIRST TO, each with arrows:
    the time (NIGHT, DAY, NOON, DUSK) and the weather (CLEAR, FOG, RAIN, THUNDERSTORM,
    HURRICANE). Any time goes with any weather; the host's pick, for that brawl only, saved
    nowhere. The brawl's board says which under its title ("DUSK · HURRICANE").
  - Weather is seen and heard, and hurts nobody: fog closes the view, rain falls (not
    indoors) and drums on roofs, a thunderstorm's bolts come down round the fighters with
    thunder after, a hurricane's rain slants with leaves and debris on a wind that blows one
    way all match. A plain night and a plain day are drawn exactly as before.
  - `WIND_PUSH`: in a hurricane, whoever is flying (a pack, the broom, the carpet, the
    oxygen) is carried about 16 studs/s the way the wind blows, and an arrow on the board shows the
    way. Not on foot, not in a car or the helicopter, not under a roof. The lead's request
    left this open, so it has its own switch.
  - Seen by the lead, a tester alone. The card's arrows by real clicks: the time NOON to DAY
    to NIGHT and back to DAY, the weather THUNDERSTORM to RAIN to HURRICANE (it stops at the
    ends), FIRST TO 10 to 15; START THE BRAWL then began a noon thunderstorm (clock 12.00,
    clouds 0.96). A dusk hurricane: the board "DUSK · HURRICANE" and "WIND ↗", clock 17.72,
    full cloud, no stars, rain streaks slanting; hovering on the broom 108 studs up, "drifting
    -12.4, 0.3, 12.1 studs/s (flat 17.3)" with the wind at 135 degrees. Forced in turn and
    looked at: night thunderstorm (clock 0.20, no stars, rain), day fog (grey-green, the far
    houses gone), noon rain. Back at base camp the lighting read value for value what it read
    before the first brawl (clock 9.20, brightness 2.40, clouds 0.42/0.32, stars 4500, bloom
    0.28). Console clean.
  - The agent's own run, not repeated by the lead: each switch off (`BRAWL_WEATHER` off: the
    card's night or day pick as it was; `WIND_PUSH` off: no drift, no arrow); how far you
    can see (fog about 150 studs, hurricane 200, thunderstorm 300; rain's 400 is a guess); no
    rain under a roof; a night hurricane's frame time 23 to 28 ms against a clear night's 25
    to 28 on this machine.
  - Known and left: rivals' markers show through fog; leaves pass through walls.
  - Not tried: a second real player (does a guest see the host's pick), someone joining late,
    by ear, touch, a gamepad, a slow machine, a live server.
    `BRAWL_WEATHER = false`: two times (night, day) and no weather, as it was.
- **2026-12-17. The brawl's clone ring (`BRAWL_CLONES`).** The owner: "another cool thing
  would be a clone ring, that makes 2 clones of you that follow you in midair or wherever,
  and they copy your moves, gun shots, and whatever else, its an equippable ring, only in
  brawl mode, that way players can spam even more attacks in the sky haha". An agent's work
  on the branch `clones`, checked again by the lead. The switch and every number are in
  `src/shared/BrawlClones.luau`.
  - A square on a brawl's hotbar (after the rides', CLONE RING; CLONES OUT while worn): press
    it and two clones of you stand 7 studs out to your sides and 6 ahead, lit in one pale blue;
    press it again and they go. Your hands stay free. Lent while a brawl is on, like the
    rest: never sold or saved, and refused anywhere else.
  - They keep their places on foot, in the air, on a pack, the broom or the carpet, and they
    wear what you wear, hold what you hold and ride what you ride. They are nothing solid:
    nobody walks into one, no round stops at one, they can't be hurt.
  - What you fire, throw or swing, each clone does again from where it stands, for real: the
    server's own shot with its own damage (`Share = 1`: all of it, so three of you do three
    times the damage), and whoever falls to a clone fell to you. A clone turns its shot to
    what yours struck; when yours struck nothing it fires beside yours.
  - Seen by the lead, a tester alone. At base camp: "can't: not a fighter in a town brawl".
    In a brawl, on: two bodies of 27 parts each, in my hat, at the places the server gives.
    The pistol at a target 14 studs off: 300 to 240 a shot (mine and "clone 1 ... −20
    (280 → 260)", "clone 2 ... −20 (260 → 240)"), and the last one "clone 2 ... (20 → down)":
    my kills 1. A rocket: each clone's own blast, −100 and −100, kills 2. The ring's own
    key, pressed for real: CLONES OUT to CLONE RING and no bodies, and back. Two real clicks
    with the pistol in hand: four clone shots, all at the spot mine struck. On the broom with
    Shift held at 212 studs/s: both clones on brooms of their own beside me, their straw lit
    as mine (`RIDE_BLAZE`). Back at base camp: "off: the job's over", no square, no bodies.
    Console clean.
  - The agent's own run, not repeated by the lead: a clone's throw and swing, the flamer, the
    brawl's own guns, the switch off (no square, every shot one), the clones away while the
    wearer is down or in a seat, their places held to 0.0001 studs at 212 studs/s.
  - Known and left, the agent's list: a minigun's flashes are brighter in first person with
    the ring on; the debug list logs a clone's shot while a gun that spins up is still winding
    (no round is fired); a clone's body shows through a wall; `Share` below 1 would not reach
    fire left burning on the ground; a charged gun's glow is on the real gun only. The lead's
    own: with three lit brooms close together a pale shirt whites out under a Shift run.
  - Judgement calls: all of a shot's damage for a clone (one number); the square's picture is
    the ring emoji; clones are drawn on each player's own machine and only the shots are the
    server's.
  - Not tried: a second real player (what a rival sees and takes, a guest's own ring), by
    ear, a gamepad or touch, a slow machine with several rings out, a live server. The guns
    still being made on other branches are not wired to it yet.
    `BRAWL_CLONES = false`: no square, no clones.
- **2026-12-17. The brawl's own guns: bigger napalm, three lasers, the whole town's reach,
  shots from your own gun.** An agent's work on the branch `guns`, six commits, a switch
  each, checked again by the lead. The switches are in `src/shared/CareerBrawlGuns.luau`
  but `OWN_SHOT_ORIGIN`, which is in `src/client/Gun.luau`. The turrets are untouched ("nah,
  turrets are fine as is").
  - `NAPALM_MG_BLASTS`. The owner: "also the napalm minigun should shoot out blasts the size
    of the regular napalm gun, it's basically a full auto napalm". Every round bursts 5 studs
    round and leaves a fire 3.5 round, as the launcher's glob does; a fighter's fires are
    capped (8 seconds each, 10 at once).
  - `BRAWL_SUPER_LASER` (S-LASER). The owner: "another cool weapon would be the super laser
    only for brawl mode, that shots just one huge continous laser blast while you hold your
    click". One beam while the button is held, through fighters and wire, not walls.
  - `BRAWL_GUN_REACH`, `BRAWL_GUN_RATE`. The owner: "i'd also prefer faster fire rate on all
    of them, and stupid long range, like whole map range". Every hand-held brawl gun reaches
    2096 studs, the town corner to corner, and fires at 0.6 of its old gap with 0.6 of its
    old damage a hit: the same damage a second on a still target, more shots in the air.
    Shells and orbs fly faster to cross it. Spread is as it was, so a cone thins with
    distance.
  - `OWN_SHOT_ORIGIN`. The owner: "something else that's also been annoying me, is when im
    flying super fast, sometimes my shots come from a position i just left, which looks
    buggy". A shot was drawn from where the server had your head, 30 to 60 studs behind you
    at a broom's speed. Your own shots are now drawn from your own gun as it is held in that
    frame. Who is hit is decided as before, by the server from where it has you.
  - `BRAWL_SPIRAL_LASER` (SPIRAL). The owner: "also a spiral laser minigun would be useful,
    like it rotates rapidly and shoots large spiraling laser beams, again all these brawl
    weapons have basically map level range". Three gold beams twisting round the aim, turning
    three times a second, hurting within about 7 studs of the line.
  - `BRAWL_GIANT_LASER` (GIANT). The owner: "another cool weapon would be like a super
    gigantic laser, that you have to charge for 5 seconds and it releases a huge massive
    width / area lasers, and it can also destroy buidlings and whatever". Hold for 5 seconds
    (a bar, a growing glow, a rising whine) and it fires by itself: one beam 30 studs across
    and the town long, for a second, through walls, 200 on its line down to 100 at its edge.
    It wrecks what it crosses by the game's own ways: buildings (the demolition's blasts),
    street lamps and the like, hedges, cars and fuel pumps. Not trees, the ground, or
    anything the demolition never moves. Letting go, changing weapon or going down loses
    the charge. 3 seconds before the next charge.
  - Seen by the lead on the merged tree, a tester alone, a target with the brawl's 300
    health: S-LASER 300 to 232 in 2 seconds, SPIRAL 232 to 176 in 2 seconds, the napalm
    minigun 176 to down in 2 seconds. GIANT by the real button held: "CHARGING 67%" with the
    gun glowing, then "COOLING"; fired by the debug command it caught two targets on its
    line, "196" and "194". SPIRAL by the real button: the twist and its flare. Third person,
    three real clicks with the pistol: "Pistol: 3 drawn · from the muzzle 0.0 studs". Console
    clean.
  - The agent's own run, not repeated by the lead: hits at 1408 studs with every gun; the gap
    between a drawn shot and the gun at 210 studs/s, about 50 studs before and 0 after, for
    nine guns; the giant through a row of five houses, across hedges, cars and pumps; a
    charge lost each of the three ways; the four newer switches off.
  - Known and left: the giant through five houses took the test window's frame from 24 to
    26 ms up to 35 to 46 ms for about 3.5 seconds (the debris; `Wreck.Air`, `Cap` and `Step`
    on its row). What it wrecks stays wrecked until the town is next built. Your own giant
    beam fills your view for its second. A flying target takes more from the flak cannon and
    the seeker than before (their rounds are faster). The older brawl guns' hint lines still
    give their old range.
  - Not tried: a second real player, by ear, several giants at once, a rival's turret or the
    helicopter in a giant's beam, a gamepad or touch, a live server.
- **2026-12-17. Thirteen weird brawl guns (`BRAWL_WEIRD_GUNS`).** An agent's work on the
  branch `weird`, nine commits, checked again by the lead. One switch, in
  `src/shared/CareerBrawlWeird.luau`; any one gun is left out by adding its id to
  `LEAVE_OUT` in the same file. Lent only while a brawl is on, endless, never sold or saved.
  The server decides every hit by its own sums; nothing of yours hurts you.
  - The owner: "maybe also some guns in brawl mode that are weird, maybe they have curved
    shoots that curve towards the enemy, or they can richotchet off the ground", "a gun where
    you can shoot multiple high speed energy balls and then you can explode them on command
    mid air", "circular energy discs that deal devasting damage and are huge", "it leaves a
    trail mid air that persists for 1 minute", "shoot directly at the ground and it reflects
    upward as a wide spread into a ton of bullets", "multiple energy beams in all directions
    that try and go towards the player". SWERVE (rounds that bend to a rival), RICOCHET (a
    laser of three bounces), POPPER (orbs set off with R-click or R), DISCS (16 studs across,
    through every fighter), TRAIL (a line that hangs a minute and burns), GEYSER (a bolt that
    bursts into 40 rounds off the surface), SWARM (8 beams out, then after a rival).
  - The owner: "a gun that it shoots a massive ball of energy in the air and it persists for
    5 seconds until it automatically blows up, this would be fun for players using these
    multiple weapons in fast switching". FUSE. Changing weapon is instant and cancels nothing
    that is out.
  - The owner: "giant laser donuts like Os, so in theory a player could fly thru them to
    dodge it", "like a giant oscilatting donut laser". RINGS: the radius swings 15 to 25
    studs each second; the hole is safe.
  - The owner: "a floating laser bomb, that is like a cube and shoots a laser from every side
    and you drop as many of them as you want, and then you can activate them or something and
    they start spinning". CUBES: up to 12, six beams of 180 studs each, set spinning with
    R-click or R for 12 seconds.
  - The owner: "some energy laser gun that shoots triangles rapidly and as they get further
    in distance they expand, these do not oscillate, you can in theory also go thru them,
    given they are big enough, so they have a triangle hole in them, they grow slowly in
    distance though, since they can cover so much, they are purpleish". TRIANGLES: corners 3
    studs out at the gun and 0.03 more a stud flown (87 at the far side of town); too small
    to pass at 60 studs, passable by 200.
  - The owner: "an automatic homing rocket launcher for middair, obviously, it can be dodged
    though, but if a player isnt moving in middair, that's an easy target in theory". HOMING:
    locks at launch on the rival nearest the aim (one in the air first), turns 120 degrees a
    second with 50 degrees to spend, never picks another. The agent's trials: hovering, 20 of
    20 hit at 300 studs; crossing at 105 studs/s, 26 of 27; at 150, 7 of 27; at 210, 2 of 27.
  - The owner: "another 5 sec charge and it shoots a giant plasma bomb into the sky that
    hoves for a second that explodes and releases dozens of smaller plasma bombs and
    explosions middair, basically covering a huge area of the sky for a minute". CLUSTER:
    hold 5 seconds, the ball climbs to 90 studs or more over the ground, hovers a second and
    bursts into 64 small bombs across 130 studs of sky that trip near a rival and go off in a
    wave every 4 seconds for a minute. 15 seconds before the next; three fields a fighter.
  - Everything that flies crosses the town (2,900 studs); what hangs (the fuse orb, a cube,
    the plasma ball) is sent on to beside the first rival near the aim.
  - Seen by the lead on the merged tree: all thirteen on the brawl's hotbar (six pages now),
    with S-LASER, SPIRAL and GIANT. Six shots each at a target: SWERVE 300 to 270, RICOCHET
    270 to 222, DISCS 222 to down, HOMING 300 to 120; kills counted. A plasma field "burst
    100 studs over" the target with "64 small bombs · 15 waves". At base camp after: three
    pages again, no brawl gear on me, nothing left in the map. Console clean.
  - The agent's own run, not repeated by the lead: each gun's trials (the popper and the
    cubes set off by the real R key and right-click, holes and bars of rings and triangles
    at both sizes, the trail's minute, hits at 2,800 studs), frame times with four shooters a
    gun, one gun left out.
  - Known and left: every damage number is sized against 100 health, as the standing rule
    has it, so against the brawl's 300 they take three times the hits. The purples and reds
    of sixteen brawl weapons sit close to each other. R is the turrets' take-back with a
    turret square in hand and the set-off with POPPER or CUBES in hand. With five or more on
    the brawl's board the key list, two rows longer now, stands beside the board, not under
    it.
  - Not tried: a second real player, a gamepad's LT or the touch button for the set-off, by
    ear, the rocket and the plasma bomb from a ride, a live server.
    `BRAWL_WEIRD_GUNS = false`: none of them, no key row.
- **2026-12-17. Where the clone ring met the guns.** Found by the lead in the merge, not by
  either agent: with `OWN_SHOT_ORIGIN` a wearer's own client put off the drawing of every
  shot marked as the wearer's to the frame's render step, by which time the server's word
  that the clones were done had come in, so a clone's shot would have been drawn as the
  wearer's own, from the wearer's gun. A put-off drawing now keeps whose shot it was
  (`BrawlClones.later`, used by `Gun.late`). Seen: ring on, three real clicks, third person:
  three shots drawn as mine and six clone shots fired. The ring's clones do not fire the
  guns of these two branches yet (S-LASER, SPIRAL, GIANT and the thirteen weird ones):
  each needs its one line.
- **2026-12-17. The clone ring fires the brawl's newer guns.** The owner's ring ("it makes 2
  clones of you that follow you in midair or wherever, and they copy your moves, gun shots,
  and whatever else") now covers the sixteen guns added after it: S-LASER, SPIRAL, GIANT and
  the thirteen weird ones. Each clone fires from its own place, as the wearer: hits and kills
  are the wearer's. One switch still, `BRAWL_CLONES`.
  - Held beams (S-LASER, SPIRAL): each clone holds a beam of its own while the wearer holds
    theirs, turned onto the point the wearer's is on when that is 4 studs or more from the
    clone and within 60 degrees of the wearer's line, beside it otherwise; off with the
    button or the ring.
  - Charged (GIANT, CLUSTER): the charge glows at each clone's gun and all three go off
    together. A clone's giant beam hurts and wrecks nothing: one line of town a charge.
    Three plasma balls leave together; three fields a fighter stays the count for all three.
  - The weird guns' counts (rounds in the air, cubes, lines, fields) are one count for the
    three, and R / R-click sets off what all three threw. At full rate three streams share
    one cap, so rounds go out sooner: the agent has RINGS reaching about 1,000 studs with
    the ring on, against 2,900 without.
  - Sounds: a clone's shot is at 0.55 of the gun's own, and silent for a brawl gun that
    fires again within 0.2 s; a beam's and a charge's copies make none.
  - Fix with it: a click of a gun still winding up (minigun, napalm minigun) no longer
    logs a shot for each clone.
  - Seen by the lead on the merged tree, ring on: a real held button with S-LASER showed a
    beam from each clone's gun, and with a target 14 studs off each clone's beam took 37
    from it in 31 ticks; one click each of DISCS (65 from each clone), HOMING (30 each),
    SWERVE (5 each) and TRIANGLES (7 each), the last bringing the target down with the kill
    on the wearer's row; a real five-second hold of GIANT showed "CHARGING 52%" with a glow
    at both clones' guns and logged a beam from each; one real click of POPPER gave three
    orbs and one real R burst all three. At base camp after: ring off, no clone bodies,
    three hotbar pages, console clean.
  - The agent's own run, not repeated by the lead: all sixteen with each clone's hits in the
    log, the cubes' set-off, three plasma fields from one charge, the ring taken off mid-hold,
    `BRAWL_CLONES = false` live (one of each), and the cost on one client: about 1 to 2 ms a
    frame more with the ring on for SPIRAL held, a giant beam into open air and a plasma
    charge, 2 to 4 ms for RINGS.
  - Known and left: three giant beams crossing one fighter are about 3 x 200 against 300
    health, a kill from full in one charge. The older five brawl guns still count a clone as
    its own shooter (SEEKER's 9 in the air and the napalm's 8 patches are per clone). On the
    wearer's own screen, three giant beams into the ground close by wash the view brighter
    than one does.
  - Not tried: a second real player, four ringed fighters at once, by ear, a beam held while
    flying fast, touch.
- **2026-12-17. Test windows make no sound.** The owner: "ensure while you test the audio on
  roblox is 0, so i can hear my meetings without that noise" and "mute all future test
  windows as well". `tools/studio/qa.sh` builds one script more into a test window's place,
  `tools/studio/QaMute.client.luau`, which plays every sound into a group of volume 0 and
  holds every speech voice at 0; the game itself is unchanged and no Studio setting is
  touched. Seen: a window opened by it answers "[QaMute] sound off", a sound and a speech
  voice made afterwards were silent at once, and a voice set to 1.5 and to 0.8 read 0.
  Not heard by anyone: the tools cannot listen.
- **2026-12-17. GIANT and CLUSTER charge in two seconds.** The owner: "the giant should take 2
  secs to charge, as well as the other gun, 2 secs for both to charge". `ChargeUp = 2` on the
  giant laser's row and `Charge = 2` on the plasma cluster bomb's (both were 5); the
  descriptions and hints say two. Nothing else of either changed, so each comes round
  sooner: the giant about every 5 seconds (2 of charge, 1 of beam, 2 of rest) where it was
  8, with the same damage and the same wrecking a beam; the bomb's 15 seconds before the
  next and its three fields a fighter stand. Seen by the lead with the real button held:
  the beam went off and the bomb left between 1.7 and 2.6 seconds after the press, and the
  bomb burst into its field. Not seen: the hint line on the screen.
- **2026-12-17. The Thunderbolt, a brawl gun of forking green lightning (`BRAWL_BOLT`).** The
  owner: "another good weapon would be one that shoots massive bolts of green lighting, very
  far reaching, and it splits apart widely into other pieces and directions, each the same
  strength as the original, it's like a more powerful middair tesla". The square is THUNDER
  (page 6 of the brawl's hotbar); the switch is in `src/shared/BrawlBolt.luau`, its own
  commit.
  - Hold click: a bolt every 0.35 s. The trunk runs 2,100 studs and forks at its knees into
    up to 26 branches, 24 to 56 degrees off their parent. Every rival within 6 studs of any
    stretch takes the full 30 of 300, once a shot. Walls stop each stretch. The server
    decides the tree and the clients draw the same one from its seed.
  - Seen by the lead on the merged tree: one click took a target 300 to 270 and the next to
    240; with the real button held, a green trunk from the gun to the target and a fan of
    forking branches a street high beyond it, and the target brought down with the kill on
    my row. With the clone ring on, one click took 90: 30 from each clone, logged as theirs.
  - The agent's own run, not repeated by the lead: 28 shots in 10 s, frame time 20 to 23 ms
    holding fire against 21 to 27 idle, four shooters 29 to 30 ms against 27, the switch off.
  - Not tried: a second real player, by ear, by day, a gamepad.
- **2026-12-17. The cheeseburger gun (`BRAWL_BURGER`).** The owner: "a cheeseburger gun would
  also be funny, it rapidly shoots a bunch of cheeseburgers that do major damage, like it
  shoots so many dude", and then: "find a good model of a cheeseburger for it or make one,
  when the burgers hit something they dissappear and leave an impact, like a bullet i guess".
  The square is BURGERS; the switch is in `src/shared/BrawlBurger.luau`, its own commit.
  - Hold click: 4 burgers every 0.06 s, 20 each, flying flat at 170 studs/s for 2,100 studs.
    One lands on the first fighter within 2.8 studs of its path, or on the wall, and is
    gone, leaving the game's own bullet hole at 2.6 times the size. Nothing stays on the
    ground.
  - The model is made, not found: `Loot.Cheeseburger` in `assets/CreatorStore.rbxm` (1,200
    triangles, Studio's mesh generator by the loot's own way, `docs/LOOT-MODELS.md`), so it
    is an asset on the account that ran Studio, as the loot's meshes are. Nothing came from
    the Creator Store.
  - Seen by the lead on the merged tree: one pull took 80 from a target (four burgers), a
    burger with sesame bun, cheese and lettuce in the air ahead of the gun and a puff where
    it landed. With the clone ring on, one pull brought a target down from 210 (twelve
    burgers); the clones' log does not yet say whose burger it was.
  - The agent's own run, not repeated by the lead: 66 pulls in 5 s, 23 to 24 ms a frame
    holding fire against 22 idle, four shooters 26 to 29 ms, the switch off.
  - Not tried: a second real player, by ear, by day, a gamepad.
- **2026-12-17. The nuke: one a fighter, a bomb that flattens the town (`BRAWL_NUKE`).** The
  owner: "and then one more weapon, which is a nuke, which explodes literally everything,
  players only have one, it's just for the meme, it kills everyone and destroys everything in
  the map, just obliterated, in theory it could be used strategically if say i had two lives
  and my oppenent had one and i just wanted to get it over with and win", and then: "it drops
  a massive bomb slowly from the sky that explodes everything when it touches the ground".
  The switch is in `src/shared/BrawlNuke.luau`, its own commit.
  - Every fighter is lent one square, NUKE. A click drops a bomb 220 studs long from 900
    studs over the middle of the town. It falls for 14 s in everyone's sight and nothing
    stops it. The square reads NUKE USED for the rest of that brawl.
  - At the ground every fighter falls, whatever protects them: a kill each for whoever
    dropped it, their own fall a death. The brawl has no lives, so it ends the match only
    for a fighter that many kills short of the count, four seconds later so the blast is
    seen.
  - Every turret breaks. A shockwave at 220 studs/s throws 12 parts of each building and
    hides the rest, knocks down the street's furniture, blows the cars and pumps, lays the
    trees flat and hides hedges and fences. Ground, roads, floors, rubble and the truck
    stay. The town is whole again when the brawl ends.
  - Seen by the lead on the merged tree, ring on, by night: one real click; "14.0 s in the
    air, landed 0.02 s late"; the bomb plain against the stars; a fireball dome on the
    horizon from 630 studs off with the board at "kills 1 → 5 (4 others fell), deaths 0 →
    1"; "24 buildings (148 parts thrown, 17471 hidden) · 116 street props knocked down · 12
    cars and pumps blown · 724 trees and poles laid flat"; the breaking 1.06 ms a server
    frame, the worst 8.36. Up again with both clones beside me. The square read NUKE USED.
    The next brawl: houses, the petrol station, lamps and trees standing, the nuke lent
    again. Console clean.
  - The agent's own run, not repeated by the lead: a win at 9 kills ("the truck goes home 4
    s on"), a brawl ended while one fell, two in one brawl (three bugs found there and
    fixed), six turrets broken, by day, `tools/perf` through the blast at 17.0 ms a frame
    with the worst 29.0, the switch off.
  - Known and left: dropping it puts the flashlight in hand and turns the hotbar to page 1.
    A fence rail thrown by any blast can leave at thousands of studs a second (the engine's,
    with a thin part let go inside another; the nuke no longer minds). A car blowing up
    beside a hidden house still breaks its hidden panes. Two mansion gate pillars stand.
    The clones do not drop one. Not seen in fog, rain or a hurricane: the branch was cut
    before the weather picker.
  - Not tried: a second real player, by ear, a gamepad, a fighter indoors or in a vehicle at
    the blast.
- **2026-12-17. The discs fly flat, as a plate thrown (`DISC_FLAT`).** The owner: "when you
  shoot the discs, they should be horizontal facing towards you, like imagine if you threw a
  plate". A disc of the disc launcher (DISCS, page 5 of the brawl's hotbar) now lies flat on
  its way, its face up and its rim to either side, its two bars turning in that face and one
  ribbon as wide as the disc behind it; it was face on, a wall of light coming at you. What it
  cuts changed with its shape, so that what you see is what hits: a rival whose middle is
  within the rim to the side (8 studs, and the body's slack) and within `Flat = 4.5` studs
  above or below the plate, where it was anyone within the rim any way round. Someone on the
  ground in its way is cut as before; someone a floor up, or jumping well clear, is now
  missed. Damage, speed, pace and reach are as they were. The switch is in
  `src/shared/CareerBrawlWeird.luau`, its own commit: `false` puts the disc face on with the
  round hit back. Seen by the lead: a disc through the real click path took a stand-in 14
  studs off from 300 to 235; a disc in flight read on the client with its axis at 0.00, 0.99,
  0.10 (up, tipped as far as the shot was aimed down from head to chest); from ahead and
  above a level teal plate over the road with its ribbon back to the gun, and from the
  shooter's eyes a thin plate through the target's chest; two targets brought down and both
  kills counted. Console clean. Not seen: a rival above or below a disc missed, by ear.
- **2026-12-17. The Thunderbolt fires three times as fast (`BOLT_RATE`).** The owner, of the
  brawl's new guns: "also the fire rate of all those new weapons should be much higher", "like
  the brawl mode weapons i mean". The lead's own change, since the branch that raises the
  weird guns' rates was cut before this gun existed. A bolt every 0.12 s with the button held
  (8.3 a second) where it was one every 0.35. The lead's call, as for the weird guns: what a
  bolt takes is unchanged (30 of 300, once a shot), so held on someone it does three times
  the harm a second. So that no more lightning is lit at once than was, a bolt is seen for
  0.10 s (0.26 before) and is not struck a second time along a new path: the next bolt is its
  flicker. The cracks are quieter and a thunder is heard at most every 0.33 s, as often as
  the slower gun's. The switch is in `src/shared/BrawlBolt.luau`, its own commit: `false`
  gives the 0.35 s gun exactly.
  - Seen by the lead: 30 bolts in a hold of about 3.6 s with the real button; from outside,
    green trunks and forks across the street; the stand-in and the three targets each brought
    down. With the clone ring on, 192 bolts in a hold (64 clicks, three bolts each), the
    clones' logged as theirs ("Target 1 −30 (270 → 240)"). Console clean.
  - Measured on this Mac with four other Studio windows working, so only each run's own idle
    is a fair comparison: one fighter firing 30.8 ms a frame against 28.0 to 29.0 idle; four
    firing beside the camera 32.5 and 34.4; the ring's three 32.9 against 30.9. The server
    0.46 ms a shot, 1.96 at the worst. The drawing pools are the slower gun's: with four
    firing beside you 2 to 4 pieces in a hundred are not drawn, with the ring 6.
  - Tried and dropped: a bolt seen for 0.15 s left one piece in seven undrawn with four
    firing; pools twice the size drew them all but cost 9 to 11 ms a frame.
  - Not tried: by ear (test windows are silent), a second real player, by day.
- **2026-12-17. The cinematic view: a third stop on the view key in a town brawl
  (`CINEMATIC_VIEW`).** The owner, of the brawl's big guns: "ideally, we can change the camera
  angle to a version where in third person we can see ourselves from a distance shooting at
  an angle, so we can see the lasers we're shooting, like it'd be a cool angle", and "maybe
  make that some button, like the one we use to go into third person, it has to toggle thru
  this mode as well, some cinematic mode". An agent's work on the branch `cam`, merged by the
  lead; the switch is in `src/client/CineView.luau`, two commits of its own.
  - V or T (D-pad up, the hotbar's button) goes first person, third person, cinematic, first.
    The key list's row reads "1st / 3rd / cinematic" in a brawl. The lead's call: a town
    brawl only, where the owner asked for it; `CINEMATIC_ANYWHERE = true` offers it wherever
    the key works (indoors every wall pulls the lens in).
  - The lens stands 30 studs off to your right, a little behind and above, and looks across
    your aim: you are left of the middle and your line of fire runs away to the right. It is
    worked out whole each frame, so it keeps up on a broom. A wall or the ground in the way
    brings it in along its own line, never nearer than 2.2 studs; posts, rails and trunks
    are looked past.
  - You still play in it. Underneath, the game's own camera is the over-the-shoulder one,
    never drawn: the far lens is put into the camera just before a frame is drawn and the
    game's own put back after, so the mouse, flying and every click are third person's and
    nothing sent to the server changed. The middle of the screen is no longer the aim, so
    the crosshair is off and a thin line runs from you down your aim to a small ring where a
    shot would land. Your body is turned to your aim by the client (the engine would turn it
    to the lens).
  - Your own shots are drawn whole in it, as anyone's: the S-LASER's and SPIRAL's beams, the
    GIANT's charge and beam, the NOVA, the plasma charge, the muzzle flashes.
  - A seat takes you out of it for good. Down in a brawl the game's own camera shows until
    you are up again. The brawl ending puts you in third person.
  - Seen by the lead on the merged tree: six presses in a brawl went first, third,
    cinematic twice round, with the row reading "1st / 3rd / cinematic"; standing by a house
    with the aim levelled down the street, my body left of the middle, the GIANT's charge a
    blue ball at the gun with "CHARGING 94%", then its beam a blue-white tube from the gun
    across the picture to the ring with "FIRING"; THUNDER's bolt forking from the gun across
    the sky; the brawl ended while in it: third person, the zoom's range 0.5 to 14 again,
    the row "1st / 3rd person", and at base camp three presses flipped first and third only.
    Console clean.
  - The agent's own run, not repeated by the lead: a rifle with the ring on a stand-in's
    chest took it 300 to 48 in three clicks, and nothing with the ring beside it; on the
    broom at 245 studs/s the lens stayed 30.00 studs off; carpet, jetpack and scooter; by day
    and in a hurricane; against a house wall the lens at 26.3, 9.6 and 3.6 studs, never
    through it; down and up again; the moped, the car and the helicopter each took it out;
    a frame of it 11 to 90 millionths of a second; the switch off (the key and the looks
    exactly as before).
  - Known and left: with a house close on your right the lens looks over its roof and the
    eaves can hide you; a tree between you and the lens is looked past, so its leaves can
    too. The lens is always on the right. The mouse wheel does nothing in it. THUNDER's own
    bolt is laid as thin by the gun as in first person. A handler of something the server
    changes that is neither an event nor a player's or the game's attribute can read the
    lens instead of the camera for that frame (`CineView.back()` is there for one).
  - Not tried: aiming with a real mouse (the bridge turns the view by keys and by writing
    the camera), walking, the dodge roll, by ear, a gamepad, a second player.
- **2026-12-17. The cinematic view is offered in a heist too (`CINEMATIC_ANYWHERE`).** The
  owner: "cinematic view should also be allowed in the regular heist mode". The switch in
  `src/client/CineView.luau` is on: the view key stops on the cinematic view wherever it
  works (a heist, base camp, the lobby, a town brawl), and the key list reads "1st / 3rd /
  cinematic" everywhere. Indoors the lens is pulled in by every wall, as close as 2.2 studs.
  - Found by the lead in that test and fixed: standing behind the truck with the lens over
    its cargo box, the lens was raised through the box's roof and showed the roof with the
    player hidden under its edge. The ray that keeps the lens off what is under it began a
    stud above the lens, so it found the roof the lens was under. It begins at the lens now,
    and a raised lens that would have something solid between it and the player is not
    raised.
  - Seen by the lead: in a heist three presses went first, third, cinematic and a fourth
    back to first; from the lens, me beside the truck and the drop-off bay; with the AK-47 in
    hand the line and the ring down the street; after the fix, in the same spot, the lens
    under the box's roof looking out of its open back at me, with head, waist and feet all in
    its sight. Console clean.
  - Known and left: with something big close on your right the view is a close one or looks
    out of a doorway; the lens does not change sides. The guns of a heist (the AK-47's
    streaks, the arsenal's shots) were not gone through for their own-eye looks as the
    brawl's were. Not tried: indoors, a prompt worked from this view, a creature's grab or a
    hiding place while in it (each takes the over-the-shoulder view away, by the code).
- **2026-12-17. Every price is a fifth, and nothing costs more than 99 Robux (`PRICES_EASY`,
  `ROBUX_TOP_99`).** The owner: "make the prices more reasonable in the regular game for
  everything, assuming peeps will only like 2k a night, we dont want to torture them, like the
  pistol should only be 2k now, the ak47, 5k, and so on, just bring prices down a lot more,
  and robux prices for them all as well", then "update all the prices and in-game dollar
  costs accordingly based on the scaling i established for the ak47 and pistol, so like an
  80% price reducition for everything i guess". Of the Robux: "max price for anything, 99
  robux, except if they buy like a huge quantity of bullets", then "nah, 299 even for the max
  bullets tbh", and last "nah, nvm, max for anything 99 robux". Both switches are in
  `src/shared/Economy.luau`, laid over the older tables, one commit.
  - Dollars: every price is 0.2 of what it was on 2026-12-16, rounded to the nearest $100
    from $1,000, $10 from $100 and $5 under that. Guns: pistol 2,000; AK-47 5,000; electric
    lance 6,000; flamethrower and minigun 10,000; prism laser and plasma caster 12,000;
    napalm launcher, laser rifle and tesla gun 14,000; rocket launcher and laser minigun
    18,000; plasma bomb launcher 20,000; fire staff 24,000. Gear: flashlight and scooter 10;
    zip ties 20; bat 30; smoke bombs and medkit 60; crowbar 80; grenades 90; molotovs 100;
    lockpick 120; window cutter 140; skimmer and monster mask 400; blowtorch 500; plasma
    grenades 800; nitrogen 1,000; axe 1,600; pure oxygen 3,000; spell book 8,000; helicopter
    backpack 16,000; nitro sneakers 20,000; jetpack 24,000. Gun light 100, super flashlight
    240. The upgrades' levels a fifth each (Speed 80 to 4,800, Bag 60 to 1,800, Armor 200 to
    3,000, the drop boxes 1,200). The orbital strike's controller 10,000 and a strike 400.
    The revive fee 1,000, doubling. A box of rounds is 1% of its gun's price as before, so a
    fifth as well (the pistol's 84 rounds $20).
  - Not changed, the lead's reading: what a job pays, and the $200 a new player starts with
    (they are not prices). So the $200 now buys the bat, the scooter, a crowbar and zip ties.
  - Robux: four prices, 12, 24, 49 and 99. Each thing is two steps under where it was
    (299 to 99, 199 to 49, 99 to 24, and 49, 24 and 12 to 12), read from the new dollar
    prices: $20,000 and over is 99, $16,000 is 49, $12,000 is 24, the rest 12. At 99: the
    fire staff, the plasma bomb launcher, the jetpack, the nitro sneakers, and the three
    biggest orders of rounds (the staff's, the plasma bomb's, a hundred orbital strikes). At
    49: the rocket launcher, the laser minigun, the helicopter backpack. At 24: the five
    $12,000 and $14,000 guns. Everything else 12. Only four Developer Products are needed
    now (12, 24, 49, 99); they are still the owner's to make.
  - Seen by the lead: `night career econ prices` in a running game lists every price above;
    `econ "robux prices"` counts 113 things at 12, 10 at 24, 5 at 49, 7 at 99 and none over,
    "every price has a row". As a regular new player with $200 at the truck's computer: the
    scooter $10, zip ties $20, the bat $30 with a "12 ROBUX" button beside it, smoke bombs
    $60; Enter on the bat, "Order placed · Bat", the balance $170; the weapons list reads gun
    light $100, super flashlight $240, 9mm Pistol $2,000, AK-47 $5,000, electric lance
    $6,000. Console clean.
  - Not tried: a Robux purchase (no product exists yet), a revive paid at the new fee, an
    order of rounds. The packs of cash for Robux (`Config.CoinPacks`, offered nowhere since
    each thing has its own Robux button) are as they were.
- **2026-12-17. Every gun leaves a trail (`GUN_TRAILS`).** The owner: "also all the brawl
  weapons and guns in general should leave some kind of trail, that also helps us see where
  they went". `src/client/Trails.luau`, one switch: a shot that lands at once (the pistol, the
  AK-47, the minigun, the arsenal's lasers, the tesla gun, the prism laser, a brawl's
  ricochet, geyser bolt and THUNDER) leaves a line of the gun's colour for 0.45 to 0.8
  seconds; a round that flies (flak, seeker, nova, scatter, the napalm guns, rockets, plasma
  balls, the fire staff's bolt, a thrown grenade, and a brawl's swerve, popper, rings,
  triangles, geyser fan, fuse shots, burgers) has a ribbon behind it for about a second; a
  held beam (S-LASER, SPIRAL) leaves a line where it was every 0.16 s. Each is a few pixels
  wide from wherever it's seen (sized by how far it is from the eye), thin where it passes
  the eye, and your own starts clear of your eye. A gun that throws many at once has a
  ribbon on a share of them (two of a scatter volley's eight, ten of a nova's sixty, one
  burger in eight). Nothing was added to the flamethrower, the lance, the bat, the axe, the
  orbital strike, GIANT, DISCS, TRAIL (its lines hang a minute already), SWARM and HOMING
  (their own smoke and ribbons), the nuke, or the turrets.
  - Added by the lead at the merge: in the cinematic view the eye is the far lens, not the
    game's own camera by your shoulder (`CineView.eye`), so your own shot's line runs from
    the gun at the width the lens sees; THUNDER's line (the way a bolt's trunk went, 0.5 s);
    BURGERS' ribbons.
  - Two words more from the server, for drawing only: a trailing `true` on a player's laser
    and prism events (an officer's has none), and the tag `CareerThrown` on a thrown ball.
  - Seen by the agent: the pistol's line by night in first and third person and by day from
    40 and from 300 to 450 studs; flak ribbons by night, by day and in a hurricane from 50
    studs (faint at 300 in the hurricane); the thirteen newer guns by night from 250 studs.
    Trails on against trails paused, alternated in one playtest, showed no frame difference
    outside the test machine's 4 ms either way (the geyser's fan was thinned anyway: it held
    237 of the 360 ribbons).
  - Seen by the lead on the merged tree: in a heist in the cinematic view, the AK-47's
    orange line from the muzzle to the truck 90 studs off (0.16 studs wide at the gun, 32
    studs from the lens); in a brawl in the cinematic view, THUNDER's straight green line
    beside its forks (four on at once on a held button), burgers down the street with
    yellow ribbons, SWERVE's stream as one yellow band, a flak shell's red ribbon from the
    muzzle; in first person SWERVE and DISCS on a held button with nothing across the view
    (the yellow at SWERVE's barrel is the gun's own lit pips: the same with the trails
    paused). Console clean.
  - Known: a ribbon behind a fast round starts a frame's flight out from the gun (some 14
    studs for SWERVE), as its old tail did. Your own line in first person runs straight
    away from you, so you see it end-on; it's for the others and for the far views. Not
    looked at: fog, rain, a thunderstorm, the heist's other guns one by one.
- **2026-12-17. A brawl's rounds fly slowly enough to watch (`BRAWL_ROUND_SPEED`).** The
  owner: "maybe bullets are a little bit too fast, because i wanna see them in the distance a
  bit as i shoot them, but they leave so fast LOL, especially the new ones we added". Studs a
  second: FLAK 1,400 to 500; NOVA 2,000 to 600; SEEKER 900 to 500 (its turn with it: the same
  52-stud circle); SWERVE and POPPER 600 to 450; TRAIL's line and GEYSER's fan 1,800 to 900;
  SWARM 500 to 450; FUSE's orb 900 to 450 and its shots 1,450 to 700; CUBES' way out 900 to
  450; TRIANGLES 560 to 450; CLUSTER's ball 700 to 450. SCATTER and the NAPALM MG land at
  once as before and are only drawn arriving later (up to 0.6 and 0.7 s). RINGS (520), DISCS
  (300), HOMING (420), THUNDER, BURGERS (170), every beam and every heist gun are as they
  were. Reach, damage and rate are untouched; each round is in the air longer for the same
  reach, and a fighter may have as many more in the air. Nova bolts, geyser rounds and fuse
  shots are drawn for their first 900 or 1,200 studs only (they hit as far as ever).
  - Seen by the agent, eight seconds on a target 300 studs off, before and after: the seeker
    495 and 495 on a hovering target, 524 and 536 on one crossing at 110 studs a second, 507
    and 408 on a flier at 212; a led flak shell 142 and 154 hovering, 169 and 91 crossing
    (one run each). The lead saw a flak shell and SWERVE's rounds fly out in the cinematic
    view.
- **2026-12-17. The brawl's newer guns fire about twice as often (`BRAWL_WEIRD_RATE`).** The
  owner: "also the fire rate of all those new weapons should be much higher", "like the brawl
  mode weapons i mean". Seconds between shots: SWERVE 0.09 to 0.05; RICOCHET 0.14 to 0.07;
  POPPER 0.11 to 0.06; DISCS 0.5 to 0.15; GEYSER 0.3 to 0.15; SWARM 0.6 to 0.3; FUSE 1.2 to
  0.6; RINGS 0.12 to 0.08; TRIANGLES 0.1 to 0.07; HOMING 0.3 to 0.15 (THUNDER went to three
  times its rate earlier the same day). What a hit takes is kept, so each does that much
  more a second: the lead's choice. About twice, not three times, is the lead's too: the
  frame with four fighters firing was the limit (the `QUICK` table is the one place to raise
  them). TRAIL, CUBES and CLUSTER are as they were.
  - Seen by the agent: shots in eight seconds, SWERVE 89 to 160, POPPER 73 to 134, DISCS 16
    to 54, RINGS 67 to 100, TRIANGLES 80 to 115, HOMING and GEYSER 27 to 54; the server's
    step under 1 ms with four shooters. Health taken in eight seconds at 300 studs: HOMING
    810 to 1,620 on a hovering target (a fighter has 300), SWERVE 435 to 745 and SWARM 600
    to 1,122 on one crossing.
  - Known: HOMING is now very strong. The drawing pools hold four fighters' rounds, not
    four fighters each with a clone ring: past a pool a round flies undrawn and still hits.
    Not measured: four ringed fighters at once.
- **2026-12-17. Cubes: as many as you like, each for a minute (`BRAWL_CUBES_MINUTE`).** The
  owner: "also we should be able to put as many cubes as we want, they should wear off in a
  minute tho", and "like per each fired". A cube lasts 60 seconds from the moment it was
  fired, waiting or spinning; one that is set off spins for what is left of its minute. No
  count is a rule any more (it was twelve). Two ceilings keep the frame, and past either the
  oldest goes out: 180 of one fighter's (their clones' count as theirs) and 300 in the
  brawl. One fighter holding the button for the minute fires 172. The gun's card says "each
  lasts a minute".
  - Seen by the agent: with the ring on one click made three cubes, set off at 14 s, gone at
    60 s; 200 fired at once left 180 out. On the test Mac 300 at rest added 4 ms to a 19 ms
    frame, 300 all spinning 16 ms; the server stayed under 1 ms.
  - Seen by the lead: a dozen fired on the held button, each listed with its own clock (55
    to 58 s left); R set them all spinning and the clocks ran on (49 to 54 s left); at 74 s
    "no cubes out". Twelve spinning: a 34 ms frame against 29 with none (one sample each).
    Console clean.
- **2026-12-17. The giant laser's beam stays on five seconds (`GIANT_SUSTAINED`).** The
  owner: "also the mega laser that takes two secs to charge, should fire for five secs
  continously as the mega laser once you charge it, unless you click again to stop it". The
  two-second charge is as it was. The beam it lets go then stays on for five seconds with no
  button held and follows your aim (the lead's reading: every held laser here does). A fresh
  press of the button ends it at once: one made after the button has been up, so the button
  still down from the charge doesn't, and a press in the first 0.4 s (a finger's bounce at
  full charge) doesn't either. Taking out another weapon, going down and the brawl ending
  end it too. Then two seconds' rest, however it ended. The bar reads "FIRING 3.6s · CLICK
  TO STOP" and runs down. One switch in `src/shared/CareerBrawlGuns.luau`; off, the old
  one-second beam on a fixed line.
  - What it does to a rival (the lead's number): 200 a second while they are inside it, in
    ticks of 20 on its line and 10 at its edge, through walls, never its owner. A fighter of
    300 held on the line is down in a second and a half.
  - What it wrecks goes where the beam is, as it moves, inside budgets measured on the test
    Mac: buildings in blasts (no more than 200 pieces in the air, none while the server has
    over 350 parts moving or its frames run past 28 ms), street props once a beam, hedges
    every half second, 150 off a car every second. One firing loosened 385 to 481 pieces.
  - Your own view: in first person and over the shoulder the beam is a bright thread in a
    see-through haze, so you can see what it is on; in the cinematic view it is whole, and
    the view key works while it is on. A clone ring's clones hold a beam each, turned to
    where yours ends; theirs hurt and wreck nothing.
  - Seen by the agent: charge 2.0 s, then the beam on 5.01 s with the button up, and with
    the button held throughout; a stand-in on the line lost 20 a tick and fell in 1.5 s, one
    8 studs off in about 2 s, the shooter's own health untouched; a stand-in 60 studs off
    the line was untouched until the aim was turned onto it mid-beam; a fresh click ended it
    in about 0.2 s, a press 0.3 s after it came on did not; another weapon out, going down
    and the brawl ending each ended it; with the clone ring on a stand-in lost about 51 a
    tick. With the switch off, the old one-second beam. A sweep of 93 degrees across the
    densest houses ran the server at 16.7 ms a frame on a quiet machine (worst 19 to 26)
    and 20.7 on a busy one against 19 to 20 with no beam (worst 33); without the budgets
    the same row gave 59 to 113 ms frames.
  - Seen by the lead on the merged tree, on the real button: let go before full charge,
    "CHARGE LOST"; held 2.3 s and let go, the bar counted "FIRING 4.3s · CLICK TO STOP"
    down to "COOLING" and the record read "its time was up", 5 seconds, 21 blasts, 464
    pieces, 5 props, 5 car hits; a second click 1.3 s in, "a fresh click" at 2.37 s; in
    first person the town seen through the haze with a bright middle; in the cinematic
    view the beam whole from the gun, and the view key pressed mid-beam went to first
    person with the beam still on; a stand-in 14 studs ahead took 316 in 16 ticks and fell,
    the lead's health 300. With the ring on two clone beams stood beside it; they took
    nothing off that stand-in, which was inside the narrow start of their funnels (a clone
    stands 7 studs to the side). Console clean.
  - Not tried: by ear (test windows are silent), a second real player, a pad or a touch
    screen, the clones' beams ending with the ring.
  - Known and left: one firing wrecks some 400 to 500 pieces and no more, held there by
    the budgets (`HeldAir` and `Awake` in the row's `Wreck` are the numbers to raise); in a busy brawl its blasts wait on everybody else's debris;
    a small white dot (the beam's middle, end-on) sits on the crosshair in your own view;
    each clone's beam hurts as much as yours, so a rival inside all three takes three times
    the rate.
- **2026-12-17. In a town brawl the wheel zooms out to 60 studs (`BRAWL_ZOOM_FAR`).** The
  owner: "also make it so we can zoom out more, it would be nice to have a greater field of
  view for air battles". The furthest the wheel (a trackpad's two fingers, a pinch) took the
  view was 14 studs; in a brawl it is now 60, on your feet, on a broom or a carpet, with a
  pack on, and behind a car (which had 32). V still snaps to third person at 8; the rest is
  the wheel's. The switch, the number (`BRAWL_ZOOM_MAX`) and `ZOOM_FAR_ANYWHERE` (off: a
  brawl only; on, a heist, base camp and the lobby too) are in `src/client/Avatar.luau`. The
  helicopter keeps its own range, to 90.
  - Seen by the lead on the real wheel, a tester alone in a brawl: the range read 0.5 to 14
    on a job and 0.5 to 60 in the brawl; ten notches out from first person put the camera 60
    studs behind, the whole street and the shop in the picture and the player small in the
    middle; console clean.
  - Not tried (the owner: "hurry up and finish, no need to test it thoroughly"): on a broom,
    a carpet or a pack, behind a car, a shot fired from that far out (the aim's code is
    untouched: from your head at whatever is under the crosshair), leaving a brawl with the
    view far out, a pad, a touch screen. Near a house the camera's own collision pulls it
    back in: seen once, 10.7 studs with a wall behind.
- **2026-12-17. In a town brawl the controls stand over the brawl's board
  (`KEYS_OVER_BOARD`).** The owner: "also put the control guide above the town brawl modal".
  The list of controls is first in the top left corner and the TOWN BRAWL board under it,
  where it was the board first. `src/client/UI/KeyList.luau` places both: the board follows
  the list's height (it changes with what you are doing), goes back to its corner whenever
  the list is not shown, and where the two do not fit one under the other the board keeps
  its corner and the list stands beside it, as before. Off, the board first again.
  - Seen by the lead, a tester alone in a brawl, a 1529 by 719 view: the list at 64 to 255
    px down, the board at 263 to 494, the pouch's counts from 522; in the picture the list
    over the board with a gap between. On a job the list is where it was.
  - Not tried: more fighters' rows on a short screen (the beside rule), on a broom (the
    list's rows change), a cutscene, a pad.
- **2026-12-17. The SWAT SUV no longer names a picture Roblox took down.** Publishing, the
  owner got Studio's "Fix issues in 1 asset" notice: an image, issue "Violation". It was the
  body texture of the Creator Store's SWAT SUV (`ServerStorage.CreatorStore.Career.SwatSUV`,
  one MeshPart's `TextureID`), not a picture of ours; the console had said for days that it
  failed to load, so the truck is drawn as it has been, in the part's own grey. The
  `TextureID` is cleared and `assets/CreatorStore.rbxm` saved again from Studio
  (`tools/studio/rbxm_export.py`). Nothing was uploaded in its place: a picture Roblox has
  refused is not put back under another name.
  - Seen by the lead: the place built as text before and after differs in that one texture
    (now empty) and the last digit of one rotation number; 4,419 instances both times.
  - Not tried: the truck looked at in a playtest after the change; the publish itself (the
    owner's click). A new paint job for the truck, if wanted, is a picture of our own.
- **2026-12-17. A picture for Drop boxes; five perk pictures wait on the upload.** The
  owner: "also the spring heels, camera sense, lock smith, two wheels, and drop boxes perks
  have no images in the computer". Four of those pictures have been in `assets/icons/` since
  2026-12-16 (`CareerJump`, `CareerSpotter`, `CareerLocksmith`, `CareerRider`); the fifth is
  new, `CareerDropBoxes.png`: a dark steel box with a yellow band and an open hatch on a
  concrete slab, as the game's own, made the same way (an image model on a GPU rented for
  nine minutes, about 10 cents, the backdrop taken down to near black, 512x512). **Still not
  in the game:** the store shows a picture only once it is an Image on Roblox and its id is
  in `Config.IconImages` (keys `CareerJump`, `CareerSpotter`, `CareerLocksmith`,
  `CareerRider`, `CareerDropBoxes`). Studio's bridge still lists no approved upload folder
  (`upload_directories = []`), so nothing was uploaded: either the owner approves
  `assets/icons` in Studio's permissions and the lead uploads the five, or the owner uploads
  them and gives the five ids.
- **2026-12-17. The sell crate's yellow gate frame no longer runs through the wood
  (`GATE_FRAME_FITS`).** The owner: "in the base camp, the sell crate gate borders kinda
  clip with the wood, like the yellow parts". The way in's two yellow posts shared faces
  with what they met: the wall's planks ended flush with a post's inner side, the beam over
  them filled the posts' own tops, and the sign hung two hundredths of a stud off the posts.
  Now the posts are wider than the wall and stand proud of it on both sides, the planks end
  inside them, the beam lies on top of the posts with a small overhang, and the sign hangs a
  tenth of a stud clear. The way in is as wide as it was and the frame as tall. The switch
  is in `src/server/Nights/Career/Base.luau`; off, the frame as it was built.
  - Seen by the lead at base camp, in pictures from outside, at the top corner and from
    inside the crate: yellow posts, the dark beam across their tops, the sign in front, the
    planks running into the posts, nothing showing through anything. Console clean.
  - Not tried: the old frame side by side in the same window (its fault was read from the
    numbers), walking in with a full bag after the change.
- **2026-12-17. A car loses health only to a player's attack on it, and a car going up never
  kills a player (`ONLY_ATTACKS`, `BLAST_NEVER_KILLS`).** The owner: "also make it so the car
  doesn't take any damage, like the brown car, it should only take damage if a player
  purposely hits it, and if they do, the explosion wont kill them". Three switches at the top
  of `src/shared/Vehicles.luau`, read as `Vehicles.Wreck.OnlyAttacks / NoKill / NoKillBrawl`:
  - `ONLY_ATTACKS = true`. What takes nothing off a car now and cannot blow it: a crash at any
    speed (into a wall, a prop, a person, a creature or another car, for the one driving and
    the one driven into), a scrape, a hard landing, glass driven through, a creature throwing
    it, a round fired at whoever is sat in it, a blast that was not aimed at it (a car, a pump
    or a helicopter going up beside it, a grenade further off) and fire on the ground that no
    weapon put on it. What still counts: a player's round, the bat, the axe, the
    flamethrower's stream, a napalm glob, a fire bolt or a molotov on it and the fire that
    leaves there until it is out, and a blast of something a player threw or fired within 3
    studs of its body (`Wreck.AimedGap`) or of a thrown grenade that knocked against it. It
    holds for the crew's car, parked cars, base camp's three, a brawl's car and moped and the
    rusty old cars. Police cars, pumps and helicopters are as they were. Off: every old number
    as written.
  - `BLAST_NEVER_KILLS = true`. A rider, or anyone caught in a car's blast, is thrown, knocked
    flat and hurt as before, but never past the last of their health, so never a life. Off:
    as it was ("Burned in a wreck", "Caught in a blast").
  - `BLAST_NEVER_KILLS_IN_BRAWL = false`. A town brawl is as it was: a car going up there
    still fells a rival and does nothing to whoever blew it. On: it takes a rival down to
    their last health and no further.
  - **What follows from it, for the owner to know:** a car now shields whoever sits in it
    from police fire for as long as no player blows it (before, 25 rounds wore the car out
    and the rounds then reached the riders), and a crash never kills the engine.
  - Debug: `night career carlog [all | rule [attacks|nokill|brawl on|off]]` prints a car's
    health and what it last took or was spared; `wreck "hit <n>"` is a weapon's hit and
    `wreck "hp <n>"` wear; `grenade "boom <studs>"`, `molotov "boom <studs>"`.
  - Seen by the lead on a job, both rules on: the crew's car driven with the real keys and
    then pushed into the map's edge wall at 67 studs a second stayed at 100 of 100 with the
    driver at 2,000 of 2,000 ("spared 100.0 hp · a crash at 67 studs/s that would have blown
    it"); a weapon's hit of 20 left 80; a grenade 15 studs ahead took nothing ("spared 30.1
    hp · a blast that wasn't aimed at it"); the car blown with the driver inside at 700
    health: thrown out, alive, 3 lives of 3; a parked minivan blown with the player 4 studs
    from its side at 100 health (the same blast took about 190 off them at 700): alive, 3 of
    3. Console clean but for the known asset line.
  - Seen by the agent that built it (its own window, not repeated by the lead): a real
    pistol round took 8, the bat 12, the axe 12, an AK burst 28; 12 seconds of fire under a
    car and a molotov 5 studs short took nothing, a molotov on it burned it to a wreck; a
    grenade 2 studs from a car's tail took 45.6; base camp's sedan the same; each switch
    turned off for the session brought the old results back (a crash at 65 blew the car, a
    rider at 1,151 health died of the wreck); in a brawl a car pushed through a house wall at
    70 kept 300 of 300.
  - Not tried: a second real player; officers really shooting or ramming (rounds came from
    the guards' own function); a creature throwing a car; the fire staff, rockets, plasma or
    the orbital strike on a car; the brawl moped and real rivals; a build with the constants
    flipped in the file; pad and touch.
  - Noticed and left alone: a grenade thrown level at a car's side from 14 studs bounced off
    and fell through the ground before going off; a thrown grenade rolls a long way on open
    ground before its fuse ends; the crew car model's grille carries a real maker's name.
- **2026-12-17. The houses' furniture and stairs are real things, not blocks: first pass
  (`NEW_HOUSE_PROPS`).** The owner: "in the basements and other parts of the house, the
  assets need to be more refined, like i dont like generic shapes, that looks bad, update
  them all to be better, or make custom better ones with blender or something", then "yeah
  dude, just go through a complete pass of the entire game and all the indoor parts and make
  any furniture, objects in basements, attics, rooms, bathrooms, kitchens and whatever more
  detailed like i said, whether it's objects we can't grab, or grabbable ones, or furniture,
  etc, and tables, just to make everything feel more quality, stairways to upstairs, the
  basement, etc", and "kitches, garages, etc".
  - What changed: 27 kinds of furniture wear a new look from
    `src/server/Nights/Career/Neighborhood/PropLooks.luau`. Generated meshes (29 templates in
    `ServerStorage.CreatorStore.Props`, made with Studio's mesh generator as the loot's
    were, 582 to 2,050 triangles each): the water heater, washer and dryer, cardboard boxes,
    workbench, pool table, armchair, coffee table, TV stand, end table, floor lamp, stove,
    dining table and chairs, hutch, single bed, nightstand, dresser, wardrobe, desk and
    chair, bathtub, toilet, vanity. Finer builds from parts where a mesh would be wrong: the
    shelf rack (with paint cans, a bucket, a tote), the bookcase (rows of books), the kitchen
    counter (cupboards, a worktop with a sink and tap, wall cupboards), a pegboard of tools
    over the workbench, a mirror over the vanity. Landmarks that use the same builders
    (apartments, mansion, police station, abandoned house, shops' back rooms, gas station)
    get them too.
  - Stairs in houses: the blocks that are walked on are untouched; each flight gains
    nosings, painted risers, closed sides and a string board (none of it collides), and the
    planks on edge round a stairwell are balustrades (shoe, balusters, handrail, newels) on
    the same line and height, which stop a body as the planks did. Sight and shots now pass
    between the balusters.
  - Kept: every piece's footprint and height, its loot spots in the same order, and the same
    draws from the room's dice, so rooms are laid out and stocked as they were. The switch
    is `NEW_HOUSE_PROPS` in `src/shared/CareerLooks.luau` (false: every piece the build it
    was); `OLD_PROPS = { washer = true }` keeps one kind old, `stairs = true` the old stairs
    and plank rails. Debug: `night props [lit|dark|old] [kinds] | go | clear | list`.
  - Seen by the lead in a town of the lead's own test window: 848 of 922 furniture models carry a mesh
    and the store holds 29 templates; pictures of a basement (rack with paint cans, pegboard
    and workbench, boxes), a kitchen (cupboards, sink, table and chairs), a bathroom (toilet,
    tub, vanity and mirror) and a bedroom (wardrobe, bed); a real body walked the basement
    flight and the upstairs flight up and down in four houses (body height -1.8 to 6.2 and
    6.2 to 16.8, and back). The four checks pass (270 files); the texture Roblox took down
    is still absent from the built place; console clean but for the known asset line.
  - Seen by the agent that built it (not repeated by the lead): all 890 pieces of one town
    matched to their old places with the switch off against on; about ten blasts in one
    house flung every new piece as one rigid piece and `career debris clear` put all 50 back;
    the switch off builds the old town with no errors. Cost, same town (18 houses, 6
    landmarks): parts 19,721 to 18,013, MeshParts 611 to 1,788, 1.18 million triangles
    added in all; the town rebuilds in the same 2.3 seconds; frame time held at 16.7 ms in
    every furnished room measured, the render thread up about 0.2 to 0.3 ms.
  - Not tried: a car driven through a furnished house; police and creatures on the stairs;
    standing in the bath, under a table or on a bed (those meshes have a precise collision
    shape); `OLD_PROPS` with one kind listed; any device but this Mac; more than one player.
  - Left for the next passes (in work): the basements' bare rooms themselves (pipes, panel,
    posts, partition, lights), ceiling lights and switches, the garage door's inside, the
    buffet and the party room, the landmarks' own pieces (filing cabinet, bench, bunk, cell
    toilet, mop sink, cot, bucket, shackle, boiler, lantern) and their stairs, shop floors,
    the police lobby, the gas station, base camp's and the truck lobby's indoor parts, and
    loot that still reads as blocks. Already Creator Store models and left alone: sofa,
    fridge, double bed, DJ table, office desk, locker, mannequin, fire extinguisher. The
    mansion's long table shows a joint in the middle.
- **2026-12-18. The two charge weapons charge on a held button, moving or not
  (`CHARGE_BY_BUTTON`).** The owner: "the 2 second chargable big caster or whatever it is,
  idk why, maybe its because we're moving while flying, but we cant charge it up easily,
  ensure we can charge it while moving, as we just need to hold the click, same for the
  other hold and click charge weapon".
  - What was wrong. Moving was not it: in the lead's test window the giant laser charged
    every time on the broom and the jetpack, sprint held or not. Two other things were.
    The plasma bomb's row called its "seconds without the button" `Hold`, and
    `Config.holdGap` reads a row's `Hold` as the pace of a held button's clicks: its clicks
    went out half a second apart, the very gap at which the server dropped the charge, so a
    plain four-second hold standing still began four charges and lost three. And both
    weapons kept a charge only while clicks reached the server no more than 0.4 s (giant)
    or 0.5 s (plasma) apart: one hitch that long, of a frame or of the network, lost all of
    it (shown with a 0.55 s stall of the test server in the middle of a hold: "no word from
    the button" at 1.68 s).
  - What changed. The plasma row's key is `Lose` (clicks go at its own 0.15 s). The button
    holds a charge: the client says the moment the button comes up (`"Drive" { career =
    "BrawlGiant", up = true }`, the plasma bomb's `{ career = "Weird", up = true }`) and the
    charge is lost then, as it always was; with no such word it stands through 1.5 s of
    silence (the rows' `Silence`). The server also loses a charge when its fighter takes
    out another weapon or goes down, which the clicks stopping used to say. The switch is
    `CHARGE_BY_BUTTON` in `src/shared/CareerBrawlGuns.luau`, for both weapons (false: lost
    `Lose` seconds after the last click, as it was; the plasma row's key stays fixed).
  - Seen by the lead in the lead's own muted test window, a solo brawl, the real mouse
    button through the bridge. Plasma bomb: a 3.2 s hold standing still, one charge begun,
    none lost, the bomb left; held 1 s and let go, lost within a quarter of a second; on the
    broom with W, Space and Shift held (213 studs/s at best) through a 0.55 s server stall,
    the bomb left and nothing was lost; another square taken with the button still down,
    lost. Giant laser: held 1.2 s and let go, lost as "the button's up"; on the jetpack
    with W, Space and Shift through the same stall, the beam came on with no charge lost;
    the beam stayed on with the button up and a fresh click ended it ("a fresh click"). The
    four checks pass; console clean but for the known asset line.
  - Not tried: the clone ring on; a pad or a touch button; two players; a live server's
    real network; the switch off.
- **2026-12-18. At base camp a bat knocks a crew mate out again (`BASE_BATS`).** The owner:
  "in base camp they can smack each other like they used to with their bats to knock each
  other out, only in the heists and brawl mode cant they do that".
  - What changed: `Harm.spares` takes `"bat"` from the bat's swing, and at base camp
    (Career's phase "Base": not the lobby, not a job, not a town brawl) a crew mate's bat is
    not spared: it lays them flat for 1.6 seconds, as before 2026-12-16, and takes no
    health. A punch, a round, the axe, a blast and a vehicle are still nothing to a mate
    there, and on a job and in a brawl nothing changed. The switch is `BASE_BATS` in
    `src/server/Harm.luau`.
  - Seen by the lead, one player, through a Studio-only trial that runs the same gate and
    the same knock-out (`night career harm "mate on"`, then `night career hands batme`): at
    base camp "it landed · flat for 1.6s", the Ragdoll attribute true and false again three
    seconds later; on a job "spared", not flat; in a brawl "spared". `night career harm` at
    base camp says a mate's bat lands and everything else of a mate's is spared.
  - Not tried: two real players swinging at each other (a test place has one), so the
    swing's own choice of who is in front was not exercised.
- **2026-12-18. Everyone starts with the scooter (`SCOOTER_START`).** The owner: "also make
  it so players start the game with a scooter in their inventory".
  - What changed: every player has the electric scooter, a brand-new one and one whose
    record never bought it alike: on the hotbar at base camp and on a job (the lobby still
    holds the flashlight and the bat only). It is the game's and not the record's: the
    server marks it (`CareerStart_Scooter`) and a save never writes it down as bought, so
    with `SCOOTER_START` (`src/shared/Nights/Career.luau`) off every record is what it was.
    Its "Bring tonight" box still works and is saved. Nobody is asked its $10 while the
    switch is on.
  - Seen by the lead as a brand-new regular player in a test window: $200, no bat, the
    hotbar reads LIGHT and SCOOTER; owned, brought and marked as a start; the record that
    session would save lists no tools; ridden with the real W key to 56 studs/s; still on
    the player at base camp.
  - Not tried: a real saved record loaded on Roblox (a local test place has no data store);
    a record that had bought the scooter (read from the code: it stays bought and unmarked).
- **2026-12-18. Indoors, second pass: fitted basements, real ceiling lights, the garage
  door, the landmarks' own pieces and every landmark stair (`NEW_HOUSE_PROPS`).** The owner,
  2026-12-17: "in the basements and other parts of the house, the assets need to be more
  refined, like i dont like generic shapes, that looks bad", "whether it's objects we can't
  grab, or grabbable ones, or furniture, etc, and tables, just to make everything feel more
  quality, stairways to upstairs, the basement, etc" and "kitches, garages, etc".
  - Houses: a basement is fitted (49 parts or more: joists, rim boards, a sheet-metal duct
    with branches, a gas pipe and two water pipes, a drain stack, posts and a header at the
    inner wall's openings, a floor drain, an electrical panel) and its inner wall is painted
    block; none of it collides. A room's ceiling light is a glass bowl on a pan, a
    basement's a bare bulb on a board across the joists, a garage's a shop light; the
    garage's rolled door has slats, guides, its roll and a chain; the party has a mirror
    ball and a buffet table that is one model.
  - Landmarks: the filing cabinet, the cell's bed and steel toilet, the mop sink, the cot,
    the pail and the boiler are generated models (eight new templates: the store's `Props`
    holds 37); the bench is a finer build in three kinds (wood, steel in the police locker
    room, padded at the jeweller's). Ceiling panels sit in trays and the mansion has
    chandeliers. Every landmark flight has nosings and string boards on the same blocks
    (the police station's keeps its own); the low walls round stairwells are balustrades
    (turned in the mansion, iron in the apartments, worn in the abandoned house); the
    mansion's two raked handrails have balusters and a newel under them. The shackle and
    the lantern stay as they were.
  - Switch: `NEW_HOUSE_PROPS` as before; `OLD_PROPS` also takes `lights`, `basement`,
    `garagedoor`, and `stairs` now covers the landmarks' too.
  - Found by the agent and fixed before it committed: a blast on the ground floor dropped a
    basement joist, because Career/Demolish calls a part "a basement's" only when its top is
    under ground + 0.3 and the joists hang higher. The fittings' model carries a tag
    (`CareerBasement`), and Demolish leaves a tagged thing alone.
  - Seen by the lead in the lead's own muted test window (a town of its own seed): 4 fitted
    basements, 107 ceiling-light models, 39 rail models, 227 nosings and 36 strings (none
    solid), 375 tray parts, 37 templates in the store; pictures of a basement (joists, duct,
    pipe, block wall, bulb), a garage (shop light, rack, workbench) and a police cell (bed,
    toilet). `career lights on H8` / `off H8`: all 10 fixtures lit, then all 10 dull with
    their lights off. Two blasts in House_H8, one on the ground floor and one in the
    basement: the basement's fittings 49 parts, none loose, hidden or solid, same place both
    times; `career debris clear` put every piece back and all 10 lights on. A real body
    walked up and down House_H8's two flights (body height -1.8 to 6.2, 6.2 to 16.8), the
    mansion's cellar and grand stairs (-5.8 to 6.2, 6.2 to 19.2), the apartments' three
    flights and the abandoned house's cellar and attic stairs. Nothing solid stands in the
    walking space above any tread of the abandoned house, the mansion, the apartments or
    three houses (a box over each of 153 treads). The four checks pass; the texture Roblox
    took down is still absent from the built place; console clean but for the known asset
    line.
  - Known and unchanged: a ceiling light under an intact ceiling comes down when a blast's
    cave-in reaches it. The agent hung the old disc beside each new bowl in one house and
    blasted once: 8 of 8 of each fell (not repeated by the lead; the lead saw 8 of 10 new
    ones go out on one blast and all 10 after two). What lies on the floor is a dark glass
    bowl on its pan instead of a dark disc.
  - Seen by the agent (not repeated by the lead): against the old kinds in the same town,
    891 pieces matched their old places; benches, cell beds, filing cabinets and rails were
    flung as rigid pieces and put back by `career debris clear`; the mansion's two
    18.5-stud gallery rails are over Demolish's 18-stud limit and go part by part. Cost: the
    town builds in about 2.5 s where it took 2.3 s; parts 25,281 to 26,893; 20,946 triangles
    added; render thread 5.2 ms against 5.4 ms, frame 16.7 ms in both. Twelve generations,
    no refusals, eight kept.
  - Not tried: the abandoned house's main stair end to end (three of its treads are missing
    by design and it wants a jump; the lead's walker could not jump it, and only checked
    that nothing new stands in its way); `NEW_HOUSE_PROPS` off with this pass; the jeweller's
    and the tech shop (not in either test town); a car through a fitted house; any device
    but this Mac; more than one player.
  - Looks plain or wrong, left for later: the boiler's stack does not meet the cellar's
    flue; the buffet is plainer than the old cloth table; the closed side of a house stair
    is one flat white triangle; the apartments' wall handrail has no brackets; a kitchen's
    wall cupboards hung askew after a blast; the mansion's chandelier is small for its
    dining room. Still to do: shop floors, the police lobby, the gas station, the mansion's
    vault tables, base camp and the truck lobby, doors and windows, loot.
- **2026-12-18. The crew car carries no maker's name.** Not an owner's request: the standing
  limit ("generic goods and vehicles with no real brands", `docs/WORKING.md`). The crew
  car's template (`CreatorStore.Cars.FamilyCar`, another creator's free model) was lettered
  with a real maker's name on the grille and the tailgate, the model's name on the tailgate
  too, and the maker's emblem on the hood ornament, both rear pillars, the four hubcaps and
  the horn pad. All of it is off or covered, in the template itself (no code, no switch:
  the old file is `backup/creatorstore/CreatorStore.before-car-badges-20261218-0129.rbxm`):
  - The lettering and the emblems' faces were one mesh that held nothing else: removed.
  - What is baked into a texture or shares a mesh with the grille is covered by a plain
    piece: `CentreCap` on each hubcap (welded to the tyre, in the wheel's own `Parts`),
    `HornBar` on the horn pad, `PillarBlank` x2, `HoodBlank` x2. Nine small parts, none
    solid, none see-through. `FamilyCar` 110 to 118 descendants.
  - Seen by the lead in a muted window: the nine pieces on the job's car, each with one
    weld, `CanCollide`, `CanTouch` and `CanQuery` off; the lettering mesh gone; the car
    driven 180 studs and back by the real W and S keys, every cap at the same place on its
    tyre on the server and on the client while the wheels turned; console clean but for the
    known asset line. The agent's before and after pictures show the grille, tailgate,
    hubcap, horn pad, pillar and hood.
  - Seen by the agent (the lead looked at two of the eight sheets, the police cruiser and
    the muscle car): no maker's name or badge on the sedan, SUV, minivan, both pickups, the
    muscle car, the police cruiser or the SWAT SUV.
  - Left as it is, the owner's to say: the plate reads "MAINE" with that state's plate
    design (a place, not a brand). Not tried: the car wrecked or burnt with the covers on;
    more than one player.
- **2026-12-18. Indoors, third pass: the shops' fixtures, the police lobby, the estate's
  pieces and a few fittings (`NEW_HOUSE_PROPS`).** The owner, as for the first two passes:
  "the assets need to be more refined, like i dont like generic shapes, that looks bad", and
  "just go through a complete pass of the entire game and all the indoor parts ... tables,
  just to make everything feel more quality". Built by the props agent, checked and merged by
  the lead. Nothing generated this time: every piece is a fine build from parts, one Model
  each, in `Neighborhood/ShopLooks.luau` and `Neighborhood/LandmarkLooks.luau` (both new).
  - Shops: the gas station's stocked gondolas, lit coolers, coffee counter, back rack and
    card stand; the tech shop's display tables, TV bench and pallets; the boutique's clothes
    rails, knit table, bag wall, shoe wall, curtains and mirror; the jeweller's lit display
    cases (the lid that breaks is still the shop file's own pane); the counters and the
    camera desk they share. The goods are plain: no lettering, no marks, nothing regulated.
  - Police lobby: a panelled front desk in two sections with monitors and a bell, beam
    seating, a vending machine, a water cooler, cork notice boards, planters; a steel table
    in the evidence room. Estate: reeded pedestals, steel vault tables, sideboards, cellar
    racks, a two-tier chandelier over the dining table.
  - Fittings: the cellar boiler's stack runs into a round flue up the corner; the closed
    side of a house stair is boarded; the apartments' wall handrail stands on brackets; a
    kitchen's wall cupboards are each their own piece (a row in one Model came down standing
    on its first cupboard with the rest hanging off it).
  - Each kind has its own id in `Looks.OLD_PROPS` (the list is in `docs/WORKING.md`). A shop
    file draws from the building's dice exactly what its old boxes drew and hands the
    colours over, so a town's loot and layout are as they were.
  - Seen by the lead in a muted window (a town with the tech shop): every new kind standing
    in its building (gondola 157 parts, cooler 170, the front desk's larger section 54, the
    vending machine 88); the coolers' light strips dull with the room's lights off and lit with them on;
    after blasts in the gas station, the police lobby, the tech shop and the mansion,
    `career debris clear` left no furniture piece out of place (7,074 parts compared against
    a snapshot: what differed was doors and panes, which the morning puts back, and lights
    that had come on); console clean but for the known asset line. The cooler's glass doors
    have the properties the old ones had.
  - Seen by the agent (not repeated by the lead): with every new kind kept old, each
    building's parts match the build before this pass line for line; aisles stay clear and
    pieces block where the boxes did; jeweller's cases 14 of 14 lit with the room; a blast
    moves each piece whole. Cost on one town: 26,715 parts before, 29,454 after (the gas
    station 536 to 1,555, most of it stock on the shelves); lights and triangles unchanged;
    the town builds in 2.3 to 2.5 s where it took 2.25 s.
  - Known: a pedestal's shaft is round and narrower than the box it replaced, so a body
    pressed against it slides round; a body walked into the waiting seats steps up onto the
    seat. Not tried: the jeweller's and the boutique by the lead (not in the lead's towns);
    taking loot out of a new case by hand; a phone; more than one player.
  - Left plain for now: the mansion storage room's block of boxes, the gas station's ice
    chest, propane cage and air machine, the tech shop's category boards, the boutique's
    plinths, steamer and tissue box. Still to do: base camp, the truck lobby and the depot,
    then loot.
- **2026-12-18. A blast still tears the walls down round a stocked shelf (`RIGID_COST`).**
  Not an owner's request: a fault the third pass brought, found by the props agent. A
  furniture model goes as one rigid piece, and a blast loosens 80 parts at the most, counted
  part by part: one gondola of 157 parts was the whole blast and the walls round it stood.
  In `Career/Demolish.luau` a rigid piece now counts as 16 parts at the most (about what the
  boxes it replaced came to) toward a blast's 80, a cave-in's 70 a pass and the 500 in the
  air at once. What flies is still every part of it. `RIGID_COST = 0` is the old counting;
  `night career debris "cost <n>"` tries another for a Studio session.
  - Seen in a muted window, one blast from the same spot at a gas station gondola, the
    debris put back between: counted part by part, 156 parts loose, the one gondola and
    nothing else; at 16, 673 parts loose: three gondolas, a cooler, the counter, eleven wall
    parts and a roof part. Worst frame in the seven seconds round it: 21 ms on the server,
    20 ms on the client (18 and 19 ms for the small blast).
  - A house kitchen, the same way: 80 parts and 77 pieces before, 91 and 95 after. Houses
    change little: their furniture is mostly one mesh a piece.
  - The police lobby's second blast: 193 parts loose, worst frame 20 ms. Its first had one
    frame of 298 ms: the officers in the lobby answered it (the test player was arrested a
    moment later). Not chased: it did not come back with the building already hit, and the
    gas station's first blast had no such frame.
  - Not tried: a live server or a phone with 600 parts coming loose at once; two blasts
    close enough together to pass the cap in the air.
- **2026-12-18. Indoors, fourth pass: the depot's yards and the trucks' insides
  (`NEW_HOUSE_PROPS`).** The owner: "the assets need to be more refined, like i dont like
  generic shapes, that looks bad", then "just go through a complete pass of the entire game
  and all the indoor parts". `Map/YardLook` builds what stands in base camp's yard, the
  lobby's yard and the backs of the trucks, for both builders (`Career/Base`,
  `Map/TruckLobby`). Seventeen kinds, each with its own id in `Looks.OLD_PROPS`.
  - In a truck's box: a boarded bench on three leg frames (`truckbench`), folded blankets
    (`blankets`, a generated mesh), the dome lamp's plate, rim and conduit (`trucklamp`), the
    lobby trucks' framed crates and a duffel (`truckcargo`), and the crew truck's workbench
    with drawers, a shelf, a vise, a pegboard of tools over it and a stool (`truckdesk`: the
    store never held a workbench or stool model, so these were the fall-back slabs).
  - In a yard: battens, caps and iron bands on the three walls of the sell crate that are not
    the way in (`sellcrate`), the lever's fittings and its conduit taken to the ground
    (`lever`: it ended in mid-air), pallets of boards on stringers (`yardpallet`), tyres
    (`tyres`, a generated mesh tinted dark), fittings round the skip, the dumpsters, the oil
    drums, the barriers and the container (`skip`, `dumpster`, `oildrum`, `barrier`,
    `container`), framed crates round the burn barrel (`seatcrate`), tape and blank labels
    on the dock's cartons (`dockload`), and a tarp tied over a crate (`tarp`).
  - A fitting that goes round a body a script names (the sell crate, the lever) is a Model
    of its own beside it, so the crate's markers and the lever's prompt are as they were.
    Everything added is trim (no collisions, rays or touches); what collides is the old
    sizes.
  - Neither depot has an inside, and base camp has no lockers or stash: nothing was built
    for them. Left as they were: the generator, the depot fronts, the lot lights, the fence,
    the exit sign, the job board, the bay signs, and the Creator Store drums, crates and
    cars.
  - Seen by the lead in a muted window: all the pieces stand (54 built pieces of 790 parts
    at base camp and in the lobby, every part anchored, nothing tagged); the lever, the
    exit sign, the job board and the computer keep their prompts; the computer seats the
    player on the stool and opens the store, and Backspace stands them up free; a body
    walked out along the truck's aisle, down the ramp, in through the sell crate's gate,
    out and to the lever, every leg reached; a filled bag dropped in the crate ("8 things
    · $319") and E at the lever sold it ($100,000 to $100,319, the sign back to "empty");
    a brawl started from base camp and ended back in the truck; in the lobby a body walked
    up truck 2's ramp joined it (its lamp on, the others off) and START took the party to
    base camp. Console: only the three known asset lines.
  - Seen by the props agent: with the same dice, everything outside the new pieces is row
    for row the old build at base camp (771 rows) and in the lobby (1,495), and with all
    seventeen kinds kept old both match the old build exactly. Two faults found by walking
    a body at a piece and fixed before the commit: a bench seat of three separate boards
    held a body at the gap (the seat is one plank again, the joins drawn on it), and the
    stool's splayed legs let a body climb onto the workbench (only the seat collides).
  - Cost: base camp 897 to 1,228 parts, the lobby 1,441 to 1,823; no piece over 60 parts.
    Four generated meshes (Blanket, Duffel, TarpedCrate one roll each, Tyre three, none
    refused); the store before them is
    `backup/creatorstore/CreatorStore.before-props-20261218-0400.rbxm`.
  - Known: the blankets are paler than the dark slabs they replace; the tyre's tread is
    coarse close up; the tarp is tied over its crate's top, not draped to the ground. Not
    tried: two players in one truck; a car driven into the yard's pallets and tyres; loot
    dropped on the bench or the pallets; a phone.
- **2026-12-18. The last plain pieces round the shops and the estate (`NEW_HOUSE_PROPS`).**
  For the same request. Eight ids in `Looks.OLD_PROPS`: the gas station's ice chest
  (`icechest`: two doors, handles, hinges, louvres), cage of gas bottles (`cylindercage`:
  frame and bars, a padlock, three plain bottles) and air machine (`airmachine`: a gauge,
  two buttons, a coiled hose); the electronics store's category boards (`categoryboard`: a
  framed panel on two wires with the shape of a phone, a laptop or a screen, no letters);
  the boutique's plinths (`plinth`), garment steamer (`steamer`) and counter wrapping
  (`tissue`); the estate's stored boxes (`storedboxes`: five taped cartons for one block).
  Nothing is lettered.
  - Seen by the lead in a muted window: a grenade set off at the gas station's front tore
    417 parts loose, the cage (8.2 studs), the ice chest (12.2) and two gondolas among them,
    worst frame 25 ms on the server and 21 ms on the client; `debris clear` put all 17 of
    the gas station's pieces back where they stood.
  - Seen by the props agent on two towns (seeds 101 and 102): outside the new pieces each
    building is the old build row for row, and with the eight kinds kept old each is exact.
    Gas station +104 parts, tech shop +53, boutique +42, estate +24.
  - Not tried: a body walked at these pieces (each is the old colliding part with trim
    round it); the boutique's and the tech shop's pieces by the lead.
  - Still to do: the loot that sits under the bar (`docs/LOOT-MODELS.md`, "What is left").
- **2026-12-18. The loot that sat under the bar (`NEW_LOOT_MODELS`, `Looks.OLD`).** The
  owner: "just go through a complete pass of the entire game ... whether it's objects we
  can't grab, or grabbable ones". Nine kinds redone (`docs/LOOT-MODELS.md`, round three):
  the basketball, the mirror ball and the bracelet rolled again (the bracelet tinted gold in
  code); the pearl necklace and the pearl earrings built from parts on a jeweller's pad
  (`LootLooks/Jewels`); the earbuds, the evening dress, and the backs and stands of the
  television and the monitor given more parts. Ids, names, values, size classes and weights
  are as they were.
  - Seen by the lead in a muted window, at base camp: each of the nine laid out is what the
    agent's table says (1 mesh part for the three rolled, 26 to 44 parts for the six built,
    one colliding part each, standing on the ground, its prompt on); a screen was carried in
    the hands with the real E; each of the other seven went into the bag with the real E, one
    at a time, and its icon drew; walked into the crate ("7 things · $409") and E at the
    lever sold them ($100,000 to $100,409). Console: only the three known asset lines.
  - Seen by the props agent: each held, dropped and taken by its prompt in a heist; 70 of 76
    pieces on two towns stand within 0.04 of their spot (four lie on generated furniture the
    ray cannot measure, two sink a little into soft furniture, as before); the new looks
    stand on the tech shop's table, bench and rack and in the boutique's fitting rooms; the
    gallery's old mode still builds every old look.
  - Rolls: basketball 2, mirror ball 3, bracelet 3, none refused. The designer jacket took
    three and none was kept. The dress was not rolled (refused on 2026-12-14).
  - Known: the mirror ball's tiles are faint from across a room; the bracelet lies flat and
    is half as tall as the two bangles were. Left as they are: the moka pot, the toaster,
    the snacks, the motor oil, the microwave, the crystal bowl, the evidence box, the
    designer jacket, and the projector (the owner's word).
  - The agent's console had nine lines about an asset (`No asset content representation
    found`) that nothing in the game refers to; the lead's window did not have them and no
    instance or attribute on its server holds that id. Not chased.
  - Not tried: `Looks.OLD` flipped in a build for these nine (the gate is the one line it
    always was, `Looks.on`); the three jewels under a jeweller's glass; throwing; a second
    player; a phone.
- **2026-12-18. The five perk pictures: the owner said yes, Studio has not been told.** The
  owner, asked to approve the upload folder or send the ids: "i approve". Read from the
  lead's own test window right after: the experience's permissions still list no approved
  upload folder (`upload_directories = []`; `asset:read` and `asset:write` are granted), and
  the bridge cannot show an approval prompt (`elicitation_supported = false`). A read of one
  of our own picture assets from that window was refused ("Scope 'asset:read' has not been
  granted"): a local file has no permissions, so no Open Cloud call can leave a test window.
  **Nothing was uploaded and `Config.IconImages` is unchanged.** The five pictures were
  looked at again before any upload (boots, a wall camera, a padlock with a pick and key, a
  green scooter, the steel drop box): no lettering that reads, nothing regulated. What is
  still needed, either one: the owner adds `assets/icons` to the game's approved upload
  folders in Studio and lets the lead send the five uploads through the owner's window, or
  the owner imports the five and gives the ids.
- **2026-12-18. The wheel zooms out 60 studs everywhere (`ZOOM_FAR_ANYWHERE`).** The owner:
  "also i remember before i told you when i pinch out, i want it so we can zoom out more in
  third person, at least twice or three times as far potentially". Outside a brawl the wheel
  stopped at 14 studs; it now goes to `BRAWL_ZOOM_MAX`, 60, as it did in a brawl only. The
  switch is `ZOOM_FAR_ANYWHERE` in `src/client/Avatar.luau` (false: 14 outside a brawl).
  Seen in the lead's muted window, on a job: the range read 0.5 to 60, fourteen real wheel
  notches put the camera 60.3 studs from the head, and the picture held the truck, a house,
  the car and the drop-off with the player small in the middle; in a brawl the range read
  the same. Not tried: a phone's pinch (the range is the same one), indoors at 60 studs.
- **2026-12-18. The orbital strike can be spammed (`ORBIT_SPAM`).** The owner: "also the
  orbitals should be spammable". A call was allowed every 1.5 seconds and a brawl made each
  fighter wait 30; now 0.2 seconds and no brawl wait (`ORBIT_SPAM` in
  `src/shared/Nights/Career.luau`; false: 1.5 and 30). Seen on a job: twelve real clicks in
  about four seconds at a roof 79 studs off, twelve strikes called and landed, none refused,
  the worst frame 29 ms on the server and 23 ms on the client; the first tore the house down
  and the caller, 37 studs from the last marks, went from 2000 health to 250: a strike still
  hurts whoever called it. In a brawl: five back to back, all landed, no wait set, two kills.
  Not tried: the 0.2 seconds at its limit (the bridge clicks every third of a second), many
  players calling at once.
- **2026-12-18. The NOVA gun is out of the brawl (`BRAWL_NOVA`).** The owner: "also i dont
  like the nova gun, you can get rid of it". Its row is taken out of the brawl guns' table
  before anything reads it, so it has no hotbar square and is lent to nobody; its code stays,
  unreached (`BRAWL_NOVA` in `src/shared/CareerBrawlGuns.luau`; true: back). Seen in a brawl:
  22 guns lent, none of them NOVA, and none on the seven hotbar pages.
- **2026-12-18. SWARM hits half as hard.** The owner: "also the swarm gun is pretty op, so if
  we can just reduce the damage it does by like half, that'd be good". A beam takes 3, not 6
  (eight a volley: 24 if all arrive; `HIT.BrawlSwarm` in `src/shared/CareerBrawlWeird.luau`).
  Seen in a brawl: a stand-in's 300 fell in steps of 3. Its rate and its seeking are as they
  were.
- **2026-12-18. A cube's beams burn through walls (`CUBE_BEAMS_PIERCE`).** The owner: "also
  for the cube gun, my friend said when he was going thru the lasers it made, he wasn't
  getting hurt". The cause: a beam is drawn its whole length through whatever stands there,
  but a wall anywhere between the cube and a body shielded that body, so in a town most of a
  beam's drawn length burned nobody. Now a beam burns whoever it is drawn across
  (`CUBE_BEAMS_PIERCE` in `src/shared/CareerBrawlWeird.luau`; false: shielded as before).
  Seen: a stand-in under a cube in the open lost 6 every 0.2 seconds; with a solid slab
  between them it lost the same, and the cube's readout said "a wall between: burned
  through". A stand-in flown through one beam four times each at 60, 110 and 212 studs a
  second lost 6 a pass every time, never missed. **One pass through one beam is 6 of a
  fighter's 300**, so a quick crossing reads as nothing: whether a pass should bite harder
  is the owner's to say. Not tried: the old shielding run side by side (read from the code),
  a friend's body rather than a stand-in.
- **2026-12-18. A charge survives a button that flutters (`CHARGE_UP_GRACE`).** The owner:
  "also the cluster plasma bomb is still buggy when loading, like i'll be loading it middair
  for an attack and then it will stop, which is odd". Tried in the lead's window with the
  real mouse button, standing and on the broom 136 to 365 studs up, before any change: a
  plain three-second hold left a bomb every time, and so did every key pressed or held mid
  charge (Ctrl, C, Tab, V, Q, Alt, E, Space, Shift, W, X, R, Z, G, T, B, M, a right click,
  the wheel). Two things lost the charge: **the button coming up for a tenth of a second**
  (the charge was lost at once and a new one begun) and **the F key** (the flashlight took
  the hand). Fixed, both: the client says the button is up only once it has stayed up 0.35
  seconds (`CHARGE_UP_GRACE` in `src/shared/CareerBrawlGuns.luau`, for CLUSTER and GIANT; 0:
  as before), and F does nothing while a charge weapon's button is held. Seen after: a 120
  ms and a 250 ms flutter mid charge, one charge begun and the bomb left; F mid charge, the
  bomb left and CLUSTER still in hand; let go at 0.9 seconds, the charge lost; up for 700 ms,
  lost and a new one begun; GIANT with a 150 ms flutter fired on time. **Whether a flutter
  was the owner's cause is not known**: it is the only thing found that stops a charge in
  the air. Not tried: a trackpad, a phone, a gamepad's trigger.
- **2026-12-18. Every fridge stood a quarter turn off (`FIT_FACES_FRONT`).** The owner: "also
  i see a fridge in some home positioned very oddly", then "yeah man, all these fridge
  positions are cooked in all the houses". The stocked fridge's doors are on its own -X side
  and every piece is placed by its -Z, so each kitchen stood it with its doors along the
  wall and a blank side to the room. The stocked model is the same in every backup since
  2026-12-11: it was always so. `Parts.fit` now turns a model whose front is not its -Z
  (`FIT_TURN`, the fridge only) and measures it against its box turned the same way
  (`FIT_FACES_FRONT` in `src/server/Nights/Career/Neighborhood/Parts.luau`; false: as
  stocked). Seen: the model drawn from its four sides (doors, handles and the note on -X
  before); after, all 29 fridges of a town on the floor, a wall 1.4 to 1.6 studs behind
  their middle and 2.8 to 27 studs clear before their doors (the 2.8 was a resident
  standing there); pictures of five of them from before their doors and of three kitchens
  from above.
  The sofa, the bed and the safe were drawn the same way and already faced the room. Not
  looked at one by one: the other 24 kitchens, the abandoned house's fridge (same builder).
- **2026-12-18. A throw aimed up goes up, and its line has no ring (`HIGH_THROW`,
  `ARC_RING`).** The owner: "also the item throwing indicator, like the trail, it cant really
  reach high, so if i wanted to throw a rock into a second story window i cant, update, also
  you dont need the circle target at the end of it, the line itself is fine for when you have
  an item and want to throw it". The lob left the hands at one pace whatever the aim, so a
  rock topped out under 6 studs over the hands. Now the more the look is over level (from 5
  degrees, in full at 35) the more of its pace upward (`Carry.High` in
  `src/shared/CareerCarry.luau`: a rock and small loot 1.9 times, medium 1.6, heavy 1.3).
  Only the upward part grows, so a throw aimed level or down is the lob as it was, and one
  aimed up comes down about 27 studs off at the most (15 before). The line, the thrower's
  machine and the server all take it from `Carry.velocity`. The ring at the line's end is
  off for what is in the hands; a grenade's own aim keeps its ring. Seen with a rock taken
  by a real click, 16 studs out from a two-storey house's upstairs window (its pane 16.6 to 21.6
  studs up): no ring; the line topped out 0.9 studs over the hands aimed level, 13.3 at 30
  degrees, 20.9 at 50 and over; at 30 degrees it crossed the wall inside the pane, and a
  real right click there threw the rock at 80 studs a second, **broke the pane and left the
  rock on the upstairs floor 9 studs in**; the server kept the throw. Not tried: loot of
  the other sizes, a throw on the run or from a flying thing, a second player watching, a
  resident struck by a rock coming down from that height.
- **2026-12-18. What stands outside is no longer a box, a post and a ball
  (`Neighborhood/OutLooks.luau`).** The owner: "also when i told you to make better assets, for
  like the stores and whatnot, you missed a lot, like for example outside the gas station, and
  probably in some other buildings, ensure all of these have better models ... just props /
  decor / furniture outside or inside these buildings, we dont want just simple 3d shapes
  everywhere of cylinders, spheres or squares". A count of every plain Part that is not inside
  a `PropLook` model (towns of seeds 101, 102 and 106) set the order, and the new module
  dresses what it found outside: the lot lamps, wall lamps and floods every landmark has; the
  gas station's canopy, its posts, islands, bollards, price sign, dumpster, roof and wall; the
  shops' signs (what the shop sells as plain shapes, no words), awnings, roof units and the
  boutique's planters; the police station's flagpole and flag, blue lamp, sign, canopy,
  bollards, roof and, indoors, its flight helmets; a house's mailbox, porch and back-door
  lanterns, fence caps, piers, railing, drive gate, birdbath and a run-down lot's bags,
  mattress and tyres; the estate's pillars, fountain, lanterns and masts; the apartments'
  canopy, dumpster and floods; the abandoned house's mailbox; every street light, park lamp
  and street-name sign. All of it is built from parts (no new mesh, no store export). 26 ids
  in `Looks.OLD_PROPS` (`src/shared/CareerLooks.luau`), each putting one kind back:
  `lamppost`, `wallpack`, `floodlight`, `lotdumpster`, `bollard`, `awning`, `rooftop`,
  `wallmeter`, `canopy`, `pumpisland`, `pricesign`, `tankvents`, `wheelstop`, `shopsign`,
  `shopplanter`, `flagpole`, `lantern`, `flighthelmet`, `mailbox`, `fencecaps`, `gatepier`,
  `ironfence`, `birdbath`, `yardjunk`, `fountain`, `streetlight`. What collided still
  collides at the same size and place and nothing new does; a lit part stays the part it
  was; a thing a car knocks down keeps its Model and its trim goes down with it.
  Seen by the agent that built it: with every id listed old a town is the old one line for
  line on the three seeds; new, 4,400 to 4,826 parts more a town (about 15%), none colliding
  and none invisible; blasts at a dumpster, the police bollards, a mailbox, a fence corner
  and a rich gate take the trim with the body, and `debris clear` puts every piece back;
  `prop break` lays a street light, a mailbox, a street sign and a park lamp down whole; a
  frame takes 16.67 ms both ways (this Mac sits at its 60 a second cap, so a cost under the
  cap does not show), triangles up 4 to 8% in four views. Seen again after the merge, in the
  lead's window: 944 `PropLook` models in a town, indoors and out; the forecourt, a pump island, a mailbox, a
  street light and the flagpole drawn close; a console of 22 lines with only the three known
  `ContentId` lines. Not tried: a car driven into a fence, a mailbox or a street light (only
  `prop break` and blasts); a phone or a slow machine; the day brawl dulling the lit sign
  shapes (read in `Brawl.daylight`, not seen). `streetlight` (14 parts a light) and
  `fencecaps` are the two to list first if parts must come down.
  **Still plain, and next:** bushes and hedges (balls and blocks: they are hiding places),
  the abandoned house's furniture, the party house's speakers and fire pit, the police
  station's small indoor pieces, the park's playground and beds, the apartments' lobby, the
  outskirts.
- **2026-12-18. The crew truck's desk lamp is a task lamp (`desklamp`).** The owner: "also
  the model of that light next to our computer in the truck sucks, update it or something".
  It was a foot, a stick and a tilted block. `YardLook.deskLamp` (`src/server/Map/YardLook.luau`)
  builds a weighted round base with a rocker, two sprung arms on wing-nut joints, a ribbed
  bell shade with a rolled rim, a reflector and a lit bulb: 37 parts, the old light (reach 9,
  warm, no shadows) now in the bulb and aimed at the keys where the old block shone at the
  wall. `desklamp` in `Looks.OLD_PROPS` puts the old one back. Seen at base camp from the
  stool, three-quarter and close: clear of the screen and of the keyboard's prompt. Not
  tried: sitting down at the computer with it there, the old look switched back in a live
  window.
- **2026-12-18. A bush is a shrub and a hedge is clipped leaf; the park, the party's fire pit
  and the outskirts have their fittings (`Neighborhood/GreenLooks.luau`).** The owner: "we dont
  want just simple 3d shapes everywhere of cylinders, spheres or squares". The third pass took
  what the second left as "still plain": a bush (lobes of leaf over its balls, a foot down to
  the ground, one in three in flower), a hedge (a clipped body with a rounded top and stems,
  on the same box), the park's flower beds (coping, soil, cushions of leaf, daisies and
  flower spikes on stalks) and playground (footings, clamps, chain links, deck frame, rails,
  braces, the seesaw's axle, handles and tyres), the party house's fire pit (boulders, ash,
  charcoal, round logs), and out of town the round bales, the field fence, the power line,
  the rail line, the hay trailer, the stock tank, the scarecrow and the wood pile. All built
  from parts: one generated bush was unusable and Roblox refused the hedge prompt (not
  reworded, not retried), so `assets/CreatorStore.rbxm` is untouched. 13 ids in
  `Looks.OLD_PROPS`: `bush`, `hedge`, `flowerbed`, `playground`, `firepit`, `haybale`,
  `fieldfence`, `powerline`, `railline`, `haytrailer`, `stocktank`, `scarecrow`, `woodpile`.
  **Greenery is cover**: a bush's hide balls are the parts they were, where and as big as
  they were (only greener), and the new leaf lies in a child Model that `Survivors` does not
  read; a hedge's box keeps its size, colour and material and its leaves stay its children,
  so a car still cuts its gap (`Career/Hedges`). The fire pit's six stones are the same parts,
  each now in a Model of its own so a blast throws a boulder whole.
  Seen by the agent that built it, on seed 102: with all 13 listed old the town's dump is
  master's line for line (39,285 lines); new, 5,216 parts added and 611 gone (4,605 more),
  none of the added colliding, taking rays or touches but those six stones; hiding answers
  the same at a bush's middle, inside its edge and outside, old and new; a moped through
  the park hedge cuts one gap and leaves nothing loose; a blast at the fire pit takes 12
  pieces down and `debris clear` puts every one back; blasts and mopeds at the playground,
  a flower bed, the scarecrow, the trailer, a bale and the fence move nothing; triangles
  after culling up 10.1% over the park, 9.8% at the farm, 8.3% along the rail line, down
  12% on a rich lot (the taller hedge hides more), with no change in frame time at this
  Mac's 60 a second cap. Seen again after the merge, in the lead's window: seed 102 builds
  34,689 parts with the 13 listed old and 39,294 new, the agent's numbers; 92 bushes each
  with its leaf Model (2,221 parts) and 16 hedges (1,126 leaf parts), none of it colliding,
  clear or loose; a tester crouched at a new bush's middle and at 0.8 of its radius is
  `InBush`, at 1.25 and 2.2 is not, and standing is not; a bush, a hedge, the playground, a
  flower bed, the fire pit, the scarecrow and the stock tank drawn close; a console of 33
  lines with only the three known `ContentId` lines. Not tried: a real car into a hedge or
  the fence (debug mopeds only); the brawl's nuke on the new parts; a seed with the park's
  gazebo; a phone. If the park must be cheaper, `BUSH` in `GreenLooks.luau` (`upper`,
  `crown`) sets how many lobes a bush has. **Still plain:** the small dark undergrowth balls
  (`Nature.undergrowth`), the park's gazebo, the party house's string lights and deck, the
  lean-to's square bales and tyres, the crossing signs' posts, the road-closed barrier, the
  field gate, a house's wall meter and AC unit, the woods' backdrop conifers.
- **2026-12-18. The last plain pieces indoors: the abandoned house, the police station's small
  pieces, the party house's mirror ball, the apartments' lobby (`Neighborhood/RoomLooks.luau`).**
  The owner: "just props / decor / furniture outside or inside these buildings, we dont want
  just simple 3d shapes everywhere of cylinders, spheres or squares". **The abandoned house**:
  its chairs, tables and sideboard are the stocked chair, table and sideboard meshes at the
  old sizes, tinted down to old wood (the sewing table has a treadle and flywheel); a dust
  sheet is a draped cloth with folds where it was a box on a box; the chests have lids,
  straps, corners, locks and handles; a longcase clock, the parlor's hearth (open firebox,
  grate, logs, ash, mantel), the fallen chandelier with its hook and chain, a coat stand, a
  dress form, the leaning mirror's frame and crack; the crib (and a mobile), the rocking
  chair, the rocking horse, the fallen bookcase and its heaps of books (stocked models,
  aged); cobwebs of thread, tatters of curtain on a rod, round bars on the cellar's cell, a
  round pipe on straps. **The police station**: round bars on the cells (each cell's front
  one piece), round hanger rods, a key board with pegs, rings, keys and tags, the
  whiteboard's clips, pens and magnets, the crests' studs and inlay, the helmet shelf's
  brackets, the mat's edge and ribs, the staff sign's frame (its lettering untouched), the
  roof stair's rails and handrail in round tube on brackets, a windsock that is a hoop and a
  tapering sock. **The party house**: the mirror ball is tiled, on a cap and swivel under a
  motor (`PropLooks.mirrorBall`); its speakers and DJ table were stocked models already.
  **The apartments' lobby**: a bench of planks on two leg frames, a bank of twenty
  mailboxes on the old block, round stair handrails. No new mesh, no store export. 33 ids
  in `Looks.OLD_PROPS` (listed in `docs/WORKING.md`).
  Seen by the agent that built it, on seed 102: with all 33 listed old the town's dump is
  master's line for line (39,286 lines); new, 1,556 parts added and 326 gone (1,230 more),
  none invisible; in the police station, the apartments and the party house every new
  collider lies inside an old collider's box; in the abandoned house 146 colliding boxes
  became 122 (a table of five boxes is one mesh), each inside its old piece's combined box;
  the same prompts (676) and lights (398); the same loot in the same spots at full fill
  (abandoned house 45, party house 17, apartments 57); every walk leg reached, old and new
  (abandoned house 162, police 66, apartments 26); blasts in the parlor, the cellar, the
  ready room, the cells, the roof stair, the party house and the lobby leave nothing loose
  and `debris clear` puts every piece of the pass back; a console with only the three known
  lines. Seen again after the merge (on top of the greenery), in the lead's window: seed 102
  builds 39,294 parts with the 33 listed old (master's number) and 40,524 new; the parlor
  (sheets, hearth and grate, trunk, clock, chairs, sideboard, the fallen chandelier), the key
  board, the mailboxes and the mirror ball drawn close; a console of 32 lines with only the
  three known `ContentId` lines. Not tried: the pieces as a player by hand (carrying loot off
  the bench, the cells' doors), a second player, a phone, the frame rate with the 1,230
  parts; the lead did not repeat the walks or the blasts. In a blast a cell front, the key
  board, the bench, the mailboxes and the mirror ball now fall as one piece each (they were
  loose sticks), so the same blast can tear a different mix. **Still plain indoors:** the
  camera brackets and wall plates (`Kit.camera`, `Houses.luau`), the cell doors' own leaf
  bars, the cellar's wall shackle, the whiteboard's frame strips and the five lettered sign
  plates, the abandoned house's loose dust, debris and board slabs, the apartments' rugs.
- **2026-12-18. The five perk pictures are in the game.** The owner, 2026-12-17: "also the
  spring heels, camera sense, lock smith, two wheels, and drop boxes perks have no images in
  the computer"; asked about the upload, "i approve"; and today, having added the repo's
  `assets` folder to Studio's upload permissions: "i added this for your mcp as a directory
  you can use for roblox, so you should have permission", then "i added the icons folder
  directly anyways". Read first through the owner's game window: `asset:read` and
  `asset:write` granted, the `assets` folder listed (a folder covers its subfolders: the
  first picture went up from `assets/icons` with only `assets` listed). The five were
  uploaded as Images from `assets/icons` (`CareerJump`, `CareerSpotter`, `CareerLocksmith`,
  `CareerRider`, `CareerDropBoxes`), one Open Cloud call each through that window and
  nothing else sent to it; Roblox's moderation answered Approved for all five within a few
  minutes. Their ids are in `Config.IconImages` (the base computer's upgrade rows read
  `"Career" .. id`) and `assets/icons/asset_ids.json`. Seen in the lead's own test window:
  the five ids fetched with Success and the boots, the wall camera, the padlock with its
  pick and key and the green scooter drawn on screen. Not seen: the rows in the computer's
  own list (the lead did not sit at the computer), the fifth picture on screen (it fetched;
  the capture was too narrow).
- **2026-12-18. The last plain pieces out of doors: a house's side wall, the party house's
  deck, the park's gazebo, the outskirts (`Neighborhood/OutLooks.luau`, `GreenLooks.luau`).**
  The owner, 2026-12-17: "you missed a lot, like for example outside the gas station, and
  probably in some other buildings ... we dont want just simple 3d shapes everywhere of
  cylinders, spheres or squares". The fourth pass, by an agent, takes what the third pass
  listed as still plain. Nine ids in `Looks.OLD_PROPS`, each its own Model with
  `PropLook = "build"`, each kept old exactly what its builder laid before:
  `stringlights` (the party house's two strings: a wire that hangs in the bulbs' curve, a
  socket on every bulb and a bulb more between every two, the pole's foot, band and hook;
  kept old, one straight wire and five balls), `partydeck` (a fascia over a boarded skirt, a
  border, the step's tread and riser; kept old, a slab and a block), `gazebo` (an
  eight-sided roof in two pitches with hips, courses, a fascia and a finial, plinths and
  capitals on the posts, a frieze, balusters under the rail, the floor made eight-sided;
  kept old, three discs on eight posts), `leanto` (the bales' flakes, twine and straw, the
  planks' sawn ends and knots, the tyres' tread and wells), `fieldgate` (an upright, strap
  hinges, bolts, a latch and chain, grass tufts), `crossingsign` (a footing, clamps, a cap
  and a reflecting strip on the pole; the lettered blades are untouched) and `roadbarrier`
  (slanted white bands in a steel edge, skids, braces, two unlit lamps; no letters).
  **Two of the nine are additions, not replacements:** a house had nothing on its side
  walls, and now has an electric meter (`housemeter`: socket, glass and dial, the feed up
  out of the ground, the main switch, the earth rod, the phone box) and, on a house that is
  kept up and four times in five, the outdoor unit of its air conditioning (`houseac`, hung
  on brackets over head height because nothing new may collide). They roll dice of their
  own, are their own commit, and `night career looks "old housemeter,houseac"` gives the
  bare walls back. **Not changed:** the undergrowth's dark balls (`Nature.undergrowth`):
  the agent built three ferns, none read better than the ball beside it, and
  `src/server/Map/Nature.luau` is as it was. The agent's checks (its report, not repeated
  by the lead unless said below): the four checks before each commit; with all nine kept
  old, seeds 102 and 103 dump identical to master line for line; new on seed 102, 1,656
  detail parts added, none colliding, taking rays or touches, clear or loose, 2 old wires
  gone, the old poles, bulbs, barrier boards and legs unchanged inside their new Models, 398
  lights both ways; a blast on a house wall takes the whole meter (36 of 36) and AC unit
  (46 of 46) with it and `debris clear` puts them back, after one fault found and fixed
  there (the meter's conduit was named `Branch`, which `Demolish` never moves, and stayed
  in the air: it is `Riser` now); a blast at a deck pole takes the string as one piece; a
  crossing sign breaks as one piece; grenades at a barrier, the lean-to, the gate and the
  gazebo tear nothing loose; a moped does not shift a barrier; the tester is stopped where
  the old barrier, deck poles and gazebo stopped them; triangles in view up 0.2% to 2.7%,
  6.8% low across the deck (the extra bulbs), the gazebo between -8% and +1.5%; frame time
  unchanged at the 60 Hz cap; a console with only the three known lines. Seen again after
  the merge, in the lead's own muted window: seed 102 builds 40,524 parts with the nine
  kept old (master's number) and 42,178 new (+1,654, the agent's figure), 398 lights both
  ways; on the server 18 meters and 11 AC units with 0 parts colliding, taking rays or
  touches, clear or loose, and the only colliders in the barriers, strings and signs the
  old boards, legs, poles and sign parts (9, 2 and 6); a meter, an AC unit, the deck and
  its strings, the lean-to, the three barriers, a crossing sign and (seed 103, 45,581
  parts) the gazebo drawn close; a console of 37 lines with only the three known
  `ContentId` lines. Not tried: the lead did not repeat the blasts or the walks; Brawl's
  day dulling of the extra bulbs (they are Neon parts named `Bulb` with no Light, so the
  code that dulls the five should catch them: reasoned, not run); a car at a barrier, the
  gate or the lean-to; a second player, a phone, the frame rate above the cap. **Still
  plain out of doors:** the undergrowth balls and the woods' backdrop conifers.
- **2026-12-18. A security camera hangs on a proper bracket (`OutLooks.cameraArm`, id
  `camerabracket`).** The main leftover of the indoor pass, done by the lead; the owner's
  ask is the one above ("we dont want just simple 3d shapes everywhere"). A camera was held
  by one square stick (and on a landmark a square plate). Now: a round arm in the stick's
  place, still named `Bracket` and stopping what the stick stopped (a house's stops a body
  and takes rays, a landmark's neither); where it leaves the wall a plate with four screws
  under a round collar (on a house, a block set across the corner); a brace under the arm;
  a ring; the camera's lead, slack under the arm into a gland. On a landmark the old stick
  ended behind the store's camera, which is smaller than the box it turns in, and held
  nothing: a neck on a knuckle now runs from the arm's end into the camera's body. A
  landmark's pieces are one Model (`CameraArm`, `PropLook = "build"`) and fall as one; a
  house's go into the camera's own Model, so it still comes off its wall in one piece. The
  tagged head, its lens, its LED and the sweep are untouched. Seen in the lead's own muted
  window, seed 102: 42,178 parts with `camerabracket` kept old (master's number), 42,415
  new (+237: 18 landmark cameras, 3 house cameras), 398 lights both ways; the arm's flags as
  the stick's on all 21, no other new part colliding, taking rays or touches, loose or
  clear; a house's and the mansion's camera drawn close from three sides, before and after
  the neck. The console: no script error; it held asset fetches failed with `DnsResolve`,
  from the Mac sleeping mid-test, not from the game. Not tried: a blast or a thrown rock at
  a camera with the new bracket, the head's sweep seen moving on it, a second player.
  **Still plain indoors:** the cell doors' leaf bars, the cellar's wall shackle, the
  whiteboard's frame strips and the lettered sign plates, the abandoned house's loose dust,
  debris and board slabs, the apartments' rugs. The store's camera also carries a small foot
  of its own that touches no wall (as it always did).
- **2026-12-18. The bat is free, downed bodies do not block, a crew mate revives the dead,
  the fee is $500, and a medkit works on yourself while you bleed out.** The owner, after
  testing: "players should start with the bat for free as well"; "the collision for knocked
  out bodies of npcs should not interfere with the player, so they wont block doorways";
  "if a player is dead, then the medkit should still possibly work, or they can go up to your
  body to pay the 1k"; "cost to revive should be lowered to 500 dollars"; "the medkit should
  be able to be self-usable when you're bleeding out, as well as being able to help your
  friend whose bleeding out". By an agent, four commits, four switches. `BAT_START`
  (`Shared.Nights.Career`): the bat is everyone's as the scooter is, marked as the game's
  (`CareerStart_Bat`), the record written as it would have been (no key renamed or dropped;
  a bat lost on a job is back the next time). `BODIES_PASS` (`Bystanders`): a body on the
  floor is in collision group `DownBody`, players in `CrewBody`, the two do not meet; toward
  everything else both are as before. A tied NPC who sits awake still blocks. `Economy.
  ReviveFee` 5000 to 2500, which the easy prices make $500 (then $1,000, $2,000).
  `Economy.REVIVE_BY_MATE`: where a player out of hearts fell, a prompt for the crew (E held
  3 s within 9 studs) spends one of the mate's medkits, else the dead player's fee from the
  mate's cash; they stand up there with 1 heart; a medkit revive does not raise the next fee.
  `DOWN_SELF_MEDKIT` (`Wounds`): down with a medkit, the H key or a USE MEDKIT button spends
  one after 3 s and stands you up wounded at half health; alone with a medkit you now bleed
  for the usual time instead of dying at once. A mate's patch-up of a bleeding friend was
  already in the game (hold E 5 s) and is unchanged. The agent's checks (its report): a
  walk across a knocked-out body, 10.2 of 11 studs with the root rising 0.01 (old group: it
  climbed over, 1.03); records load and save back identical; the button by a click. Seen by
  the lead after the merge, in the lead's muted window: `econ out` "fee $500"; the spot
  "[Revive] ... a medkit, or $500 · hold 3s · reach 9"; `econ "revive mate cash"` up with 1
  heart of 3; `down` then `selfkit key`: "not down · health 1000 / 2000 · medkits 3 to 2".
  Not tried: two players (the real prompt, a mate's checks), a body in a real doorway, a
  phone, a real data store.
- **2026-12-18. The helicopter: half as loud, lost if left in the air, parked by the dock;
  the plasma cluster bomb waits 5 s; the homes hold more.** The owner, after testing: "the
  helicopter should be half as loud, and if no one is flying it, it spins out of control and
  explodes like if the pilot jumped out middair"; "i dont like how the helicopter is parked at
  base camp, put it somewhere else there, different spot"; "for brawl mode, make it so that
  gun that takes 15 seconds to recharge for another blast, instead takes just 5"; "the houses
  should have better loot, like is everyone in the town broke?". By an agent, five commits,
  five switches. `HELI_HALF_AGAIN` (`Shared.Nights.Career`): `Shared.Chopper.Loud` 0.2 to
  0.1 and the flown helicopter's other sounds at half; the police helicopter shares the
  number and is halved too. `HELI_PILOTLESS_CRASH`: the pilot's seat empty more than 12
  studs over what is under the skids, it spins, falls and goes up on what it meets (the
  game's own helicopter explosion); lower than that or landed it settles as before; a
  passenger rides it down and takes the blast as anyone beside it; whoever reaches the
  pilot's seat in the fall has it back. The save's `Heli` is untouched; the crew's own is
  gone for that job, as after any crash. `BASE_BY_THE_DOCK` (`Chopper`): base camp's stands
  on the asphalt before the warehouse's dock doors, off the walk from the truck to the gate.
  `PLASMA_WAIT_5` (`Shared.CareerBrawlWeird`): the cluster bomb's wait 15 to 5, the only
  brawl weapon that waited 15. `RICHER_HOMES` (`LootPlaces`, table `RICH`): Home, Hood,
  Apartment, Party and Rich only; jewellery, money, electronics and the carried safe weighted
  up, the cheapest things down, fewer bare spots, each piece worth ×1.2 there (×1.3 in a rich
  house). The agent's audit, expected dollars a place, seeds 101 and 103: Home $873 to
  $1,439 and $935 to $1,542; Hood $166 to $293; Apartment block $3,118 to $5,022; Party
  $1,117 to $1,649; Rich $3,877 to $5,975; the whole town +13%; shops, station, mansion,
  abandoned house and farm identical. The projector, headphones and camera keep their rows
  and looks but are worth ×1.2 in a home like everything there (the owner's 2026-12-14 word
  was to leave them as they were: asked). Seen by the lead after the merge, in the lead's
  muted window: lifted to 374 studs, `chopper out`, then `chopper lost`: "went up on what
  was under its skids 7.1 s and 6.1 turns on ... 0 aboard", state "a wreck"; the agent's
  picture of the new spot; a console with only the three known lines. Not tried: a passenger
  aboard, a pilot dying in the seat, the stick retaken in the fall, the brawl's helicopter,
  the 5 s wait and the audit again by the lead, the new loot picked up by hand.
- **2026-12-18. The trucks' faces no longer fight, a car knocks benches over, its crash is
  heard at half, and a hard ram hurts the other car.** The owner, after testing: "there's some
  clipping for the truck like the stuff outside of it and its interior, like the surface of
  the truck"; "the car should break benches as well"; "the sound effect for the crash should
  be 50% quieter"; "ensure that the brown car we're driving, if it crashes hard into another
  car it does that other car damage, and that other car can explode, any of the other cars in
  the game, tho the brown car we have still takes no damage". By an agent, four commits, four
  switches. `TruckLook.CLEAN_FACES` (`Map/TruckLook`, `YardLook`, `TruckLobby`, `Base`'s
  truck): faces of different looks in one plane stand 0.03 to 0.07 studs apart; the agent's
  count of fighting pairs, crew's truck 55 to 0, each lobby truck 35 to 0. `BENCHES_BREAK`
  (`Shared.Vehicles`): the park benches are breakable props of kind `Bench`; a car loses 15%
  of its speed on one. `CRASH_HALF`: the car's Crash and Bump at half on the client, and a
  car-against-car crash sound once per 0.35 s a car (it fired every frame). `RAM_HURTS_CARS`:
  a car with a player at the wheel into another at `Knock.RamHard` 27 studs/s (20 mph) or
  more takes the crash wear off the car it hit, once per ram, and at 0 that car goes up by
  its own rules; nothing comes off the rammer, the crew's car or a car someone sits in. A
  police car now needs that speed and a driver (it took wear from 13 studs/s before), and
  ramming one is still the crime it was. Seen by the lead after the merge, in the lead's
  muted window (`night career ramcar "<car|cop|old|bench> [studs/s]"`): a parked pickup at 20
  studs/s 100 to 100; at 45 three times 100, 59, 17, "0 of 100 hp (it went up)"; the crew's
  car 100 to 100 each time; a bench at 30 "whole" to "down", `prop` "Bench 7 standing, 1
  down". The agent's further runs (its report): a police car gone on the second 45 ram, an
  old car 100% to 36%. Not tried by the lead: the trucks' faces looked at, the sound's
  volume, a police car. Not tried at all: mopeds and stolen cars as targets, two players,
  loot stacked in the truck against its walls.
- **2026-12-18. Police called after someone come in 15 s; the shops have burglar alarms; one
  home in four has an armed owner; spike strips, a police scanner and an insulated vest.** The
  owner, after testing: "make it so police backup doesnt take 5 seconds, they take 15 secs";
  "some houses should have alarms that go off regardless of if anyone calls 911, like the
  tech/jewelry/clothes store"; "make it so some home owners have weapons, like a pistol or
  shotgun and can deal serious damage to the player without one shotting them, if they get
  enough time to shoot them, though ideally players should be able to have enough time to
  attack"; "there should be more ways to get defenses over the cops". By an agent, four
  commits. `CopTiers.QUICK.FLAT = 15`: once the police are after someone, a car called (911,
  guard, alarm, backup) pulls up 15 s after its call (`nil`: the old near-to-far timing); the
  agent measured 15.0 to 15.1 s, a pair's second car 1.5 s behind. `ShopAlarm.ON`
  (`Career/ShopAlarm`): the tech shop, the jeweller's and the boutique have an alarm box by
  the door; a player inside on a job or a break-in noise starts an 8 s entry delay, then it
  rings 40 s (the game's siren at 0.3, a red strobe), calls the police and sends the guards,
  and re-arms after 90 s; E held 3 s on the box cuts it, a thrown rock or a blast smashes it,
  for the night. `HomeGuns.ON` (`Career/HomeGuns`): from the house's own dice 25% of ordinary
  homes, 20% of hood homes, 40% of rich homes have an armed owner, a sign in the yard by the
  mailbox saying so; 1.8 s from the draw to the first shot; a pistol 30% of health a hit, a
  shotgun 45% within 10 studs, 30% within 18, 15% beyond; no shot kills from full health; the
  owner holds their ground, does not shoot a player who is down, hidden, in a car or off the
  property, and knocked out or tied does not shoot; the gun is not loot. `Shared.
  CareerDefenses`: `SPIKE_STRIP` ($100 for two, six carried, laid from the hotbar 5 studs
  ahead; the next police car over it on its way to a call stands 15 s), `SCANNER` ($1,000:
  every police car on the minimap and the map for the crew), `INSULATED` ($1,500: a police
  Taser's wires do nothing). The store puts its standing Robux price on every row, these
  three too: no Robux-only thing was added, and whether those rows should show it is the
  owner's (asked). Turrets untouched. Seen by the lead after the merge, in the lead's muted
  window: `homeguns` "6 armed (draw 1.8 s, pistol 30% of health, shotgun 45/30/15% by
  range)", five pistols and a shotgun; `alarm` "Boutique: Set", `alarm trip` "Entry 8.0 s
  left of 8", then "Ringing 38 s left of 40" with two cruisers "(alarm, called ...)"; a
  console with only the three known lines. The agent's further runs (its report): a pistol
  hit 600 of the tester's 2000; a shove and a knockout stop the owner; a strip held a car 15
  s; the vest "no stun". Not tried: a shotgun fired, the alarm on the tech shop and the
  jeweller's (the town had the boutique), a real rock at the box, the alarm's sound, a
  phone, two players, each switch off.
- 2026-12-18, the owner: "tied npcs should be walkable as well, as well as knocked out and dead
  ones", "also make a better projector model, it looks lazy right now", "also ensure headshots
  on cops do more damage, though im sure that's already a mechanic", "whether an npc has a gone
  or not should just be random, maybe some nights you'll get lucky and not encounter many with
  or you'll get bad rng and lots though, and if you get even worse rng those guns will be a
  shotgun".
  - Tied (`TIED_PASS`, Career/ZipTies; `Bystanders.pass`): someone tied is in the bodies' group
    from the tie till it gives, awake and sat as much as out cold. In the lead's window: a clerk
    knocked out and tied, 16 parts in `DownBody`; awake and sat 22 s on, still 16 in `DownBody`;
    the tie given, 16 in `Default`. Knocked out and dead were so already (`BODIES_PASS`).
  - Armed owners (`NIGHT_DICE`, Career/HomeGuns): every town built rolls the night's two shares:
    homes armed, none to 60% (24% on average, the same for every kind of home), and of those
    the shotguns, none to 85% (28% on average). The yard sign and the rest are as they were.
    Seen: "tonight's luck: 4% of homes armed, 2% of those shotguns · 1 armed". false: the lot's
    own dice and the shares by kind of home, as first built.
  - The projector wears its generated mesh (LootLooks/Shops' list; off the list: the three
    parts). This replaces the owner's 2026-12-14 word that it stay as it was. Seen in the loot
    gallery beside the old one: a lens in a ring, vents, feet.
  - Headshots on the police: nothing changed. An ordinary officer dies of one round anywhere;
    a plated one (tier 3 up) takes the gun's HeadDamage, twice its Damage. `killcop` on tier 3:
    the pistol 8 rounds to the body, 3 to the head (hp 16 and 12); the AK-47 12 and 6.
- 2026-12-18, the owner: "also you should be able to use a flamer / napalm or laser weapon to
  open safes, even if you dont have a blowtorch, i mean, it just makes sense haha". `HOT_CUTS`
  (Shared.Nights.Career's `hotCuts`): with a flamethrower, a napalm launcher, the fire staff or
  a laser gun in their hands (the gun's id has Flame, Napalm, FireStaff or Laser) a player has
  the blowtorch's prompts, on a safe and on a steel or a vault door, at the blowtorch's own
  time and noise. In the lead's window, the blowtorch switched off for the tester: `safe can`
  false with the bat and the pistol in hand (the safe's prompt at no hold: "You need a
  BLOWTORCH."), true with the flamethrower, the laser rifle and the napalm launcher (the
  prompt at its 6 s hold on the client). Not tried: the hold itself to an open safe, a door.
  false: the blowtorch alone.
- 2026-12-18, the owner: "also you should be able to buy the shotgun as something as well,
  cheaper than the ak47 i'd imagine". `SHOTGUN_FOR_SALE` (Shared.Nights.Career, a gun row of
  Career's own): a pump shotgun at the base computer, $3,000 (the pistol $2,000, the AK-47
  $5,000), a box of 18 shells $30. 8 pellets a shell in 4.5 degrees, a pellet 1.5 (3 to the
  head) to 12 studs falling to a fifth at 60, 6 in the magazine, a shot a second, a pump after
  each. Built of parts (the homeowner's shotgun's look). In the lead's window: `shotgun` the
  numbers above, the price list "Shotgun 200 -> 3000", `killcop Shotgun` on a tier 3 officer
  of 16 health 11 pellets, 6 to the head. The agent's own runs: bought, fired, pumped, reloaded,
  run dry, shells bought. Turned off after someone bought one, their next save would not list
  it (read in the code, not tried). Not tried: two players, a real save, the Robux button.
- 2026-12-18, the owner: "also i remember a stone fence, like cobblestone fence, that when
  rammed with the car, it didnt seem to break apart, though we could go thru it ... the car
  should drive as fast as it does off road as it does on road, and backup speed should be
  faster, and you should be able to take slightly sharper turns, if possible".
  - `LONG_WALLS_CUT` (Career/Demolish): a wall longer than 60 studs was never a piece, so a car
    went through it and it stood whole (the rich lots' brick side and back walls, the mansion's
    estate wall). Now a car's punch cuts the stretch in its way to rubble and the rest stands
    either side, coping too; a blast still leaves a long wall alone. The agent's runs on seed
    101, before and after, at 14 to 88 studs/s; not repeated by the lead.
  - `OFFROAD_AS_ROAD` (Shared.Vehicles): every car a player drives tops out off the road as on
    it, with the same pull (grip, ride and sound are still the ground's). The moped and the
    police's own driving are as they were. The lead's window: 89.7 studs/s on grass.
  - `REVERSE_FAST`: 30 studs/s back, where it was 15. The lead's window: 29.8.
  - `SHARPER_TURNS`: lock 45 degrees for 40, fading later: a sixth to a fifth tighter to half
    speed, a twentieth flat out (the agent's table). The lead's window: 15 studs round at 7.6
    studs/s on grass.
  - `night career drive "<pedal> <wheel> <seconds>"` holds the crew car's pedal and wheel and
    prints what it reached; `ramat` sends it at a point.
- 2026-12-18, the owner: "also make security guards tougher, they should be able to take more
  hits from a bullet, and also i hear they have like some radio chatter, when they're knocked
  out or dead or zip tied, that radio chatter should instantly end", "toughen up their security
  more, for the jewelery store they should have aks, the bank should also have guys with aks",
  "the mansion house, like the big one, should have at least 4 security guards around the
  perimeter, maybe one or two inside the house, and they have aks", and of a lab to come: "the
  security have like energy weapons, the laser rifle, plasma caster, and they have super
  strong armor". All in Career/Guards (and client People for the radio):
  - `TOUGH`: a guard has 10 health and a round takes its gun's own Damage: 5 pistol rounds (3
    to the head), 10 of the AK-47 (5). Out cold or tied, one still kills.
  - `RADIO_CUT`: knocked over, out, tied or dead, his radio's recording and his voice stop on
    every client at once, and nothing more starts till he's up. A call he hadn't finished
    doesn't count.
  - `SITE_KIT`, the table `SITES` by the kind of place: tech shop and boutique 3 guards with
    pistols at 15 health; the jeweller's 4 with AK-47s at 20; the mansion 7 with AK-47s at 30
    (5 on the grounds, 2 in the hall); rows ready for a Bank (5, AK-47s, 30) and a Lab (6,
    laser rifle and plasma caster, plated, 60). A burst lands one round at the most.
  - The lead's window: the list showed the jeweller's four at 20 with rifles and the mansion's
    at 30; a jeweller's guard took 10 pistol rounds, 14 shotgun pellets, 10 AK rounds to the
    head. The radio and the bursts are the agent's runs. Fire and blasts still take half a
    guard's health a time, a lab guard's too.
- 2026-12-18, the owner: "there should be like some bank in town that you can break into, but
  doing so instantly triggers alarms and so you have to be quick, since police will come",
  "maybe you can add the clothing, tech, and jewelery store all in town at the same time
  instead of them spawning in only one of them", "police response will be much heavier for a
  store robbery than a regular house, and the heaviest for a bank heist, ensure that the bank
  is destroyable like other buildings".
  - `Layout.ALL_SHOPS`: the seed's own shop keeps its site (plot "Shop"); the other two stand
    on roadside sites of their own (plots "Shop2", "Shop3", `EXTRA_SITES`), each built by its
    own module with all it had. House lots are dealt again round the new plots, so a seed's
    houses aren't where they were. About 5,000 parts and 50 lights more a town, the build 3.5 s
    to 4.4 s (the agent's two seeds).
  - `Layout.BANK`, Neighborhood/Bank (kind "Bank", tier 4, about 2,040 parts): a stone front
    with a portico, a hall with a teller line behind glass, an office, a counting room and a
    vault behind a round steel door (the blowtorch, 15 s) with three safes. Its alarm
    (`ShopAlarm.BANK_AT_ONCE`) rings the moment anyone's inside or a door is forced, and can't
    be cut or blasted. Worth about 1.85 of the jeweller's (the agent's audit: $33,925 lying).
  - `Cops.Weight`: a shop's call starts at tier 2 (two SWAT trucks), the bank's at tier 3 with
    four trucks; a house's as ever (two cruisers); the gas station and the mansion as a house.
  - The lead's window: `bank` "tier 4, 2038 parts ... vault 28 ... safes 3 ... alarm Set";
    the four alarms listed; stood in the hall, 3 s on "Bank: Ringing 37 s left of 40 (someone
    inside) [no delay, can't be cut]" and `weight` "out now: Bank: tier 3 SUV ×4"; the guards'
    list had 5 at the bank with rifles at 30 health, 4 at the jeweller's, 3 at the boutique, 7
    at the mansion. The vault cut and the blasts are the agent's runs. Not tried: a full
    cave-in, each switch off, a town with no free site.
  - To add another roadside building: a row in Layout's `EXTRAS` (and `SIZES`), a row in
    Landmarks' `ORDER`; Cops.luau is at Luau's 200 locals (its new state hangs on the table).
- 2026-12-18, the owner: "it's also be cool if there was a two story science lab building that
  you could rob, and it had a lab and the security have like energy weapons, the laser rifle,
  plasma caster, and they have super strong armor". Neighborhood/Lab (`Lab.ON`; its plot
  `Layout.LAB`; kind "Lab", tier 6, about 4,080 parts): a fenced plot with a guard booth; a
  lobby, offices and a server room below; the laboratory, a test bay, a sample store and a
  vault above. Five new kinds of loot (LootLooks/Lab). The agent's audit: $94,700 expected,
  1.68 of the mansion. A shop's alarm box (`ShopAlarm` KINDS.Lab) and the bank's police weight.
  In the lead's window, in a town: the alarm list had "Lab Lab: Set" and the guards' list 8 at
  the lab, plated, 60 health, four laser rifles and four casters. Not tried by the lead: its
  rooms by eye in a town, the vault, the stairs by the police, blasts (the agent's, stood by
  `night career lab stand`).
- 2026-12-18, the owner: "another building which is like a fast food place that sells burgers,
  open at night, and you can go in the drive thru ... in the gas station or fast food place, if
  you pull a gun on the cashier, or any projectile weapon, you can rob press e or something to
  rob them and they'll give you money from the register ... they wont call police obv once you
  rob them, until you leave the store".
  - Neighborhood/BurgerPlace (`BurgerPlace.ON`, plot `Layout.BURGER`, kind "BurgerPlace", about
    1,470 parts): glass on the front and one side, a counter, booths, a kitchen, a drive-thru
    lane 13.4 studs wide round the back with an order board and a pick-up window. No lettering.
    Two staff. Career/Diner: a burger $10 at the counter or the window (a driver's too), 40
    health. `night career diner`.
  - `ROB_CASHIER` (Shared CareerHoldup, Career/Holdup): a gun or a thrown weapon in hand within
    10 studs of a shop's staff in their sight: hands up, everyone who works there, and "Rob the
    register" on them, hold G 1.5 s (E there is the register's own Take and the zip tie): the
    nearest register's cash into the bag. Nobody there phones while a robber's inside or within
    16 studs of them; 4 s after the last has gone, the usual call. `night career rob`.
  - In the lead's window, in a town: `diner` "the burger place at (3826, 158) · staff ... Calm
    ... registers: $97, $82 · a burger $10, +40 health". The holdup, the sale and the blast are
    the agent's runs. Not tried: the real key hold, the lane driven, a second player.
- 2026-12-18, the owner: "an o-block road full of raggady houses full of gangsters that have
  miniguns, shotguns, aks, and they throw molotovs at you ... going there will get you attacked
  on sight ... the loot maybe slightly better than regular houses ... bullet proof vests and be
  tough to fight". Career/Gang (`GANG_BLOCK`), GangLooks: "the Block" (no real place's name),
  the biggest cluster of run-down lots, its houses the gang's own (no residents, tier 3.3:
  about 1.28 of a home), a red box on the map. Nine or ten a town so far: a group by a burn
  barrel, a walker, a lookout, stoops, one or two in each house; AK-47s mostly, shotguns, one
  minigun; 16 health (the minigunner 26) by the gun's own damage; bottles from some. Seen on
  the block, fired on after 2.4 s; a chase ends 14 studs past the bounds. In the lead's
  window: "the Block ... 2 houses ... 10 gangsters (AK 5, shotgun 4, minigun 1)". The agent's
  last changes never ran (softer AK and shotgun, the bottle's knock test in Career/Grenades,
  which is the police's bottle too). Open: the block is two houses in most towns; more
  run-down lots on that street are Layout's to deal.
- 2026-12-18, the owner: "armor or hp perks that can scale to a crazy amount given enough
  money, so that eventually you can be almost invincible ... perks to increase ammo capacity
  for all guns, reload time, or shot speed or amount shot ... double shot ... maybe to even 10
  shots per shot, and it still costs only 1 bullet, an maybe there can be an achievement for
  beating all the cops in one night". `ENDGAME_PERKS` (Shared CareerPerks): Iron constitution
  (20 levels, +50 health each), Reactive armor (20, ×0.87 each, 93.8% off at the top),
  Deep pockets (10, +15% rounds each), Quick hands (10, reload ×0.88), Hair trigger (10, gap
  ×0.93), Multishot (9, to 10 projectiles a round: the pistol, the AK-47, the shotgun, the
  minigun), $1,000 to $2,800,000 a level. With a level of health or armor a round is 50 health
  × the armor's share, not a wound. Nothing of them in a brawl. Career/Badges: `CleanSweep`
  when tier 5 is beaten on a night an officer of each tier below died; its id is 0 till the
  owner makes the badge. The agent saw health, armor, blasts and magazines; no shot with
  Multishot or Hair trigger, no buy at the computer and no brawl has run. In the lead's
  window: `perks` "ENDGAME_PERKS true ... Health 0/20 ...".
- 2026-12-18: playable games of chance are not built: Roblox's Community Standards prohibit
  simulated gambling with in-experience currency. A casino (branch `casino`, never run) has
  its tables as scenery only.
- 2026-12-18, the owner: "once you've engaged the security for the new buildings, they should
  have way better vision to see you and shoot you at a distance, like once they are aggroed".
  `AGGRO_EYES` (Career/Guards; `aggro` in a `SITES` row): a guard whose site is after someone,
  or who's fighting them, sees them that many studs off whatever the light or a crouch (a true
  line and the way he faces still count) and fires that far: the bank 100, the lab 120; every
  other place as it was (34, and 90 to fire). In the lead's second window: the bank calm, its
  guard 55 and 63 studs off "sees you as: nothing"; the bank after the tester, "Fight ... sees
  you as: help" at 55 and 56 studs, rifles fired from 53 and 58; a tech shop's guard at 58 and
  48 studs with his site after the tester still "nothing". Not tried: the lab's, 100 studs.
- 2026-12-18, the owner: "there should be like a huge casino somewhere, like really big inside
  and spacious ... a cage for the cashier that's needs to be unlocked, some vaults, like you can
  do a casino heist, maybe a glass roof, the casino will be two stories high, huge building",
  then "i couldnt find the casino" and "it should be huge, and have some kind of like big sign
  in neon or something". The Starfall Casino (an invented name; `Neighborhood/Casino`,
  `CasinoLooks`, `Career/CasinoStand`; `Casino.ON`, `Layout.CASINO`) is now in every town on
  its own big sites (C1 to C6, 220 x 200 studs, about 6,400 parts): two storeys under a glass
  roof, a floor of tables and machines with a mezzanine, a locked cashier's cage, three vaults,
  a lit front and a 34-stud neon pylon sign at the road. Open to walk in; a staff-only room
  (the cage, the vaults, the count room) or a shot turns its ten rifle guards (hp 30, long
  sight once after you) on you. Its police response is the bank's (`Cops.Weight.OF`).
  **No playable gambling**: Roblox's rules prohibit it, so the tables, wheel and machines are
  scenery. The agent's checks: placed on 9 seeds live and 200 offline with every other landmark
  still placed, stairs walked, the cage door picked, blasts through wall, mezzanine and roof,
  loot about $137,700 lying plus $41,900 in safes (the richest job in town). In the lead's
  window: `casino go cage` in a heist, 25 s later all ten guards Investigate/Fight and
  "out now: Casino: tier 3 SUV ×4"; console clean. Not confirmed: cutting a vault door by a
  held blowtorch (a scripted hold never took; needs a hand), the vault safes, guests fleeing,
  site C2, two players.
- 2026-12-18, the owner: "i think the bank should have some kind of wall perimater around it,
  like a larger land it's covering with the concrete floor and then wall surrounding or
  something cool ... the bank should also be a bit bigger since there will be guards inside".
  `Layout.BANK_COMPOUND` (`Neighborhood/BankCompound`, `BankLooks`): the bank stands on a
  132 x 112 paved plot inside a panelled wall with piers and a spiked railing, a gate with a
  guard hut and raised barrier, a staff car park and a van dock; the building is 68 x 52 with a
  tall hall, a gallery up two stairs, a security room and a vault lobby behind a barred gate
  (about 5,980 parts). A town with no room for the big plot gets the old bank on its old plot
  (`SIZES.BankOld`); the switch off gives the old bank everywhere. Guards: eight (`SITES.Bank`
  count 5 → 8: two rings of the yard, the gate, three indoors). The agent's checks: placed in
  three towns live and 1,500 offline, a blast and a car through the wall, the hall wall torn
  open, safes and the strongroom gate. In the lead's window with the casino also in town:
  "5983 parts ... guard routes 6", eight Bank guards hp 30, `bank hall` → "Ringing 34 s left
  of 40", then "out now: Bank: tier 3 SUV ×4"; console clean. Only the building rings the
  alarm, not the yard. Not tried: police cars inside the compound, the stairs by hand, a town
  where the big plot fails, frame time.
- 2026-12-18, the owner: "for the lab, maybe a way to get in via the roof would be good, like
  you could make the lab building 3 stories actually, and with a basement too, and it would be
  huge inside like it already is, with guards inside". `Lab.TALL` (Neighborhood/Lab; false =
  the two-storey lab, part for part): a top floor (clean laboratory under a skylight, two
  offices, records), a basement (the secure vault behind the steel door, a reactor hall, cold
  storage, a quarantine bay), one stair from the basement to a stair-head on the roof, and on
  the roof a locked steel door, six breakable skylight panes to drop through, a caged ladder
  up the back wall and a landing pad. Twelve guard loops, so twelve guards (two in the
  basement, four in the grounds, five on the floors, one on the roof). About 8,500 parts (was
  4,080); loot $120,453 expected (was $94,700). The agent's checks: the stairs walked and
  pathfound storey to storey, a pane broken and dropped through (breaking glass alerts the
  guards; the cutter is quiet), the ladder climbed, blasts on every floor above ground (the
  basement doesn't break, as the mansion's). In the lead's window, a town with the bank's
  compound and the casino: "Lab 8557/49 ... all 39934 parts, 306 lights, 1.21s", twelve plated
  Lab guards hp 60, the alarm Set, console clean. Not tried: the helicopter on the pad, the
  roof door by its prompt, coming down the ladder, frame time on a phone.
- 2026-12-18, the owner: "another cool place to have on the map would be like a car dealership
  with some lots full of cars, like real life, this would be fun for players wanting to blow up
  lots of cars". `Layout.DEALERSHIP` (`Neighborhood/Dealership`, `Dealership.ON`; plot
  150 x 104, about 2,680 parts): a glass-fronted showroom with three cars on turntables, sales
  desks, a manager's office with a safe, a service bay with a car on a lift, and two lots of
  painted bays behind a chain, with pennants, a pylon sign and price boards (no letters, makes
  or badges). `Career/DealerLot` (`DealerLot.ON`, `DealerLot.CHAIN`) stands a real parked car on
  each of the 31 bays: they take damage, burn, are rammed and blow up as the town's cars do,
  and a lot car going up sets off the ones within 9 studs, so a row goes in a chain (the
  chain is the lot's own: elsewhere a blown car still doesn't hurt its neighbour). Closed at
  night: a shop's alarm, two watchmen with pistols (`SITES.Dealership`), five cameras, a
  shop's police response. The agent's checks: four seeds with every other landmark still
  placed (it costs up to two house lots; last in EXTRAS, it can miss a crowded town), chains
  by grenade, rocket, molotov and ramming, a car through the showroom glass, blasts. In the
  lead's window, a town with the casino, the bank's compound and the tall lab: "31 cars
  whole", `dealer "boom A"` → "7 cars in 1.62 s · the server's frames meanwhile: mean
  24.5 ms", landmarks "all 42627 parts, 332 lights, 1.27s"; console clean. Not tried: a plain
  bullet on a lot car, stealing one by hand (31 cars at $450 to $1,400 each at the chop spot
  is a lot of money), two players.
- 2026-12-18, the owner: "even though i have the police helicopter spotlight on me, i dont
  think cops are chasing me aggressively enough when its the case, like i'd expect them to at
  least go in there cars to try and catch me, even if it's off the road". `SPOTLIGHT_PURSUIT`
  (`Career/Pursuit`): while the helicopter's light is on someone wanted, each unit works out
  whether running or driving gets there sooner; if driving, the crew gets back in and the car
  takes the road to the nearest point and then a straight run over open ground (checked for
  slope, water and obstacles), stopping about 14 studs short; one extra pair is called per
  spell of light. The agent's one timing (a field 165 studs off the road, tier 2): first
  officer within 30 studs in 11.8 s against 15.4 s with it off, three cars leaving the road.
  A small gain there, since tier 2 runs nearly as fast as mounting and driving; slow tiers,
  longer distances and a fleeing player were not timed. The lead only read `pursuit state`.
- 2026-12-18, the owner: "if you kill all the level 5 tiers of cops, then the town goes on
  lockdown and there's cars at every road, maybe there's even some like jetpack cops with the
  level 5 gear ... like maybe 2 or 3 of them ... other cops will randomly start showing up in
  waves, like just randomly, any of the 5 levels ... if you kill them all, then no more cops
  for the night, they're in stationary spots, they dont go seeking you, but they have great
  vision and if they see you they will close in". `LOCKDOWN` (`Career/Lockdown`,
  `Career/Jetpacks`): once tier 5 is beaten, 10 to 14 police cars stand beside the roads with
  crews of two or three of a random tier, stationary, seeing 110 studs whatever the light;
  whoever they see is wanted and that crew and its neighbours close in, on foot or by car.
  Four waves of two vehicles of a random tier come 60 to 120 s apart, and two or three
  jetpack officers in tier 5 plate with plasma casters circle, dive and fire from the air.
  All of them dead: no more police that night, and the badge key "Lockdown" (no id yet). The
  agent reached it by really killing tier 5, saw a crew spot the tester at 100 studs and
  drive in, and measured a jet's fire (about 80 a hit on 2000). In the lead's window:
  `lockdown start`, 30 s later "roadblocks 10 of 10 wanted, 26 officers alive ... jetpack
  officers 3 sent, 3 alive", heartbeat 1.6 ms; a jet took 94 minigun rounds by the debug
  path; `lockdown end`, then `call` answered "nothing left to send"; console clean.
  Roadblocks stand beside the road, not across it (a car across the lane stalls other
  police cars). Not tried: the whole roster killed by play, real gunfire at a jet, two
  players, jets over tall buildings.
- 2026-12-18, the owner: "another cool place to add might be a prison, so if your character
  gets arrested, they dont lost their life just yet, they end up in the prison ... your player
  spawns inside a jail cell but with all their gear, the door is locked though, in front of
  them is a guard with the key that they can reach and pickpocket ... the other prisoner in
  the jail aren't aggressive until you attack them, they have prison shivs, if you kill a
  prisoner you get their shiv and unlock it as a permanent item for yourself in the
  nightshift mode, brawl mode does not have shivs ... guards in prison dont rearrest you,
  they shoot to kill". The prison (`Neighborhood/Prison`, `PrisonLooks`; `Prison.ON`,
  `Layout.PRISON`; a 200 x 176 plot of its own on County Road 9's south side, about 7,500
  parts): a double chain-link fence with wire coils, four corner towers, a gatehouse and
  sally port, a yard, and a three-storey cell block open down the middle (36 barred cells,
  railed tiers looking down to the floor). `ARREST_TO_PRISON` (Shared's `Prison` table;
  `Career/Jail`; false, or a town without the prison, or a brawl: the arrest it was): an
  arrest puts the player in a locked cell with gear and bag, wanted state cleared. The
  walkway guard's key ring is a hold-E "Take the keys" (1.2 s): from behind or beside, five
  keys; from in front he notices and the prison turns on you. Past the fence you are free;
  police come only if the prison was after you. Guards (`SITES.Prison`: rifles, long sight,
  towers and booth held, sight and fire across the tiers and through bars) leave a calm,
  unarmed prisoner alone in the block, mess hall and yard; a weapon in hand, a forced door or
  staff ground gets you shot, never re-arrested. Twelve prisoners, calm until one is attacked
  in their sight, then they stab (8% of health a stab). Killing one gives the shiv (`SHIV`;
  saved as the new Data key `Shiv`, nothing renamed): quiet, a kill from behind on any NPC,
  out of reach in a brawl. The agent's checks: seven seeds, the real cuff path, both key
  cases, a calm walk, fire across tiers and from towers, both ways out, a death, a prisoner
  killed for the shiv, a brawl, 7 AM in a cell, a tower demolished, the car through the
  gates. In the lead's window with every other landmark in town ("all 50064 parts, 377
  lights, 1.44s"): `jail arrest` → "jailed: ... cell 13 calm keys 0", `jail "take behind"` →
  "taken", `jail door` → "cell 13: unlocked, open · keys left 4"; console clean. Not tried:
  the prompts by a real key, picking or cutting a cell door, two players, the shiv after a
  rejoin, its look in hand, blasts on the block.
- 2026-12-18, the owner: "maybe you can add another apartment somewhere, and this is like a
  rich person hotal, three floors, and maybe another place which is like a motel, two floors,
  another thing, maybe you could have another gas station somewhere on the map, a bigger one,
  and it has like a 7/11 like convenience store with it, like a classic gas station". Three
  buildings, each behind its switch (false = no plot), all with invented names:
  the hotel (`Layout.HOTEL`, Neighborhood/Hotel, "The Brass Heron": three storeys, an open
  lobby with a night clerk and a till, a soft-drinks lounge, real stairs, rooms and suites,
  two penthouses, five safes, three pistol guards (`SITES.Hotel`), about 4,200 parts, loot
  about $9,200 plus $3,900 in safes); the motel (`Layout.MOTEL`, Neighborhood/Motel,
  "Moonpine Motel": two storeys of six rooms off a railed balcony with outdoor stairs, an
  office with neon OFFICE and VACANCY signs, a pool, about 2,970 parts, loot about $1,200);
  the truck stop (`Layout.TRUCKSTOP`, Neighborhood/TruckStop, "County 9 Travel Stop": a canopy
  over six pumps that blow as the small station's do, a car wash bay, a shop with aisles,
  coolers, a coffee counter and two registers, open all night with two clerks; the small gas
  station stays). `Career/Lodging` holds their rule: a lobby, an office and the ground out of
  doors are anybody's, a room is its guest's, the hotel's upstairs halls are trespass. A clerk
  held up at the truck stop and the hotel handed the register over (the agent's run).
- 2026-12-19: room for all of it. With the prison, casino, dealership, truck stop, motel and
  hotel all wanting plots, Layout's EXTRA_SITES ran out (offline over 400 towns: the hotel
  placed in 212, the dealership 302, the motel 303, the truck stop 313). `MORE_SITES` (Y1 to
  Y11: outside the loop's north and south sides and further along County Road 9) is tried
  after EXTRA_SITES with no dice drawn: every extra then placed in 400 of 400. In the lead's
  window all 17 landmarks built in the opening town and on seeds 101, 555 and 41432
  ("all 60358 parts, 448 lights"; `town 101` "84341 parts · 683 lights · 6.31s"), three Hotel
  guards, heartbeat 1.1 ms; console clean. The town has grown from about 55,000 parts to
  about 86,000 this week: frame rate on a phone is not measured.
