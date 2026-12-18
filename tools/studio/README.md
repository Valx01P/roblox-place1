# Studio and Blender helpers (command line)

Small scripts for driving the open Roblox Studio place and Blender from a terminal, for playtest
automation and the enemy-model steps. They talk to Studio through its own MCP server
(`/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP`), so Studio must be open on the place with
"MCP Ready" showing. Python 3 only, no packages.

| Script | What it does |
|---|---|
| `studiod.py` | Keeps one Studio MCP connection alive and serves calls on a unix socket. Start it first and leave it running: `python3 tools/studio/studiod.py` |
| `studio.py <tool> '<json>'` | One MCP tool call (`get_studio_state`, `start_stop_play`, `save_place`, `get_console_output`, ...). `studio.py lua <Edit\|Server\|Client> <file\|->` runs Luau (only the first return value comes back); `studio.py shot out.png [x y z lx ly lz]` takes a screenshot (six bare numbers: the camera's place and what it looks at; words like `cam` are ignored without a warning). `studio_id` is filled in for you; if Studio says the id "is not connected" after a long pause, `studio.py __studio__ '{}'` picks it up again. |
| `dbg.py <cmd> [a] [b] [c]` | `ServerStorage.GigglesDebug:Invoke(cmd, a, b, c)` in the running playtest, e.g. `dbg.py start Career`, `dbg.py night gear all`, `dbg.py night copcar boom`. |
| `qa.sh <tree> <name> [edit\|close]` | A test window of your own: builds a tree into `<tree>/build/<name>.rbxl`, opens it in its own Studio window, presses Play and starts a heist (`edit`: stops at Edit mode; `close`: shuts that window). Writes the window's id to `<tree>/build/<name>.id` for `STUDIO_ID`. Never touches the owner's window. The window is a brand-new regular player; with `QA_TESTER=1` in the environment the session is made a tester's once the heist has started (`night career econ tester`: every weapon, endless rounds, $100,000, the 2,000 health bar). The window makes no sound (`QaMute.client.luau`, below); `QA_SOUND=1` leaves the sound on. |
| `QaMute.client.luau` | Keeps a test window silent: every Sound on that client plays into a SoundGroup of volume 0 and every speech voice is held at volume 0, as each is made. `qa.sh` builds it into the window's place as a LocalScript in `ReplicatedFirst` (a copy of the project in `build/<name>.project.json`; the game's own project never names it), so every playtest in that window starts silent. On a window that is already playing: `studio.py lua Client tools/studio/QaMute.client.luau`. It touches no Studio setting. |
| `hotload.py <file.luau> ...` | Puts changed source files into an already-open Studio window without a relaunch and without the Rojo plugin: stops the playtest, sets each script's Source in the edit view (creates a missing ModuleScript). For when a new window cannot be opened (2026-12-14: every new launch stopped at Roblox's "Login to continue in Studio" dialog while open windows kept working). Needs `STUDIO_ID`; `HOT_ROOT` reads the files from another tree. Press Play afterwards. |
| `rbxm_export.py <instance path> <out.rbxm>` | Saves an instance of the open place as a binary model file (Studio's SerializationService; the bytes come back in chunks). |
| `prep_enemy.sh <Name> "<source>"` | `Workspace.<Name>Static_autosetup` → `ServerStorage.CreatorStore.Enemies.<Name>` (runs `assets/enemies/tools/prep_r15.lua`). |
| `blender.py <command> ['<json>']` | One command to the Blender MCP add-on on localhost:9876 (`get_scene_info`; `blender.py code <file\|->` runs Python in the open Blender). |
| `loot_gallery.py [--label NAME] [--old] [--only Id,...] [--keep]` | Photographs every kind of loot as labelled contact sheets, lit and by torch: `build/gallery/<label>/`. Needs `STUDIO_ID`. |
| `loot_gen.py gen\|fix\|shot\|keep\|drop\|list\|export [Id ...]` | Loot models from Studio's mesh generator: prompts in `assets/loot/prompts.json`, templates in `ServerStorage.CreatorStore.Loot`. Edit mode, needs `STUDIO_ID`. |
| `cover_cam.luau` | Run in the Client of a test window (`studio.py lua Client tools/studio/cover_cam.luau`): a camera for cover pictures. While the camera's `CoverMode` attribute is set the HUD is off and the frame is drawn from a camera placed by attributes, and the game goes on steering by its own. Its header lists the attributes; `docs/WORKING.md` (Cover pictures) has the method. |

Every call says which Studio window it is for. With one window open and no test windows, pick
it once after starting the daemon: `python3 tools/studio/studio.py __studio__ '{}'` (the first
window listed; `'{"name":"<part of its name>"}'` for a named one). With test windows, put
`STUDIO_ID=<id>` on each call (`qa.sh` writes the id to `build/<name>.id`). A call with neither
is refused and nothing is sent.

## Adding or replacing an enemy body

1. Get a one-piece, T-posed mesh into `Workspace` as a Model named `<Name>Static` (5.6 studs tall,
   facing -Z): import a GLB from `assets/enemies/<Name>/`, or generate one in Studio.
2. Rig it: Studio's avatar auto-setup (Development), which leaves `<Name>Static_autosetup`; check the
   15 parts' sizes look like body parts (a robe or a very thin body can end up on one leg). When it
   can't, cut the GLB with `assets/enemies/tools/r15split.py` + `r15bend.py`, import that, and run
   `build_r15.lua` instead.
3. `tools/studio/prep_enemy.sh <Name> "<where the mesh came from>"`.
4. Take the working models out of `Workspace` (it must stay empty: the map is built at run time).
5. Save the store back to the repo, because Rojo syncs `ServerStorage.CreatorStore` from
   `assets/CreatorStore.rbxm` and would otherwise drop the new template on the next connect:
   back up the old file into `backup/creatorstore/`, then
   `python3 tools/studio/rbxm_export.py ServerStorage.CreatorStore assets/CreatorStore.rbxm`.
6. Rojo then adds its own copy of every instance it did not create, so each new template is there
   twice (and a replaced one is rewritten in place wherever the old instance was moved to). Delete
   the copy you made by hand and keep Rojo's (the later one), and check the store's descendant count
   matches the file's.

**Removing a template** goes the same way: delete it under `ServerStorage.CreatorStore` in Studio,
then steps 5 and 6. Don't rewrite `assets/CreatorStore.rbxm` with lune instead
(`roblox.deserializeModel` then `serializeModel`). Measured on 2026-12-13, that round trip keeps
every instance and property but snaps 446 almost-square rotations to exactly square (by up to
0.154 degrees, in `CFrame`, `PivotOffset`, weld `C0` / `C1` and `WeldConstraint.CFrame0`) and drops
the file's `ExplicitAutoJoints` flag. Reading the file with lune is fine.

Uploading a local file through the MCP (`open_cloud_invoke` with `files`) only works from a folder the
place's owner has approved in Studio: Assistant Settings → MCP Permissions.

## Loot models

The whole workflow is in `docs/LOOT-MODELS.md`. In short, with `STUDIO_ID` set to your own
window (a place built with `rojo build` and opened as a local file, Rojo not connected):

```sh
python3 tools/studio/loot_gallery.py --label after      # every kind, lit and dark; --old for the old looks
python3 tools/studio/loot_gen.py gen Toaster            # a candidate from its prompt (about a minute), with pictures
python3 tools/studio/loot_gen.py fix Toaster            # after editing turn / material / size in the prompt file
python3 tools/studio/loot_gen.py keep Toaster           # candidate → ServerStorage.CreatorStore.Loot.Toaster
python3 tools/studio/loot_gen.py export                 # back up assets/CreatorStore.rbxm, then have Studio write it
```

`loot_gen.py --set props ...` does the same for the houses' furniture (`assets/props/prompts.json`,
the store folder `Props`), and `prop_gallery.py [--old]` pictures every kind of furniture as
`loot_gallery.py` does the loot.

