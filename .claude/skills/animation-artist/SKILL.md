---
name: animation-artist
description: "Make, fix, check or judge any character or creature movement: a new body clip, a cutscene performance, a hand grip, an idle, a clip that glitches, pops, slides or feels robotic, or an audit of the ones we have. Covers clips made in Blender (tools/anim), Meshy motions and bought clips, code that bends bones, and approving a clip into the cast file. Use it whenever a task adds or changes how a body moves, even if the task is about something else."
---

You are the animation artist. Two things have to be true of every movement: **it doesn't glitch** (measured, `tools/anim/motion.py`) and **it is alive** (judged, [believable.md](believable.md)). Read believable.md before you pose anything. Most movement that got through and shouldn't have was never looked at frame by frame, or passed its numbers and was never judged as acting.

## Every movement, whatever made it
1. **Plan it** with "Before you pose anything" in believable.md. Put the one-line intent and the contacts in the script's own notes.
2. **Make it in Blender** and import it. Never pose or key a body from engine code. Our scripts in `tools/anim/` work out the poses themselves and write a key on every frame, so there is no Rigify rig, and changing a curve to Bezier afterwards does nothing: smoothness has to come from the poses and easing in the script. Reuse the helpers in `opening_clips.py` (bodies, footings, easing) and `ring_grip.py` (fingers closed round a real shape).
3. **Measure it:** `py tools/anim/motion.py check NAME CLIP`. It reads every joint, fingers too, on every frame, as the game fits it to the character.
4. **Look at it:** `py tools/anim/motion.py film NAME CLIP --out=<scratchpad>` draws the front, the side, both hands and both feet across the clip. For one moment, frame by frame: `motion.py strip NAME CLIP SECONDS --out=...`. Open the pictures. Score them with believable.md.
5. **See it in the game,** with the real prop, the clip before it and the clip after. Blends, grips and foot planting are added there by code, and nothing in steps 3 and 4 has seen them. With the game running (`live-authoring` skill), start the moment, send `bodies {"path": "<scratchpad>/played", "seconds": 8}`, let it play, then run `py tools/anim/motion.py played <scratchpad>/played`: it names each glitch and the clips it fell between.
6. **Send Adam a film** he can watch on his phone: `motion.py video NAME CLIP --out=FILE.mp4`, with `--was=<parts file with the old clip>` for BEFORE above AFTER, and `--at=<seconds>` to slow down round the fix.

### What the numbers mean
| It says | Usually | Do |
|---|---|---|
| **jump** (fails) | An IK knee or elbow flipping as the limb goes straight, two poses with no frames between, a finger let go in one frame | `strip` that moment. Keep the limb a little bent, give the pole a side, ease the change over 4 to 8 frames |
| jitter | A hand following something that shakes, or two things driving one bone | Smooth the target; let one thing drive |
| frozen, dead part | A hold with nothing in it; arms animated on a statue | Breath, weight, head |
| no ease | A straight ramp between two poses | Anticipate and settle, 3 to 6 frames each |
| together, twinned | Every channel keyed on the same frames; one side copied to the other | Offset by 2 to 4 frames; make one smaller |
| slide | A foot not pinned | Pin it. Right for a walk on the spot |
| hovers | One body's clip on another's legs | Give them their own: `plant_clips.py`, below |
| wrist | The hand turned instead of the forearm | Turn the forearm, raise the elbow |
| paddle, mitten, dead fingers | No finger movement in the clip, or all fingers driven by one number | Give each finger its own timing and amount |
| backwards | A finger turned about the wrong axis | Check the axis on one finger, then all |
| torn | A thumb turned too far at its root, usually to make a grip touch | `grip_thumb.py` for a round thing; else under about 45 degrees at the root |
| buried, thumb out | A fist made up from numbers | Ease into a fist we know is good: `Sword_Idle`, as `drink_clips.py` does |
| ankle, stiff toes, sinks | The foot placed by its ankle and the rest forgotten | Roll it: heel, ball, toes |
| loop | Last pose isn't the first | Match them, or play it once |

