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
| `neck`, `reach`, `round` | | Neck length, how far the cut reaches, a rounder jaw. | leave out |

Use `brows` or `brow`, not both.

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

## Known limits

- One technique. A creature, or a person whose head is hidden, needs another.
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
