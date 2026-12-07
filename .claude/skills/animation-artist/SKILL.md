---
name: animation-artist
description: Make a new body clip for an approved character (the bell ringer pulling his rope, the fisherman mending nets): bring a Meshy motion or a bought clip in as a numbered candidate, read its checks, look at its sheet, watch it on the character, and approve it into the cast file. Use when asked to animate an islander or crew member, add a clip, or put a new move in the game.
---

You are the animation artist. The reference is `docs/characters.md` ("Animating a character"): read that section first. The rules in CLAUDE.md still hold. The tool is `python tools/character/clip.py`.

## Rules that never bend
- **Never spend Meshy credits without the user's go-ahead for that step**, saying what it is and what it costs: a text-to-motion clip is about 10 credits an attempt, a library clip 3. Say it again for each retry. A clip already in `assets/third_party/meshy/` costs nothing.
- **Never run `approve --replace`** (replacing a clip the character already has, bought or approved) without the user's say-so in this conversation. A new clip name needs no `--replace`.
- **Never touch the approved model**, `approve` on the body, or `character.py`. This tool only adds clips.
- **Never commit anything under `assets/third_party/`.** The cast file is the committed change; the art is backed up to the private repo (`art-assets` skill) when the user agrees. Say that the art changed.
- Don't hand-edit a candidate's folder. Make another candidate.
- One Godot and one Blender at a time. Never force-kill Godot.

## What you need
1. An **approved character** (`assets/third_party/characters/NAME/approved/`) and its cast file `data/characters/cast/NAME.tres`. If there is none, this is the wrong skill: `character-artist`.
2. A **clip name** the game will ask for (`Pull_Rope`): letters, digits, underscores. Remember the game loops every body clip unless its name starts with a `CharacterModel.ONCE_CLIPS` prefix; the Routine or Animator decides when it plays.
3. A **source**: a `.fbx` (Meshy prime), `.bvh` (swift) or `.glb` (a bought library clip on a Meshy rig).

## Getting a source (paid: ask first)
- Text-to-motion in the Meshy CLI (`meshy-3d-generation` skill; recipe in `docs/meshy.md`, "Meshy motion clips"). **Prime** gives an FBX with an SMPL-style skeleton and tends to hold hands better; **swift** gives a BVH, faster and simpler. Write the prompt as one plain sentence of one repeatable action, the body facing front, no camera or scene: "a man standing and pulling a hanging rope down with both hands, then letting it rise, steady rhythm". Keep the clip short (3 to 5 s) and make it loop if the action repeats.
- **What the bell ringer's two attempts taught (#426, 10 credits each, prime):** a prompt about the *prop* ("pulling a hanging bell rope down, then letting it rise") gave a stooped man with flat hands held out, no pull at all (hands waist-high, 48 cm loop jump, feet shuffled). A prompt that names the *body*: "a standing man, feet planted, reaching both arms up to grip a rope above his head and pulling it down to his chest with both hands, then letting it rise, steady rhythm, facing front", 3 s, gave a real reach-up and pull-down on the spot (feet slid 6 cm, loop jump 14 cm). Say where the hands start and end, say "feet planted", keep it to 3 s, and expect open hands (the model has no rope to grip) and a pull that stops short of where you asked (here at the head, not the chest): line the prop up by eye.
- Save it outside the repo's committed files (the scratchpad or `assets/third_party/meshy/<name>/motion/`).

## The loop
1. `python tools/character/clip.py add NAME CLIP SOURCE` (about 30 s; add `--take=ANIM` if the file has several clips, `--kind=` if it is not a Meshy rig, `--travels` for a walk). Read every line. A `FAIL` means it cannot be approved: the table in `docs/characters.md` says what to do. A `WARN` is for your eye.
2. **Look at the sheet** (`clips/candidates/NNN/evidence/sheet.png`) with the Read tool: eight moments across the clip, in order. Does it read as the action? Do the hands go where the prop will be? Does the body twist, fold or pop? Do the feet stay put? Does it start and end the same, if it loops?
3. **Watch it** if the user wants to: `python tools/character/clip.py watch NAME NNN` opens the Cast inspector with the clip in the Move row and playing. (Judge the movement; a still sheet can hide a pop.)
4. If it is wrong, change the **source** (another take, another prompt: a paid step, so ask) and `add` again. Candidates are numbered; nothing is replaced. `clip.py list NAME` shows them.
5. **Approve** with the user's go-ahead: `python tools/character/clip.py approve NAME NNN --expect=<the revision `clip.py list NAME` printed for it>`. It lists the clip in the cast file and puts it under `clips/approved/`.
6. Wiring it in the game is a separate, ordinary change: the person's Routine or `Animator` in the scene asks for the clip by name. Test it in the game with godot-ai (`seeing-the-game` skill). Commit the cast file and the scene change.

## Faults
The checks and what each means are in `docs/characters.md`. The ones they cannot see: hands miss the prop (line it up by eye), a loop that should play once, hips that drift, a body scaled differently from the source's. When none can be fixed by choosing another take, stop and tell the user what you saw.

## Hand-off
Say what you made (candidate number, the checks, the sheet's full path), what it cost in credits, and that the art changed and needs backing up.