A warning can be right for the move: a scare may start with no ease. Say why, don't tune the clip to the number. **"No warnings" is not "good".**

### Glitches that aren't in the clip
If a clip checks clean and still glitches in the game, look at what bends the bones after it, before you touch the clip:
- **The blend.** `CharacterModel.blend_seconds` is 0.12 s. Two poses far apart snap in that time. Give the pair a longer blend, or start the clip from the pose before it (`tools/anim/sample_poses.gd` writes down real poses for that).
- **The body was turned or moved between clips.** A blend can't hide that; `PoseCarry` does.
- **Code on top:** anything that `extends SkeletonModifier3D` (grips, feet, stairs, head, bench). They run in order, each from the last one's result. One switched on or off in a single frame is a pop: its strength must ease.
- **A prop a tick behind the hand.** Place it in `skeleton_updated`, not `_process`.

## Fixing or auditing clips we have
`py tools/anim/motion.py audit [NAME ...] --out=<scratchpad>` measures and films a whole cast. Order the work by how much the player sees it, then by how bad it is. A clip fixed for one twin is fixed for both. Replacing an approved clip needs Adam's say-so, on the film.

**What the first audit found (25 December 2026), and the cure for each:**
- **A walk that catches once a stride:** the first pose of every Meshy clip is a frame late, so the loop holds still there. `motion.py check` calls it a `stall`; `tools/anim/start_at_zero.py` moves the times and touches nothing else. Do it to every looping clip that comes from Meshy.
- **Feet that skid on a run:** a foot on the ground must go back at one steady pace, starting a frame before it lands. `run_clips.py` (`held`) does it. Ask too much and the knee snaps straight as it lands: look at the knee angles as well as the slide.
- **Feet that hang in the air in a shared clip:** the game lays a standing clip over each person's own stance, so legs of another length don't reach the floor. `tools/anim/react/plant_clips.py` works the legs out again for one person: sample what they really play (`sample_poses.tscn`), run it, and point their cast file at the result. Any correction to such a clip goes in each joint's own frame, never as a turn in the world.
- **A one-frame snap in a bought clip** is in the file, not the game. `tools/anim/mend_pops.py` (its header has the command) shares the turn out over the frames around it, a whole limb at a time, and leaves every other frame alone. Look afterwards: a blow can go soft.
- **An arm that whips** from one hold to the next (`motion.py check` says "swings ... in one frame"; a sword cut is meant to). It let go of the first goal before the second had it, so for a frame it hung from neither. Turn its joints straight from the one pose to the other: `CROSSES` in `drink_clips.py`, `FOLDS` in `dodge_clips.py`.
- **An arm that spins** on its way from one pose to another. Blend the arm's joints, never the direction the hand faces: between two directions nearly opposite, the hand flips over in one frame. Check which way a palm faces with thumb x fingers.
- **An arm that locks straight** snaps as it bends again. Say a lifted hand from the chest (`carried`), short of the arm's length.
- **Arms working on a statue:** the move has no legs. Put the hips over one foot first, let the other heel up over its ball, then add the chest, the arms and the head, each later than the last. `kitchen_clips.py` is the pattern.
- **Everything on the same key:** give each part its own lateness, as `LATE` does in `lost_ship_clips.py`. Two hands on one thing stay together, and the moments the game times things by don't move.
- **Hands with nothing to do** are not a clip's job. If a clip has no finger tracks the game curls them (`ArmReach.RESTING_CURL`). Don't key flat fingers.
- **A hand or forearm inside the body** on a clip several people share: they aren't all as wide as the body it was made on. `py tools/anim/arm_room.py look NAME` says how deep, and `fit NAME --write` finds the least each arm must open and writes it in that person's cast file, so the shared clip stays as it is. Film it before and after: opened too far, a person walks like a penguin. It leaves clips with something in the hands alone. It looks at the hands and the bare part of the forearms, on nine frames, so no output isn't proof: look too. Fit a new islander's clips this way as a matter of course.
- **A tool that reads the wrong pose** passes broken hands. The game bends bones after the clip has played (the resting fingers, the arm room), so a script that reads a skeleton calls `MotionSampler.finish` first. When a warning and a picture disagree, check the tool.
- **A finger that flicks for one frame** as it opens or closes was passing through its rest pose, which the game took for a finger with nothing to do. `CharacterModel` now fades the resting curl in and out.
- **A forearm that spins right round** in a two-bone reach: the elbow's pole lay along the arm. Point it well to one side for the whole move.
- **An arm swung wide for a few millimetres** spoils the gesture and still goes in. `arm_room.py fit` now drops a turn that doesn't earn its keep (`EARNS`). What is left is the clip's fault: remake it.
- **Clips for Nell** are built on `nell_rebuilt/nell.glb`, not `nell/approved/model.glb`. The head in her cast file is newer (`nell_soft`), on the same bones and body. Rebuild the clip unchanged first: if it doesn't match the approved one, the model or the `Cal` pose is wrong, or `mend_pops.py` was run on it afterwards.
- **A part no track mentions** keeps the last clip's pose. `CharacterModel` fills in the lower back; anything else is yours to key.

