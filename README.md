# Thief Crew Simulator

A Roblox robbing game. A crew of 1 to 4 starts in the back of a truck, drives into a town at
night and robs it. The people who live there call the police, monsters roam, and at 7 AM the
truck takes whatever is in it back to base camp, where the crew sells it and buys tools,
weapons and perks. In the code the game is the mode `Career`; its contract is `docs/CAREER.md`.

This repo used to hold a second game as well, a horror game (Night 1, Willow Creek Elementary).
It was split out at tag `split-base` on 2026-12-13 and lives in
https://github.com/Valx01P/nightmare-survival-simulator (`roblox-horror` until 2026-12-16).
This repo keeps the Roblox place ("Place1") and its saved player data.

## First-time setup

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in this folder.
   It installs the tools pinned in `rokit.toml`: `rojo`, `stylua`, `selene` and `lune`.
2. Install the Rojo plugin in Roblox Studio (`rojo plugin install`, or from the Creator Store).
3. Start the sync server: `rojo serve default.project.json`.
4. In Studio, open the existing place **Place1**. Don't start a new place: the saved player
   data belongs to this one. For a playtest in Studio to keep its progress, turn on **Enable
   Studio Access to API Services** once (Game Settings, Security). A place opened from a local
   file has no data store: nothing in it is saved, and the game says so on the screen.
5. In Studio: **Plugins** → **Rojo** → **Connect**.

## Daily loop

1. Open Place1 in Studio, run `rojo serve default.project.json`, and connect the plugin.
2. Edit the `.luau` files here. Each save shows up in Studio's Explorer.
3. Press **Play** in Studio to test. `print()` output is in Studio's **Output** window.
4. Rojo syncs one way only, from these files into Studio, so don't edit the `Server`, `Client`
   or `Shared` scripts in Studio: the next sync overwrites them. A playtest that is already
   running keeps the code it started with. Stop it and press Play again to run a change.
5. Run the checks below before a commit.
6. Save or publish the place from Studio (that also stores the synced scripts in the place).

## Where things live

| Here | In Studio | What |
|---|---|---|
| `src/server/` | ServerScriptService → Server | The server. `Main.server.luau` starts everything; `Nights/Career/` is the game; `Map/TruckLobby.luau` builds the lobby (a depot's back lot at night; a party gets into the back of a box truck); `Round`, `Tents`, `Party`, `Data` and the rest are the engine. |
| `src/client/` | StarterPlayer → StarterPlayerScripts → Client | Each player's side. `Main.client.luau` starts it; `Nights/Career/` is the game's client; `UI/` is the screens. |
| `src/shared/` | ReplicatedStorage → Shared | Modules both sides `require`: `Config`, `Net`, `Sounds`, `Nights/Career.luau` (the game's data). |
| `assets/CreatorStore.rbxm` | ServerStorage → CreatorStore | Every model the code clones by name: the teacher, enemies, cars, trees, weapons and props. |
| `default.project.json` | (the mapping above) | Also sets Lighting, StarterPlayer and SoundService properties. |

- `Foo.server.luau` is a Script, `Foo.client.luau` a LocalScript, `Foo.luau` a ModuleScript.
- `docs/CAREER.md` is the game's contract. `docs/NIGHTS.md` is the engine's. `docs/WORKING.md`
  is the short list of the owner's preferences and of how the work is done.
- `assets/` (besides the store), `enemy_models/` and `model_images/` hold the source files the
  models and icons were made from.
- `tools/check/` holds the compile check. `tools/studio/` holds scripts that drive the open
  Studio from a terminal; read its README before using them.
- `backup/` holds earlier versions of the store and code that was cut. `template-snapshot/`
  holds read-only copies of the Village template's scripts; see its README.

## The map is built by code

Nothing is placed by hand in Studio. When the server starts, `src/server/Map` builds the lobby
and `src/server/Nights/Career` builds base camp and, for each heist, a town. So `Workspace`
stays empty in the saved place, and anything you put there is not part of the game. To change
the world, change the code. To add a model, add it to `ServerStorage.CreatorStore` and save the
store back to `assets/CreatorStore.rbxm` (steps in `tools/studio/README.md`).

## Judging lighting in Studio

Set Studio's graphics **Quality Level to 21**, not Automatic, before you judge how lighting
looks. Measured on 2026-12-13: on Automatic, Studio dropped to a level where Future lighting
draws local lights in coarse blocks.

## Checks before a commit

Run these from the repo root. All four must pass.

```sh
~/.rokit/bin/stylua src                              # format
~/.rokit/bin/selene src                              # lint: 0 errors, 0 warnings
~/.rokit/bin/lune run tools/check/compile.luau       # every script compiles: 0 failed
~/.rokit/bin/rojo build default.project.json -o build/heist.rbxl
```

The compile check catches what the linter can't, such as Luau's limit of 200 locals in one
function, which stops a module from loading at run time. `build/` is ignored by git.
