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

(Those five were rebased after the table was written. On `master` and `loot2` they are
`64782d5`, `01a40bc`, `3414ffd`, `cb07cd7` and `0578d9f`, in the same order. If a hash here has
moved again, find the commit by its subject: `git log --oneline --grep LootLooks`.)

The templates in `assets/CreatorStore.rbxm` can stay either way: a template no pack lists is
never used. The store as it was before them is
`backup/creatorstore/CreatorStore.before-loot-20261213-2018.rbxm`.

### Round two (2026-12-14)

The owner: "as far as the loot models, get rid of the old ones, dont mix them with the new ones
you just made". Every kind that was still on an old look got a new one, and the weak ones from
round one were redone. The same switch covers all of it. Checked on 2026-12-14 in the gallery:
with `NEW_LOOT_MODELS = false` the plates read 82 `parts` and 7 `store`, nothing new; with
`Phone` and `SilverTeaSet` in `Looks.OLD` those two were old and the rest new.

| Commit | What it added |
|---|---|
| `b4969cf` | the templates and prompts for all of round two (`assets/`), and the store as it was before in `backup/creatorstore/CreatorStore.before-loot-20261214-0218.rbxm` |
| `1a8ab54` | `Kit.rod` and `Kit.egg` (`Heirlooms` and `Framed` use them: revert those two first) |
| `8dc07e0` | `LootLooks/Household` |
| `ab19af0` | `LootLooks/Heirlooms` |
| `bcc3e94` | `LootLooks/Shops` |
| `ef04af8` | `LootLooks/Flat` |
| `ab0b8e3` | `LootLooks/Framed`: the frames' backs (no flicker), the screens' backs |
| `b687cd1` | `LootLooks/Small`: the phone, the tablet, the smartwatch and the earbuds again |

The hashes are as on `master` (cherry-picked from the agent's branch on 2026-12-14). Each of the six look commits (the four packs, `Framed`,
`Small`) can go alone: the tree without each was built and passed the four checks on
2026-12-14. The first commit also holds new rolls of four round-one templates (the gold bar,
the luxury watch, the purse, the moka pot): to get those four back as they were, take them
from the backup named in that row.

### Round three (2026-12-18)

The owner: "just go through a complete pass of the entire game ... whether it's objects we
can't grab, or grabbable ones". Nine of the kinds listed under "Good enough, not good" were
redone; ids, names, values, size classes and weights are as they were, and the same switch
covers them (`Looks.on(id)` is asked before a build or a mesh alike).

| Commit | What it added |
|---|---|
| `5786728` | new rolls of the basketball, the mirror ball and the bracelet (`assets/`), and the store as it was before in `backup/creatorstore/CreatorStore.before-loot-20261218-0534.rbxm` |
| `9b4a8a2` | a pack's `tints`, and `LootLooks/Heirlooms` tints the bracelet gold |
| `0abf51a` | `LootLooks/Jewels`: the pearl necklace and the pearl earrings built from parts |
| `3b4a39f` | `LootLooks/Small`: the earbuds are buds with stems and tips |
| `465d7f8` | `LootLooks/Flat`: the evening dress, pleated, in its box |
| `555b504` | `LootLooks/Framed`: the backs, leads and stands of the television and the monitor |

The hashes are as on `master` (cherry-picked from the agent's branch on 2026-12-18). To get
the three templates back as they were, take them from the backup in the first row; to get the
generated pearls and earrings back, take `Jewels.luau` away.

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
| `Household` | CoinJar | Perfume, Drill, Toaster, Toolbox, Speaker, RecordPlayer, Microwave, Vase, Globe, Teddy, Basketball, Extinguisher, OldBooks, Cooler, RockingHorse |
| `Heirlooms` | SilverTeaSet | CrystalBowl, Candelabra, OldRadio, MirrorBall, AntiqueClock, OldJewelryBox, CashTin, PocketWatch, Bracelet, Earrings |
| `Shops` | | Drone, VRHeadset, GraphicsCard, Handbag, DesignerJacket, Heels, Sunglasses, EnergyDrinks, Batteries, MotorOil, Till |
| `Flat` | DebitCard, GoldCard, PlatinumCard, BlackCard, GiftCards, BurnerPhone, BoxedPhone, Silverware, Dress | |
| `Jewels` | Pearls, Earrings | |

A build wins over a mesh of the same id: `Jewels` (2026-12-18) builds the pearls and the
earrings, which `Small` and `Heirlooms` still list as meshes. A pack may also carry
`tints = { [id] = Color3 }`: the mesh's texture multiplied by that colour, for a template made
with `"tint": true` in the prompt file (it is given a SurfaceAppearance named `Tint`). The
bracelet's gold is one.

That is 88 of the 89 kinds: 64 generated meshes and 24 code builds. No kind wears a Creator
Store model any more (the seven that did were all replaced: none held up beside the new ones on
the dark sheet).

The one kind left is the projector. It keeps its old part build because the owner named it,
with the headphones and the camera, as one of the good ones, and the word was to leave those
three exactly as they were (2026-12-14). Its plate in the gallery still reads `parts`. A
generated projector is in the store as `Projector`: add `"Projector"` to `Shops`' `meshes` to
put it on.

The owner's bar for a good one is the headphones and the camera: each is one generated mesh of
about 2,500 triangles with its own texture, a shape you know from across a room (the band and
two cups; the body, the lens barrel and the grip) and small true details up close (the cushions'
seams, the lens rings, the dials). A code build meets it with the same two things: a silhouette
no box has, and the details a hand would find on the real thing (keys, ports, hinges, lenses).

One template in the store's `Loot` folder is not loot: `Cheeseburger` (2026-12-17, 1,200
triangles, its prompt in `assets/loot/prompts.json` with the rest). It is what the town brawl's
cheeseburger gun throws (`Shared.BrawlBurger`, server `Career/BrawlBurgerLook`): no pack lists
it, so it never turns up in a house. It was made here because this is the game's one way of
making a mesh. Three were rolled and the widest kept; the store went from 4,122 descendants to
4,124, and the store as it was before is
`backup/creatorstore/CreatorStore.before-loot-20261217-1144.rbxm`.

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

