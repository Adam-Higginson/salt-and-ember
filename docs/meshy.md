# Making a character with Meshy

How the heron captain was made (#139), so the rest of the crew can follow. Meshy makes 3D models from pictures; the Meshy CLI (`meshy`, npm package `meshy-cli` 0.8) and its Claude skill (`meshy-3d-generation`) drive it from the terminal. We have a paid plan: about 1,100 credits a month, reset monthly, so the costs below are small, but every step spends them, so say what a step costs and ask before running it.

**A person who needs a moving face** (blink, gaze, moods) gets it after these steps, from the rigged body, by the one-command build in `docs/characters.md`.

## The steps

1. **A concept picture** (text-to-image, 9 credits; an edit with image-to-image, 12). Describe the character whole and unobstructed, in an A-pose (arms out and down), on a plain light grey background in soft studio light, in the painted style described in `docs/look.md`. Show it before going on: a new picture costs less than a new model.
   - **A three-quarter view** (body and head turned the same way, about 30 degrees) is best for a single picture: from the front a long beak or snout looks short, and a head turned away from the body gets baked into the model and fights the rig.
2. **The model** (image-to-3D, 15 credits): clean game geometry ("smart topology", `meshy-t2.5`) with a triangle target, the `meshy-n1` texture model at 2K and the A-pose. The heron is 2,812 triangles.
   ```bash
   meshy image-to-3d create --input-task-id IMAGE_TASK --model-type smart-topology --ai-model meshy-t2.5 --target-polycount 3000 --texture-model meshy-n1 --texture-resolution 2k --pose-mode a-pose --target-formats glb --async --format json --no-update-check
   ```
3. **The rig** (5 credits), at the height you want in metres. It comes with a walk and a run.
   ```bash
   meshy rigging create --input-task-id MODEL_TASK --height-meters 1.9 --async --format json --no-update-check
   ```
4. **Animations: we don't buy these for people any more** (Adam, 2 January 2027). New movement is made with Kimodo ([kimodo.md](kimodo.md)) or in Blender. How the ones we have were made: 3 credits each, up to 10 in one file, from Meshy's library. Look them up for free with `meshy animation-catalog list --search talk`; each has a preview GIF to watch first. Film the candidates on the character in Godot before choosing: a move that looks fine on Meshy's mannequin can look wrong on a bird in a coat.
   ```bash
   meshy animate create --rig-task-id RIG_TASK --action-ids 309,313,47,336 --async --format json --no-update-check
   ```

Wait on each task with `meshy <kind> wait ID`, then fetch it with `meshy <kind> get ID -o <folder>` (`meshy download --resource rigging|animate ...` for a rig's or an animation's own files).

## Into the game

- **Where it goes:** `assets/third_party/meshy/<character>/`, gitignored like the packs: never commit it. A fresh clone or CI shows the greybox instead.
- **How it's drawn:** a `ThirdPartyModel` loads it by path and optionally applies a stylised character material.
- **Its size:** Meshy's armature is scaled by 0.01 and its animations move bones in centimetres, so the model can't be fitted by `fit_size` (it reads 100 times too small, gets blown up, and its animations fly off). Leave `fit_size` at zero and scale the `ThirdPartyModel` node instead (the heron: 2.3 / 1.9 = 1.21).
- **Which way it faces:** Meshy models face +Z; our crew face -Z, so turn the node 180 degrees.
- **Its animations:** a `CrewAnimator` plays them from the conversation (idle, talking, listening), by the names in the file.

## What the heron cost

Three pictures (33), the model (15), the rig (5) and seven animations (21): 74 credits.

## Props and food (#152)

Not every Meshy model is a character. The galley's treasure chests and the fish and crab meat were made the same way, with steps 1 and 2 only (no rig):

- **The concept picture**, three-quarter view, whole and unobstructed, on plain light grey; for something meant to open, ask for "a clear seam where it opens". Pictures come out in crisp pixels, but the model's own texture is painted soft.
- **The model** with fewer triangles than a character: 2,000 for a chest, 1,000 for a fish.
- **A lid that opens:** Meshy makes a chest as one closed mesh. `tools/meshy/split_lid.py` (Blender 4.4) cuts it at the seam's height into a `Body` and a `Lid` whose origin is its back edge on the cut, so turning the lid about X opens it on a hinge. Find the seam by eye: run it with a preview path and it renders the chest open, from the front and from the side (where a lid floating off its hinge would show). The hinge is measured on the cut line only: the dome can bulge further back higher up.
- **See-through by accident:** Meshy's textures carry an alpha channel, so the imported materials are see-through and don't hide what's behind them. The chest (`TreasureChest`) and the food (`ItemModel`) set them solid when the model loads.
- **One model, several items:** an item can reuse another's model with a `model_tint`: the mackerel is the herring tinted greener, and the cooked dishes are the fillet and the claw tinted golden brown.

The chests' seams: the big gold one at -0.005 (just under its band, so the band lifts with the lid like a hasp), the small sea-worn one at 0.025. Each split model is saved beside its download as `chest_big.glb` / `chest_small.glb`:

```bash
"C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b -P tools/meshy/split_lid.py -- \
    assets/third_party/meshy/chest_big/model/model.glb assets/third_party/meshy/chest_big/chest_big.glb -0.005
```

What they cost: the chests (two pictures, 18; two models, 30) and the food (three pictures, 27; three models, 45): 120 credits.

## The ship's hull and the ship's props (#196)

**The hull** is a Meshy model too, made to wrap our own decks and rooms rather than replace them:

- **Draw the concept over our greybox.** A render of our ship (side and quarter views, on plain grey) went in with the style reference, so the picture kept our layout: raised forecastle and quarterdeck, the stern, the heron. Then edits took away what we build ourselves: no masts, sails or rigging; no rails, stairs or deck (an **open, hollow hull**, like an empty boat); no portholes or stern windows (we place windows where the rooms want them). Ask for "longer and sleeker" and "a pointed raked bow": the first open hull came out a tubby rowing boat.
- **A black background with a glow** came back once: `tools/meshy/plain_background.gd` greyed it first.
- **The model:** image-to-3D from one picture (the stern quarter), smart topology at 30,000 triangles, `meshy-7` texture at 4K (15 credits). A second, bow-side picture disagreed with the first about the shape, so it wasn't used.
- **It came with holes.** Its port side's upper planking is mostly missing, and both skins have smaller holes. `HullShell` builds the hull from the starboard half and a mirror of it, cut exactly on the centreline (so the heron is symmetrical too).
- **Fitting it** (`HullShell`; see the GDD's Architecture notes): the model is a metre long, its length along X, bow at -X. It's stretched along the ship by a few pairs (the middle more than the ends), deeper below its top edge than above so the rooms sit where it's wide, and let out where a room would poke through. Check every change from outside and on deck: a render can look right from one side and show a room's wall through the hull from the other.
- **Its inside is ours.** Meshy painted the hull to be seen from outside; up close its inner faces are smeared. Each triangle is marked as outer skin or inside when it's fitted (by which way its corners wind, which agrees with Godot; Meshy's normals don't everywhere), and the shader draws the inside with our planks, coloured from a blurred read of Meshy's paint.
- After changing the fit, run `tools/ship/measure_hull.gd` to save its shape again (`data/ship/hull_outline.tres`): the decks, rails, walls and porthole depths follow that file.

**Props** went in the same way as before (`ThirdPartyModel`, `keep_as_made`, the greybox as stand-ins), stretched to their greybox's box: the galley hearth (made a little taller, so the hobs on its top sit on it), pantry, plate rack, crock shelf, the table's benches, the coat stand (with its coat and cap), the peg rails (with the oilskin and sou'wester) and the galley's bell (hung still: its bracket is in the model, so it can't swing).

- **One book, many books.** The bookshelf is an empty Meshy shelf, filled with `BookRow`s of the one Meshy book (`ShelfBook`): its tan leather recoloured per book, its gilt (the most saturated paint) and page edges (by which way they face) left alone. Ask for the book's cover in a plain undyed leather so it takes any colour.
- **The porthole** model wasn't used: its glass is painted solid blue, and our portholes are see-through now.

What it cost: 444 credits in all, including the pictures and models that weren't used (the first hull concepts, the bow view, the porthole, the life ring's picture).

## Tucking one layer into another (#206)

Layers fitted by `tools/meshy/fit_layer.py` each sit 12 mm off the body, so where two overlap neither is inside the other: the shirt's back hung over the trousers, and the slimmed boots let the trouser legs poke through. `tools/meshy/tuck_layer.py` pulls the inner layer in wherever the outer one covers it, until it's just inside (6 mm), and leaves the outer one alone. It measures the outer layer in slices (by height, and by angle round the body's middle, or round each leg's for boots), so it follows the waistband and the boot tops. Run it after fitting, inner first, then outer:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b -P tools/meshy/tuck_layer.py -- \
        start_top.glb start_legs.glb start_top.glb waist
    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b -P tools/meshy/tuck_layer.py -- \
        start_legs.glb sea_feet.glb start_legs.glb legs

The hero's own (`meshy/boy_stern/layers/`) were tucked this way: shirt into trousers, trousers into the sea boots. A layer refitted with `fit_layer.py` comes out untucked again, so tuck it again after.

## Models wanted (home waters, #227)

**Done in #234:** the cottage, the home cottage, the jetty, the lamp post, the mooring and the chain link, plus the rowboat's hull and oars and the hydrangea pots (see the Model library below). The loose gear (rope coil, oil can, boathook) and the buoy's model came after, in the batch below; the buoy scene is still greybox until #246 merges. The table is what each prop was asked to be.

The opening's first beat (`scenes/prototype/intro/home_waters.tscn`) was greybox. Every prop is its own scene under `scenes/props/home/`, so a Meshy model replaces a prop in one place and every instance picks it up. Sizes are rough, in metres. Concept images are in `docs/concept/opening/`.

| Scene | Size (W x H x D) | What it is | Concept image |
|---|---|---|---|
| `cottage.tscn` | 6.8 x 9 x 5.6 (chimney included) | A stone-walled island cottage with a red roof, chimney, two glowing windows, a window light and a smoke plume. Five of them climb the hill. | `home-from-the-water.webp` |
| `jetty_cottage.tscn` | 6.8 x 9 x 5.6 | Your home by the jetty: like the cottage but with one big lit window, a green door and a warmer light. Holds `SiblingVoice`, where your sibling's call comes from. | `jetty-start.webp`, `home-from-the-water.webp` |
| `jetty.tscn` | 3 x 5 x 11 | A wooden jetty on piles, running out into the water; the boat is tied up at its end. | `jetty-start.webp` |
| `lamp_post.tscn` | 0.6 x 3.1 x 1.0 | A wooden post with an arm and a hanging lit lantern (flickering light). Six along the path up from the jetty. | `jetty-start.webp` |
| `mooring.tscn` | 12 x 9 x 12 | The stone mooring on the island's summit, with an iron post and a great ring where the chain was fixed. | `home-from-the-water.webp` |
| `buoy.tscn` | 5 x 7 x 5 | The rusted marker buoy: a round float with eyes, a four-legged cage rising to a railed platform and a lantern with a cap. Floats on the swell. Its `Model` node holds the shapes; `FloatOnSea` and `Wall` stay. | `buoy-and-chain.webp`, `rowing-out.webp` |

Not wanted as models: the island's land (hill, shelf, knoll and rocks) is terrain, left as plain shapes; the great chain is built by `HangingChain` from one link; the rowboat has its own scene (`scenes/prototype/intro/rowboat.tscn`).

**Swapping one in:** open the prop's scene, replace its shapes with the model (via `ThirdPartyModel`, as for the props above), and keep the root's name and any logic nodes (`SiblingVoice`, `Wall`, `FloatOnSea`, the lights and smoke). `home_waters.gd` finds the buoy, the buoy's wall and `SiblingVoice` by their paths.

## Model library (#234)

Every model is one reusable part. Where another part attaches or moves, the prop scene has a named `Marker3D`, so a part can be swapped or combined without touching the others. Each model's folder, `assets/third_party/meshy/<name>/`, has a `meta.json` (the picture, the prompt, Meshy's task, settings, size, scale and rotation used in Godot, attach points, and which scenes use it) and `concept.png` (the picture it was made from). The pictures were drawn in ChatGPT, then each went into one image-to-3D task (smart topology, `meshy-t2.5`, `meshy-n1` texture at 2K), 15 credits each: 135 for the nine, then 60 for the second batch of four.

Meshy always hands back a one-metre model, so each is scaled by `fit_size` (these aren't rigged, so that's safe) or by the node's scale, and turned to face our way.

| Model | File (`assets/third_party/meshy/...`) | Scene | Size (m) | Attach points | Composes with | Credits |
|---|---|---|---|---|---|---|
| Rowboat hull | `rowboat_hull/model/model.glb` | `scenes/prototype/intro/rowboat.tscn` (`HullModel`) | 3.4 long, 1.3 wide | `BowPole/LanternHook` (the ring on the bow pole's arm), `OarlockPort`, `OarlockStarboard` | oar x2, `lantern_body` | 15 |
| Oar | `oar/model/model.glb`; the boat draws `oar_slim`, its handle thinned by `tools/anim/slim_oar.py` (#989) | the same scene (`OarModel`, twice) | 2.8 long | its collar sits on the oarlock | rowboat hull | 15 |
| Cottage | `cottage/model/model.glb` | `scenes/props/home/cottage.tscn` (x5) | 6.8 x 9 x 5.6 | `SmokeOut`, `WindowUpper`, `WindowLower`, `WindowLight` | hydrangea pots | 15 |
| Home cottage | `jetty_cottage/model/model.glb` | `scenes/props/home/jetty_cottage.tscn` | 8.1 x 5.2 x 6.3 | `LanternHook` (door bracket), `SiblingVoice`, `BigWindow`, `WindowLight`, `SmokeOut` | hydrangea pots, `lantern.tscn` | 15 |
| Hydrangea pots | `hydrangea_pots/model/model.glb` | `scenes/props/home/hydrangea_pots.tscn` | 1.2 x 1.07 x 0.9 | none | cottages (doors, steps) | 15 |
| Jetty | `jetty/model/model.glb` | `scenes/props/home/jetty.tscn` | 11 x 5 x 3 | `TieUp` (the bollards at the sea end) | rowboat, lamp posts | 15 |
| Lamp post | `lamp_post/model/model.glb` | `scenes/props/home/lamp_post.tscn` (x6) | 0.52 x 3.1 x 1.2 | `LanternHook` (the hook; `lantern.tscn` hangs from it) | `lantern.tscn` | 15 |
| Mooring | `mooring/model/model.glb` | `scenes/props/home/mooring.tscn` | 12 x 8.6 x 12 | `ChainEye` (the eye on the post) | chain link | 15 |
| Chain link | `chain_link/model/model.glb` | `HangingChain.link_model` (home waters' chain, the Grave's three) | scaled by `link_length` | none (the chain starts at the mooring's `ChainEye`) | mooring | 15 |
| Rope coil | `rope_coil/model/model.glb` | `scenes/props/home/rope_coil.tscn` (also in the rowboat's `Gear`) | 0.76 x 0.2 x 0.89 | none | rowboat, jetty, deck, buoy | 15 |
| Oil can | `oil_can/model/model.glb` | `scenes/props/home/oil_can.tscn` (also in the rowboat's `Gear`) | 0.35 x 0.3 x 0.13 | none | rowboat, jetty, deck | 15 |
| Boathook | `boathook/model/model.glb` | `scenes/props/home/boathook.tscn` (also in the rowboat's `Gear`) | 2.0 long | none | rowboat, jetty | 15 |
| Buoy | `buoy/model/model.glb` | not placed yet: it goes in `scenes/props/home/buoy.tscn` after #246 merges | 0.53 x 0.95 x 0.54 at one metre (fit by height, about 3.9 x 7 x 4) | the mounting plate for `Lamp`, the ladder up one leg (`LadderSpot`/`ClimbTop`), two lifting eyes for the chain | buoy lamp (not made), chain link | 15 |
| Cliff piece | `cliff_a/model/model.glb` | `scenes/props/home/island/cliff_a.tscn` | 8 x 6 x 4 | none | cliff corner, boulders | 15 |
| Cliff corner | `cliff_corner/model/model.glb` | `scenes/props/home/island/cliff_corner.tscn` | 6 x 9 x 6 | none | cliff piece | 15 |
| Boulders | `boulders/model/model.glb` | `scenes/props/home/island/boulders.tscn` | 4.5 x 2.25 x 5 (a pair) | none | cliffs | 15 |
| Wind-bent tree | `tree_windbent/model/model.glb` | `scenes/props/home/island/tree_windbent.tscn` | 8.8 x 6 x 6.3 (its crown leans towards -X) | none | | 15 |
| ~~Heather~~ (dropped) | `heather/model/model.glb` (kept in the art repo, unused) | none | 1.2 x 0.45 x 1.1 | none | | 15 |

The last five are the home island's landscape kit, made for the terrain work to place (the scenes aren't in the game yet; `scenes/props/home/island/kit_gallery.tscn` lays them out in a row to check scale). Same recipe, 75 credits. Cliffs 8,000 triangles targeted (6,721 and 7,489 came back), boulders 4,000 (3,757), tree 6,000 (5,732), heather 2,000 (1,599). The face of each looks along +Z, with no rotation. The corner is stretched about 1.5 times taller than it was made, to the 9 m asked for. The tree comes with its grass mound and rock. The heather came out small, dark and spiky, so it was dropped from the kit: the island's heather will be a painted terrain texture or particles instead.

Notes:

- **Without the art**, each scene shows its greybox: the model nodes are `ThirdPartyModel`s whose `stand_ins` are the old shapes, and `HangingChain` keeps its torus links when `link_model`'s file isn't there. The attach-point markers are always there.
- **The chain link** is not a scene: `HangingChain.link_model` takes a `.glb`, scales it so its length is `link_length` and turns each link a quarter turn from the last. The link lies the way Meshy made it (length along Y, width along X, thickness along Z). It brings its own rust paint, so `iron` and `thickness` only dress the torus.
- **The lamp post** has no light of its own any more: the hanging `lantern.tscn` is its light (it flickers and swings).
- **The mooring's eye** is about 1.5 m across, and the great chain's links (7 m long) are far bigger than it. Seen from the island it reads fine, but if it looks wrong up close, make the eye bigger or the chain's links smaller.
- **The windows** have dark glass in every model; the glow is a see-through quad in the scene (`WindowUpper`, `WindowLower`, `BigWindow`) plus `WindowLight`.
- **Footings:** the cottages stand on a hillside, so each keeps a dark stone `Foundation` box under the model, down into the hill, as the old greybox body did.
- **Rowboat:** the greybox rower sits on the model's rowing thwart; the lantern hangs at the bow pole's ring, lower than the old greybox pole held it (the model's pole is shorter), and its `Voice` is 0.35 m above it.
- **Loose gear (second batch, 60 credits for the four):** the rope coil and oil can lie on the rowboat's floor in the bow and the boathook rests on the thwarts along the starboard side, all under the rowboat's `Gear` node (a test checks none overlaps the rower or another). Each is its own prop scene with a greybox stand-in, so they can go on the jetty or the deck too (not placed there yet).
- **The buoy** model is made and saved (`buoy/model/model.glb`, 9,679 triangles) but **not swapped into `buoy.tscn`**: PR #246 is reworking that scene (lamp node, interaction markers, ladder), so the swap waits for it. Its proportions are taller and narrower than the 5 x 7 x 5 brief (0.53 : 0.95 : 0.54), so fit it by height and check the legs against #246's markers.
- **Still to make:** the buoy's caged lamp.

## The kids, made whole (#278)

The boy and girl (about 11, rigged at 1.45 m) were first dressed in separate fitted layers (shirt, trousers, boots). Fitted layers never sat right on a kid's body: they crumpled, poked through each other and showed holes. **Whole clothed models beat fitted layers for Meshy.** Each kid's everyday outfit is now one model made from a turnaround picture of the kid already dressed (`kid_boy_everyday`, `kid_girl_everyday`): image-to-3D with smart topology (`meshy-t2.5`, 12,000 triangles), `meshy-n1` at 2K, A-pose (15 credits), then a rig at 1.45 m (5). It shares the body's Meshy rig, retargeted on import with `tools/meshy/retarget_import.py meshy`, so the same clips play. `CharacterOutfit.model` points at it; the layers stay as the fallback when the art is missing. The sea coat is still layers (known issue: dark holes in the coat).

## Meshy motion clips, and the Animation Lab (#286)

**History: don't buy more of these.** New movement is made with Kimodo ([kimodo.md](kimodo.md)) or in Blender. This is how the ones we have were made, and how to rebuild them.

Meshy's text-to-motion makes a clip from a sentence, in two modes: **prime** (an FBX on an SMPL-style skeleton: `Pelvis`, `Spine1..3`, `L_Collar`, `L_Shoulder`, `L_Hip`...) and **swift** (a BVH on a Mixamo-style one: `Hips`, `Spine1`, `Chest`, `LeftArm`, `LeftLeg` for the thigh...). To put one on the kids:

1. Turn it into a GLB with Blender (Blender 4.4 is installed; it keeps just the skeleton and the clip, in metres, and stands a prime skeleton's rest pose on the ground, since its hip positions are measured from the ground and Godot scales them by the rest hips' height):
   `blender --background --python tools/meshy/motion_to_glb.py -- IN.fbx|IN.bvh assets/third_party/meshy/motion_tests/R1_prime.glb`
2. Import it once: `godot_console.exe --headless --path . --import`.
3. Set its retargeting: `python tools/meshy/retarget_import.py motion_smpl --moves-only R1_prime.glb` (`motion_bvh` for a swift one), run in that folder, then import again.
4. Open `scenes/tools/animation_lab.tscn`: the clip is in every kid's list, marked +. Back up the art repo as the rules say (`assets/third_party/`, commit with `Adam-Higginson/salt-and-ember#286`).

**The rowing stroke (#291).** `tools/anim/prep_rowing_clip.py` makes `R2_stroke` from R2 prime's FBX in place of step 1: one looping relaxed stroke (2.7 s, drive 1 : recovery 2), the finish layback tamed, the hands put on an oar's path and the feet pinned, plus `R2_stroke.json` beside it (`blade_in`, `blade_out`, the oar's swing and the hands' heights). Its header says how each step works; then steps 2 to 4 as above:
   `blender --background --python tools/anim/prep_rowing_clip.py -- path/to/R2_prime/motion.fbx assets/third_party/meshy/motion_tests/R2_stroke.glb --sweep=20 --hand-height=0.354 --oarlock-side=1.062 --inboard=0.74`

   The last four put the wrists on the rowboat's real handle path, in the take's own metres (the kids are 0.565 of its size): the oars sweep 20 degrees, the hands ride 0.354 m above the seat on the recovery, and each handle turns about an oarlock 1.062 m out from the seat with the hand 0.74 m in from it. Without them the take's hands sit in the lap, 30 cm under the handles. Change the boat (its oarlocks, the grips, the seat in `rowboat.tscn`) and these change with it. Then make the game's copy of the timing: `python tools/anim/stroke_data.py assets/third_party/meshy/motion_tests/R2_stroke.json data/rowing/relaxed_stroke.tres` (committed, so the boat rows the same without the art).

The Lab itself (`scripts/art/animation_lab.gd`) is for judging: kid, clip, play, scrub, speed, orbit camera (plus the rowing game camera), props (rowboat with oars, chopping board and knife, pot and spoon), hand IK on or off, and the game's code-driven rowing beside the clip. Contact sheets: `tools/capture/lab_sheet.sh --sheet=C:/path/s.png --clip=R1_swift --prop=rowboat`. Video: Godot's Movie Maker (see the Lab scene's description for the command).

## The home island's islanders (#296)

The fisherman, gardener and bell-ringer (`assets/third_party/meshy/fisherman`, `gardener`, `bell_ringer`), made like the kids (#278): a three-quarter A-pose concept picture drawn in ChatGPT (free; the head turned the same way as the body), image-to-3D with smart topology (`meshy-t2.5`, 12,000 triangles, `meshy-n1` 2K, A-pose; 15 credits each), a rig (5 each, at 1.65, 1.65 and 1.8 m), and library clips bought in one animate task each (3 credits a clip): an idle, two talks and an errand clip (the fisherman's and gardener's bend-and-pick-up); the bell-ringer has idle and two talks. 33 credits for clips; 93 in all, and 0 for the pictures. The library has nothing for mending nets or pulling a bell rope (a text-to-motion clip, about 10 credits each, is needed). The bell-ringer's `Pull_Rope` (#426) is one: prime, 3 s, from a prompt that names the body (see the `animation-artist` skill), made through `tools/character/clip.py`; the tower has no rope for his hands yet.

- **The bell-ringer's idle (#318):** his first, `Idle_02`, barely moves and holds the arms stiffly out, so he looked stuck in his rest pose. He now idles with the library's plain `Idle` (action 0, 3 credits), bought alone on his rig into `bell_ringer/idle/animation_glb.glb`. A clip file fresh from Meshy plays but moves nothing until it's retargeted like the others (`retarget_import.py meshy --moves-only`, then import): its tracks name `Skeleton3D`, the game's skeletons are `GeneralSkeleton`.
- **Retargeted on import** (`retarget_import.py meshy`; the clip files with `--moves-only`), so the kids' free `meshy_walk.glb` plays on them too.
- **In game:** each `Islander` in `home_islanders.tscn` has its model's `path` set and an `Animator` whose `borrowed` clips are `file.glb#ClipName`: `CrewAnimator` takes the named clip out of the file (without the `#`, still the first). With no art they stay the greybox.
- Scale 1 and the islander scene's 180 degree turn were right as made; no `fit_size`.
