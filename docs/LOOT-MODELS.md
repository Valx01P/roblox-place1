# Loot models

How the things you steal get their looks, how to see them all at once, and how to make or
replace one. Started 2026-12-13: the lead found the loot and the safe unimpressive ("they dont
look impressive at all", "the safe looks buns"). House interiors stay simple part builds (they
get destroyed); what you can take should look clearly better than the furniture round it.

## Turning it off

Everything new sits behind one switch, `src/shared/CareerLooks.luau`. The old builds are all
still in the code.

| To get | Do |
|---|---|
| Everything as it was before | `Looks.NEW_LOOT_MODELS = false` |
| One kind of loot as it was | add its id to `Looks.OLD`, e.g. `Phone = true` (ids are on the gallery's plates) |
| The old safes in buildings | `TownSafe = true` in `Looks.OLD` (the small carried safe is the loot kind `Safe`) |
| No glint on loot | `Glint = true` in `Looks.OLD` |

Rebuild and press Play again after changing it. Checked on 2026-12-13 by running each: with the
switch off a heist had 507 loot models, none of them a generated mesh and none with a picture
on it, every safe was the old box, and no glint existed; with `Phone`, `Painting`, `TownSafe`
and `Glint` listed, just those four were old.

Each look also came in its own commit, so `git revert <commit>` takes one away for good. Each
revert was tried on 2026-12-13, alone and all five together: they apply cleanly and the four
checks pass.

| Commit | What it added |
|---|---|
| `4496548` | the safes (`Career/SafeLook`, the small carried safe) |
| `8de6a64` | paintings, the mirror, the television and the monitor (`LootLooks/Framed`) |
| `24f7c6f` | the first batch of loot (`LootLooks/Small`) |
| `976e1f6` | the second batch (`LootLooks/Showpieces`) |
| `27965b3` | the glint (client `Career/Glint`) |

The templates in `assets/CreatorStore.rbxm` can stay either way: a template no pack lists is
never used. The store as it was before them is
`backup/creatorstore/CreatorStore.before-loot-20261213-2018.rbxm`.

## Seeing all of it: the gallery

`night gallery` (server `Career/LootGallery`, Studio only) stands every kind on stepped shelves
in a closed room, each over a plate with its id, size class, base value, name and which look it
wears (`mesh`, `build`, `parts` or `store`). `tools/studio/loot_gallery.py` photographs it as
contact sheets.

```sh
export STUDIO_ID=<your window's id>        # python3 tools/studio/studio.py list_roblox_studios '{}'
python3 tools/studio/loot_gallery.py --label after           # build/gallery/after/<sheet>_{lit,dark}.jpg
python3 tools/studio/loot_gallery.py --label before --old    # every kind in its old build
python3 tools/studio/loot_gallery.py --only Phone,Painting   # one or two close sheets
python3 tools/studio/loot_gallery.py --keep                  # leave it standing: `dbg.py night gallery go`
```

`lit` is the room's lamps; `dark` is a torch like the flashlight's, which is how loot is met in
a house. Judge a model on the dark sheet and in a house, not only on the lit one. `build/` is
not in git. The script presses Play and starts Career itself; it won't run without `STUDIO_ID`,
so it can't land in somebody else's window.

## Where a look comes from

`Career/Loot` asks `Career/LootLooks` for a kind's model first and builds its own old one when
there is none. The looks come in packs, the modules in `src/server/Nights/Career/LootLooks/`:

- `meshes`: made with Studio's mesh generator. The template is
  `ServerStorage.CreatorStore.Loot.<Id>` (one MeshPart with its own texture), kept in
  `assets/CreatorStore.rbxm`. Good for chunky things: cash, a camera, a statue, a gramophone.
- `builds`: parts put together in code with `LootLooks/Kit`. For what the generator does badly
  (flat and thin things, frames, screens) and what has to move.

| Pack | Built in code | Generated |
|---|---|---|
| `Safe` | Safe (the small one you carry) | |
| `Framed` | TV, Monitor, Painting, FineArt, OldPortrait, Mirror | |
| `Small` | Phone, Tablet, Smartwatch, Earbuds | Cash, Wallet, LooseCash, Lamp, Laptop, Purse, Snacks, MokaPot, Watch, Camera, Pearls, Ring, Headphones, Console, Sneakers, EvidenceBox |
| `Showpieces` | | Guitar, GamingPC, Statue, RareVase, CashBag, PartySpeaker, DJDeck, Gramophone, GoldBar, CashStack, Diamonds, JewelryBox, LuxWatch, GoldChain |

That is 41 of the 89 kinds. The other 48 still wear their old looks (41 part builds, 7 Creator
Store models).

The safes that stand in buildings are `Career/SafeLook` (below). A model keeps the contract in
`Career/Loot`'s header whichever way it is made: `LootLooks.build(id)` returns the model with
its base centre on its pivot, front -Z, and the part to be its Handle; `Loot` welds it, hangs
the prompt and sets the tags and attributes as it does for its own builds. The bag's icons are
built the same way.

## Making or re-rolling a generated model

Use your own Studio window, in Edit mode, opened from a built place with Rojo not connected:

```sh
~/.rokit/bin/rojo build default.project.json -o build/loot.rbxl
open -g -a RobloxStudio "$PWD/build/loot.rbxl"
python3 tools/studio/studio.py list_roblox_studios '{}'      # find its id
export STUDIO_ID=<that id>
```

1. Write the kind's entry in `assets/loot/prompts.json` (`kinds.<Id>`: `prompt`, `size`, `tris`).
2. Generate and look:

   ```sh
   python3 tools/studio/loot_gen.py gen Toaster Drill CoinJar   # up to six at once
   ```

   Each takes about a minute (45 to 70 s measured; six together finish in about two). The
   pictures are `build/gallery/candidates/<label>_{lit,dark,front}.jpg`. A new roll of the same
   id replaces the candidate.
3. If it lies the wrong way, set `turn` (`[rx, ry, rz]` degrees) in the prompt file and apply it
   without generating again: `python3 tools/studio/loot_gen.py fix Toaster`. `material`,
   `reflectance` and `size` are applied the same way.
4. If it is poor, change the prompt and run `gen` again. If a generation is refused, skip that
   kind and note it: don't reword a prompt to get round a refusal.
5. Keep it and save the store:

   ```sh
   python3 tools/studio/loot_gen.py keep Toaster     # candidate → ServerStorage.CreatorStore.Loot.Toaster
   python3 tools/studio/loot_gen.py list             # templates and candidates, sizes and triangles
   python3 tools/studio/loot_gen.py export           # backs up assets/CreatorStore.rbxm, then writes it
   ```

   `export` copies the old file into `backup/creatorstore/` and has Studio write the new one
   (`rbxm_export.py`). Never rewrite that file with lune (`tools/studio/README.md`).
6. List the id in a pack's `meshes` (a new pack file for a new batch, so the batch is its own
   commit), rebuild, and look at it in the gallery and in a house.

