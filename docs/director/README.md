# Director Mode

Adam directs his game interactively, with Claude operating Godot and Codex (Astra) giving
an independent eye on real frames. Say **"Enter Director Mode"** and a session picks it up
from here.

Read in this order:

| File | What it is |
|---|---|
| [workflow.md](workflow.md) | How we work: the roles, the loop, what Adam can say, where state lives. **Read first.** |
| [creative-direction.md](creative-direction.md) | What holds across every scene, and the rules an agent must not break |
| [progress.md](progress.md) | Where directing has got to, and the screenplay against what is built |
| [decisions.md](decisions.md) | What Adam approved and rejected, and why |
| [scenes/](scenes/) | One record per scene, by work: `scenes/<work>/<scene-id>.md` |

The tools:

- `tools/director/director.py` — the screenplay, the scenes, the film's sections, and
  camera alternatives
- `tools/director/visual_review.py` — consult Astra on real frames, read-only
- `.claude/skills/director-mode/SKILL.md` — the operating steps for a session

The screenplay itself is Adam's unpublished writing and lives in private storage, never in
this repository. `py tools/director/director.py works` says what is there.

Nothing here is specific to one chapter: a second screenplay is a second `.txt` in the
store, and a second folder under `scenes/`.
