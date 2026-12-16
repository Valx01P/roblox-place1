# CLAUDE.md

## What this repo is

**Thief Crew Simulator**: a Roblox robbing game in Luau, synced into Roblox Studio with Rojo.
The owner chose the name on 2026-12-15 (`docs/CAREER.md`, its last entries); in the code the
game is the mode `Career`, and file names such as `build/heist.rbxl` keep the old working title.
The repo is **public**: https://github.com/Valx01P/thief-crew-simulator (`roblox-place1` until
2026-12-15; GitHub redirects the old address).

Its sibling is the horror game, https://github.com/Valx01P/nightmare-survival-simulator
(`roblox-horror` until 2026-12-16), split from this repo at tag `split-base` on 2026-12-13.
Night 1, the school and the woods live there, not here.

## Docs

- `docs/CAREER.md`: the game's contract. What Career is, its parts, and every decision and fix,
  dated. Its last section records the split.
- `docs/WORKING.md`: the owner's standing preferences and how the work is done (agents in
  worktrees, test windows, merging, switches), kept short. Read it before starting work.
- `docs/NIGHTS.md`: the engine's contract (the night registry, rounds, parties, the monster,
  minions, searching, the debug hook). The note at its top says which sections are history.
- `README.md`: setup and the daily loop. `tools/studio/README.md`: the Studio helpers.

## Commands (run from the repo root)

```sh
~/.rokit/bin/stylua <files you changed>            # format; `stylua --check src` must pass
~/.rokit/bin/selene src                            # lint: 0 errors, 0 warnings
~/.rokit/bin/lune run tools/check/compile.luau     # compile check: 0 failed
~/.rokit/bin/rojo build default.project.json -o build/heist.rbxl
```

All four must pass before a commit.

## Rules

- **Never `require` a game module from the Studio bridge in a running playtest**
  (`tools/studio/studio.py lua ...`). That code runs in its own context with its own module
  cache, so the module loads a second time beside the game's and can break the session: on
  2026-12-13 a second `PlayerModule` took over the movement keys. Read instances and
  attributes only. For the game's own state use the debug hook, `tools/studio/dbg.py`, which
  runs inside the game. The full note is in `tools/studio/README.md`.
- **Rojo syncs one way**, from the files into Studio. A running playtest keeps the code it
  started with: stop it and press Play again to test a change.
- **The whole map is built by code** when the server starts. `Workspace` stays empty in the
  saved place.
- **The lobby** is `src/server/Map/TruckLobby.luau`: a freight depot's back lot at night with
  four box trucks. A party forms by walking up a ramp into a truck's cargo box; the host presses
  START and everyone inside leaves for base camp together.
- **Trucks are called tents in the code.** The lobby's party pads read TRUCK to players, but
  the identifiers stay as they are: the `Tents` modules (`src/server/Tents.luau`,
  `src/client/UI/Tents.luau`), `GameState.Tents`, the `Tent` attribute, the `TentSet` /
  `TentStart` / `TentLeave` requests and the ids `Tent1` to `Tent4`. Don't rename them. Change
  only the text players see.
- **Saved data:** don't rename or drop a key in `src/server/Data.luau`. Existing saves hold
  them.
- **`assets/CreatorStore.rbxm` is written by Studio** (`tools/studio/rbxm_export.py`). Don't
  rewrite it with lune: that round trip snaps some rotations (see the split section of
  `docs/CAREER.md`).
- **Keep the docs maintained.** Every change the owner asks for gets a dated bullet at the end
  of `docs/CAREER.md` that quotes them and says what was seen working. When the owner states a
  standing preference, or a technique changes, update `docs/WORKING.md` in the same push, and
  remove what no longer holds.

## Commits

Commit with the repo's personal identity, never a work email:

```sh
git -c user.name="Pablo Valdes" -c user.email="pablovaldes0925@gmail.com" commit ...
```