Then list the id in a pack under `src/server/Nights/Career/LootLooks/`. `export` is step 5 of
the enemy list above (the backup and `rbxm_export.py`) in one command; with Rojo not connected
there are no doubled templates to clear (step 6).

## Notes from use

- **A test window in one command**: `tools/studio/qa.sh "$PWD" qa-mine`, then
  `export STUDIO_ID=$(cat build/qa-mine.id)` before every `studio.py` and `dbg.py` call, and
  `tools/studio/qa.sh "$PWD" qa-mine close` when done. It does by script what the note "A
  playtest that leaves the owner's Studio window alone" below describes by hand. How the test
  windows fit into the work is in `docs/WORKING.md`. It starts Studio's binary on the file
  (`STUDIO_BIN` names another install's): since Studio 0.751, `open -a RobloxStudio <file>`
  stops at the start page with no place open.
- **The mouse in a playtest**: `studio.py user_mouse_input` takes the actions `moveTo`,
  `mouseButtonDown`, `mouseButtonUp`, `mouseButtonClick` (with `"mouse_button":"left"` or
  `"right"`), `scrollUp`, `scrollDown` and `wait`. A target given as `instance_path` starts with
  `LocalPlayer.`, `game.` or `Workspace.`, for example `LocalPlayer.PlayerGui.CareerBag.Bag.Slot3`.
- **Keys in a playtest**: `studio.py user_keyboard_input '{"datamodel_type":"Client","actions":[{"action":"keyDown","key_code":"W"},{"action":"wait","wait_time_ms":4000},{"action":"keyUp","key_code":"W"}]}'`.
  Since Studio 0.751 (2026-12-16) the movement keys (W, A, S, D, the arrows) sent this way no
  longer move the player; Space and the keys the game binds itself still work. Move the player
  from the server instead (`Character:PivotTo` through `studio.py lua Server`).
  `VirtualInputManager` is closed to scripts there; for the hotbar and the mouse button use the
  game's own hook, `dbg.py night career hotbarkey page|1..0|away|use|e|light|hold<N>`
  (a square's own key again, or `away`, puts the item away: empty hands).
- **A playtest that leaves the owner's Studio window alone**: build the place and open it as a
  local file, `open -a RobloxStudio "$PWD/build/heist.rbxl"`. That is a second Studio process
  (`ps -axo pid,command | grep localPlaceFile` shows it). A call says which window it is for:
  `STUDIO_ID=<id>` on the call (below), or the daemon's own window, picked once with
  `studio.py __studio__ '{"name":"heist"}'` (the one whose name holds that text;
  `studio.py list_roblox_studios '{}'` lists them). Since 2026-12-17 a call with neither is
  refused and nothing is sent: until then it went to the first window listed, the owner's.
  A name no open window has is refused, and so is every call after it until a window is picked:
  the daemon never sends a call to another window in its place. (Until 2026-12-14 it fell back to
  the first window, and a "stop the playtest" meant for a test window that was not open yet
  stopped the owner's own playtest. A script that stops, closes or reopens its own window should
  still look its id up in `list_roblox_studios` and pass `STUDIO_ID` on every call.)
  Then `studio.py start_stop_play '{"is_start":true}'`, wait for `[Server] running` in
  `studio.py get_console_output '{}'`, and use `dbg.py` and `studio.py shot` as usual. A local
  file has no saves, so the player starts fresh every time. When done: stop Play, close that
  process by its pid (`kill -INT <pid>`; it ignores a plain `kill`), and switch the daemon back
  (`studio.py __studio__ '{}'` takes the first window). Done this way on 2026-12-13 for both
  games after the split.
- **Two sessions, two windows**: set `STUDIO_ID=<id from list_roblox_studios>` on a call
  (`STUDIO_ID=... python3 tools/studio/studio.py ...`, `dbg.py` too) and it goes to that
  window whatever window the daemon is on, so one session can generate meshes in its own window
  while another runs a playtest in a second. Don't call `__studio__` from the session that uses
  `STUDIO_ID`: it moves the daemon's default for everyone.
- **Walking the player in a playtest**: from the Client,
  `game.Players.LocalPlayer.Character.Humanoid:MoveTo(point)` walks them there (up a ramp
  too); nothing of the game's is required. The debug hook's `tp` jumps them instead.
- **Aiming the first-person view**: from the Client, `workspace.CurrentCamera.CFrame =
  CFrame.lookAt(cam.CFrame.Position, target)`; it stays where you put it.
- **Rojo and `PrimaryPart`**: when Rojo rebuilds a model from `assets/CreatorStore.rbxm` it can
  drop the `PrimaryPart` reference, and the pivot falls back to the bounding box's middle. Set
  `WorldPivot` on the model itself before exporting (the gun templates do), and read a template's
  main part as `m.PrimaryPart or m:FindFirstChild("Handle")`.
- **Pictures in Edit mode** come out black on an empty map: put a few PointLights and a backdrop
  in a temporary `Workspace._PhotoStudio` folder and delete it afterwards.
- **Never `require` a game module from `studio.py lua` in a running playtest.** That code runs
  in its own context with its own module cache, so the module loads a second time beside the
  game's. `require(PlayerScripts.PlayerModule)` on the Client did real damage on 2026-12-13: a
  second ControlModule took over the movement key bindings (ContextActionService names are
  global) and a second camera at Roblox's default 12.5 zoom fought the game's, so the oxygen's
  flight and the scooter stopped seeing W/A/S/D for the rest of that session. A second
  `Bystanders` or `Gun` on the Server has empty tables and proves nothing. Read instances and
  attributes only; for the game's own state use the hook (`dbg.py`), which runs inside the game.
- **The camera after a Client call**: `studio.py lua Client` puts the camera's `CameraType` back
  to what it was when the call began, so a script that restores it itself is undone and the
  view stays where the last picture was taken. Restore it after the call has returned
  (`task.delay(0.5, ...)`, as `loot_gallery.py` does).
- **Before a commit**: `stylua src`, `selene src`, `lune run tools/check/compile.luau` (it
  compiles every script: selene can't see Luau's limit of 200 locals in one function, which
  stops a module loading at run time) and `rojo build default.project.json -o build/heist.rbxl`.

