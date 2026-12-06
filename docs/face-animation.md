# Faces that move (#409, a proof of concept)

The twins' Meshy faces are paint on a smooth shell: no eyelids, no mouth, nothing to rig. This is an experiment in letting Claude give such a face a blink, a gaze and expressions by itself, judging its own renders as it goes. It is a prototype: the game doesn't use it yet. Only the demo scene does.

## What it is

The face is animated **as paint**, not as geometry.

- A copy of the character's model gets a second set of UVs on its face triangles, and a **face plate**: a 1024 px picture of the face's paint seen flat from straight in front.
- The stylised character shader redraws the face from the plate. Expressions are soft **pushes** that slide the paint (a mouth corner up, a brow's inner end up). The eyes are layered: clean whites, an iris that slides to look, an upper lid that carries the lash down and stretches the skin above it after, and a lower lid that rises in a smile.
- `FaceRig` (a node) works out the numbers each frame: blinks, where the eyes look, each expression's weight easing in and out. Expressions add up, so a smile, a blink and a look can all be on at once.
- With nothing asked of it the face is the original paint, untouched.

| Piece | Where |
| --- | --- |
| Makes the model copy and the plate (Blender) | `tools/anim/face/build_face.py` |
| Finds the eyes, previews poses, writes the spec | `tools/anim/face/face_paint.py` |
| Import settings for the folder | `tools/anim/face/set_imports.py` |
| What Claude authored per character | `tools/anim/face/specs/<name>/` (`expressions.json`, `poses.json`, `landmarks.json`) |
| The spec the game reads | `data/characters/faces/<name>.tres` (`FaceSpec`) |
| The runtime | `scripts/art/face_rig.gd`, `scripts/art/face_spec.gd`, the face block in `shaders/stylised_character.gdshader` |
| The demo | `scenes/tools/face_demo.tscn` |
| The art (private, gitignored) | `assets/third_party/meshy/<name>_face/`: `model.glb`, `plate.png`, `eyes.png`, `iris.png`, and `work/` (the editable `source.blend`, pictures of what was taken as face, the evidence) |

## Try it

Open `scenes/tools/face_demo.tscn` and press F6. `1` blinks, `2` smiles, `3` worries, `4` notices, the arrows move the eyes, `0` rests, `5` plays the short performance (she notices someone, looks, smiles, blinks, grows concerned), `C` steps the camera back (close-up, dialogue, gameplay), `O` swaps in the untouched original. Add `--boy` after `--` on the command line for her twin.

## Making it again

For `kid_girl` (the same for `kid_boy`). The face belongs to **the model the game draws**: the twins' everyday outfit is a whole model of its own, so that is the one to start from, not the bare body.

```
blender -b -P tools/anim/face/build_face.py -- assets/third_party/meshy/kid_girl_everyday/rig/rigged_character_fingers.glb assets/third_party/meshy/kid_girl_face
python tools/anim/face/face_paint.py find   assets/third_party/meshy/kid_girl_face tools/anim/face/specs/kid_girl
python tools/anim/face/face_paint.py sheet  assets/third_party/meshy/kid_girl_face tools/anim/face/specs/kid_girl out.png [--zoom]
python tools/anim/face/face_paint.py export assets/third_party/meshy/kid_girl_face tools/anim/face/specs/kid_girl data/characters/faces/kid_girl.tres
godot_console.exe --headless --path . --import
python tools/meshy/retarget_import.py meshy_fingers assets/third_party/meshy/kid_girl_face/model.glb
python tools/anim/face/set_imports.py assets/third_party/meshy/kid_girl_face
godot_console.exe --headless --path . --import
```

The retargeting line is needed once, the first time the folder is imported: it gives the copy the bone map every Meshy rig here has.

Then look at it in the game's rendering (a window is needed: `--headless` draws nothing):

```
godot_console.exe --path . --quit-after 4000 res://scenes/tools/face_demo.tscn -- --shots=<folder outside the repo>
godot_console.exe --path . --quit-after 1100 --write-movie <folder>/f.png --fixed-fps 30 res://scenes/tools/face_demo.tscn -- --perform --view=close
```

`--shots` saves every pose at three distances, front and three-quarter, beside the untouched original. `--write-movie` saves the performance as frames.

Blender 4.4 and Python with numpy and Pillow. Nothing paid, no plugins, no project settings changed.

## What Claude judged and changed

The loop was: render, look, say what is wrong, change one thing, render again. Rounds 1 to 6 were on the flat preview, the rest in the game.

| Round | What looked wrong | What changed | Better? |
| --- | --- | --- | --- |
| 1 | Plate unrolled round the head: eyeballs seen side-on, irises folded | Plate projected straight on | Yes |
| 2 | Eyeballs missing from the face, hair counted as face | Loose mesh pieces: a mirrored round pair is the eyes, other loose pieces are hair | Yes |
| 3 | Shut lid a streaky smear of stretched pixels | Lid filled with its own colour | Partly (see 10) |
| 4 | Blocky leftovers where the iris was painted out; iris cut off flat by the lash | Whites refilled in their usual colour; iris completed as a round | Yes |
| 5 | Hard edges and flares at the eye corners | Lids ease off past the corners | Yes |
| 6 | Shut lash line ragged | Lash top and bottom found per column and smoothed | Yes |
| 7 | **In the game nothing moved at all** | Two bugs. "Not face" was written as UV (0,0) in Blender, which is (0,1) in the game. And the face had been built on the bare body, while the game draws the everyday outfit's own model: a different mesh and a different painted face | Yes. Rounds 1 to 6 had been judged on a face the game never shows; everything after `build_face` was redone |
| 8 | Eye finder missed the pupil on the real face (teal iris, black pupil) | Dark-and-cold counts as iris; the lash is dark and warm | Yes |
| 9 | Shut eye a flat box with a hard outline, torn where the lash line jumped | Median then smoothing on the lash curves | Tears gone, box not |
| 10 | Still a pasted-on patch | Dropped painting a lid. The lid is now the skin above the lash stretched down after it, the face's own paint | Yes: the biggest single gain |
| 11 | Dark streaks where lash tails were caught in the stretch | Much-darker paint in the stretch turns to the lid's colour | Mostly; faint creases remain on one eye up close |
| 12 | Photographs of "look right" showed shut eyes | A big change of gaze brings a blink, as intended, but not when blinking is off | Yes |
| 13 | Worry and notice too faint to read at dialogue distance | Brow pushes moved onto the real brows and made larger | Yes |
| 14 | Performance unreadable: the idle clip looks about by itself and fought the acting; holding the body still made the head-look pile up | Camera a little to the visitor's side; the acting starts once the idle's look-about has passed | Yes |
| 15 | Boy: the "eyeballs" picked were his lash shells, his real eyes left out | The biggest mirrored pair is the eyes; little shells over them are face too | Yes, he works. His blink is rougher than hers |

How good the judging was, honestly: it caught every visible fault it was shown, and choosing to stop painting a lid (round 10) was a judgement, not a tweak. Its weak point was round 7: six rounds were spent polishing a preview before checking that the game drew the same face. Check in the real renderer first.

## What was checked

- **Neutral is unchanged.** The living face at rest against the untouched model, same pose: at most 23 of 1.17 million pixels differ by more than 8/255 (close-up), 4 at dialogue distance, 3 at gameplay distance.
- **Other characters are unchanged.** The face block is behind `face_on`, off by default. The untouched model drawn with the old shader and the new differs by no more than two runs of the same shader differ from each other (a few hundred edge pixels of animation timing).
- **From an angle**: no seams, no lighting change, proportions the same (the three-quarter sheets).
- **Together**: smile + half blink + look, and worry + look, hold up at dialogue and gameplay distance. Zoomed right in, small flaws show: a faint outline where the lid's stretch starts, a nick in the iris's top edge when it looks far aside.
- **Body animation**: `tools/meshy/compare_glb.py` on each copy against its source: the same joints, triangles, texture (same md5) and clip, with one UV set added. The idle, the head-look and the outfit all still work on the copy.
- The evidence is in `assets/third_party/meshy/kid_girl_face/work/evidence/` (and `kid_boy_face`): contact sheets at three distances, front and angle, and the performance as GIFs and filmstrips.

## What was investigated and not used

- **Geometry blend shapes.** Not built. The face shell has no eyelid or lip edges to move: a shape could only bulge the surface under paint that stays still, which is why paint was moved instead. Worth revisiting only for the jaw, if the mouth ever needs to open.
- **Swapped textures** (a drawn set of mouths and eyes). Would work with this same plate and would give open mouths and shut-eye shapes paint-pushing can't, but each needs drawing or generating. The natural next step for speech.
- **Faceit and other auto riggers**: assume a real face topology; cost money. **Audio2Face**: speech only. **Cartwheel, Meshy animation**: bodies only. **Blender MCP**: not needed, headless scripts were enough. (Prices and features from a quick search, not checked in depth.)

## Known limits

- One face per model. Each outfit that is a model of its own needs its own build (about a minute, plus looking at it).
- The mouth cannot open. No speech.
- The eye whites on these models are angular: that is the model's own paint, visible in the original too.
- Up close, faint creases show on the girl's shut right lid; the boy's lash line is jagged when shut and his whites ragged when he looks far aside.
- The eye finder expects blue or teal irises on warm skin.
- Not wired into the game: `CharacterModel` knows nothing of it. The demo swaps the outfit's model by hand.

## Could this be a skill?

Yes, and a small one: the recipe above plus the rule "judge in the game's renderer, at three distances, against the original". What a person gives is direction ("she should look worried, not frightened"); what comes back is an `expressions.json`, a contact sheet and a clip. It should stay a recipe and three scripts until the game uses faces for real.