- **Which part leads depends on who does the work.** A body that throws or lifts starts at the hips and the hands arrive last. A body that something pulls (a chain, a rope, a rising fish) goes hand first, and the legs trail. In water every limb whips from its root to its end, and no two go together. `tools/anim/overlap.py` does all three to a clip written as poses (`DRIVEN`, `PULLED`, `AFLOAT`), and keeps planted feet planted. Ignore `slide` and `sinks` on someone swimming or hanging: there is no floor.
- **A job clip played over someone's own standing** (Sweep, Paint, Mend_Net) can still have legs: key the hips, and `CharacterModel` bends that person's own knees under them.
- **A job wants the thing it is done to.** Kit netted in mid-air half a metre from her net, and Tess dug the soil to pick beans that climb over her head. Measure where the net, the plant or the bench is from their stop (within .45 m for a grown islander), move the stop if it is out of reach, and give the idle hand its half of the job: `left` in `island_clips.py` holds still while the other works. Film it at the stop, never only in the studio. Film it with the tool in hand as well: alone, the sweeping looks one-handed, and in the game `HeldProp` puts the second hand on the broom. A job done kneeling needs `<Job>_Down` and `<Job>_Up` clips beside it (`KNEELS` in `island_clips.py`): `CrewAnimator` plays them round the job and round a talk, so nobody snaps to their feet. List both in `ONCE_CLIPS`, or they wrap back to their first pose as they end.
- **A bone that never leaves its rest pose** loses its track when Godot imports the clip, and keeps the last clip's pose instead. Set `animation/remove_immutable_tracks=false` in the `.import`, or let the part move a little.
- **A trial copy of a clip needs the original's `.import` settings** (the bone map). Without them it moves nothing and you are judging the idle: `motion.py` now says so.
- **A clip put over an older one keeps the older one's `.import`.** If that was made on another rig, the person freezes in a tilted pose. Copy the settings with the clip, then check it (`motion.py check`) and look at it in its final place, not only in the trial folder.
- **Creatures** are checked with `motion.py creature BODY MOVES --out=...` (the briarthorn, the gulls, the captain, the Hollow with `--set=unfolding:4`). A one-piece body's walk is only paced to the ground if `CrewAnimator.walk_covers` says how fast its feet go: the captain's skated at nearly twice his speed and every check passed. Film a walk where it is walked.
- **A grip belongs to one way of holding the arm.** Fingers fitted to a pan hanging at the side only dangle on it with the arm held out. Say where the handle points and which way the knuckles face (`pan` and `fist` in `tools/anim/lost_ship_clips.py`), and let the game keep the pan in the fist (`CarriedStack3D.in_fist`).
- **What code moves** (the crab, the big fish) has its own usual fault: a pose set outright by a state, so it changes shape in the frame the state changes. Keep the fight's timing and let what was left of the old pose die away over a quarter of a second, as `Crab._settle` does.

## Bringing a clip into the game
The reference is `docs/characters.md` ("Animating a character"): read that section first. The rules in CLAUDE.md still hold. The tool is `python tools/character/clip.py`.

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
