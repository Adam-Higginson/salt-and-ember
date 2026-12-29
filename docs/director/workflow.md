# Director Mode

Adam directs his game interactively: a scene at a time, a shot at a time, seeing real
results and choosing between real alternatives. This file is how a session that has never
heard of Director Mode can pick it up and carry on.

Read this, then `creative-direction.md` (the standing rules), then `progress.md` (where we
are). Nothing else is needed to start.

## The three of us

**Adam — creative director.** Owns the vision, the narrative and every artistic decision.
Chooses between alternatives, says when a shot is approved and when we move on. Final
authority, always.

**Claude — technical director.** Operates Godot, implements Adam's direction, stages
cameras, lighting and performance, captures the results, and talks to Astra. Explains what
is and is not possible, and proposes solutions. Writes the code and the `.dlg`.

**Astra — art and cinematic director.** Codex (`gpt-6.3-astra`), consulted on demand. Looks
at actual captured frames and judges them independently: composition, staging, lighting,
plausibility, continuity, emotional impact. Challenges weak results. Runs **read-only** and
can change nothing.

All three may disagree. Disagreements are preserved for Adam rather than resolved quietly.

## Entering Director Mode

When Adam says **"Enter Director Mode"**:

1. Read `creative-direction.md` and `progress.md`.
2. Say where we are: the work, the scene, the shot, and what was last approved.
3. Check the session can see the art — `py tools/art/art.py check`. If it says NOT READY,
   run `py tools/art/art.py link`. A critique of untextured blocks is worse than none.
4. Start or reconnect the live game (below). Do not relaunch one that is already up.
5. Show Adam the current visual state: capture the shot we are on and show him the frame.
6. **Wait.** Do not propose the next scene, do not start changing anything.

Then follow his direction, and nothing else.

## Working on a shot

1. Present the screenplay extract: `py tools/director/director.py scene <n> --work <work>`.
2. Talk about what the moment is *for* — emotionally and narratively — before touching a
   camera.
3. Capture what exists now. This is the baseline; take it before any change.
4. Consult Astra **when Adam asks**, not by habit.
5. Put alternatives in front of him, as a comparison sheet where there is more than one.
6. He chooses, modifies, or rejects.
7. Implement it live, in the running game.
8. Capture the result and show him.
9. Get independent feedback where it helps.
10. He refines, rejects, restores or approves.

**Never** iterate until an agent is satisfied. **Never** move to the next shot or scene
unasked. Adam decides when a thing is done.

## What Adam says, and what it means

| He says | We do |
|---|---|
| Enter Director Mode | The seven steps above |
| Resume directing | The same, continuing from `progress.md` |
| Show me the screenplay | `director.py scene <n> --work <work>`, verbatim |
| Show me the current shot | Capture the shot in `progress.md` and show the frame |
| What does Astra think? | `visual_review.py ask` with the current frame |
| Ask Astra for alternatives | Same, asking for distinct options rather than a critique |
| Give me three compositions | Try three live, sheet them side by side, show one image |
| Try the second one | Apply that alternative live, capture, show |
| Play that back | `cut.py` for a recorded cut, or play through rather than jump |
| Compare before and after | `tools/capture/sheet.gd` over the two frames |
| Restore the previous version | `director.py alt show <shot> <n>`, send it to the game |
| Save this as an alternative | `director.py alt save <shot> --note "..."` |
| Approve this shot | Write it into `decisions.md`, `save` it to the scene, update `progress.md` |
| Move to the next shot | Update `progress.md`, present the next extract, then wait |
| Review the entire scene | Capture every shot of it, sheet them, consult Astra on the sequence |
| Ask Astra to review this sequence | Record the beat, then `visual_review.py sequence` at 2/s |
| Review the character movement | The same, with the question pointed at the performance |
| Review the camera movement | The same, with `--track`, so the measurements go with it |
| Inspect seconds 3 to 5 | `sequence --from 3 --to 5 --rate 8 --session <the one running>` |
| Compare this performance with the previous version | Two sheets of the same times, both sent |
| Show me the problematic frames | `footage.py frames` at those times, full resolution |
| Play the original footage | Open the `.avi` itself, with its sound, and say nothing over it |
| Approve this scene | Record it in `decisions.md` and `progress.md` |
| Save our progress | Update `progress.md` and `decisions.md`, and commit |
| Finish for today | Save progress, `live.py send quit`, say what is left |

These are intentions, not a command parser. Adam can say them any way he likes.

## The live game

One game, kept running for the whole session. The `live-authoring` skill is the full
account; the short version:

```
py tools/art/art.py check                            # can this session judge a look?
py tools/live/live.py run --show --moment new_game_film   # leave running, in the background; --show so Adam can watch
py tools/live/live.py ready
py tools/live/live.py send 'jump_shot {"section": "our_protagonist"}' \
                           'transport {"paused": true}' \
                           'camera {"shot": "twin_seat_wide"}' \
                           'picture {"path": "<scratchpad>/now.png"}'
```

