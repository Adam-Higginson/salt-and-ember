# The tucked-head experiment, as it was run (#409)

These are the working scripts and settings from the investigation, kept so
nothing is lost. They are not the pipeline: they expect `$SCRATCH` to be a
folder outside the repo, and the one-command build that replaces them is the
next piece of work. Godot ignores this folder (`.gdignore`).

## The three characters and their exact settings

Each is a VRoid head (57 `Fcl_*` blend shapes) tucked into a whole Meshy body
by `tools/vroid/head_on_body.py`, then imported, retargeted
(`python tools/meshy/retarget_import.py meshy_graft <model.glb>`) and imported
again. Built files are in `assets/third_party/vroid/<name>/` (private art repo);
the VRoid sources are in `assets/third_party/vroid/_sources/`.

| Character | Meshy body | VRoid face | Options |
|---|---|---|---|
| `boy_tucked` | `meshy/kid_boy_everyday/rig/rigged_character_fingers.glb` | `boy_13_barehead.vrm` | `--fit 1.22 --move 0,0.004,-0.012 --brow 0.012,0.6 --blush 0.5` |
| `girl_tucked` | `meshy/kid_girl_everyday/rig/rigged_character_fingers.glb` | `girl_01.vrm` | `--fit 1.22 --move 0,0.004,-0.012 --brow 0.012,0.6 --blush 0.5 --tone 1` |
| `bell_ringer_tucked` | `meshy/bell_ringer/rig/rigged_character.glb` | `bell_03.vrm` | `--fit 1.0 --tone 0.8 --chin 1 --nose 0.004,0.005 --lines 1 --brows 1.3 --iris 1.25,0.003 --blush 0.3` |

`bell_ringer_ref` is a copy of his Meshy rig, so the compare tool can show the
original beside the new head.

## What is here

- `build.sh` (boy), `build2.sh` (any child), `bell.sh` and `bellgame.sh` (the
  bell ringer): Blender, import, retarget, the comparison shots.
- `sheet3.py`, `sheet4.py`: lay the shots out as one sheet.
- `diag/`: Blender scripts that render or measure one thing (`whole.py` is the
  flat textured render used to check a build before Godot).
- `facecheck*.gd`: run the face in the duel arena and photograph each mood.
- `batches/`: every batch sent to VRoid Studio through `tools/vroid/drive.py`,
  in order. `97_barehead_v13` made the boy's face, `g01_girl` the girl's,
  `b01`–`b03_bell` the bell ringer's.
- `local-2.17.patch`, `pip-freeze.txt`: the local change to the VRoid tool
  (pinned at `a7fe1d0945b4691727cfabd7c0915dbaac64025f`) and its Python
  packages.

## Faults met, and the option that fixed each

| What you see | Cause | Fix |
|---|---|---|
| Gap between scarf and shoulders | Pale shirt taken for skin and cut away | Fixed in the tool: only skin joined to the head is removed |
| Skin showing through the hair | The new head is smaller than the old skull | Fixed in the tool: the scalp is painted in the hair's shade |
| Skull pokes through the hair | Head too big | Lower `--fit` (the bell ringer needs 1.0, the twins 1.22) |
| Dark blot under the chin | The old chin's painted shadow left behind | Fixed in the tool (`chin_shadow_taken` in the report) |
| Face paler or darker than the hands | VRoid skin colour differs | `--tone 1` |
| "no eyeballs found" | The body's eyes are painted, not separate pieces | Found from the front automatically; `--eyes x,z` if that fails |
| Neck looks long on an adult | VRoid's face is short, so the chin sits too high | `--chin 1` |
| Brows thin, jagged or spiky when thickened | VRoid's brow is a thin strip that crops anything thicker | `--brows 1.3` (painted into the skin; still moves) |
| Eyes look rolled up in the game | Irises small and high, seen from above | `--iris 1.25,0.003` |
| Adult looks too young | VRoid skin has no lines | `--lines 1` (eye bags, nose-to-mouth folds) |
| Nose too small | VRoid's sliders run out | `--nose out,down` |
| No blush | VRoid skin is flat | `--blush 0.3` to `0.5` |