`loot_gen.py drop <Id>` takes a template out of the store; `shot --kept <Id>` photographs
templates instead of candidates.

### Rules

- **Prompts describe generic objects**: no brand names, logos or real products' looks. `style`
  in the prompt file is added to every prompt and says so again. Look at each result for
  anything that reads as a mark; the first sneakers came out with one and were re-rolled as
  plain canvas shoes.
- **Size**: the kind's box in studs, `[wide, tall, deep]`, front -Z. Use the old build's
  footprint so it fits the same shelves, hands and bag icon.
- **Triangles**: 1,000 to 3,000 for small things (`tris` is the generator's limit); up to about
  5,000 for a showpiece carried in both hands. The 30 kept run from 254 (the gold bar) to 4,928
  (the statue).
- **Collision** is a box unless `collision` says `Hull` (the guitar). Render fidelity is
  Automatic. Small parts cast no shadow.
- Generated meshes become assets on the Roblox account of whoever runs Studio.

## Adding a code build

Write a function in a pack that returns the model and its first part, put together with
`Kit.box`, `Kit.ycyl`, `Kit.zcyl` and `Kit.ball` (base centre at the origin, front -Z), and add
it to the pack's `builds`. Pictures on a flat face are a SurfaceGui of plain frames (`Framed`:
the landscape, the still life, the portrait, the mirror's and the screens' reflections); they
draw in a playtest but not in an Edit-mode picture or a bag icon's viewport.

## The safes

