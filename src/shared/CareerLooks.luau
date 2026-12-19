-- ModuleScript → ReplicatedStorage.Shared.CareerLooks
-- The one switch for the new looks of what's stolen (docs/LOOT-MODELS.md): the loot models (server
-- Career/LootLooks: generated meshes and better builds), the safes (server Career/SafeLook) and the
-- glint on loot in the dark (client Career/Glint). Server and client both read it here.
-- And, below it, the one switch for the new looks of what the loot stands on: the houses'
-- furniture and fittings (NEW_HOUSE_PROPS, server Neighborhood/PropLooks).
--
--   • NEW_LOOT_MODELS = false: everything is as it was before. Every kind of loot is its old
--     build in Career/Loot (or its old Creator Store model), every safe is the old steel box, and
--     nothing glints. None of the new code builds anything; the templates in
--     ServerStorage.CreatorStore.Loot just go unused.
--   • OLD: with the switch on, what's listed here keeps its old look all the same, so one model
--     can be turned down without losing the rest. A loot kind's id ("Phone", "Painting": the ids
--     in Career/Loot's catalogue, and on the gallery's plates), or one of:
--       "TownSafe"   the safes that stand in buildings and open (not the small safe you carry:
--                    that one is the loot kind "Safe")
--       "Glint"      the glint on loot

local Looks = {}

Looks.NEW_LOOT_MODELS = true

Looks.OLD = {
	-- Phone = true,
} :: { [string]: boolean }

-- Whether `id` (a loot kind, "TownSafe" or "Glint") wears its new look.
function Looks.on(id: string): boolean
	return Looks.NEW_LOOT_MODELS and Looks.OLD[id] ~= true
end

