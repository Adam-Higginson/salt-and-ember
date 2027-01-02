# Making a character

How a person in the game gets a body that walks and a face that blinks, looks
about and shows moods. One command builds a character from a small settings
file (its **recipe**). The `character-artist` skill is the step-by-step for
Claude; this page is the reference.

## The idea

- The **body** is a whole Meshy character: clothes, hair and all, painted in
  our style, already rigged.
- The **face** is an exported VRoid head (a `.vrm` file) with 57 blend shapes
  (`Fcl_*`): a blend shape is a second position stored for every point of the
  face, and sliding it from 0 to 1 moves the face there (a blink, a smile).
- The build cuts the body's old painted face away, tucks the VRoid head in
  under the hair and into the collar, and repaints its skin to match. Nothing
  is welded: the neck hides in the clothes.
- A bearded body keeps its lower face just as it was painted, from the top of
  the moustache down: moustache, lip, beard. The new face shows above it (eyes,
  brows, nose, cheeks) and its mouth works unseen behind. The build finds a
  beard by itself and says so.
- Only paint of the body's own skin colour is cut away. A beard, a moustache,
  grey hair, a hat or a scarf is not skin, so it stays, and the new face sits
  behind it.
- `ShapeFace` (`scripts/art/shape_face.gd`) moves the face in the game.

VRoid Studio is never run by the build. A new face starts from a starter face
in `assets/third_party/characters/faces/` (`child_boy`, `child_girl`, `man`, `old_man`).
A face none of them suits is made by hand in VRoid Studio and exported as VRM;
`tools/vroid/drive.py` can do that by script, but nothing depends on it.

## The recipe

`data/characters/recipes/<name>.json`:

| Field | What it is |
|---|---|
| `name` | The file's own name: lower-case letters, digits, underscores. |
| `brief` | Who this is and what they should look like, in a sentence or two. |
| `reference` | The concept picture, if there is one. |
| `person` | The `data/people/<person>.tres` this is the look of, if any. Identity lives there; the model can change without touching dialogue or quests. |
| `technique` | `tucked_head`, the only one so far. |
| `body` | The rigged Meshy `.glb`. |
| `face` | The exported `.vrm`. |
| `options` | The build numbers below. Leave one out to leave it off. |
| `notes` | Why the numbers are what they are; decisions the user made. |

### Options

| Option | Numbers | What it does | Usual |
|---|---|---|---|
| `fit` | 1 | Head size on top of the measured fit. | 1.22 for a child, 1.0 for an adult |
| `move` | x, y, z | Nudge the head, in metres (y back, z up). | `[0, 0.004, -0.012]` for the twins |
| `tone` | 0–1 | Tint the face to the body's own skin. | 0.8–1 when the face and hands differ |
| `blush` | 0–1 | Rosy cheeks and a touch on the nose. | 0.3–0.5 |
| `chin` | 0–1.5 | Stretch the lower face down to the body's own chin. | 1 for an adult |
| `nose` | out, down | Push the nose tip out and down, in metres. | `[0.004, 0.005]` for a strong nose |
| `brows` | 0–2 | Paint thick soft brows into the skin (they still move). | 1.3 for heavy brows |
| `brow` | down, level | Keep VRoid's thin brows, lowered and levelled. | `[0.012, 0.6]` for a child |
| `iris` | scale, down | Bigger irises, lower in the eye. | `[1.25, 0.003]` for an adult |
| `lines` | 0–2 | Eye bags and the folds round the mouth. | 1 for middle age |
| `eyes` | x, z | Where the body's eyes are, if the build can't find them: metres from the centre line to one eye, then height. Read them off the `measure` picture. | only when `measure` says they weren't found, or its rings are off the eyes |
| `face_window` | Half-width, forehead height, jaw drop, depth behind the eyes, all in metres | Optional. Use the measurement grid when curls disappear or painted features remain. The window width sets the base face width before `fit`. |
| `beard_drop` | Distance down from the eyes to the top of the moustache in metres | Optional. Keeps the original lower face when automatic detection misses a beard. This hides mouth movement. |
| `neck_join` | Distance below the head bone in metres | Optional. Start at 0.014 for an open collar. Protects the original neck and shoulders, and tapers the replacement inside. Check from below and during a turn. |
| `neck`, `reach`, `round` | | Neck length, how far the cut reaches, a rounder jaw. | leave out |

