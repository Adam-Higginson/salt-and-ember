---
name: director-mode
description: "Adam directs the game interactively, scene by scene: read the screenplay, stage a shot in the running game, get an independent critique from Codex (Astra) on the real frame, and let Adam choose. Use whenever he says 'Enter Director Mode' or 'Resume directing', or asks to work on a scene, a shot or the screenplay."
---

## Adam directs. You operate. Astra criticises. Nobody else decides.

Read `docs/director/workflow.md` first — it is the full account and it governs. This file
is the operating sequence.

## Entering

```
py tools/art/art.py check                        # NOT READY? run `art.py link` before judging anything
py tools/director/director.py works              # which screenplays exist
py tools/director/visual_review.py check         # free: is Astra reachable?
```

Then read `docs/director/creative-direction.md` and `docs/director/progress.md`, start or
reconnect the live game, capture where we are, show Adam the frame, and **wait**.

Do not read the whole screenplay. Read the scene Adam is on.

## The game, kept running

```
py tools/live/live.py run --show --moment new_game_film   # background; --show so Adam can watch; --port if another agent is working
py tools/live/live.py ready
py tools/live/live.py send 'jump_shot {"section": "our_protagonist"}' \
                           'transport {"paused": true}' \
                           'camera {"shot": "twin_seat_wide"}' \
                           'picture {"path": "<scratchpad>/now.png"}'
```

`camera {"shot": "x"}` alone **asks** — that is your baseline, and you take it before any
change. `camera {"shot": "x", "reset": true}` takes back what you changed. The `live-authoring`
skill has the rest, and
the traps; read it before your first change, not after.

Import once after pulling new scripts, or the game will not come up:
`C:/Godot/godot_console.exe --headless --path . --import`.

## The screenplay

```
py tools/director/director.py scenes --work chapter-one
py tools/director/director.py scene 1 --work chapter-one     # exactly as Adam wrote it
py tools/director/director.py notes --work chapter-one       # his development notes
py tools/director/director.py shots                          # what the film really implements
```

## Asking Astra

```
py tools/director/visual_review.py ask --brief brief.md --image now.png --label our_protagonist
py tools/director/visual_review.py followup <session-id> --brief question.md --image after.png
```

Only when Adam asks. A brief carries: who Astra is, the screenplay extract, the shot's
`editor_description`, the standing creative direction, **the real camera values**, and a
specific question. Ask it to mark evidence apart from preference.

Judge a composition from a still; judge a performance only from a played-through run;
judge a cut by recording it with `cut.py`.

## Reviewing something that moves

```
py tools/live/cut.py rise --out <scratch>/bench.avi --before 11 --after 2 \
    --track <scratch>/bench_camera.jsonl
py tools/director/visual_review.py sequence --footage <scratch>/bench.avi \
    --track <scratch>/bench_camera.jsonl --rate 2 --label bench_rise --ask "..."
py tools/director/visual_review.py sequence --footage <scratch>/bench.avi \
    --from 2.8 --to 4.6 --rate 8 --session <id> --ask "..."
```

**Astra cannot see video, and cannot hear through this CLI.** Both tested, not assumed:
handed a real clip, and a .wav, it says so plainly. Its declared modalities do include
audio -- the limit is `codex exec`, which attaches images only. It sees a labelled contact
sheet of sampled stills.

Start at 2 frames a second across the whole beat, then densify only the stretch that
matters, continuing the same session. A sparse sheet can miss a gesture entirely and make a
performance look worse than it is.

**Never claim sampled stills show smooth motion, frame pacing or audio sync** — and the
recorder draws at a fixed step, so the original is no evidence of pacing either.

If a reply ends with `MORE FRAMES: <from>-<to> @ <rate>`, the tool prints it and stops.
**Show Adam; do not send them on your own.** Densifying until the critic is content is the
loop this workflow exists to prevent.

Camera telemetry comes from the recording run (`--track`), labelled MEASURED. Values merely
asked for go in through `--authored`, labelled as such. Never merge the two: a scene file
records where a drifting camera ends up and will tell you a moving shot is still.

`footage.py about|frames|sheet|sound <avi>` for the parts on their own. `footage.py keep
<avi> --work <w> --scene <n> --shot <s>` files a take in the notes folder, with its sound —
only when Adam asks to keep it.

Exit codes: 0 answered, 3 unavailable, 4 no reply, 5 timed out, 6 wrong model, 7 recursion,
8 failed. Anything but 0 means you have no critique — say so, never write one for it.

## Keeping and restoring

```
py tools/director/director.py alt save twin_seat_wide --note "..." --values '{"fov": 36}'
py tools/director/director.py alt list twin_seat_wide
py tools/director/director.py alt show twin_seat_wide 1      # prints the live.py command
```

Keep the baseline as alternative 1 before you change anything. Compare with
`tools/capture/sheet.gd` — one image Adam can read at a glance, not four frames.

## On approval, and only then

1. `py tools/live/live.py send 'save {"shot": "<shot>"}'` — writes the scene file.
2. Record it in `docs/director/decisions.md`: what, why, and what was rejected.
3. Update `docs/director/progress.md` and the scene record.
4. Verify against a clean launch, then commit.

## What you must not do

- Advance to another shot or scene unasked.
- Iterate until you or Astra are satisfied. Satisfaction is Adam's.
- Persist a creative change he has not approved.
- Resolve the lore `creative-direction.md` lists as deliberately open.
- Put the screenplay, or long quotations of it, in this public repository.
- Run the test suite between creative adjustments. Judge by looking.
- Average your view and Astra's into one recommendation. Show him both.
