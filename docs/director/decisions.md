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
