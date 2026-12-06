# Stage 3: fisherman face (a test of the character-artist skill)

Result: candidate **003**, all checks pass (blend shapes 57, hair kept, old face removed, neck, chin, lower face 1.50, moves photographed 4 of 4). Not approved, not placed in any scene. Recipe: `data/characters/recipes/fisherman.json`. Sheets: `assets/third_party/characters/fisherman/candidates/003/evidence/{look,join,faces,motion}.png`.

## Steps taken
1. Read the skill, `docs/characters.md`, the art-assets skill. Fetched main (already up to date), cloned the art repo into `assets/third_party/`, ran `--import` (over 2 minutes: it hit the tool timeout and went to the background).
2. Looked at `concept.png`: old man, grey beard and moustache, grey hair under a navy cap, crow's feet. Face file: `man.vrm` (nearest starter). Copied `bell_ringer.json`, raised `lines` to 1.5.
3. `check` passed. `build` 1 STOPPED: "no eyes found on the Meshy head: give them with --eyes x,z".
4. Build 2 (candidate 001): added `eyes: [0.03, 1.52]`. Checks passed.
5. Build 3 (candidate 002): `fit` 1.0 to 1.12, `tone` 0.8 to 1. Fuller head, skin matches the hands.
6. Build 4 (candidate 003): `fit` 1.12 to 1.04, because join.png profile showed the head's scalp dome pushing out of the cap. The dome shrank but is still visible.

## Where the skill and docs were enough
The loop, the recipe fields, the four-sheet reading order and the fault table were clear. Copying the nearest recipe worked. The blink, the gaze left, right, up and down, and the moods all work and read.

## Where I got stuck or guessed
- **`eyes` is unusable as documented.** Docs: `"eyes": [x, z]`: metres from the middle, and height`. Nothing says how to find the height, which frame it is in (ground is z=0 and the body is 1.65 m tall, found by running Blender myself), or what x to use. I guessed `[0.03, 1.52]` from the concept (eyes at 92% of height). It worked, but a cheap model cannot be expected to do that. Quote missing: how to measure the eyes.
- **A Meshy rig's mesh object is `char1`, plus stray Cube and Icosphere** with bounding boxes of 2 m that spoil a naive bounding-box measure. Unmentioned.
- **A bearded character is not covered.** The build removes the old painted face, beard included, and the VRoid `man` face is clean-shaven. The skill says "If no option fixes a fault, stop and tell the user", but the fault table has no row for beards or moustaches. Result: the grey beard and moustache, the character's main feature, are gone.
- **Brow colour.** `brows: 1.3` painted them blue-grey (picked up from the cap?). The concept's are grey. No option sets brow or hair colour. Not in the fault table.
- **Hat or cap characters.** The VRoid scalp shows as a dark navy dome pushing through the knit cap (visible in `join.png`, profile and turn). The table says lower `fit`, which helped only a little (1.12 to 1.04) and conflicts with the "hair floats, gap at temples" row. No option removes the scalp under a hat.
- **"Three builds without progress"**: unclear whether a failed build (no candidate) counts, and whether progress on one fault while another stays counts. I counted the beard, brow colour and age as not fixable by options and stopped.
- Brief for an old person: "lines: 1" is "middle age"; the docs give no value for old (I used 1.5; the face still reads about 35).

## What still looks wrong in the sheets (candidate 003)
- No beard or moustache; chin and mouth look bare and young.
- Brows are blue-grey, thinner than the original's thick grey brows.
- The face reads as a young or middle-aged man, not the weathered old man. The nose is long and pointed in profile; the jaw narrower than the original's.
- Scalp dome still shows through the cap's top and back.
- Hair tufts at the ears are ragged, shards sticking out.
- Eyes brown; the original's are blue-grey.
- The expression is a blank neutral; the original smiles.
- Joins at collar and neck are clean; the neck holds when the head turns.

## Suggested edits
Skill:
- Add to "What you need before starting": "A body with a beard, moustache or a cap pulled low (the face would fight them): the starter faces are clean-shaven and the build removes the painted face. Tell the user before building."
- Say whether a build that STOPs counts toward the "three builds" rule.

Docs (`docs/characters.md`):
- Under `eyes`: explain how to find them. For example, "stand the character in Blender or use `tools/character/character.py` to print the head's top; the eyes sit about 0.92 of the body's height; x is about 0.03 for an adult". Better: make `check` print a suggested value.
- Faults table, new rows: "No beard" (tool fix, tell the user), "Brows the wrong colour" (tool fix), "Scalp dome through a cap" (lower `fit` by 0.1; if it stays, tell the user), "Old face still looks young" (try `lines` up to 2, `brows`; say that the face file is the limit).
- Known limits: no beards, no hair or brow or eye colour options, no old face, hats.
- Options: say the maximum useful `lines` and what age each value reads as.

Tool (not changed here): a `brow_colour` option, a way to paint a beard into the lower face (or a bearded starter face), and `check` printing eye height automatically.