`loot_gen.py drop <Id>` takes a template out of the store (not the candidate: a new roll
replaces that); `shot --kept <Id>` photographs templates instead of candidates.

`turn` is measured from the mesh as it was generated, not from where the last `fix` left it, and
without one the tool lays the mesh whichever way fills its box best. Before setting it, read the
candidate's size in `loot_gen.py list`: the booth's picture is wide-angle, and a thing near its
edge looks turned when it is not (the register and the luxury watch were both "fixed" a quarter
turn the wrong way from that picture, then put back).

### Other sets: the houses' furniture (2026-12-17)

`loot_gen.py --set props <command>` works on `assets/props/prompts.json` and the store folder
`ServerStorage.CreatorStore.Props` in place of the loot's (`--set` and `--out` go before the
command, `--label` after it). A kind there can also carry `"fit": "exact"` (the mesh fills
the old build's box), `"tops": [[x, z, below?]]` (heights measured on the mesh and kept on the
template as `Top1`, `Top2`..., so loot rests on the piece and not in it), `"tint": true` (the
piece takes the colour the old build drew, through a SurfaceAppearance) and `"turn": [rx, ry,
rz]` (without it the tool lays the mesh as it fits best, which can tip it over). The looks
that use them are in `src/server/Nights/Career/Neighborhood/PropLooks.luau`, behind
`NEW_HOUSE_PROPS` in `src/shared/CareerLooks.luau`. The first 29 templates took 35
generations with no refusals; the next 8 (2026-12-18: buffet table, filing cabinet, cell
bed, cell toilet, mop sink, cot, pail, boiler) took 12, so the folder holds 37. A wrong
result is rolled again, three rolls a kind at the most, and the prompt may be made clearer
(the cell bed came back two-tiered twice); a refusal is never reworded.

### Rules

- **Prompts describe generic objects**: no brand names, logos or real products' looks. `style`
  in the prompt file is added to every prompt and says so again. Look at each result for
  anything that reads as a mark; the first sneakers came out with one and were re-rolled as
  plain canvas shoes.
- **Size**: the kind's box in studs, `[wide, tall, deep]`, front -Z. Use the old build's
  footprint so it fits the same shelves, hands and bag icon.