-- THE SWITCH for the furniture and fittings in the houses (2026-12-17). The owner: "in the
-- basements and other parts of the house, the assets need to be more refined, like i dont like
-- generic shapes, that looks bad, update them all to be better, or make custom better ones with
-- blender or something".
--   • NEW_HOUSE_PROPS = true: the pieces server Neighborhood/PropLooks lists wear its looks: a
--     generated mesh (ServerStorage.CreatorStore.Props, made as the loot's are) or a finer build
--     from parts, each on the footprint its old build had, with the same loot spots and the same
--     draws from the room's dice, so every room is laid out and stocked as it was.
--   • NEW_HOUSE_PROPS = false: every piece is exactly the build it was on 2026-12-17
--     (Neighborhood/FurnitureDetail's, and under that Furniture's own). PropLooks builds
--     nothing; the templates in the store just go unused.
--   • OLD_PROPS: with the switch on, a kind listed here keeps its old build all the same. The
--     names are the builders' ("washer", "armchair", "shelfrack": in lower case on the plates of
--     `night props`), or PropLooks' own:
--       "stairs"     the joinery on a house's stairs (nosings, risers, closed-in sides) and the
--                    balustrades round its stairwells; kept old, bare blocks and planks on edge.
--                    The landmarks' too (LandmarkKit's stairs, rails and the mansion's banisters)
--       "lights"     a room's ceiling light: a glass bowl on a pan, a basement's bare bulb, a
--                    garage's shop light, the tray round a landmark's panel, the mansion's
--                    chandeliers, the party's mirror ball; kept old, a bare glowing disc or tile
--       "basement"   what a house's basement is fitted with (joists, a duct, pipes, the panel,
--                    a floor drain, posts at its inner wall's openings) and that wall in painted
--                    block; kept old, bare concrete and a smooth grey wall
--       "garagedoor" a garage's rolled-up door (slats, its roll, guides, a chain); kept old, a slab
--     or a shop fixture's (Neighborhood/ShopLooks, each kept old the boxes its shop's file lays):
--       the gas station's "gondola", "cooler", "coffee", "backrack", "cardstand";
--       the electronics store's "displaytable", "tvbench", "pallet";
--       the boutique's "clothesrail", "knittable", "bagwall", "shoewall", "curtain";
--       and what more than one shop has: "shopcounter", "displaycase", "cctv", "mirror"
--     or a landmark's piece (Neighborhood/LandmarkLooks, each kept old the boxes its file lays):
--       the police lobby's "frontdesk" (and its gate), "waitseats", "vending", "watercooler",
--       "noticeboard", "planter"; the estate's "pedestal", "sideboard", "cellarrack"; a vault's or
--       an evidence room's "worktable"; the cellar boiler's "boilerflue"; the "railbrackets" under
--       the apartments' wall handrail
--     or a piece of the depot's yards and trucks, at base camp and in the lobby (Map/YardLook,
--     each kept old the boxes Career/Base and Map/TruckLobby lay):
--       in a truck's box: "truckbench", "blankets", "trucklamp" (the dome lamp's fitting),
--       "truckcargo" (the lobby trucks' crates and duffel), "truckdesk" (the crew truck's
--       workbench, its pegboard and the shop stool);
--       in a yard: "sellcrate" (its battens, caps and iron), "lever" (the sell lever's fittings
--       and its conduit's way to the ground), "yardpallet", "tyres", "skip", "dumpster",
--       "oildrum" (hoops and lids, the burn barrel's too), "seatcrate" (round the burn barrel),
--       "barrier", "dockload" (the dock's pallet's boxes: tape and labels), "tarp", "container"
--       and "desklamp": the task lamp beside the crew truck's computer (kept old, a foot, a stick
--       and a tilted block)
--     or what stands outside the town's buildings (Neighborhood/OutLooks, 2026-12-18, each kept
--     old the boxes its builder lays):
--       every landmark's: "lamppost" (a lot lamp's footing, base section and cobra head),
--       "wallpack" (the lamp on an outside wall: hood, cheeks, conduit), "floodlight" (a
--       canopy's downlight in its can, a flood in its housing and yoke), "lotdumpster" (lids,
--       ribs, fork pockets), "bollard" (a domed, banded post on a flange), "awning" (its edge
--       channel, ribs, tie rods and downpipe; kept old, a bare slab), "rooftop" (a roof's
--       condenser and vents; kept old, none) and "wallmeter" (the electric service on a wall;
--       kept old, none; a shop's roof units kept old are the plain boxes they were);
--       a shop's front: "shopsign" (the frame round the sign over the door, and what the shop
--       sells on it as plain shapes; kept old, a blank lit box or a blank plate) and
--       "shopplanter" (the boutique's panelled planters and their two-tier balls);
--       the gas station's forecourt: "canopy" (its posts' crash sleeves, capitals and fittings,
--       and the canopy's seams, drip edge and corner caps), "pumpisland" (the kerb's line and
--       the pumps' plates), "pricesign" (its struts, frames, drops and blank blocks; kept old,
--       a slab on two legs), "tankvents" (the tanks' vent pipes and fill covers; kept old,
--       none) and "wheelstop" (the bays' wheel stops; kept old, none);
--       the police station's: "flagpole" (its foot, its head, a halyard and a flag that
--       ripples; kept old, a bare pole and a flat sheet), "lantern" (the fitting round a lamp
--       that was a bare glowing ball or block: the station's blue lamp, the helipad's studs)
--       and, indoors, "flighthelmet" (LandmarkLooks: the ready room's; kept old, a ball and a
--       slip of glass); its sign's frame is "shopsign", its bollards "bollard", its canopy's
--       edge "awning", its roof masts' feet and vent stacks' fittings "rooftop";
--       a house's lot: "mailbox" (a rounded top, a door, a plate, a brace; kept old, a box on
--       a stick), "lantern" (the porch's and the back door's carriage lantern, a run-down
--       porch's lampholder), "fencecaps" (a cap on every fence post), "gatepier" (a rich
--       lot's piers: plinth, necking, the globe's collar and bands), "ironfence" (its
--       railing's ball finials and low rail, and the drive gate's leaves of bars; kept old, a
--       smoked slab a leaf), "birdbath" (its foot, collar, lip and water), "yardjunk" (a
--       run-down lot's tied bin bags, its mattress's tape and tufts, its tyres' shoulders;
--       kept old, balls, a slab and discs); a rich house's floods' fittings are "floodlight";
--       the estate's grounds: "fountain" (the forecourt fountain's course, lips, collars and
--       spout), its wall's pillars are "gatepier", its lanterns "lantern", its flood masts'
--       feet "lamppost"; the apartments' entrance posts are "awning", their dumpster
--       "lotdumpster", their ground floods' pads "floodlight"; the abandoned house's mailbox
--       is "mailbox";
--       the street's: "streetlight" (a street light's footing, base section, collar, brace
--       and head; a street-name sign's footing, cap and clamps; a park lamp's foot, rings,
--       scrolls and lantern bars; kept old, bare poles)
--     or the town's greenery (Neighborhood/GreenLooks, 2026-12-18, each kept old what its
--     builder lays):
--       "bush" (every bush a player hides in, Map/Nature.bush: a shrub's lobes of leaf over its
--       balls, its foot down to the ground, one in three in flower; kept old, two or three
--       balls) and "hedge" (a rich lot's, the park's, the boutique's, the jeweller's and the
--       estate's: a clipped hedge's leaves proud of both faces, its rounded top and the stems
--       at its foot; kept old, a row of leaf blocks on a box); the park's "flowerbed" (a coping
--       and corner piers on its curb, mounded soil, cushions of leaf with daisies and flower
--       spikes on stalks; kept old, five leaf balls with two small balls on each) and
--       "playground" (footings, the swing set's ties, clamps and chain links, the slide's deck
--       frame, rails, braces and run-out, the seesaw's axle, handles, pads and tyres; kept
--       old, bare bars and boards); the party house's "firepit" (boulders for its ring of
--       blocks, ash and charcoal on the embers, round logs with sawn ends and kindling; kept
--       old, six blocks, a glowing disc and three square beams); and out of town
--       (Neighborhood/Field and Neighborhood's extras): "haybale" (a round bale's rolled
--       ends, two more bands of wrap, the loose hay it lies in), "fieldfence" (a post's ridged
--       top, the rail ends lapped past it, long grass at its foot), "powerline" (a pole's
--       braces, insulator skirts, steps, earth wire and the transformer where the farm's drop
--       leaves; its wires hung in eight runs along their curve for three), "railline" (a
--       rail's foot and head, fishplates, tie plates, the rotting ties between the laid ones,
--       the ballast), "haytrailer" (cross members, rims, hitch, the headboard's frame, ropes
--       over the bales), "stocktank" (hoops, the fill pipe and its float, a drain plug,
--       duckweed), "scarecrow" (a round hat with a band, a face, straw at neck and cuffs,
--       the coat's collar, buttons and ragged hem, trousers) and "woodpile" (the logs' sawn
--       ends, chips, split billets); each kept old is the bare shapes it was
--     or a piece indoors that was still plain blocks (RoomLooks):
--       the abandoned house's: "ruinchair" (a chair with turned legs, a seat and a back, old
--       and dark; kept old, five boxes), "ruintable" (its dining, kitchen, sewing and cellar
--       tables; the sewing table's treadle and flywheel), "ruinsideboard", "dustsheet" (a dust
--       sheet's cloth over a lump or its folds round a flat top; kept old, a box and a
--       second box), "trunk" (a chest's lid, straps, corners, lock and handles), "longcaseclock",
--       "hearth" (the parlor's fireplace, hearth, mantel and chimney breast: an open firebox
--       with its grate, logs and ash), "fallenchandelier" (the dining room's hoop, cups and
--       candles on the floor, and the hook and chain it fell from), "coatstand", "dressform",
--       "leaningmirror" (the attic mirror's frame and crack), "crib" (the nursery's cot and
--       the mobile over it), "rockingchair", "rockinghorse", "fallenbookcase" (the study's
--       bookcase on its back, and the heaps of books), "cobweb", "tatters" (a broken
--       window's rod, rings and strips of curtain), "cellbars" (the cellar cell's bars round,
--       each run one piece, and its corner post; kept old, square sticks), "cellarpipe";
--       the police station's: "stationbars" (the cells' fronts: round bars, each cell's front
--       one piece with a flat at the ceiling and bolts; kept old, square sticks, every one
--       loose), "hangrod" (the rods the hall's lights hang by: round, a cup at the ceiling, a
--       socket on the light), "keyboard" (the ready room's key board: a frame, round pegs,
--       and on a peg a ring, a key and its tag), "whiteboard" (its corner pieces, clips, pens,
--       eraser and magnets), "crest" (studs, ridges and a boss on the wall's crest; a round of
--       diamonds and a roundel in the floor's), "wallshelf" (the helmet shelf's lip, brackets
--       and screws), "doormat" (its rubber edge and ribs), "staffsign" (the staff sign's
--       frame, wall plate and stay), "stairrail" (the roof stair's posts and rails are round
--       tube, and so is the handrail on its wall, on a rose and an arm at each bracket),
--       "windsock" (the roof's: a hoop on stays and a tapering sock; kept old, four drums);
--       the party house's "mirrorball" (PropLooks': the ball is tiled, under a motor with its
--       plate, gearbox and spindle; kept old, a bare ball on a stick under a drum);
--       the apartments' lobby's: "lobbybench" (planks on two leg frames; kept old, a block),
--       "mailboxwall" (a bank of twenty boxes with doors, locks and slots; kept old, a block
--       with three lines) and the stairs' "roundhandrail";
--       a security camera's "camerabracket" (OutLooks', on a house's corner and a landmark's
--       wall: a round arm off a screwed plate and collar, a brace under it, a ring where the
--       head turns, the camera's lead; kept old, a square stick, and on a landmark a plate)
--     or one of the last plain pieces out of doors (Neighborhood/OutLooks and GreenLooks,
--     2026-12-18, each kept old what its builder lays):
--       a house's side wall: "housemeter" (the electric meter's socket, glass and dial, its
--       feed up out of the ground, the main switch and its branch, the earth rod and the phone
--       line's box) and "houseac" (on a house that's kept up, the air conditioning's outdoor
--       unit hung on two brackets over head height: its fan, louvres, lines and switch); both
--       are new on a wall that was bare siding, and kept old is that wall;
--       the party house's deck: "stringlights" (its two strings: the wire hung in the bulbs'
--       curve, a socket on every bulb and a bulb more between every two, the pole's foot,
--       bands and hook; kept old, one straight wire and five balls) and "partydeck" (a fascia
--       over a boarded skirt, a border board, the step's tread and riser; kept old, a slab);
--       the park's "gazebo" (an eight-sided roof in two pitches over its three discs, hips,
--       courses, a fascia and a finial; the posts' plinths and capitals, a frieze of spindles
--       on brackets, balusters under the rail, the floor made eight-sided with a skirt);
--       out of town: "leanto" (what's kept under the farm's: the square bales' flakes, strings
--       and straw, the open one's fallen flakes, the planks' sawn ends, knots and offcuts, the
--       tyres' shoulders, lugs and wells), "fieldgate" (an upright, strap hinges, bolts, a
--       latch and chain, the grass grown up through it), "crossingsign" (a rail crossing
--       sign's footing, clamps, cap and reflecting strip; its blades are untouched) and
--       "roadbarrier" (slanted white bands in a steel edge on each board, skids, braces and
--       two unlit lamps; no letters)
--     or one of the last plain pieces round the shops and the estate (ShopLooks, LandmarkLooks):
--       the gas station's "icechest", "cylindercage" (the cage of gas bottles) and "airmachine";
--       the electronics store's "categoryboard"; the boutique's "plinth" (the round one and the
--       windows'), "steamer" and "tissue" (what its counter wraps with); the estate's
--       "storedboxes" (its basement storage)
--     or one part of a look, kept old without the rest of it:
--       "stairside"     the boards and the skirting on a house stair's closed side (a flat sheet)
--       "chandelier"    the estate's dining room's is the size of its others
--       "wallcupboards" a kitchen's wall cupboards are one piece, not one each
Looks.NEW_HOUSE_PROPS = true

Looks.OLD_PROPS = {
	-- washer = true,
} :: { [string]: boolean }

-- Whether a house's piece of kind `kind` (a furniture builder's name) wears its new look.
function Looks.prop(kind: string): boolean
	return Looks.NEW_HOUSE_PROPS and Looks.OLD_PROPS[kind] ~= true
end

return Looks
