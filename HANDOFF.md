# Hand-off — 18 December 2026

Scene 1 of the *Last Light* script, and the tooling that came out of building it.

## On `main` now

| PR | What |
|---|---|
| #621 | A film preview can reach a shot past a question (`jump_shot ... "choices": [0]`), and four tools that answered with the request now answer with what happened. |
| #622 | Drystones have a bottom, so a wall is not see-through from below. |
| #623 | **`sightline`** — ask the running game how much of a person standing *here* can be seen from *there*. |
| #624 | The story check runs as a scene, so `tools/story/check.sh` prints its verdict and nothing else. |

### `sightline`, for whoever stages the next shot

```
sightline {"from": [37, 4.2, 18.5], "at": [26, 9.8, 27.6], "ignore": "Nell"}
sightline {"shot": "hill_call", "around": [26, 9.8, 29.5], "span": 4, "step": 0.5}
```

Four heights, ankle to head: how many are clear and what stopped the lowest that
wasn't. **Name whoever already stands there as `ignore`**, or her own body is
what the ground ray lands on. A clear answer can still name `dressing` — visible
meshes a ray cannot feel, like `bunting_post.tscn`, which has no collider at all.
Three of four is a figure; one of four is a sliver.

It exists because I measured one point, called it a person, and reported a spot
clear where Nell was a sliver of red behind a retaining wall.

## Open: PR #625, scene 1 itself

Branch `claude/chapter-one-script-reconciliation-7ace9b`. Nineteen commits,
closes #316. **One test red, on purpose**, and three decisions waiting on Adam.

1. **How Three sails opens.** The branch had gated `home_sail` on
   `home_blue_flag`, which nothing in the game sets — it belongs to scene 5 — so
   the quest chain was dead on a fresh voyage (Codex, P1). The gate is back on
   `quest.home_errand.started`. That gate had quietly been holding the twin
   beside you at the hand-off.
2. **The twin at the hand-off.** `home_walk_test` asserts they stay within 2.5 m;
   they are now 7 m off. Since `@home twin` was fixed they genuinely set off for
   the cottage, which is what the script asks for — so that assertion looks like
   an expectation written before the twin could leave at all. **Not touched:**
   making CI green here means rewriting it, and that is Adam's call.
3. **Silence at the bench.** The three replies all lead the same way, but they
   are ordinary blocking choices: say nothing and the film waits forever. The
   script reads as though the twin just carries on. Making that real needs an
   unanswered continuation with a timeout in `Conversation` — a new mechanism,
   not a tweak.

Fixed on the branch today, all found by Codex: the missing `@shot
together_two_shot cut` in `~ together` (the film sat on `twin_arrives` for
thirteen seconds while an animation wound an unused camera's fov), and `@send
twin home`, which did nothing at all because walking "home" resolves through a
`CrewStation` and the twin keeps their home on a `Routine`.

## Also worth knowing

- **Nell's `Call_Out` clip is backed up** (`restaurant-assets`, `710e50b`), with
  its candidates and evidence sheets. The `.import` churn across the cast is not,
  and should not be.
- **Two load-sensitive tests.** `home_walk_test` and `island_solid_test` each
  have a case that fails under twelve shards and passes alone — 54s against 3.7s.
  Adam said to leave them. They are on `main`, not from this branch.
- **The hill-call cut is two lines long** (`opening_cinematic.dlg:309–311`), so a
  still cannot be caught from outside the film. Its framing was judged by eye in
  the running game; `sightline` can now recheck it in one command.
