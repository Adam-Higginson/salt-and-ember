# The character artist experiment (#409)

Can Claude make a character with a face that moves, largely on its own? This is the record of the first try: the boy twin, kept as he is, with a VRoid face in place of his painted one. It is an experiment: nothing in the game uses it, and no existing art was replaced.

## What it does
1. **VRoid Studio, driven by tool calls.** A copy of VRoid Studio (the "lab") is driven through froz3ncore's VRoid-Character-MCP: sliders, colours, review pictures, save, VRM export. No mouse or keyboard.
2. **Blender, no add-on.** A `.vrm` is a glTF file, so Blender reads it. The face keeps its 57 blend shapes (`Fcl_*`: joy, sorrow, angry, surprised, blink, the vowels).
3. **The graft.** The Meshy boy keeps his body, hair, ears and clothes. The front of his head (painted skin and eyeballs) is cut away and the VRoid face is fitted there, on the Head bone, with two new eye bones. The rim of the face is pressed on to the shape his head had, so the two meet.
4. **Godot.** Imported with the usual bone map, so every clip he had still plays. Photographed beside the current boy under one light and camera.

## Commands
Tool folder (outside the repo): `C:\Godot\vroidmcp\` holds `VRoid-MCP/` (pinned at commit `a7fe1d0945b4691727cfabd7c0915dbaac64025f`, its own Python environment), `lab-217/` (the lab copy of VRoid Studio 2.17.0) and `work/` (each batch and its answers).

- **Change the face in VRoid** (from `C:\Godot\vroidmcp\VRoid-MCP`):
  `./.venv/Scripts/python.exe <repo>/tools/vroid/drive.py --tool . --lab ../lab-217 --out ../work/<step> --model <file>.vroid ../work/<step>/batch.json`
  A batch is a list of tool calls: `set_face_params`, `set_body_params`, `set_parameters` (domain `colors`), `capture_review`, `save_as`, `export_vrm`. Without `--model` it starts from a fresh base (`--variant M00`).
- **Build the graft and bring it into the game:**
  `bash tools/vroid/graft.sh <meshy model.glb> <face.vrm> <name> [--fit 1.15,1.1,1.02] [--tuck 0.5] [--keep 0.05] [--edge 0.7,1.15] [--brow 1.8] [--blush 0.45] [--smooth 12]`
  Writes `assets/third_party/vroid/<name>/` with `graft.json` (how it was fitted, the Meshy skin's colour) and `work/source.blend`.
- **Photograph and lay out the sheets:**
  `REFERENCE=<concept picture> bash tools/vroid/compare.sh <folder outside the repo> kid_boy <name>`
  Three sheets: the look beside the current boy, the join (profile, under the chin, behind, head turned), and the faces (emotions, blink, vowels, gaze).
- **A whole VRoid character** (no graft): `blender -b -P tools/vroid/vrm_to_glb.py -- IN.vrm OUT_DIR`, then `python tools/meshy/retarget_import.py vroid OUT_DIR/model.glb`.

## The loop that worked
Change one thing in a batch, export, graft, shoot, read the sheets, write down what is wrong, repeat. Judge only the Godot sheets: VRoid's own review pictures flatter the face. Each face kept so far is `boy_01_shape` to `boy_04_brow` in the lab's `saves/`, copied with its batch into the art folder's `work/vroid/`.

## What was learnt
- **Measure eyes from the iris, not the eye bones.** VRoid's head-size slider grows the face mesh and leaves the eye bones behind; fitting by the bones made the face more than twice too big.
- **Take the Meshy skin's own colour** (`meshy_skin_colour` in `graft.json`) for VRoid's skin colour. Guessing came out pale and yellow.
- **VRoid's shared colours are written once:** face skin, not face and body both.
- **Eyebrows Length joins the brows** into one line well before its maximum.
- **VRoid's brows, lashes and eye highlights are see-through sheets.** The stylised shader now cuts them out (`cutout`) and gives them no outline.
- **VRoid marks the face skin see-through at its edges,** which cost it the game's dark outline. The graft makes it solid and fills the picture's faded border with skin colour.
- **Our shader draws brush strokes along a surface's texture layout.** VRoid lays the face out as seen from the front, so the sides get a sliver and the strokes smear into dark streaks by the jaw. The graft lays the skin out afresh, evenly, and redraws its picture (a bake). This took five wrong guesses (join, normals, texture border, scraps, shadows) before reading the shader: when shading looks wrong, read the shader first.
- **Blush, freckles and thicker brows are ours, painted by the graft** (`--blush`, `--brow`), not VRoid's.
- **The face's rim is pressed on to the Meshy head's shape** straight out from the head's middle, then smoothed; the Meshy ears and neck stay.
- **The Blender armature must be called "Armature"**, or the clips don't find the skeleton.

## Where it stands
- **Works:** the whole route, with no hand work; six clearly different expressions, an open mouth with teeth and tongue, a real blink, eyes that look left, right, up and down, the head turning, Idle and Walk.
- **Better than it was:** from the front and at an angle he now reads as our boy: tan skin, sea-blue eyes, blush, freckles, dark brows, the game's outline and brush shading.
- **Not good enough yet:** the eyes are still large and glossy in the anime way and the nose is a small point; from the side the chin is deeper and sharper than the painted boy's, with a ragged notch behind the jaw and a gap under it.
- **Not done:** the all-VRoid boy as a control beyond the first import; blush and freckles (VRoid's cheek colour can't be set this way; a painted layer or our own shader is the next thing to try); smooth transitions filmed as a clip; a second character.

## VRoid Studio 2.17.0
The tool supports builds up to 2.16; 2.17.0 was admitted locally by adding its build to the tool's list and a profile for it. Two things are off on 2.17: per-garment clothing sliders and the hair length and count controls. Neither was needed here. The local changes are kept as a patch with the art (`work/tool/local-2.17.patch`), not in this repo.

## Cautions
- **pixiv's terms** forbid analysing or modifying VRoid Studio, which is how this tool works. The user chose to go on, knowing that. Exported models may be used commercially.
- **The lab is a copy,** run as a normal user, never signed in. It can still reach the network. The driver refuses the tool calls that reach a real VRoid session.
- **The art is not in this repo:** `assets/third_party/vroid/`. `data/characters/vroid/*.tres` name it by path.

## Dressing a whole VRoid character in Meshy garments (tried 6 December 2026: it fails)

The idea: VRoid makes the human, Meshy makes each garment on its own, Blender fits them. `tools/vroid/dress.sh VROID.vrm NAME SLOT=PIECE.glb ...` does it: `dress.py bare` takes VRoid's own clothes off (they are faces of the body mesh, one material each for top, bottoms and shoes) and lowers the arms to the garments' A-pose; `tools/meshy/fit_layer.py` fits each piece (`--body-height` tells it the height to scale its bands by, since a child's head is big); `dress.py wear` joins them on the one armature and removes the skin they cover.

Tried with the boy's old shirt, trousers and boots (`meshy/boy/outfit_start/`, no credits spent). It fails the same way the fitted layers failed on the Meshy kids (#278, `docs/meshy.md`): the shirt front tears into holes, the feet poke through the boots, the hems are ragged. A smoother body underneath doesn't help: the trouble is pushing a garment made for no body onto a body. Meshy does make garments as hollow shells, so that was never the unknown.

Not tried yet: VRoid's own garments with our textures. They are already separate pieces of the mesh, made for the body and skinned to it.

## Dressing him in VRoid's own wardrobe (6 December 2026: works, plain)

All by tool calls (batches kept in `assets/third_party/vroid/boy_09_hair/work/vroid/`): `list_clothing_presets` and `list_hair_presets` give the wardrobe (page past 200 with `offset`); `apply_clothing_preset` and `apply_hair_preset` put a piece on (`.../none` takes one off); `colorize` with `target: "texture"` and the garment's own id as `group_id` recolours it (`multiply` for a white garment, `colorize` for a coloured one). Names mislead (a "Spiky Hair Tufts" part is a pair of animal ears): look at `capture_review` after each change. The body's proportions are `set_body_params` (`boy_06_body`: head size 0.12, leg length -0.3, shoulders -0.55).

## Hair (6 December 2026)

- **Drawn in VRoid, strand by strand** (`tools/vroid/hair_mop.py` writes the batch; `edit_hair_structure add_brush`, then `draw_hair_strand`): works, but the result is flat blades scattered by a formula, and the user rejected it. VRoid 2.17 drops a control point closer than about 26 mm to the one before, which fails the tool's own check; space points 30 mm apart. The driver gained `{"$from": label, "path": [...]}` (an id out of an earlier answer) and `"may_fail"`.
- **The Meshy character's own hair on the VRoid head** (`tools/vroid/meshy_hair.py MESHY.glb VROID.vrm OUT_DIR`): works. It cuts out the part of the Meshy head whose paint isn't skin, sizes it by the two faces' width at the eyes, and hangs it on the head bone. Rigid, no sway. Take VRoid's hairstyle off first and give the ears back (`boy_13_barehead`).
