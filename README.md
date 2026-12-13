# Place1 (Roblox, Village template)

Code lives here and is edited in VS Code. The 3D world lives in Roblox Studio.
**Rojo** pushes the code from this folder into the open Studio place live.

## Daily loop

1. Open Place1 in Roblox Studio.
2. In VS Code: click **Rojo** in the bottom status bar → start `default.project.json`
   (or run `rojo serve` in the VS Code terminal).
3. In Studio: **Plugins** tab → **Rojo** → **Connect**.
4. Edit `.luau` files → save → they update in Studio's Explorer instantly.
5. Press **Play** in Studio to test. `print()` output shows in Studio's **Output** window.
6. Save or publish the place in Studio (this also saves the synced scripts into the place).

## Where things go

| Folder in VS Code | Becomes in Studio | Runs on |
|---|---|---|
| `src/server/*.server.luau` | ServerScriptService → Server | Server (authoritative logic) |
| `src/client/*.client.luau` | StarterPlayer → StarterPlayerScripts → Client | Each player's device |
| `src/shared/*.luau` | ReplicatedStorage → Shared | Modules both sides `require` |

* `Foo.server.luau` = Script, `Foo.client.luau` = LocalScript, `Foo.luau` = ModuleScript.
* Rojo syncs one way only (files → Studio). Don't edit the `Server` / `Client` / `Shared`
  scripts inside Studio. Your changes get overwritten.
* Anything not listed above (Workspace, Lighting, models, terrain, UI layouts) is owned
  by Studio, and Rojo leaves it alone.

## Linking parts to code: tags

Build or place the part in Studio → add a tag (Properties → **Tags**) → write the behavior once
in `src/server/` using `CollectionService:GetTagged("TagName")`. See `src/server/Hazards.server.luau`
(the tag `KillBrick` kills anyone who touches the part).

## Tools (managed by Rokit, pinned in `rokit.toml`)

* `rojo`: sync
* `stylua`: formatter (runs on save in VS Code)
* `selene`: linter (`selene src`)
* `lune`: run Luau scripts outside Roblox (for example, to read `.rbxl` files)

`template-snapshot/` holds read-only copies of the Village template's built-in scripts. See its README.
