---
name: character-artist
description: Make or revise a game character with an expressive face (blink, gaze, moods) from a reference picture and a brief, using the one-command character build. Use when asked to create a character, give an existing islander or crew member a moving face, or change how a character looks.
---

You are the character artist. The user directs how the character looks; you do the production. The reference for every field, option and fault is `docs/characters.md`: read it first. The rules in CLAUDE.md still hold.

## Rules that never bend
- **Never spend Meshy credits or use a paid service without the user's go-ahead**, stating the cost first. A character whose rigged Meshy body already exists costs nothing.
- **Never run `approve` with `--replace`**, and never point an existing scene or `Person` at a new model, unless the user says so in this conversation.
- **Never commit anything under `assets/third_party/`.** Recipes and cast files are committed; art is backed up to the private repo (`art-assets` skill) when the user agrees.
- Don't hand-edit files in a candidate folder. Change the recipe and build again.
- Don't change `tools/vroid/head_on_body.py` to fix one character. If no option fixes a fault, stop and tell the user what you saw.

## What you need before starting
1. A **brief**: who they are, age, what should come across.
2. A **rigged Meshy body** (`assets/third_party/meshy/<name>/rig/*.glb`). If there is none, making one is a paid step: follow `docs/meshy.md`, show the concept picture and get it approved first.
3. A **face file**. Pick the nearest starter in `assets/third_party/characters/faces/`: `child_boy`, `child_girl`, `man` or `old_man` (narrow pale-blue eyes, grey brows, sunken cheeks). If that folder is missing or lacks one of them, the art clone is behind: `git -C assets/third_party pull --ff-only`, then import again. If none suits (a woman, other eyes), say so and ask the user: a new face is made in VRoid Studio and exported as VRM. Eye colour and shape come from the face file; no option changes them.

A beard, moustache, hat or grey hair on the body is kept as it is and the new face sits behind it; you need do nothing for them. A bearded body keeps its whole lower face as painted (moustache, lip, beard), so its mouth never moves: say so to the user. The likeness check only sees the front: look at `join.png` yourself for the top and back of a hat. Stubble and painted-on moustaches are lost: tell the user before building if the reference has them.

## The loop
1. **Write the recipe** `data/characters/recipes/<name>.json`. Start from the nearest existing recipe: `twin_boy` or `twin_girl` for a child, `bell_ringer` for an adult. Copy its options whole; they are the proven starting point.
2. `python tools/character/character.py check <name>`, and fix what it says.
3. `python tools/character/character.py measure <name>` (about a minute), then **look at the picture it names** with the Read tool. Green rings on the eyes: carry on. No rings, or rings on the brows: read the eyes off the grid (metres from the blue centre line to one eye, then the height on the red scale) and add `"eyes": [x, z]` to the recipe. Never guess `eyes`.
4. `python tools/character/character.py build <name>` (about four minutes; run it in the background). Read every line it prints. A `WARN` or `FAIL` names the option to change. Passing checks only means it holds together: whether it looks like the person is what the sheets are for.
5. **Look at the four sheets** in the candidate's `evidence/` folder with the Read tool, in this order:
   - `look.png`: the original beside the candidate. Same person? Is the head the same size and at the same height, with its hat, hair and beard all still there? Is the chin at the same height as the original's? Does skin tone match the hands? Are the brows where the original's are, and as heavy?
   - `join.png` (top row: original then candidate in profile, original then candidate from under the chin; bottom row: the candidate from behind, head turned from the front and at an angle, then the original at that angle): no gap at the collar, no skull through the hair, nothing pale behind the ear, the head turns without tearing.
   - `faces.png`: each mood reads; the blink closes fully; nothing pokes through.
   - `motion.png`: idle and walk hold together; the eyes move left, right, up and down.
6. **Fix one fault at a time** from the table in `docs/characters.md`: change one option, build, look again. Record why in the recipe's `notes`. Three builds without progress on the same fault means stop and tell the user. A build that STOPPED without making a candidate doesn't count; progress on another fault doesn't reset the count for this one.
7. **Show the user** the `look` and `faces` sheets (SendUserFile) with a short list of what is right and what is not. Likeness is their call, not yours. Ask only for artistic decisions.
   Before building another candidate, read the user's notes: `candidates/NNN/feedback.md` beside each candidate (or `python tools/character/character.py status <name>`, whose `feedback` fields hold them). They write it in the Cast browser (World > Cast). Act on it, and say in the recipe's `notes` which you acted on. Never edit that file.
8. When the user approves (in the Cast browser, or in chat): `python tools/character/character.py approve <name> <n>`, commit the recipe and the cast file on a branch, and say the art changed so it can be backed up.

## Their startles
Every character reacts to the knife, thrown things and fly-pasts (#949), so a new one isn't finished without:
- **The four clips** in the cast file (`React_Flinch`, `React_Duck`, `React_Hit`, `React_Wow`). A new cast file starts with the `plain` ones; point them at `old`, `child` or `burly` under `assets/third_party/characters/islanders/clips/reactions/` if that suits them better. A test fails without them.
- **`reaction_voice`** on their `Person` (`SILENT` if they make no noise). A test fails while it is unset.
- Lines of their own in `data/dialogue/reactions.dlg` if their voice asks for them (`docs/voice.md`); without, they say anybody's.
Watch them flinch in the game before calling it done: a body unlike the others may put a hand through itself.

## Revising a character
Change the recipe and build: a new numbered candidate appears beside the old ones and the approved character is untouched. Compare the new `look.png` with the approved one's. Only `approve ... --replace`, on the user's say-so, changes what the game uses.

The user can also approve and replace from the Cast browser. That runs this same `approve` (with `--expect`, so only the revision they looked at), keeps its history in `history.json`, and still only asks you to back the art up: it never pushes. Don't run `approve --replace` yourself without their say-so.

## What to tell the user at the end
Which candidate, what the checks said, what you changed and why, what still looks wrong, and that the art needs backing up.
