# Creative decisions

What Adam has approved, what he rejected and why. Newest first. Only Adam's approval puts
an entry here; an agent's opinion does not, however confident.

A rejection with its reason is worth as much as an approval: it stops the next session
proposing the same thing.

## The form

```
### <date> — <scene / shot> — <what was decided>

**Approved:** what it is, concretely. Camera values, a line, a cut.
**Because:** Adam's reason, in his words where possible.
**Rejected along the way:** what was tried and turned down, and why.
**Still open:** anything deliberately left undecided.
```

An approved camera arrangement is written into the scene file with
`py tools/live/live.py send 'save {"shot": "<shot>"}'` in the same session, so the decision
and the game agree. Record the values here as well — a scene file can be changed by
anything, and this is the record of what was *meant*.

---

## Decisions

### 19 December 2026 — Scene 1 (and all play) — the beacon burns as a great fire

**Approved:** the offshore beacon is a real fire in an iron brazier on top of its lamp cage,
in the film and throughout play. The fire is Astra's design, applied as written: one
camera-facing card, 4.2 m × 4.8 m, 0.35 m above the flame origin, drawn by
`shaders/beacon_flame.gdshader` as a golden furnace breaking into three unequal swaying
tongues, solid and outside the haze so it holds against the sunset. Under it: a dark
plum-iron bowl (rim 1.22 m), a soft glow (`beacon_halo.gdshader`), a few pale-gold sparks,
and a stronger lamp light. It burns only while the lamp is lit (`BuoyLamp.flame`).
**Because:** Adam wants it clear the beacon is lit, and grand: in the lore it is the last
defence against the encroaching fog, and its going out is what sets the prologue's trouble
off.
**Rejected along the way:** a flame inside the cage (hidden by the cage and the sky); five
side-by-side flame cards (read as streaks, then as a steeple); one wide body with a dark rim
(read as a tent or sail at distance).
**Still open:** Astra's second note, putting darker sky behind the fire in the beacon
close-up and keeping the ship clear of it in the bench shot, which would move the sunset
composition. The brazier is built from greybox shapes; a modelled one is undecided.

### 18 December 2026 — Director Mode — how we will work

**Approved:** Adam directs scene by scene, at his pace. Claude operates Godot and
implements. Astra (Codex `gpt-6.3-astra`) is consulted on real frames, read-only, on
request. Durable state lives in this folder; the screenplay stays in private storage.

**Because:** in Adam's words, "I think I'd want to work through the scenes, with you bit by
bit, rather than all together", and he retains final creative authority throughout.

**Rejected along the way:** keeping all production state in the un-backed-up private notes
folder (no history, invisible to a new worktree); and a separately billed API for the
visual critique, when the existing ChatGPT subscription already covers it.

**Still open:** everything about the screenplay itself. Nothing in Chapter One has been
directed yet.

---

*No shot has been approved yet. The `our_protagonist` work on 18 December was a
demonstration of the workflow: the experimental camera was reverted and nothing was saved.*