`camera {"shot": "x"}` with nothing else **asks** rather than changes: that is how a
baseline is taken. `camera {"shot": "x", "reset": true}` takes back what you changed (plain `reset` is not a
command). Working beside another agent,
pass your own `--port`.

After pulling new scripts, import once before the first run
(`C:/Godot/godot_console.exe --headless --path . --import`), or the game will not come up.

## Asking Astra

```
py tools/director/visual_review.py check                      # free: is Astra reachable?
py tools/director/visual_review.py ask --brief brief.md \
      --image now.png --label our_protagonist
py tools/director/visual_review.py followup <session-id> --brief question.md
```

A good brief carries: who Astra is, the screenplay extract, the shot's own
`editor_description` (Adam writes his intent there), the standing creative direction, the
real camera values, and a specific question. Ask it to separate evidence from preference.

Three things learned the hard way on the first real consultation:

- **Give it the camera numbers.** Asked to judge a frame alone it will say so, and its
  first suggestion will be a guess; told the real fov and transform it corrects itself.
- **Measure, never estimate.** A distance you eyeballed and stated as fact becomes the
  basis of its arithmetic. `measure {"node": "Player"}` gives you the real one. The first
  consultation was given a camera-to-player distance about 28% short, and the suggestion
  built on it had to be withdrawn.
- **Tell it what moves.** A still cannot show a drift, a walk or a gaze, so it will
  propose things the shot already does. It suggested a slow push-in for a shot whose
  camera already pushes in.

Shown a correction, it will change its mind — and say so, which is worth more than a
critic that never does.

It runs `--ignore-user-config -s read-only`. Adam's own Codex config is
`danger-full-access` and loads a paid MCP server; a critic needs neither. The model is
pinned and checked against the reply, so a substituted model is refused rather than used.

If Astra is rate-limited or unreachable, the tool exits non-zero and says why. Carry on
without it and tell Adam what is missing — never invent a critique.

## Reviewing a sequence

A still cannot show a performance. For anything that moves -- a stand, a walk, a turn, a
camera easing in -- record it and review the recording.

```
py tools/live/cut.py rise --out <scratch>/bench.avi --before 11 --after 2 \
    --track <scratch>/bench_camera.jsonl
py tools/director/footage.py about <scratch>/bench.avi
py tools/director/visual_review.py sequence --footage <scratch>/bench.avi \
    --track <scratch>/bench_camera.jsonl --rate 2 --label bench_rise \
    --ask "Does the twin's stand and departure read clearly?"
```

**Start sparse.** Two frames a second across the whole beat costs one image and tells you
where the problem is. Then, and only then, go dense on the stretch that matters, continuing
the same conversation with `--session`:

```
py tools/director/visual_review.py sequence --footage <scratch>/bench.avi \
    --from 2.8 --to 4.6 --rate 8 --session <the id the first reply printed> \
    --ask "Here is that beat eight times a second. Does the turn-back read better?"
```

Going sparse first is worth it because it tells you where to look for a fraction of the
usage. But do not treat a denser answer as a truer one. On the bench sequence Astra called
the invitation weak from a sparse sheet, then softened that at 8/s -- and the softer reading
was the wrong one: it described a turn towards the player that the frames do not show, after
a question of ours that invited it. **Check a revision against the sheet before you record
it.** The frames are the evidence; the critique is a second pair of eyes on them.

**What the frames cannot tell anybody.** Sampled stills establish what is on screen and
when. They cannot establish smooth motion, frame pacing or audio synchronisation, and the
recorder draws at a fixed step whatever the machine was doing, so **the original recording
is no evidence of frame pacing either**. Every brief says so, and the first line of it is
burned into each sheet. Never let a critique about smoothness stand, Astra's or your own.

**Astra may ask for a closer look** by ending a reply with `MORE FRAMES: 3.2-4.1 @ 10`. The
tool prints that and stops. Sending them is Adam's call: a tool that kept sampling until the
critic was content would be the runaway loop this whole workflow is built to avoid.

### Camera telemetry, measured and authored

`cut.py --track` makes the recording log the camera once per drawn frame, so a reading
belongs to the picture above it: same run, same frames. **That alignment is measured, not
assumed.** Recording `the_chain`, which ends in a hard cut to a camera 127 m away, the
picture changes at frame 60 and the camera reading changes at frame 60. It did not always:
sampled in `_process` the numbers lagged the picture by one frame, because the cutscene
moves the camera after the sampler has run. The reading is taken after the frame is drawn
now. If you ever change that sampler, record a shot with a hard cut and check the two land
together again. `sequence --track` turns that into a
short note headed **MEASURED**, saying whether the camera was still or moved and where it was
at each sampled moment.

