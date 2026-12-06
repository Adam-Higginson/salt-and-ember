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
- `ShapeFace` (`scripts/art/shape_face.gd`) moves the face in the game.

VRoid Studio is never run by the build. A new face starts from a starter face
in `assets/third_party/characters/faces/` (`child_boy`, `child_girl`, `man`).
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
| `eyes` | x, z | Where the body's eyes are, if the build can't find them. | only when told to |
| `neck`, `reach`, `round` | | Neck length, how far the cut reaches, a rounder jaw. | leave out |

Use `brows` or `brow`, not both.

## The commands

Run from the repo root in Git Bash.

```
python tools/character/character.py check NAME      # is the recipe fit to build?
python tools/character/character.py build NAME      # make a candidate, checked and photographed
python tools/character/character.py shots NAME [N]  # photograph a candidate again
python tools/character/character.py list            # who has which candidates
python tools/character/character.py approve NAME N  # make candidate N the approved character
```

A build takes about four minutes. It:

1. checks the recipe, Blender (4.4), Godot (4.7) and that the art is there;
2. does nothing if a candidate was already built from exactly this recipe,
   body, face and tool (`--force` builds anyway);
3. makes the next numbered candidate, imports it and hangs it on the game's
   skeleton names;
4. photographs it beside the untouched original in the game;
5. prints its checks, each failure with the option that fixes it.

A candidate that fails a check is kept to look at but cannot be approved.

### Where things go

```
assets/third_party/characters/<name>/     (private art repo, never committed here)
  original/           the untouched body, for comparison
  candidates/001/     model.glb, recipe.json (as built), head.json, checks.json,
                      build.json, work/source.blend, evidence/*.png
  approved/           a copy of the approved candidate, and approved.json
data/characters/cast/<name>.tres          the game's handle on the approved character
```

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
| "The body's eyes were not found" | Unusual painted eyes | `"eyes": [x, z]`: metres from the middle, and height |
| Pale gap between collar and neck | The neck stops short | Raise `neck` to 0.08 |
| A dark blot under the chin, or holes in a scarf | Paint near the old chin misread | Tell the user; this is a tool fix, not a number |

## Known limits

- One technique. A creature, or a person whose head is hidden, needs another.
- The mouth does not yet move with speech, and cutscenes cannot yet set a mood.
- A change to any option rebuilds the whole head (about four minutes).
- Starter faces: a boy, a girl and a man. There is no woman's face yet.
- The scripts in `tools/vroid/lab/` are the investigation's own; use the
  commands above instead.