Use `brows` or `brow`, not both.

Leave both boundaries out for automatic fitting. For a manual cut, read the distances
from the midpoint between the eyes. For example, `"face_window": [0.09, 0.05, 0.12, 0.08]`
clears a front patch 18 cm wide, from 5 cm above the eyes to 12 cm below, reaching
8 cm behind them. Check the profile and underside in `join.png` for cuts into hair
or ears. Compare the blink and speech poses for a second set of eyes or lips even
when the automated checks pass. A beard boundary takes priority over that patch.

## The commands

Run from the repo root in Git Bash.

```
python tools/character/character.py check NAME      # is the recipe fit to build?
python tools/character/character.py measure NAME    # where are the body's eyes? draws a grid picture
python tools/character/character.py build NAME      # make a candidate, checked and photographed
python tools/character/character.py shots NAME [N]  # photograph a candidate again
python tools/character/character.py list            # who has which candidates
python tools/character/character.py approve NAME N  # make candidate N the approved character
python tools/character/character.py status NAME     # everything the Cast browser shows, as JSON (read-only)
```

`measure` takes about a minute. It writes
`assets/third_party/characters/NAME/measure/measure.png`: the body's face from
the front, red lines every 10 cm of height and blue every 5 cm across, each
labelled in metres, with a green ring where the build finds each eye. Run it
before the first build of a new body and look at the picture. Rings on the eyes:
nothing to do. No rings, or rings on the brows or cheeks: read the eyes off the
grid and give them as `"eyes": [x, z]`.

A build takes about four minutes. It:

1. checks the recipe, Blender (4.4), Godot (4.7) and that the art is there;
2. does nothing if a candidate was already built from exactly this recipe,
   body, face and tool (`--force` builds anyway);
3. makes the next numbered candidate, imports it and hangs it on the game's
   skeleton names;
4. photographs it beside the untouched original in the game;
5. prints its checks, each failure with the option that fixes it. One of them
   compares photographs, taken from the same spot for both: how much of the
   original's hair, hat, beard and clothes round the face still looks the same.
   A head at the wrong height or size, a skull showing through a cap, or a lost
   beard changes too much and the build says so.

**Passing checks means the character holds together, not that it looks like the
person.** Likeness is judged on `look.png`, by you and then by the user.

A candidate that fails a check is kept to look at but cannot be approved.

### Where things go

```
assets/third_party/characters/<name>/     (private art repo, never committed here)
  original/           the untouched body, for comparison
  candidates/001/     model.glb, recipe.json (as built), head.json, checks.json,
                      build.json, work/source.blend, evidence/*.png
  approved/           a copy of the approved candidate, and approved.json
  history.json        every approval, oldest first (never replaced; see "Approving")
  candidates/001/feedback.md   the user's notes on that candidate (see "Feedback")
data/characters/cast/<name>.tres          the game's handle on the approved character
```

The painted brows (`brows`) take the colour of the body's own brows.

`evidence/` holds four sheets: `look` (original beside candidate, close, at
talking distance and at play distance), `join` (profile, under the chin,
behind, head turned), `faces` (each mood, blink, mouth shapes) and `motion`
(idle, walk and the eyes looking each way).

### Approving

`approve` copies a candidate to `approved/` and writes the cast file the first
time. **It refuses to replace an approved character** unless run with
`--replace`, and that needs the user's explicit say-so in the conversation.
After approving, back the character's folder up to the private art repo
(`art-assets` skill) and commit the cast file.

- `approve --expect=REVISION` approves only if the candidate's `model.glb` is still exactly that
  revision (the start of its hash, printed by `status`). The Cast browser always passes the one the
  user was looking at, so a candidate rebuilt behind their back is refused.
- A candidate that is incomplete or failed its checks is refused, by `blocked_reason` in
  `character.py`: the one place that decides, which `status` also asks for the browser.
- The old approved copy is set aside and put back on **any** failure (a failed import, a full disk,
  a killed run: the next `approve` restores it first). The cast file and its `whole` path
  (`.../approved/model.glb`) never change, so scenes keep working when the revision does.
- Each success appends `{candidate, approved, replaced, revision}` to `history.json`, beside
  `approved/` so replacing never loses it. The candidates are kept, so an earlier approved version
  can be looked at again from the browser's History. A character approved before the history
  existed has its one entry read from `approved.json`.