`Career/SafeLook` builds the safes in houses (`Furniture`'s `B.safe`, bottle green), in
landmarks (`LandmarkKit`'s `Kit.safe`, steel; the mansion's big one black) and the debug test
safe (`Tools`). Each of those calls `SafeLook.build` and falls back to its old build when the
switch says so. It is parts, not a mesh, because the door has to swing and fly off: a raised
panel with a gold line, a brass dial with ticks and a knob, a three-spoke wheel, hinges, bolts
behind the door, felt and a shelf inside.

It keeps `Tools`' contract: model `Safe` tagged `CareerSafe`, PrimaryPart `Body`, a `Door` part
with attribute `Hinge`, everything on the door its child and welded to it, model attribute
`Inside`. `Tools` opens a safe two ways and both were run in a playtest on 2026-12-13:

- **Blowtorch** (hold E 6 s): a house safe with a real held key and the abandoned house's
  cellar safe with `night career safe open`. The door swung 105 degrees and the loot was inside.
- **Blast** (a grenade or the fireball, on a rich house's or the mansion's): the mansion's
  vault safe and the test safe with `night career grenade boom`. The door was hidden, its 42
  parts flew off as debris, and the loot was inside.

There is no combination to dial; the dial is for looks.

A safe in a cellar digs the earth out of itself. `Kit.carve` cuts cellars out of the terrain by
voxels and leaves earth over the floor and against the walls; in the mansion's vault and the
abandoned house's cellar it filled the bottom of the safe and buried what spilled. `SafeLook`
checks two seconds after it is built and clears the voxels it stands in. The earth over the rest
of those floors is still there (a note for whoever owns `Neighborhood/`).

## The glint

Client `Career/Glint`: on a job, loot between 7 and 32 studs off that is in front of the camera
and lying still twinkles now and then, a small four-pointed star on its top for half a second,
sooner again for what is worth more. No text, no arrow, no outline. Nearer than 7 studs it
stops; `UI/Glow`'s outline takes over there as before.

It is there because good models are enough in the torch's beam and not outside it: in a dark
room the beam lights a patch, and a watch on a shelf beside it is a dark shape. Cost: four
BillboardGuis in a pool and one pass over the tagged loot every 0.3 s on the client; nothing
runs per item per frame, nothing on the server.

## Checking a model in the game

```sh
python3 tools/studio/dbg.py start Career
python3 tools/studio/dbg.py night loot <Id>              # one in front of you
python3 tools/studio/dbg.py night career phase heist     # then walk a house by flashlight
python3 tools/studio/dbg.py night career safe            # a test safe; `safe open` torches the nearest
python3 tools/studio/dbg.py night career grenade boom    # a real grenade 10 studs ahead
```

Take it (E), look at its bag icon, carry a size L one (click) and put it down (R), set it in the
sell crate and pull the lever. The debug loadout owns the super flashlight, which is far
brighter than a new player's: for a fair picture set the player's `Gear_SuperLight` attribute
false for that playtest.

## Tried and rejected

- **Generating flat or thin things.** A phone and a tablet came out as bricks, earbuds as
  lumps (two rolls), a painting as a melted frame, the fine art and the old portrait as small
  cubes, a mirror as a blob with white glass, a television and a monitor with pale screens. All
  of those are code builds now.
- **Asking the generator to fill a flat box.** It squashes the object. `loot_gen.py` gives it a
  cube as big as the kind's longest side and fits the result afterwards.
- **Trusting the tool's guess at which way up.** It lays a thing whichever way fills its box
  best, which put the statue on its side and the guitar askew: `turn` in the prompt file fixes
  those.
- **A dark television.** A black screen in a dark room is invisible by flashlight, worse than
  the old grey one. The screens now carry a blue-grey reflection and a chrome strip.
- **A glint the same size at every distance.** Fine across a room, a large star in your face
  at arm's length. It now starts at 7 studs and grows with distance to stay about as big on
  the screen.
- **Blender uploads and RunPod.** Not used. Uploading a local mesh needs a folder the place's
  owner approves in Studio; nothing here needed it.
- **Studio's camera after a picture.** A Client call through the bridge puts the camera's type
  back to what it was when the call began, so a script that sets it back itself is undone.
  `loot_gallery.py` restores it half a second after its last call returns.

## What is left

48 kinds on their old looks. About 30 suit the generator (the toaster, the drill, the toolbox,
the candelabra, the tea set, the vase, the cooler, the microwave and so on): five or six
batches of six at about two minutes each; four of the thirty kept so far needed a second roll. The
flat ones want code builds: the four bank cards, the gift cards, the burner phone and the boxed
phone (the phone's slab again), the silverware. Seven are Creator Store models already (the
globe, the teddy, the rocking horse and others) and can stay.