- **Triangles**: 1,000 to 3,000 for small things (`tris` is the generator's limit); up to about
  5,000 for a showpiece carried in both hands. The 67 kept run from 582 (the cash) to 4,928
  (the statue).
- **Collision** is a box unless `collision` says `Hull` (the guitar). Render fidelity is
  Automatic. Small parts cast no shadow.
- Generated meshes become assets on the Roblox account of whoever runs Studio.

## Adding a code build

Write a function in a pack that returns the model and its first part, put together with
`Kit.box`, `Kit.ycyl`, `Kit.zcyl` and `Kit.ball` (base centre at the origin, front -Z), and add
it to the pack's `builds`. Two more since round two: `Kit.rod(m, a, b, d, ...)`, a round bar
from one point to another (a spout, a handle's loop, a picture's wire), and `Kit.egg`, a ball
squashed to any three sizes (a teapot's belly, a lid). Pictures on a flat face are a SurfaceGui
of plain frames (`Framed`: the landscape, the still life, the portrait, the mirror's and the
screens' reflections); they draw in a playtest but not in an Edit-mode picture or a bag icon's
viewport.

- **A lit screen** (`Small`: the phone, the tablet, the smartwatch) is a SurfaceGui on the top
  face of a thin part, `LightInfluence = 0` so it is lit by itself. On a top face the gui's x
  runs from +Z to -Z and its y from -X to +X; `Small`'s helpers (`tile`, `dot`, `ring`,
  `shade`, `digits`, `apps`) take places as the owner sees them and turn them. A bag icon draws
  no gui, so the part under it wears the wallpaper's colour (`screenOn`'s `tint`) and the icon
  shows a lit screen all the same.
- **No two faces in one plane.** Two faces that share a plane flicker as the camera moves
  (z-fighting). End a part inside its neighbour, not flush with it, and keep faces that overlap
  and look the same way at least 0.02 studs apart on anything big (0.002 is enough on a phone).
  The picture frames had their backing board's back flush with the rails' backs, and the owner
  saw it: "the back of the old painting is kind of buggy looking". The board now sits in a
  rebate, its back 0.04 short of the rails' and its edges inside them.
- **Parts**: about 20 to 45 for something small, up to about 75 for a set on a tray (the tea
  set is 72). The 22 builds are 713 parts between them, 32 each on average; a job has a
  hundred or so built models out (113 of the 483 pieces of loot in the one counted below).
- **Looks that misled**: `Fabric` on a small coloured part reads as blotches (plain
  `SmoothPlastic` for felt and straps); `Neon` glows through a dark room (a phone's flash is
  plain plastic); `Reflectance` darkens a part in a dark room more than it shines, so polished
  silver is a pale colour with a little reflectance (0.2), not grey with a lot; a pale ball with
  a dark dot on it is an eye (the earbuds' rubber tips went).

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
false for that playtest. A size L one needs the Heavy lifting upgrade on a job:
`dbg.py night carry 2` gives it for the playtest.

Run on 2026-12-14 after round two, in a town of 18 houses: 483 pieces of loot of 81 kinds, 367
of them generated meshes, 113 code builds and 2 projectors (old, as above); nothing else old.
Eight kinds were taken with E and their bag icons drawn; a television (L) was carried and put
down on the job and a painting (L) at the base; a drone, a register, a phone and the painting
were sold from the crate for their values. The console had no error from any of it.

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
- **Generating glass.** A coin jar came out opaque white twice, coins and all. It is a code
  build with real `Glass` round the coins.
- **Generating a set on a tray.** The silver tea set was rolled three times: a pewter pot with
  no tray, a pot and a bowl with no creamer on a warped plate, then the tray standing on its
  edge. It is a code build (and the owner had said of the first, kept for an hour, "the silve
  tea set model sucks").
- **Generating clothes.** The dress was refused outright ("Moderation failed") and was not
  asked for again in other words: it is a code build on a hanger. The designer jacket took four
  rolls and is still a shell with a hollow hem from low down; it reads from above, where it is
  met. Three more rolls on 2026-12-18 were no better and none was kept: folded came out a
  rolled bundle half the size, laid flat came out red with a hollow hem again, in a gift box
  came out a doll's jacket standing in a small box.
- **Generating a mirror ball or chrome.** Silver comes out grey paint. `material` Metal and a
  little `reflectance` in the prompt file help (in SmoothPlastic the ball is white). `Color`
  does nothing to a textured MeshPart, but a template made with `"tint": true` can be
  tinted by its pack (above).
- **Generating gold.** "Gold" comes out ivory or the colour of butter (the bracelet, three
  rolls on 2026-12-18): tint it.
- **A gold bar of 254 triangles.** It was a yellow brick. Round two's has a stamped panel and
  bevels in 896.
- **A flush backing board, Fabric felt, a Neon flash, grey silver, eyes on the earbuds.** See
  the rules under "Adding a code build".
- **`open` once made two windows.** One `open -g -a RobloxStudio build/loot2.rbxl` started two
  Studio processes on the same file; the bridge then refused calls until the second was closed
  by its pid. After opening, count the lines of `pgrep -f 'localPlaceFile.*<file>'`.

## What is left

- **The projector** is the only kind on its old look (three parts), by the owner's word. The
  generated one is waiting in the store (above).
- **Good enough, not good.** These read for what they are but sit under the bar: the moka
  pot, the toaster, the snacks, the motor oil (grey, not black), the microwave (a plain box
  from behind), the crystal bowl, the evidence box; the designer jacket (its hollow hem
  shows); and the mirror ball, better now but its tiles are faint from across a room. A new
  roll or a few more parts each.
- **Done on 2026-12-18:** the basketball (orange, real seams), the mirror ball (tiles all
  over, a ring to hang it by), the bracelet (a gold cuff with a ruby, tinted in code), the
  pearls and the earrings (built from parts on a jeweller's pad), the earbuds, the dress,
  and the backs and stands of the television and the monitor. The bracelet now lies flat
  and is half as tall as the two bangles were (0.19 for 0.39); the mirror ball is a little
  wider and lower (0.62 by 0.73 for 0.57 by 0.84).
- **Bag icons of the code builds with screens** show the screen as one flat colour (no gui in
  a viewport).

Round two ran 59 generations: one was refused (the dress) and 58 came back. 41 of those are in
the store: 36 kinds new to the generator, four round-one kinds rolled again, and the
projector's, unworn. The other 17 lost to a later roll or to a code build.