- The rules are tested without Blender or art: `python tools/character/test_approve.py` (CI runs it).

### Feedback

The user writes notes on a candidate in the Cast browser (World > Cast): a plain file,
`candidates/NNN/feedback.md`, beside the candidate. **Read it before making the next candidate**
(`status NAME` shows it too): it says what to change, in the user's words. Change the recipe for it,
build, and say in the recipe's `notes` which feedback you acted on. Don't edit or delete the file: it
is the user's; they can clear it.

### Three different things

The Cast browser keeps these apart, and so should you:

1. **Approval**: the user's decision on the look. `approve`.
2. **Backing up**: the art reaches the private art repo (`art-assets` skill). Nothing in Godot pushes
   it: the browser only shows whether Studio sees unbacked art. Claude does it.
3. **In the game**: the game loads `approved/` through the cast file, so approving over an existing
   character is what changes the game. The browser asks the user in a dialog before it passes
   `--replace`.

## Faults and fixes

| What you see | Cause | Fix |
|---|---|---|
| Neck looks long | The face is short, so its chin sits above the body's own | `"chin": 1` (the build warns of this) |
| Skull pokes through the hair | Head too big | Lower `fit` by 0.1 |
| Hair floats off the head, gap at the temples | Head too small | Raise `fit` by 0.05 |
| Face paler or darker than the hands | VRoid's skin colour | `"tone": 1` |
| Brows thin and high on an adult | VRoid's inked brows | `"brows": 1.3`, and drop `brow` |
| Brows jagged or cropped | Thick brows drawn on VRoid's thin brow strip | Use `brows`, not `brow` with a third number |
| Eyes look rolled up, white under the iris | Small irises seen from above | `"iris": [1.25, 0.003]` |
| An adult looks like a teenager | Smooth skin | `"lines": 1`, `chin`, `brows` |
| Nose too small or snub | VRoid's nose | `"nose": [0.004, 0.005]` |
| Flat, doll-like cheeks | No blush | `"blush": 0.3` |
| "The body's eyes were not found" | Unusual painted eyes | Run `measure`, read the eyes off its picture, give `"eyes": [x, z]` |
| Whole head too high or low; skull through a hat; chin far from the body's own | The eyes were given or found in the wrong place | Run `measure`; correct `eyes` to what the picture shows |
| "keeps N% of the original's hair, hat and clothes round the face" warns or fails | What was round the old face has changed | Look at `look.png`. Wrong height: `measure` and `eyes`. Too small or big: `fit`. A beard, hat or hair gone: tell the user (a tool fix) |
| Head too small on a body with sideburns or a low fringe | Hair hides the sides of the face, so it measures narrow | The build sizes by the eyes' spacing instead and says so ("sized by"); nudge with `fit` |
| Skull shows through a cap or flat hair | VRoid's skull is big for its face | The build draws it back inside the hat, front, top and back. If some still shows, lower `fit` by 0.05 |
| A hole in a collar, hood or shoulder | Cloth near the neck of the skin's own colour was taken for skin | Below the head only the neck itself is taken. If a hole still shows, tell the user (a tool fix) |
| A strip of scalp shows under a hat's front edge | The new forehead stands in front of the hat | The build sets the head back to the hat's edge and says by how much ("the head sits N mm back"). If a strip still shows, `"move": [0, 0.01, 0]` |
| A bearded character's mouth never moves | The body's own moustache, lip and beard are kept in front of the new face | Nothing: that is how a bearded character works. His eyes and brows carry the moods |
| The new chin or lip pokes through a kept beard on a mouth shape | The mouth opens further than the beard allows | Tell the user (a tool fix) |
| "moves photographed: 0 of 4" | The photograph run ended early | Run `shots NAME N` again before anything else |
| An old face still looks young | A young starter face | Use the `old_man` face, with `"lines"` up to 2 and `brows`. Try `lines` once: if he is still too young, the face file is the limit: stop and tell the user |
| Eyes the wrong colour or shape | They are the face file's | No option changes them: pick another starter face, or tell the user a new one is needed |
| Pale gap between collar and neck | The neck stops short | Raise `neck` to 0.08 |
| A dark blot under the chin, or holes in a scarf | Paint near the old chin misread | Tell the user; this is a tool fix, not a number |