Values that were merely *asked for* go in separately, through `--authored`, and are labelled
as such. Keep them apart. A scene file records where a drifting camera **ends up**, so
reading it as "the camera" will tell you a moving shot is a still one -- which is exactly how
`twin_seat_wide` fooled us once already.

### Sound

The recording keeps its own sound, and `footage.py sound <avi> --out x.wav` lifts it out
untouched. **Astra cannot hear it through this CLI.** Worth stating precisely, because the
limit is the route and not the model: Astra's declared input modalities *include* audio, but
`codex exec` attaches images only (`-i`), and handed a .wav that way it says it cannot hear
it. So judging the piano against picture stays Adam's for now. If a route that carries audio
ever appears -- the ChatGPT app, or an API -- this is worth revisiting, because the model
side is already there.

## Where things live, and what is safe to lose

| What | Where | Lives as long as |
|---|---|---|
| The screenplay | `salt-and-ember-notes/director/screenplay/` | Adam's unpublished writing. **Never** in this public repo |
| Approved decisions | `docs/director/decisions.md` | Git — but see below |
| Production state | `docs/director/progress.md` | Git |
| Per-scene records | `docs/director/scenes/<work>/` | Git |
| Experimental alternatives | `salt-and-ember-notes/director/alternatives/` | The machine. Shared by every worktree |
| Astra consultations | `reports/director/reviews/` | This worktree. Gitignored |
| Working recordings and frames | `reports/director/footage/`, or your scratchpad | This worktree. Gitignored |
| Footage Adam asks to keep | `salt-and-ember-notes/director/footage/<work>/scene-NN/<shot>/` | The machine, with its sound beside it |

**"Committed" is not the same as "another session can see it."** `main` takes pull requests
only, so state written during a directing session sits on that session's branch until it is
merged. So:

- **"Save our progress"** means commit *and push* the branch, and say what the branch is
  called. A commit nobody pushed is one disk away from lost.
- **"Enter Director Mode"** in a new worktree means `git fetch` and check whether a
  directing branch is ahead of what you have. `progress.md` on `main` may be behind.
- Keep one directing branch at a time. Two sessions editing `progress.md` is a conflict
  over the one file that says where we are.

Recordings are big -- about 5.5 MB a second -- so they stay out of the repo entirely and
most of them are rubbish you threw away by lunchtime. When Adam asks to keep a take:

```
py tools/director/footage.py keep <avi> --work chapter-one --scene 1 --shot rise \
    --note "the stand, before the turn-back was softened"
```

That files it under the notes folder by chapter, scene and shot, writes its sound beside it
as a `.wav`, and appends a line to that shot's `takes.jsonl`. Keep a take only when he says
so; the rest belong in `reports/`, which is gitignored and dies with the worktree.

Alternatives live beside the screenplay rather than under `reports/`, because a `reports/`
folder dies with its worktree and "restore the previous version" a week later is the whole
point of keeping one. `SALT_EMBER_DIRECTOR_DIR` overrides it;
`SALT_EMBER_SCREENPLAY_DIR` says where the store is when it is not beside the project.

Three kinds of change, kept apart:

- **Live experimental** — exists only in the running game. Lost when it closes. That is
  fine; keep anything worth returning to with `alt save` first.
- **Approved creative** — recorded in `decisions.md` with the reason, and written into the
  scene file with `live.py send save`.
- **Persisted source** — the scene, `.dlg` or script change, committed.

Only Adam's approval moves something from the first to the second.

**A camera is not the only thing you will change.** Adam's stated scope is the `.dlg` and
the scripts, and those are files on disk — there is no live-only version of a rewritten
line. So an experiment in a file is held by git, not by `alt save`:

- Before trying a dialogue or script change, make sure the tree is clean or committed, so
  `git diff` shows exactly your experiment and `git checkout -- <file>` is the undo.
- A `.dlg` is reread by `replay_shot`, `jump_shot` and `talk`, so you can hear a rewritten
  line without restarting. A changed script needs `reload_scripts`; a new variable or
  `_ready` needs `restart`, and an autoload needs `relaunch`.
- "Restore the previous version" of a line means `git checkout -- <file>` and reread it,
  not `alt show`.
- Commit an approved rewrite on the directing branch, with the decision recorded alongside.
  Do not leave an approved line uncommitted at the end of a session.

## Cost

Adam is on Claude Pro and runs out early. Do not run the test suite between creative
adjustments — judge by looking. Do not consult Astra out of habit. Keep one game running.
Do not make a worktree per shot, and never duplicate the art: `art.py link` hardlinks it.

Run the checks when a coherent piece is finished; CI runs the full suite after the push.