### Blinks that scowl, and mouths that tear (#1006)
Look at a new face half shut, shut and speaking, close up. Then ask the numbers:

```
python tools/character/face_shapes.py check NAME [NAME ...]
python tools/character/face_shapes.py mend NAME OUT.glb [--lash=MM --brow=MM]
```

- `check` finds a blink that drags the eyebrows down, a shape with points missing (Godot
  ignores it without a word, which is why Vale never blinked) and a mouth's inside thrown forward.
- `mend` refuses a file that is already there, under any name. It finds the lash and the brow in the paint.
  Pale brows or a heavy lash can fool it: give both heights, in millimetres above the middle of
  the eye (Vale needed 5 and 11, Fern 15 and 25).
- **Numbers don't pass a face.** `check` has called a smeared lid sound: photograph it.

## Animating a character (#426)

A new body clip for an approved character (the bell ringer pulling his rope, the fisherman mending nets) goes through `tools/character/clip.py`, the same way a body goes through `character.py`: a numbered candidate, checks, a sheet to look at, then approval. The step-by-step is the `animation-artist` skill. It is a sibling of `character.py` and uses its helpers (paths, hashing, `Stop`), because a clip belongs to an approved character and shares its store and its cast file.

- `clip.py add NAME CLIP SOURCE [--take=ANIM] [--kind=KIND] [--travels]` makes `assets/third_party/characters/NAME/clips/candidates/NNN/`: `clip.glb` (retargeted onto the game's skeleton and imported), `parts.tres` (the cast file with the clip added, so the character can be watched with it), `checks.json`, `source.json`, `evidence/sheet.png` (the character at eight moments across the clip). SOURCE is the `.glb` that `tools/kimodo/moves.py fit` made for this person (`--kind=motion_bvh`; see [kimodo.md](kimodo.md)) or one made in Blender on a Meshy rig (kind `meshy`, the default). It still reads the Meshy motion files we have (`.fbx` from prime mode, `.bvh` from swift), but we don't buy those any more, and a Kimodo `.bvh` must go through `fit` first. CLIP is the name the game will ask for: letters, digits and underscores.
- `clip.py list NAME`, then `clip.py watch NAME NNN`: opens the character in the Cast inspector with the candidate in the Move row (every clip from a `clips/` folder is listed there, candidate or approved), already playing. Close it with the Close button.
- `clip.py approve NAME NNN [--expect=REVISION] [--replace]` copies the clip to `clips/approved/CLIP.glb`, imports it, and lists it in `data/characters/cast/NAME.tres` (`whole_clips`, and `whole_clip_names` for its name inside the file). The cast file is the only committed change: commit it, and back the art up. It refuses a candidate that failed its checks or is missing its files, and one made on a character that has since been replaced (add it again). A clip that is already in the cast file, bought or approved, is replaced only with `--replace`, the user's say-so. If anything fails, the clips and the cast file are as they were. It never touches the approved model. Nothing changes in the game until a scene's Routine or `Animator` asks for the new clip name.

### What the checks mean
Measured in Godot on the real character (`scripts/art/clip_check.gd`), so they hold on this skeleton, not just in the file.

| Check | Fails or warns when | Fix |
|---|---|---|
| tracks drive the skeleton's bones | fewer than 10 do (fail) | The file was not retargeted, or the `--kind` is wrong for its skeleton. A fresh Meshy file plays but moves nothing until retargeted. |
| it moves the body | hips, hands, feet and head move less than 2 cm (fail) | Same: not retargeted. |
| length | under 0.4 s or over 30 s (warn) | The source is a fragment or several takes. |
| first and last pose | more than 5 cm apart in a clip that loops (warn) | It jumps where it goes round. Trim, or name it so it plays once (below). |
| planted feet slide | planted feet travel more than 5 cm along the floor in a standing clip (warn) | Feet skate. Look at the sheet; fix in Blender or pick another take. `--travels` marks a walk, which may move. |
| the file's clips | several clips and no `--take` (fail), or `--take` names none | `--take=NAME`, one of the names it lists. |

Since #1006 `add` also runs `tools/anim/motion.py` on the candidate: every joint, on every frame. A joint that jumps in a single frame **fails** it; stiffness, skating and folded wrists warn. `--jump-ok="why"` lets through a jump that is meant and keeps the reason; `--still-ok="why"` does it for a clip that only breathes. What each one means is in the `animation-artist` skill, and the bar for the acting itself is `believable.md` beside it.

### Faults the checks cannot see
- **Loops and once-only:** the game loops every body clip unless its name starts with one of `CharacterModel.ONCE_CLIPS` (`Sword_Regular`, `Sword_Heavy`, `Roll`, `Jump`, `NinjaJump`). A rope pull that should play once and stop is not one of them: the Routine or Animator that plays it decides (`CharacterModel.direct(clip, &"")` plays once), or the clip loops by design.
- **Hands do not meet the prop:** the clip is lined up by eye. Look at the sheet, then in the game, at the rope or net; the tools do not do hand IK to a prop.
- **Sliding when the character is placed:** a clip plays where the character stands; hips that start off-centre are moved back, but a clip that walks away does not.
- **Wrong take:** a library file holding several clips plays the first when no `--take` is given. The tool refuses to guess when there is more than one.
- **A take has a different body proportion** from ours: the clip is retargeted, but a long reach on a small person looks wrong. Judge the sheet, not the numbers.

### Hands on somebody's own clothes (#1068)
A hand laid by the bones alone sinks into thick trousers, or floats off thin ones. For the twins on the bench, `tools/anim/skin_dump.gd` writes down each twin's skin as the game poses it, `tools/anim/lap_solve.py` rests the hands on top of it, `tools/anim/lap_fit.py` writes that into the clips in Blender (only the arms and fingers change), and `tools/anim/lap_room.py` says how deep or how far off the hands are on every frame. The commands are at the top of `lap_fit.py`. Run them again if a twin's model, outfit or seated clips change.

## Hair that moves (#710)

A whole character's hair is part of its one body mesh, with no bones of its own, so out of the box it follows the head like a helmet. A cast file can give it **locks**: `hair_chains` in `data/characters/cast/<name>.tres`, each a `HairChain`. As the character loads, each lock gets a short chain of bones under the head (`HairRig`), the hair around it is handed over to them, and a Godot spring bone simulator (`HairSprings`) swings them: the hair lags as the character runs and turns, springs back, and leans in the wind. The approved model file is never touched.

- **A lock** is a line, `from` (where it leaves the scalp) to `to` (its tip), in the model's own rest coordinates: metres, +Y up, +Z the face's front, +X the character's left (the same as `whole_loose_hair`). `joints` (2 to 8) is how many bones it bends at.
- **What it moves:** hair within `reach` of the line, fading out over the outer half, and only once it hangs clear of the skull: the hand-over fades in over `hang` past the ball `hair_skull_centre`/`hair_skull_radius`, so the roots stay put and a strand bends rather than tears. Only what follows the head moves, so a scarf or collar under a lock stays still. Two locks that meet share the hair between them.
- **How it swings:** `stiffness` (springs back harder), `drag` (settles sooner), `gravity` (hangs down as it swings). The skull is in the way, so hair can't swing into the head. `HairSprings` (a child of the skeleton) has the wind's push (`wind`), how much each lock's push wavers (`flutter`) and how much of the character's run the hair feels (`momentum`).
- **The wind:** each lock blows in gusts of its own, out of step with its neighbours, so the hair flickers strand by strand; one shared push only made the whole head of hair lean a few degrees and hold still, which nobody sees. Above the usual wind the hair feels only part of the extra (`GALE_SHARE`), so a gale tosses it without whipping it across the face.
- **Indoors:** under a roof (a `ShelterZone`, the same one that muffles the rain: the galley, the twins' kitchen, Nell's cottage) the wind eases out of anyone's hair over a second, player or not, and back on coming out; faded straight into a room, it's out at once. A new room needs a `ShelterZone` with a box covering everywhere people stand in it (`shelter_zone_test.gd` checks every mark in the rooms it lists).
- **Cover all of it:** hair no lock reaches doesn't move at all. Each twin has five hand-placed locks (fringe, sides, back, the curl) and twelve crown locks, one for each group of the rest of the hair, grouped by which way it points out from the skull.
- **Placing a lock:** paint which hair each lock takes, look at it from four sides, and move `from`/`to` until a lock takes a whole strand and nothing else. Look for white: hair no lock takes. Too wide a `reach` drags in its neighbours; too small a `hang` swings the roots off the scalp.
- **Wet (#747):** everyone carries their own wetness (`Soaking`, a child of the character: 0 dry to 1 soaked). It builds out in the rain, stops under a `ShelterZone`, and dries slowly, fastest beside a hearth (anything in the `hearths` group: Nell's hearth, the galley stove). It isn't saved. Soaked hair hangs heavier and settles sooner, and the wind moves it less (`HairSprings`, group "Wet": `wet_weight`, `wet_spring`, `wet_drag`, `wet_wind`). The character shader darkens soaked cloth from the shoulders down and wet hair most, gives hair a tighter, brighter highlight and a stronger rim, and leaves skin with only a sheen (`stylised_character.gdshader`, group "wet"). The live `storm {"soaked": 1}` drenches everyone at once, and `0` dries them. **Water they get into (#1210)** wets them from the feet up instead, to the highest it reached (`Soaking.waterline`, and `dipped` for how wet it has left them), and `Dripping` runs off that part. What the character shader doesn't draw (fur, animals) is darkened by `wet_overlay.gdshader` laid over it while wet.
- A pose held for a picture (`hold`) puts the hair at rest and holds it still; a film joined part way puts it back at rest so it isn't whipped across the jump, and so does a move of more than 0.75 m in one frame.

## Clothes over a sculpted body (#834)

A `CharacterOutfit` (`data/art/outfits/`) hides the body under it so nothing pokes through. On most
bodies the shader does that by bone. A sculpted body follows up to eight bones a point, more than the
shader is told of, so `ThirdPartyModel` draws a copy of it with the covered triangles left out.

- `long_sleeves` and `closed_top` cover the arms and trunk by bone.
- `covered_box` covers a region whatever its bones: a box round the body in its T-pose, in metres. Keep its bottom above the hem.

## Nell, modelled from code

Nell (`data/characters/cast/nell.tres`) is built by `tools/character/nell/`, not by a recipe: her body, face,
hair and each piece of clothing are Python scripts run in Blender 4.4. Her head and hair in the game are newer
(next section). She has finger
and eye bones, seven face shapes, and three outfits in `data/art/outfits/`: `nell_cardigan` (every day),
`nell_kitchen` and `nell_raincoat`.

- Build the parts, side by side if you like: `blender -b --factory-startup -P tools/character/nell/part.py --
  <part> <folder>`, for `head`, `hair`, `body`, `cardigan`, `kitchen`, `raincoat`, `trousers` and `boots`.
- Put her together: `blender -b --factory-startup -P tools/character/nell/assemble.py -- <folder>
  assets/third_party/characters/nell_rebuilt`, then let Godot import. This writes over her models.
- `whole_style` in `nell_before.tres` is her own painted style (`data/art/styles/nell.tres`). Her face picture is
  laid out differently, so the shared brush size drew bristles on her jaw. Empty uses the shared style.

Known faults: specks of skin show between her silver curls close to, and the apron and raincoat hems bend
sharply on a long stride.

## Nell's grandmother face (#1185)

Nell in the game (`data/characters/cast/nell.tres`) wears this head, hair, hoops and reading glasses since 1 January
2027. Her body, clothes, bones and clips are still the ones above. The Nell before her is
`data/characters/cast/nell_before.tres`: in the console, `look nell nell_before`, then load the scene again, shows her
(`look nell` puts today's back).

- **Her head** began as a painting, which Tripo made into one solid head. `tools/character/nell_soft/mould.py` lines our
  own moving face up with it, presses ours onto its surface, and takes its paint, its hair and its ears. So she has
  Tripo's likeness with our lids, mouth and looks.
- **What she is made from** is in the private art, `assets/third_party/tripo/nell_grandma_head/source/`: the painting,
  Tripo's head, our face before moulding (`face.blend`), the body and the glasses. `sculpt/` holds the scripts that made
  our face from `tools/character/nell_soft/head.py`.
- **Build her:** `blender -b --factory-startup -P tools/character/nell_soft/mould.py -- <source> <folder>`, then
  `blender -b --factory-startup -P tools/character/nell_soft/together.py -- <folder> assets/third_party/characters/nell_soft <source>`,
  with whole paths, and let Godot import.
- **Skin:** `gentle_skin` in a `CharacterStyle` names the materials whose light and shade follow the face's real shape,
  with a wide soft edge. Hers is `data/art/styles/nell_soft.tres`. Nobody else's style names any.
- **Talking:** `speaks_in_vowels` in a cast file rounds the mouth for "oh" and widens it for "ee"
  (`Fcl_MTH_O`, `Fcl_MTH_E`). The twins, the gardener and the bell ringer have shapes by those names that nobody
  has checked: photograph them before switching it on.
- **The game doesn't draw the backs of faces.** The lining of a mouth has to face into it, or the world shows through.

## Nell the otter, a candidate (#1146)

`data/characters/cast/nell_otter.tres` is Nell as an elderly otter in a headscarf, beside human Nell and
not in place of her. **Try her on:** in the console, `look nell nell_otter`, then load the scene again
(`look nell` puts human Nell back). She plays every clip human Nell does.

- **Her parts** are built by `tools/character/nell_otter/part.py` (`head`, `trim`, `scarf`, `limbs`, `dress`) and put
  together by `together.py`, the same way as human Nell's. The lids, lips and seven face shapes are human
  Nell's machinery with an otter's skull under it; her trousers, boots, kitchen clothes and raincoat are human Nell's own.
- **Fur, linen, eyes, whiskers and brass** come from `FurredStyle` (`data/art/styles/nell_otter.tres`), which
  picks a shader by the first word of a material's name (`Fur head`, `Cloth scarf`) and its maps by the second.
  Another furred person needs a model named this way and their own maps, and no new code.
- **The scarf's loose ends** hang on bones made with the model. A `HairChain` with `bones_called` swings them
  like hair: wind, shelter, wet and all. `hair_rests_on` in the cast file (or in an outfit, for a raincoat's hood)
  lists the balls that keep them out of the neck, shoulders and collar.
- **Ears and whiskers** move by `CreatureDetail`: the ears follow the mood, the whiskers trail a turning head.
  It also drops layers of the coat as the camera draws back.
- **Sleeves over fur:** an outfit's `sleeve_end` says how far along the arm its sleeves reach, so the fur lies flat
  and shaded inside them. A new outfit for her needs it, or fur stands out through the cloth.

## Jo, modelled from code

Jo (`data/characters/cast/jo.tres`), who keeps the general store, is made the same way by `tools/character/jo/`.
She has her own head, hair, body and shop clothes, and borrows Nell's hands and bones, so she takes the same
clips. `HomeWaters` puts her behind the counter.

- Build `head`, `hair`, `body`, `apron`, `trousers` and `shoes` with `tools/character/jo/part.py`, then
  `tools/character/jo/assemble.py -- <folder> assets/third_party/characters/jo`.
- `tools/character/jo/check.py -- assets/third_party/characters/jo <pictures> turn faces poses hands` photographs her.

Known faults: her apron's hem bends on a long stride, and her open mouth is slightly lopsided from the side.

## Known limits

- One technique. A creature, or a person whose head is hidden, needs another.
- Hair locks are only on the twins so far. A lock collides only with the skull, not the shoulders or a collar.
- The mouth does not yet move with speech, and cutscenes cannot yet set a mood.
- A change to any option rebuilds the whole head (about four minutes).
- Starter faces: a boy, a girl, a man and an old man. There is no woman's face
  yet. VRoid's sliders make no wrinkles: an old face gets only the eye bags and
  mouth folds that `lines` paints.
- The likeness check does not see the face itself (eyes, age): that is judged
  on `look.png`.
- A kept beard is rigid: it follows the head, not the jaw, and the painted mouth
  in it does not move. Speech and smiles won't show on a bearded character.
- The likeness check looks at the two close photographs. A fault seen only from
  the side or behind (a skull through the back of a hat) is for the eye, on
  `join.png`.
- Stubble, or a thin moustache that is only paint on the skin, goes with the
  old face. A beard or hair close to the skin's own colour (sandy, ginger on a
  tan) may be taken for skin and lost.
- No option sets eye colour: the eyes are the face file's.
- The scripts in `tools/vroid/lab/` are the investigation's own; use the
  commands above instead.
- Clips: `clip.py watch` opens the Cast inspector from the command line; the Cast page
  in World does not list candidate clips yet. A clip is judged on its numbers and a
  sheet, and lined up to a prop by eye. One clip is added at a time, and clips are not
  yet in the Cast page's approve button.
