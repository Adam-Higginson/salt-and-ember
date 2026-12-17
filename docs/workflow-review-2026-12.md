# Salt & Ember — review of how we develop the game

16 December 2026. Investigation only: nothing was deleted, no production code or
agent instruction was changed, CI was not touched. Two files the Godot import
rewrote in this worktree were reverted; `git status` is clean.

Claims are tagged **[M]** measured (I ran it or counted it), **[E]** informed
estimate (sampled, sample size given) or **[H]** hypothesis (argued, not
demonstrated).

A sceptical reviewer attacked the first draft of this report and overturned five
of its conclusions. Those reversals are marked **[corrected]** where they appear,
and listed in full in the appendix, because what the draft got wrong is itself
evidence about how we work.

---

> **Reference only. This is not instructions, and no agent needs to read it.**
>
> A point-in-time review written on 15–16 December 2026, before any of the
> live-authoring work existed. It argues for changes that have since been
> made, and its measurements describe the repository as it was then. Where it
> disagrees with `CLAUDE.md`, `AGENTS.md` or the `live-authoring` skill, those
> are current and this is history. Kept because the reasoning behind the
> change is worth being able to re-read, and because it records what the old
> loop actually cost.
>
> Nothing here is a rule. Don't cite it as one.

## Executive summary

**Your hypothesis is half right. The wrong half is the expensive half, and
acting only on the right half would make the game worse.**

**Right:** the test suite charges real rent on creative work. 70,905 lines of
test code against 79,125 lines of game script **[M]**. 76.4% of all
code-touching commits also edit tests **[M]**. And 65 commits where a pure
*content* change — dressing a shrine, moving a stall, rewriting a line — dragged
a test edit with it **[M]**. There are tests pinning the exact wording of
dialogue, exactly six terrain regions, exactly two shadow-casting lights by node
path, 120 treetop crowns, and a combat opening at tick 70 derived from one
crab's windup. That is the design, copied into assertions.

**Also right, and worse than you said:** **CI runs without the art** **[M]**.
There is no third-party art in the test workflow at all, so the suite is
*structurally incapable* of noticing that the game looks wrong. I proved it:
this worktree has none of the 4.7 GB of art, and **`tests/scenes/bunk_room_test.gd`
— all 16 cases, including the one that loads 39 named scene pieces and the one
that checks which lights cast shadows — passes green in 19 s** **[M]**. The
entire look of that room can be missing and the tests are happy.

**But the suite also demonstrably earns its keep, and it earns it in the very
place I was about to call brittle.** I classified all 29 CI failures in the last
300 runs: **17 caught a real regression, 6 were test brittleness, 6 were flakes,
and 24 of the 29 were stopped on a branch before merge** **[M]**. The catches are
not trivial — solid rocks walling off a path, an NPC standing in the ridge trail,
a terrain bend the player could not climb, a bed buried in the ground, dialogue
speakers missing from the catalog. **Those are the slow, content-coupled walk
tests doing exactly what they should.** So the recommendation is not "cut the
walk tests" but "cut the counted constants parked inside them": keep *can the
player get from A to B*, drop *there are exactly ten paths*.

**Wrong:** the tests are not the thing slowing the game down, and I cannot find
evidence that the agent is "blind". The draft of this report claimed the agent
has no way to measure sliding or foot contact. That was false, and the sceptic
caught it **[corrected]**:

- `scripts/art/clip_check.gd` already measures planted-foot slide in metres
  (`SLIDE = 0.05`, "planted feet that travel further than this look like
  skating") **[M]**.
- `tests/scripts/player/ground_contact_test.gd:8` already asserts
  "heel and toe clear the visible slab without changing the floor" **[M]**.
- `tests/game_test_suite.gd` already drives synthetic input: `walk`, `press`,
  `hold`, `release`, `walk_to_3d`, `place_player_3d`, `stand_firm` **[M]**.
- `tools/cinematic/film.gd` already boots a real scene with autoloads, starts a
  story beat and injects a skip press **[M]**.
- And `--write-movie` is **already used in this repo** — `docs/face-animation.md`
  records faces as PNG frames, `godot-notes.md` documents it, and
  `scripts/art/animation_lab.gd` names it in its header **[M, corrected]**.

**So the real finding is sharper and cheaper than "the agent can't see":**

> **Every primitive we need already exists. None of them are composed into one
> command an agent can point at a gameplay situation and get an answer back.**
> The measuring code is locked inside pass/fail tests against synthetic rigs and
> hand-built slabs; the visual code is locked inside still-photo tools; the
> scenario loading is locked inside debug keys. An agent that wants to know why
> a foot goes through the island's real stairs has to assemble a one-off each
> time — so in practice it renders a still, squints, and asks you.

And I verified the decisive missing link myself: **`--write-movie <out>/f.png`
produces numbered PNG frames plus a WAV** — 60 frames and `f.wav` in 21 s
**[M]**. Frames are agent-readable. That turns "record a video for the human"
into "produce a frame sequence the agent can read", which is the difference
between a convenience and a capability.

**The three things I would do, in order:**

1. **Compose what exists into one `play` command** — load a beat, run a scripted
   input sequence, write a per-tick state trace plus PNG frames. Estimated
   **200–250 lines** **[E, corrected down from 500]**, because `ClipCheck`,
   `GameTestSuite`'s input helpers and `film.gd`'s boot already do the hard
   parts. Build it as a throwaway for one bug first; only keep it if it works.
2. **Retire content-snapshot assertions as a class, and the rule that creates
   them.** "Add or update tests in every task" is the most expensive sentence in
   `CLAUDE.md`.
3. **Attack the few slow tests, not the many tests.** `export_list_test.gd`
   alone takes **470 s — 22% of the whole suite's serial time** **[M]**; the
   slowest 20 of 418 suites account for **59%** of it **[M]**. Test *count* is
   not the cost. Twenty files are.

**On Talos:** it is real, I read the announcement and the site, and its "Argus"
layer is a direct statement of what you have been asking me for — including,
almost word for word, "tell you if a menu ate the input". Its claims are
unaudited vendor marketing and switching engines is out of scope, but it is
worth knowing that **three of its advantages are engine properties we cannot
tool our way to**: sub-second iteration, hot reload while running, and
guaranteed deterministic replay. Godot gives us a ~10 s boot and no determinism
guarantee under Jolt. Details in §4.

**§10 is an addendum** added after the director challenged this report with "it
takes tens of minutes locally, and deterministic play judged frame by frame
would beat unit tests". Short version: the premise is right but the suite is not
the cause — **the full suite is 218 s on this machine** **[M]**, and the tens of
minutes come from `--changed` degrading to "run everything" for exactly the
changes creative work makes. Deterministic replay is achievable and nearly free
(**a quiet scene already replays bit-identically, 120 of 120 frames**
**[M]**). Judging by frames is right for composition and **wrong for clipping
and contact**, which is where I would confidently tell you a broken frame looks
fine.

**The smallest validating experiment:** one session, throwaway code, pointed at
the feet-through-stairs problem. Success is the agent naming the tick, the
penetration depth and the cause from the trace. If the numbers don't localise
it, drop the whole proposal and keep only the subtractions.

---

## 1. The current development experience

### What is here

| Thing | Size | Note |
|---|---|---|
| Game script (`scripts/`, `ui/`) | 79,125 lines **[M]** | |
| Shaders | 7,421 lines **[M]** | |
| Our tools (`tools/`) | 17,623 lines across 16 families **[M]** | |
| Test code | 70,905 lines, 443 suites, 4,407 cases **[M]** | |
| Docs | 9,445 lines; `godot-notes.md` is 216 KB **[M]** | |
| Instructions | `CLAUDE.md` 18.5 KB, `AGENTS.md` 17.9 KB, 2 rules, 5 skills **[M]** | |
| Third-party art | 4.7 GB, gitignored, private repo **[M]** | **absent from CI** |
| Worktrees on disk | 66 **[M]** | mostly finished tasks |
| Merged PRs | 316 **[M, corrected from ~597: issues and PRs share numbering]** | |

### The process tax

A creative gameplay task is pointed at `CLAUDE.md`, `pr-flow`,
`testing-details`, `studio.md`, `seeing-the-game` and the GDD index: **13,533
tokens** before the first line of game code **[E — measured sum over an assumed
reading list]**. `docs/working-in-the-editor.md` is another 17,475 if an editor
tool is involved.

The token cost is survivable. The framing cost is the one I'd worry about: an
agent that has just read four documents about branch names, review loops and
approval gates is primed to produce a compliant PR, not a beautiful scene
**[H]**.

`CLAUDE.md` and `AGENTS.md` share **101 of 119 lines** **[M]**, kept in step by
hand. The differences are deliberate (Codex can't load skills, so it gets file
paths) rather than drift **[corrected]** — but it is still two hand-maintained
copies of one policy.

### Execution time of the process itself

| Step | Time |
|---|---|
| Cold import, fresh worktree, no art | **59 s** **[M]** |
| Headless sanity run (`--quit-after 300`) | **8 s** **[M]** |
| One small folder (`state`, 69 cases) | **13 s** **[M]** |
| One medium folder (`cooking`, 133 cases) | **42 s** **[M]** |
| Whole suite, serial | **35.5 min** across 418 suites **[M]** |
| Whole suite, 12-way sharded | **~204 s** **[M, measured in #569]** |
| One CI run | mean **5.6 min**, max 13.9 **[M, n=300]** |
| CI minutes over the last 300 runs | **1,684** **[M]** |
| Record 60 PNG frames + WAV of the real game | **21 s** **[M]** |

**The inner loop is not slow.** Eight seconds to know the game boots and forty
to check a subsystem are good numbers. The outer loop is where the time goes:
full suite → push → CI (5.6 min) → Codex → ask again → wait for you.

### Where the workflow visibly hurt the game

1. **The opening cinematic (#436): 13 commits on `main`, 32 across all branches,
   almost all in one night** **[M, corrected — the draft quoted 32 without
   saying it spanned branches]**. Titles include *"Shot 6's camera was never
   where I put it"*, *"A cut lands on the clip's first key, not on its last"*,
   *"Film a skip, and find out it is a hold"*. The hand-off records shot 8
   needing **seven framings** and still having no sun in frame. That the loop
   was expensive is measured; that tooling caused it is **[H]** — `film.gd` was
   built that same night, so part of the count is the tool being made.
2. **A silent failure found by arithmetic.** The hand-off's own warning: the
   twin's walk stopped 0.28 m short because it collided with the seated player,
   and this "only showed up as a framing that would not match the arithmetic".
3. **40 minutes lost to a tool that lies** **[M, recorded in the skill]**.
   `project_run` waits 3 s for a 10 s boot, reports a healthy game as
   `not_live`, and attaches errors from *earlier editor sessions*. We documented
   the lie rather than fixing it.
4. **65 content-only commits that edited tests** **[M]**. Not all are
   brittleness — the bucket includes `.uid` housekeeping and new tests for new
   features **[corrected]** — but the clear cases are clear: `b6e00fbe` "Dress
   the shrine and shelter in painted island materials" → edits
   `home_long_way_walk_test.gd`; `471ff359` "Dress the ridge stall in Blender"
   → edits two suites; `bf8335af` "Keep the twin's stew aside clear of the first
   directions" → edits `home_neighbours_test.gd`.
5. **CI cannot see the art at all** **[M]**. No art fetch in `tests.yml`.
6. **CI never exports a build** **[M]**. `publish.yml` is separate and manual;
   #594 added a dry-run only when the icon changes. Yet `export_list_test.gd` —
   the proxy for export health — is the most expensive test in the repo.

---

## 2. Test suite audit

### Counted

- **443 suites, 4,407 cases, 70,905 lines** **[M]**.
- **803 cases (18%) do not test the game** **[M]**: `tests/addons/salt_ember`
  (520) drives the editor dock's UI against a fake editor;
  `tests/scripts/workspace` (283) tests `.dlg` parsers, scene indexes and Studio
  commands. Competent tests of the authoring tools, but not a net for anything a
  player experiences. They cost only **1.8 min of the 35.5** **[M]**, so moving
  them out of the gate buys clarity, not speed **[corrected — the draft implied
  a speed win]**.
- **Brittleness signals across the whole corpus** **[M]**: 11% of cases contain a
  literal `Vector3(x,y,z)`; 23% assert a float against a literal decimal; 14%
  depend on a strict node path; 21% wait a literal number of physics ticks; 20%
  spin up a real scene.
- `scene_runner` is concentrated where it hurts: combat 130/206 cases, cutscene
  111/151, player 92/165, scenes 56/108 **[M]**. Pure-logic areas barely touch
  it (cooking 5/133, state 0/69, data 0/70).

### The real cost distribution — this is the headline

| | Serial time | Share |
|---|---|---|
| `tests/scripts/build/export_list_test.gd` (15 cases) | **470 s** | **22%** |
| Slowest 20 suites of 418 | **21.0 min** | **59%** |
| All 418 suites | 35.5 min | 100% |
| The 81 tooling suites (803 cases) | 1.8 min | 5% |

Slowest after `export_list`: `home_walk_test` 94.5 s, `island_grass_test`
85.2 s, `buoy_tending_test` 80.6 s, `opening_test` 77.8 s, `home_errand_test`
50.3 s, `code_standards_test` 48.7 s **[M]**.

**Four thousand tests is not the problem. Twenty files are.** The slow tail is
exactly the `intro/` scene walks — the content-coupled ones — which means the
same tests are both the most brittle *and* the most expensive.

### Classified (stratified sample, ~30 suites, ~780 cases = 18% of the corpus) **[E, ±10 points, hand-picked not random]**

| Class | Share of cases |
|---|---|
| (a) Real logic invariant | 45–55% overall; **35–45%** of the player-facing 3D game once tooling and legacy are set aside |
| (b)/(c)/(e) Implementation detail, content snapshot, or blocks creative change | **30–40%** |
| (d) Duplicate / legacy | ~5% |
| (f) Could pass while visibly broken | not quantified; **the dominant pattern in scene tests**, and guaranteed by CI having no art |

### The offenders (I read every line quoted)

| # | Location | What it pins |
|---|---|---|
| 1 | `tests/scripts/data/catalog_test.gd:24-36` | `contains_exactly_in_any_order` over **all 33 item ids**. Its own header says the values "mirror" the GDD "so if either changes, update both deliberately" — the test is a second copy of the design. |
| 2 | `tests/scripts/data/catalog_test.gd:139-145` | every townsperson's patience (90/180/90/120/120/150) and their loved/liked/disliked dishes: the balance. |
| 3 | `tests/scenes/bunk_room_test.gd:9-21,126-133` | **39 hardcoded scene paths**, loaded only to assert non-null. **I ran this suite in this worktree, which contains none of the 4.7 GB of art: all 16 cases pass, in 19 s** **[M]**. That is category (f) proved, not argued — the room's whole look can be absent and the tests are green. |
| 4 | `tests/scenes/bunk_room_test.gd:64-77` | exactly two lights may cast shadows, **by node path**. Adding a lamp to improve the look fails the build. |
| 5 | `tests/scenes/galley_hearth_test.gd:153-167` | exactly three shadowed lights in a hand-typed AABB — a performance *guideline* as a hard gate, with **no profiling data anywhere in the repo to justify the number** **[M]**. |
| 6 | `tests/scenes/galley_hearth_test.gd:113-129` | shader `exposure == 0.0` on seven meshes, to assert "the galley stays dry in the rain". Checks a number, never the picture. |
| 7 | `tests/scripts/terrain/home_island_test.gd:47-49` | **exactly six terrain regions**; summit above 35 m at (0,70). Any resculpt fails. |
| 8 | `tests/scripts/terrain/home_island_test.gd:14-16` | a hand-typed list of 18 lamp paths, `Lamp3`…`Lamp13`. |
| 9 | `tests/scripts/terrain/stair_path_test.gd:55,74` | exactly 10 paths; a hand-typed bed edge. A genuinely good invariant ("no path steeper than the stairs", with a helpful failure message) trapped inside a content snapshot. |
| 10 | `tests/scripts/intro/home_walk_test.gd:159,165-166` | **verbatim dialogue**: "Not yet. We haven't finished the round." / "No fish yet. The nets are just down by the jetty." Your planned voice pass (`docs/voice.md`) fails these. |
| 11 | `tests/scripts/combat/duellist_test.gd:16-19` | `FIRST_HIT = 56`, `FIRST_OPENING = 70 + HitStop.HURT_TICKS`, derived from the crab's 0.8 s windup. *Softened* **[corrected]**: the constants are documented and named, so retiming costs a one-line edit, not a redesign. It is still the clearest case of combat *feel* work having to pay a test tax. |
| 12 | `tests/scripts/combat/duellist_test.gd:22-30` | the calibrated palm point `Vector3(-0.006, 0.107, 0.0)`. *Softened* **[corrected]**: this is a legitimate art-calibration guard, not a silly assertion. |
| 13 | `tests/scripts/islands/island_scatter_test.gd:9,137` | 12 scatter spots, **120 treetop crowns**. |
| 14 | `tests/scripts/art/character_model_test.gd:33-36` | reaches into `model._hand_bones`, `model._hand_fixes`, calls `_place_hands` — the refactor is pinned too. |
| 15 | `tests/scripts/player/camera_rig_test.gd` | sprint widens fov by >1.0 and restores within 0.1 **after exactly 55 ticks**; a Bezier handle of `0.5523 * 15.0`. |

### Tests that have earned their place

- `tests/scripts/story/story_check_test.gd` — 50 cases running the real story
  checker over **all** real content, plus deliberately-broken fixtures. The same
  check ships as a CLI tool. **Best value per line in the repo.**
- `tests/scripts/workspace/dlg/dlg_every_edit_test.gd` — every `.dlg` file in
  the repo round-trips through the editor model. Property-style, content-proof.
- `game_clock_test`, `dialogue_runner_test`, `vessel_contents_test`,
  `toolbar_test`, `arm_reach_test`, `pause_screen_test` — pure logic on inline
  fixtures. **These are the model to copy.**

### Which tests have caught genuine regressions

See §2a below, from a forensic pass over all 29 CI failures.

### Maintenance

Only two flake *issues* have been filed (#267 closed, #469 open) **[M]**, but
that understates it: **6 of the 29 CI failures were flakes** **[M]**, almost all
one known cause (§2a). And **100 commits are test-only** **[M]**, a substantial
share of them pure harness
plumbing: `.uid` files, freeing nodes "so CI sees no orphans", "wait on the
game's clock, not real seconds", "reset player momentum between island route
comparisons". *(The draft said "25 of 100"; that counted only the 60 lines the
script printed, and the bucket also holds docs commits — so treat the share as
unquantified* **[corrected]***.)*

### Recommendation

**The organising rule, from §2a: keep reachability, cut snapshots** — including
*within* the same suite. The walk tests stay; the counted constants inside them
go.

| Action | What | Scope |
|---|---|---|
| **First** | fix the islander non-determinism in island-walking suites (**#592, already open**) | 4 of the last 5 red `main` runs |
| **Then measure** | split or speed `export_list_test.gd` | 22% of all test time, one file |
| **Delete** | assertions that enumerate authored content (item lists, lamp paths, scene-piece lists, region counts, scatter counts, light paths, path counts) | the (c) class |
| **Rewrite** | tuning-pinned timings and positions as *relationships*: "the opening comes after the blow lands", not "tick 70"; "no path is steeper than the stairs", not "there are 10 paths" | combat, camera, terrain |
| **Rewrite** | verbatim dialogue as structural: the refusal *names the next step*, not its exact words | `intro`, `people` |
| **Delete, carefully** | only suites whose subject has **zero references outside the legacy folders**. `customers`, `table`, `counter` qualify. **`game_state` does not** | see below |
| **Keep** | story checker, `.dlg` sweeps, pure-logic engine suites | the real net |
| **Move** | editor-plugin and workspace suites to a non-gating tier (for clarity, not speed) | 803 cases |
| **Consolidate** | `tests/scenes/*` layout assertions into one "every placed scene loads and its collision is sane" sweep | ~108 cases → ~10 |

> **[corrected — the draft's single most dangerous recommendation.]** It said
> "delete the legacy 2D layer and its ~225 tests". That is wrong. `Game` — the
> autoload used throughout the 3D game — **is** `scripts/state/game_state.gd`
> **[M]**, so `game_state_test` (32 cases) covers live, load-bearing code, and
> 15 non-legacy scripts reference `GameState`; `Person` is referenced by 21
> scripts and `Pockets` by 11. Only `customers/*`, `Table` and `Counter` look
> cleanly dead, and even `Table` has one live reference. **Run a reachability
> check from `boot.tscn` per class before deleting anything.**

No target number of tests. The target is: **no test should fail because
something got prettier.**

---

## 2a. Which tests actually caught something

I classified **all 29 CI failures** in the last 300 runs (back to 7 December) by
reading each failed log and then diffing the failing SHA against the next green
one, to see whether the fix landed in production or in the test **[M]**.

| Class | Runs |
|---|---|
| **Regression caught** (fix landed in production code) | **17** |
| **Test brittleness** (the production change was fine; the test was edited) | **6** |
| **Flake** | **6** |
| Infrastructure / unknown | **0** |

Counting distinct *bugs* rather than runs — Ash on the ridge path accounts for
three runs, `menu_theme` for two — it is roughly **12 real defects caught**, of
which **9 are behavioural bugs in game, scene or terrain content** and the rest
are hygiene or rule checks (resource format, missing `uid`, "no third-party
geometry saved into a scene", a malformed `clip.py`). "A real bug" and "the
standards check caught a malformed file" are different claims and I am keeping
them apart.

**The suite earns its keep, and it earns it in exactly the place I called most
brittle.** The five clearest catches:

1. **Solid trees and rocks walled off a walkable path.**
   `island_solid_test` — "Cottage2ToCottage4 way 0: 2 of 13, was 13". Fixed by
   refitting collision columns in the rock and tree scenes. **No test edited.**
2. **An NPC standing in the main ridge path.**
   `home_long_way_walk_test` — "stuck going to point 16 of 44, (22.82, 30.27,
   76.05)", failing at identical coordinates on three runs. Fixed by moving Ash
   in the scenes. The test file dated from 3 December and was untouched.
3. **A terrain bend the player could not climb.** `path_walk_test` — "Path 0
   going up: stuck at (-1.7, 22.8, 38.6), 231 of 496 points along". Fixed in one
   terrain data file.
4. **Herb roots buried and a bed sunk into the ground.** `home_walk_test`
   gathering points at -0.034 where 0.125–0.175 was wanted;
   `home_island_test` — "Islanders/Beds/Bed3 is buried". Fixed by raising the
   bed's sink from 0.08 to 0.25.
5. **Dialogue speakers missing from the catalog.** `dialogue_data_test` —
   "fern.dlg: nobody is called 'fern'". Fixed by registering the people and
   quests in `data/`.

**This changes the recommendation, and it is the most important correction in
this report.** The walk tests are both the slowest suites *and* the most
content-coupled *and* the ones catching the bugs a player would actually hit.
They are not the enemy. **What is wrong with them is not that they walk the
island — it is the snapshot assertions parked inside them.** The distinction to
hold onto:

- **Keep (reachability):** can the player walk from A to B; is anything buried;
  is anything standing inside a solid; is every speaker in the catalog.
- **Cut (snapshot):** there are exactly 10 paths; exactly six regions; this bed
  edge is at `(26.15, 9.83, 37.0)`; the refusal says these exact words.

The brittleness cases prove the same point from the other side: `stair_path_test`
failed twice — 8 vs 9, then 9 vs 10 — purely because a new path was authored,
and both times the constant was simply bumped. The valuable assertion in that
file ("no path is steeper than the stairs") never failed.

**On my "two green branches merge into a red main" hypothesis: it holds for one
of the five** **[M, corrected]**. All five main failures had passed on their own
PR head first. But:

- **#513 is a genuine stale-base conflict.** Its branch predated #512 (212 lines
  of `player_3d.gd`, "player feel"); its PR run finished 27 seconds before #512
  merged; it then merged without a re-run, main went red, and the fix was in
  production (#517, move Ash). This is the one real case, and it is a
  **merge-queue problem, not a test problem** — nothing re-ran #513 against the
  base it was actually merging into.
- **The other four are one unfixed non-determinism.** The gardener is a solid
  body walking a random-clock round; when she crosses `HerbWalk` she and the
  player deadlock. #591 patched it in the test ("Hold islanders still"), and
  **#592 is open to do the same for every island-walking suite**. Three of the
  last five main failures are this. *(The specific mechanism behind the shop
  variant — an islander winning interact focus over the counter, so the prompt
  reads "Talk to Dot" instead of "Browse the shelves" — is inferred from the
  prompt text and was not reproduced* **[H]***.)*

**So the single highest-value test-infrastructure fix is already identified and
sitting in your backlog: #592.** Four of the five red `main` runs in the sample
are that one bug. Flakiness is not "low" as the draft claimed **[corrected]** —
it is 6 of 29 failures, concentrated in one known cause.

---

## 3. A testing strategy for a game still being discovered

Current philosophy is one tier — "tests pass or the PR isn't ready" — applied
equally to a save format and a shrine's dressing. That is the mismatch.

| Tier | Runs | Budget | Contents | Gate? |
|---|---|---|---|---|
| **T0 Boot** | every edit | **8 s** **[M]** | headless boot + story check | yes, locally |
| **T1 Touched** | every iteration | **13–45 s** **[M]** | `./run_tests.sh --changed` | yes, locally |
| **T2 Rules** | before push | **~3.5 min** **[M]** | pure-logic suites + story checker + `.dlg` sweeps | yes |
| **T3 Integration** | CI on PR | ~6 min | T2 + one scene-load sweep + **a real export dry-run** | yes |
| **T4 Scenarios** | nightly / pre-milestone | minutes | scripted playthroughs: frame sequence + per-tick trace, diffed against the last run | **no — reports only** |
| **T5 Performance** | nightly | minutes | frame time, draw calls, shadow-light counts on the island and the ship | **no — reports only** |
| **T6 Looks & feel** | when the work is visual | human + agent | comparison sheets, frames, your judgement | **no** |

Three rules make it work:

- **A gate may assert a rule, never a fact about content.** "A ★★★ soup needs
  boiling water" is a rule. "There are 33 items" is a fact.
- **Scenario, performance and visual tiers never block a merge.** They produce
  evidence. A regression there is a conversation, not a red tick. (Frostbite's
  published experience: screenshot gates generate false positives *and*
  negatives, and regenerating references swamps the benefit **[REPORTED]**.)
- **Anything that cannot see the art cannot judge the art.** Since CI has no art,
  CI must stop pretending to check looks at all; that job moves to T6.

T5 is new to this draft **[corrected — the sceptic was right that a 3D game on
Forward+ with no frame-time measurement anywhere is a real gap]**. The only
"performance" tool in the repo, `tools/workspace/spike_performance.gd`, measures
*acting* performances, not frame rate **[M]**.

**Save integrity, specifically:** saves are versioned (`VERSION: 2`) and a
mismatch **discards the save entirely** **[M]**. That is a defensible choice
during a prototype and an indefensible one once anyone has a real playthrough.
Worth a deliberate decision, not a default.

---

## 4. What the field offers: verified vs claimed

**Talos and Argus are real. I read the announcement and the site myself**
**[M — opened in the browser; a research subagent had been blocked by a 402 and
reported them unverifiable, so this corrects that too]**. Talos Engine is a Rust
engine by Sean Pinnock, built explicitly for Claude Code / Codex / Cursor, with
its own MCP server; early access is by invitation; 174 MB install.

What the author claims, in his words — **all of it vendor marketing, none of it
independently verified, and the headline benchmark is graded by the engine's own
checks** **[UNVERIFIED]**:

- **Deterministic simulation.** "Give the same build the same starting state and
  the same inputs, and you get the same result… If a bug happens 20 minutes into
  a game, your agent can replay the exact inputs that caused it, make a change
  and run the same test again."
- **Sub-second iteration.** "Compiling the game and launching the editor take
  your agents sub 1 second with a warm cache"; the site advertises 0.8 s from
  editor launch to playing. Scripts, scenes and shaders are editable while the
  game runs.
- **Headless parallel instances** on CPU, for a swarm of agents.
- **Argus**: "deep visibility into what's happening inside the engine. Your
  agents can inspect animations, physics, gameplay systems and UI, profile
  individual frames and take screenshots at specific points in a replay." And
  then, almost verbatim your question: *"If you hit the space bar and your
  character doesn't jump, your agent can even tell you if a menu ate the input
  or if it crossed the gap."*
- **2–3× faster task completion on half to a third of the tokens**, head to
  head. No methodology given.
- The MCP verb set is `project.create`, `behaviour.write`, `scene.patch`,
  `critic.check`, `critic.play` — note **`critic.play`**: "plays the game through
  every goal". That is the verb we do not have.

**What I take from it.** Not that we should switch engines — that is out of
scope and the claims are unaudited. Two things: first, **Argus's feature list is
the best available specification** for what §6 should build, and it is
reassuring that it reaches the same four items (replay from inputs, per-frame
inspection, frames at chosen points, input-propagation tracing). Second, and
less comfortable: **the three Talos properties we cannot replicate — sub-second
iteration, hot reload while running, guaranteed determinism — are engine
properties, not tooling.** Godot gives us a ~10 s boot and no determinism
guarantee under Jolt. No tool of ours closes that gap, and it is worth knowing
that the ceiling exists.

There is also a real, unrelated `KSamsoe/argus`: Apache-2.0, agent-driven,
exposing `observe` (a frame as ~3 KB of data), `query`, `events` and
`run`/`seek` for deterministic time travel — but **2D, v0.2.1, first public
release** **[VERIFIED from its README]**. Not adoptable; useful as a second
specification.

**Your 15 capabilities, each given a row** (verified against our own 4.7.2
binary where marked **[M]**):

| Capability | Status here |
|---|---|
| Deterministic simulation | **Partial.** Fixed 60 Hz physics tick; `--fixed-fps` disables real-time sync **[M]**. Jolt (default since 4.4) is **not** guaranteed deterministic **[REPORTED]**. Expect same-machine repeatability only. |
| Input recording & replay | **Primitives present, no recorder.** `Input.parse_input_event` triggers `_input`; `Input.action_press` only affects polling **[VERIFIED in docs]** — a strong candidate cause of "the input didn't trigger". `film.gd` already injects a press **[M]**; `GameTestSuite` has `walk`/`press`/`hold`/`release` **[M]**. Nothing records a human's session. |
| Gameplay checkpoints | **Present.** `BeatPreset` + `StartAtBeat` + `debug_commands` (`goto`, `flag`, `beat`, `quest`, `marks`) **[M]**. |
| Reproducible scenarios | **Half present.** Situation loading yes; the *input* half has no file format. |
| Runtime state inspection | **Present but scattered.** godot-ai `node_get_properties` / `scene_get_hierarchy` in the editor; nothing from a plain run. |
| Physics & collision inspection | **Partial.** `ground_contact_test` raycasts against a built slab **[M]**; nothing against real island geometry in a running game. |
| Animation / skeletal inspection | **Present and good.** `ClipCheck.measure` returns travel, loop gap and planted-foot slide in metres **[M]**; the rehearsal room renders labelled strips **[M]**. |
| Frame-level debugging | **Absent.** No step-and-inspect outside the editor. |
| Camera & composition analysis | **Present.** `capture.gd` views/markers/fov; `film.gd --log-cuts` logs each cut against the music **[M]**. |
| Input propagation tracing | **Absent.** Nothing says which node consumed an action. |
| Headless parallel simulation | **Partial.** 12-way sharded tests **[M]**; `--headless` **draws nothing**, so visual work needs rendering on. |
| Persistent game instances | **Absent** outside the editor, and godot-ai's is unreliable (`project_run`). |
| Live iteration / resource reload | **Not verified.** Not researched; editor-side only in practice. |
| Automated visual evaluation | **Absent.** No image comparison anywhere **[M]**. |
| Performance profiling | **Absent.** `EngineProfiler`/`EngineDebugger.profiler_add_frame_data()` exist in the engine **[VERIFIED in docs]**; we use neither **[M]**. |

**`--write-movie`, verified on our binary and our project** **[M]**: writes
either an AVI, or — more useful — a **numbered PNG sequence plus a WAV**
(`--write-movie out/f.png` gave 60 frames and `f.wav` in 21 s). Forces
`--fixed-fps`; pairs with `--quit-after`; quit cleanly or output can be
malformed. **Already used in this repo** for faces and the animation lab
**[M, corrected]** — just never for gameplay.

**Godot agent tooling elsewhere**: several MCP servers claim runtime inspection
and input (`godot-mcp-runtime`, Beckett, a paid "Godot MCP Pro",
`yanhuifair/Godot-MCP` claiming 386 tools). All self-reported, none verified;
and most Godot MCP servers only *edit* headlessly rather than *observe* at
runtime **[REPORTED]**. We already have a better editing half than any of them.

**LLMs judging visuals**: VideoGameQA-Bench (May 2025) puts frontier models at
up to 82.8% on image glitch detection, **with body-configuration glitches,
intricate object clipping and common-sense physics as the named weak spots**
**[REPORTED]**. That is exactly feet-in-stairs and sliding. **Do not plan to
solve clipping by looking at pictures.** Measure it; use pictures for
composition and mood, where models are good.

---

## 5. The agent feedback loop, question by question

| Your question | Today | Why |
|---|---|---|
| What does the player actually see? | **Partly** | `film.gd` plays the real moment and saves stills at named seconds. No motion in practice — though `--write-movie` as PNGs would give it today. |
| Why does a character appear to slide? | **Measurable, not measured** | `ClipCheck` gives planted-foot slide in metres — **for a clip on a rig**, not for the character walking the real island. |
| Why does a foot penetrate a stair? | **Measurable, not measured** | `ground_contact_test` checks heel and toe — **against a built slab**, not the island's stair treads. No scene-level walk trace exists. |
| Why does a camera movement feel awkward? | **No** | Feel is velocity and acceleration over time; nothing records either. |
| Why did an input fail to trigger an action? | **Rarely** | No runtime trace of which node consumed an action, and `parse_input_event` vs `action_press` is invisible at runtime. |
| Why is an NPC behaving unexpectedly? | **Partly** | Flags and quests are inspectable; nav and steering state are not. The twin's blocked walk is the proof. |
| Has a change improved the appearance? | **Yes, decently** | `capture.gd --toggle/--vary --sheet --reference` is the strongest tool we have. Keep it. |
| Has a change introduced a regression elsewhere? | **For rules yes; for looks, structurally no** | 4,407 cases cover rules; CI has no art; nothing compares a frame. |
| Can you reproduce a bug I hit while playing? | **Partly** | The situation half exists; the input half has no format. |

**The honest summary, corrected:** I am not blind. I have good instruments, all
pointed at test fixtures instead of at the game, and no way to run them over a
real situation and read the result. So I infer, and then I ask you to look.

---

## 6. Proposed architecture: compose, don't build

One command, built as a sibling of `film.gd` (a scene, so autoloads exist;
rendering on, so it can see):

```
C:/Godot/godot.exe --path . res://tools/play/play.tscn \
  --write-movie <out>/f.png --fixed-fps 60 --quit-after 600 -- \
  --scene res://scenes/prototype/intro/home_island.tscn \
  --beat  res://data/beats/last_evening.tres \
  --do    "wait:30, move_forward:120, interact, wait:60" \
  --probe "Player:global_position,velocity; Player:LeftFoot,RightFoot"
```

Writes to a scratchpad folder: numbered PNG frames + WAV (the engine does this),
and **`run.jsonl` — one line per physics tick** with the probed values, each
probed bone's world position and velocity, and the distance to the surface
beneath it.

Unanswerable questions become arithmetic:

- **Foot through stair** → `foot.y - surface.y < 0` for n ticks, with the exact
  tick and depth. *Reuses `ground_contact_test`'s raycast approach and
  `ClipCheck`'s bone lookup.*
- **Sliding** → planted-foot world velocity, in m/s. *Reuses `ClipCheck.SLIDE`'s
  definition of planted.*
- **Input failed** → the action's pressed state per tick beside the node that
  consumed it.
- **Camera feel** → camera position and angular velocity per tick; "awkward"
  becomes a spike in a curve.
- **Reproduce your bug** → `--beat` + `--do` *is* the repro file.

**Size, re-estimated: 200–250 lines** **[E, corrected down from 500]**, because
`capture.gd` is 340 lines and `film.gd` 208 **[M]** — the draft's "1,160" was
the whole `tools/capture/` directory, not the file. The honest caveat: those
tools each parse their own arguments and extend their own base class, so "reuse"
will partly mean copy. Keep the first cut to probe + input script only. **The
numeric diff and baselines are a second tool and must not be bundled.**

**Frames are for me; sound and motion are for you.** The draft blurred this and
the sceptic was right to call it a contradiction **[corrected]**: I cannot watch
an AVI. The agent-facing deliverable is `run.jsonl` plus readable PNG frames.
The WAV and any assembled video are for the director.

**Baselines without golden images in the repo.** Keep baseline traces in the
scratchpad keyed by scenario, and diff *numbers*. No binaries in git, no
reference-image churn, and it sidesteps the failure mode Frostbite documented.

**Size discipline, and I am sceptical of myself here.** This repo has twice
grown a tool layer into tens of thousands of lines with its own 803-case test
suite. So: one smoke test, not a suite; no new `addons/`; **if it is not in
daily use three weeks after it lands, delete it.** And do not build it at all
until the §9 experiment says it works.

**Precedent, and it is a good one.** Every visual instrument we own was built
reactively, inside the task that needed it: `capture.gd` during the island
close-up pass (29 Nov, #280), `clip_check.gd` during the animation-artist work
(7 Dec, #426), `film.gd` during the cinematic night itself (11 Dec) **[M]**.
That is `studio.md`'s "no tools on spec" rule working as intended, and it is
exactly the shape I am proposing: build the trace *while* fixing the stairs, not
before.

**Removing infrastructure beats adding it everywhere else in this report.**

---

## 7. The benchmark problems

| Problem | Today | With the trace |
|---|---|---|
| **Feet clipping through island stairs** (#549–#552) | Measurement code *was* written (`0505b9af` "Check the rock supporting the boots after a climb settles") — so the draft's claim that it "was never verified" was unfair **[corrected]**. What is true: it was verified against built fixtures, and you still report the problem. That makes it the single best example of (f) — passing tests, visible fault. | A walk down the real treads, penetration depth per tick. |
| **Awkward movement away from the opening bench** (#302, #436) | No numeric handle at all. | Velocity and acceleration leaving the bench, plus 60 readable frames. |
| **Character posture and locomotion** (#524, #570) | Well served by the rehearsal room — labelled strips per clip. | Adds gait *in situ*, not only on the rig. |
| **Combat animation and responsiveness** (#524) | Worst case. Timing *is* the feature, and the tests name the ticks, so improving feel means editing constants. | Input-to-response latency per attempt; retiming becomes a measurement. |
| **Opening cinematic composition** (#436) | `film.gd` + stills + seven framings. | Watch the cut. "Is it a hold or a skip" answers itself. |
| **Environmental visual improvements** | Already well served by `capture.gd --toggle --sheet --reference`. **Keep as-is.** | Unchanged. |
| **Quest progression and dialogue** | Well served: the story checker and registry are real nets. | Unchanged, minus verbatim-wording assertions. |

**Measured time-to-first-feedback today:** 59 s cold import → 8 s to know it
boots → ~40 s for a subsystem → 21 s for 60 readable frames of the real game
**[M]**. The mechanics are cheap. The expensive part is that afterwards the
agent still asks you whether it looks right.

---

## 8. Agent instructions: what to cut

1. **"Add or update gdUnit4 tests for gameplay logic in every task."** The most
   expensive sentence. **Replace with the tier policy: a test when a *rule*
   changes; no test when *content* changes; never a test that enumerates
   authored content.**
2. **"Codex reviews every code PR … keep asking until Codex gives the
   go-ahead."** An unbounded loop against a reviewer with no stake in whether
   the game is good; mean 4.8 comments per PR **[M]**. **Narrow** to PRs
   touching save/progression, data formats, the story registry or shared
   systems. *(I did not measure Codex round counts or sample its findings, so
   the size of the win is* **[H]***.)*
3. **"Plan and discuss before writing code … wait for explicit approval"** for
   every non-trivial change. It serialises creative work on you; your own
   standing-approval run (#349–#356) is the counter-evidence. **Keep approval
   for architecture and spend; drop it for creative work inside an agreed area.**
4. **`AGENTS.md` by hand** — 101/119 duplicated lines **[M]**. Generate it.
5. **"Every code PR includes click-by-click try-it-in-the-editor steps."** This
   has the agent writing *verification instructions for you* instead of
   verifying. Once traces exist, the PR carries the numbers and the frames.
6. **`docs/godot-notes.md` at 216 KB**, which the instructions must then warn the
   agent never to read. A document that has to be defended against is not an
   asset.
7. **`python` vs `py`.** The draft claimed there is no Python here; wrong —
   `py -3` is **Python 3.14.3** **[M, corrected]**, only the bare `python` alias
   fails. Worth one line in `CLAUDE.md` so no future session loses time to it.
8. **66 stale worktrees, 4.7 GB of art, and the junction hazard** that already
   cost you an art wipe once. Worth a cleanup pass.
9. **Nothing re-checks a branch against the base it is actually merging into.**
   #513's PR run finished 27 seconds before #512 merged, and #513 then merged on
   its stale base and broke `main` **[M]**. With several parallel worktrees this
   will recur. Cheapest fix: before merging, require the branch to contain the
   current `origin/main` (one `git merge-base --is-ancestor` check — the same
   test `pr-flow` already applies to the user's workspace), and re-run if it
   does not. **This is a one-line addition to the merge step, and it is the only
   process I would *add*.**

**Four modes, each with its own rules** (extending `studio.md`'s "name the
mode"):

| Mode | Approval | Tests | Review |
|---|---|---|---|
| **Sketch** (throwaway, never merged) | none | T0 | none |
| **Creative** (dressing, dialogue, staging, tuning, looks) | none inside an agreed area | T0–T1; **no new tests**; content snapshots may be deleted | you, by watching |
| **Systems** (gameplay rules, save, data, parsers) | plan first | T2 + a new rule test | Codex |
| **Infrastructure** (tools, CI, instructions) | plan first | smoke test only | Codex |

---

## 9. Roadmap, costs, risks

**The experiment first — one session, throwaway, nothing merged.** Minimum
`play.gd`: probe + `--do`, no movie, no baselines. Point it at
feet-through-stairs on the island's real treads. **Success: the agent names the
tick, the depth and the cause, and the number goes to zero after its fix.**
Failure: the trace doesn't localise it — then drop the build entirely and do
only the subtractions. *(The draft made "shows you a clip" part of the success
test; that was circular, since the clip needs you* **[corrected]***.)*

| # | Work | Cost | Benefit |
|---|---|---|---|
| 0 | **#592: hold islanders still in every island-walking suite** | hours | **4 of the last 5 red `main` runs** |
| 1 | Split or speed `export_list_test.gd` | hours | **22% of all test time** |
| 2 | Delete content-snapshot assertions at the named locations | hours | content changes stop editing tests |
| 3 | Rewrite tuning-pinned combat/camera/terrain assertions as relationships | a session | **unblocks combat feel work** |
| 4 | Reachability check, then delete only the provably dead legacy classes | a session | removes doubled coverage safely |
| 5 | Generate `AGENTS.md`; fold `testing-details` into one testing section | hours | one copy of the policy |
| 6 | Adopt the four modes and the tier policy in `CLAUDE.md` | a session, your sign-off | the change that makes the rest stick |
| 7 | `play.gd` proper — **only if the experiment passed** | a session | the actual bottleneck |
| 8 | Add T3's export dry-run and T5's frame-time probe | a session | the two gaps nothing covers |
| 9 | Worktree and art-cache cleanup | hours | faster cold starts |

**Risks:**

- **The tool becomes the next workspace layer.** The real danger. Mitigations
  are self-policed, which is a weakness I can't engineer away: the cap, one
  smoke test, the three-week delete rule, and your willingness to hold me to it.
- **Cutting content snapshots removes some genuine coverage.** A few are real
  (the slope invariant, the walkability checks). They must be *rewritten*, which
  is why I listed locations rather than a percentage.
- **Narrowing Codex loses a real reviewer.** Narrow, don't remove; and I have
  not measured how often Codex is right.
- **Frames must never become a gate.** The moment a frame diff blocks a merge we
  have rebuilt the problem.
- **Bus factor.** The entire look of the game lives in one private 4.7 GB repo
  and your workspace clone. Nothing in this review improves that.

### Not covered

Performance beyond adding T5; export and packaging health beyond adding a dry
run; asset-pipeline robustness; save migration beyond naming it; onboarding a
second human (the instruction set has no human entry point); and any judgement
resting on a rendered frame, since **this worktree has no art**.

### What I think you inadvertently made harder

You asked, so: test everything, review everything, plan-and-wait on everything
were each individually reasonable, and together they taught the agent that
*finishing* means passing checks rather than making the thing good. Then,
because nothing composed the instruments onto a real situation, the only
judgement that actually mattered was the one left to you. The fix is not fewer
tests as such — it is moving the agent's definition of done from "green" to
"I measured it, here are the numbers and the frames".

---

## 10. Addendum: is deterministic play the answer?

Added after the director challenged the first pass with: *local iteration takes
tens of minutes, unit tests are the wrong instrument for visual behaviour, and
deterministic play judged frame by frame would be better.* I tested the premise
and the proposal rather than arguing.

### The premise: local iteration

**The suite is not intrinsically slow. On this machine, with nothing else
running: 218 s — 3 min 38 s — for 4,432 cases, 0 failures, 0 flaky, 0 orphans**
**[M]**. So "tens of minutes" is not the suite's cost; it is the cost of *how we
run it*. Four contributors, all measured or read in the code:

1. **`--changed` degrades to "run everything" for exactly the changes creative
   work makes.** Read in `run_tests.sh`: a changed *scene, data file, `.dlg`,
   test base, `project.godot` or addon* means the whole suite runs, by design —
   *"the only safe default is everything"* **[M]**. Dressing a room or editing a
   line therefore gets the worst case, every time.
2. **Contention.** The runner's own header records it: 8 copies took 263 s, 12
   took 204 s. A second run, an open editor or a parallel session shares the
   same cores and both slow down **[M]**. A Claude session plus a Codex session
   plus an editor is how 3½ minutes becomes fifteen.
3. **Repetition.** The loop is change → full run → push → CI (5.6 min) → Codex →
   change → full run. Nothing in the instructions says to run less than
   everything.
4. **Cold start.** 59 s of import per fresh worktree, and there are 66 of them
   **[M]**.

**Against that, the visual loop costs about 20 s**: a real game run, rendering,
recording readable frames **[M]**. That is the ~10× the director is sensing. The
instinct is right.

### The proposal, part 1: deterministic replay — **achievable, and nearly free**

I ran the same scene twice and compared every frame's checksum **[M]**:

| Scene | Identical frames | First divergence |
|---|---|---|
| `scenes/prototype/bunk_room.tscn` | **120 of 120** | none |
| `scenes/prototype/sea.tscn` | 6 of 120 | **frame 6** |
| `scenes/boot.tscn` | 12 of 120 | frame 6 |

So a quiet scene already replays **bit-identically** under `--fixed-fps`, and
the engine is not the obstacle. What breaks the busy scene is ours and it is
small: **12 `randomize()` calls** (clock-seeded) and **21 uses of the global
RNG** across 11 files **[M]** — `bow_spray.gd:25`, `leaping_fish.gd`,
`islander.gd:80`, `chatter.gd:69` and so on.

**And the fix is already half-built.** The convention in this codebase is
already dependency injection: `islander.gd` and `chatter.gd` do
`if rng == null: rng = RandomNumberGenerator.new(); rng.randomize()`, and
`FishingLine._init(seed_value)` seeds from an argument. Tests already inject
seeded generators. What is missing is **one switch that pre-seeds those sites
from a single master seed.** That is plumbing, not redesign. *(That seeding
actually produces identical frames in `sea.tscn` is* **[H]** *— I located the
cause by grep and did not patch production code to prove it.)*

Two bugs found in our own filming tool while checking this, both one-liners,
both of the exact class the director keeps hitting **[M]**:

- `film.gd:_press_skip` uses `Input.action_press`, which **does not trigger
  `_input`** — only polling sees it. Any handler listening on
  `_input`/`_unhandled_input` is invisible to our synthetic input. This is
  literally "why did the input not trigger".
- The same function measures its hold with `Time.get_ticks_msec()` — the **wall
  clock** — while `--fixed-fps` decouples game time from it. The hold is
  therefore a different length in game time on every run. That is a plausible
  direct cause of *"Film a skip, and find out it is a hold"*.

### The proposal, part 2: judging by frames — **right for half the questions**

Here I disagree, with evidence.

**Frames are the wrong judge for the bugs we actually keep hitting.** The
published benchmark (VideoGameQA-Bench, May 2025) puts frontier models at up to
82.8% on image glitch detection but names the weak spots precisely:
**body-configuration glitches, intricate object clipping, and common-sense
physics** **[REPORTED]**. Feet through a stair tread and a sliding foot *are*
those categories. Shown a frame of a boot intersecting a tread I would quite
plausibly call it fine. A number will not.

There is also a cost problem the test suite does not have: **two seconds of game
at 60 fps is 120 images.** I cannot read 120 frames. So a frame-judging loop
needs something to say *which* frames to open — and that something is a number.

**The split I would actually make:**

| Question | Judge |
|---|---|
| Composition, framing, light, colour, mood, staging, "does this look like the painting" | **Frames.** I am good at this, and `capture.gd --sheet --reference` already does it well. |
| Contact, penetration, foot slide, velocity, timing, input latency, "did the action fire" | **Numbers.** A per-tick trace. |
| Which frames to look at | **Numbers, then frames.** The trace is the index. |

So: not "frames instead of tests", and not "tests instead of frames". **A
deterministic scenario run that emits both, where the trace tells me where to
look and the frames tell you whether it is beautiful.**

### What this changes about the recommendation

Mostly it makes it cheaper and reorders it. The §6 tool is the same tool; the
determinism switch joins it; and three of the four causes of slow local
iteration need no tooling at all:

| # | Do this | Cost | Effect |
|---|---|---|---|
| A | **Stop running the full suite during iteration.** T0 boot is 8 s; a named folder 13–42 s. Nothing requires more until you push. | an instruction change | the biggest single win, and it is free |
| B | **Fix `--changed`'s scene/data fallback**: select the suites that *load that scene* (greppable) instead of everything. | hours | removes the worst case from exactly the creative loop |
| C | **#592 — hold islanders still in walk suites.** | hours | 4 of the last 5 red `main` runs, *and* a precondition for deterministic replay of any walk |
| D | **Seed the 12 + 21 RNG sites from one master seed**, and add a two-run frame-checksum check to prove it. | a session | deterministic replay |
| E | Fix `film.gd`'s `action_press` and wall-clock hold. | minutes | synthetic input that behaves like a player's |
| F | Then the scenario runner (trace + frames), as §6. | a session | the loop the director is asking for |

A, B, C and E are subtraction and repair. Only D and F are new, and D is
twenty-odd lines in files that already expect it.

## Appendix A: what the first draft got wrong

Thirteen conclusions were overturned between the first draft and this one — by a
sceptical reviewer, by the CI forensics, and by my own re-checks. Worth reading
on its own, because it is a fair sample of how this workflow fails: plausible
inferences from tool headers and commit titles, each one cheap to check and
none of them checked until something forced it.

1. **"Delete the legacy 2D layer and its ~225 tests"** — would have deleted
   coverage of `GameState`, the live autoload the whole 3D game uses. **Failed.**
2. **"The agent cannot measure sliding or foot contact"** — `ClipCheck` and
   `ground_contact_test` already do, against fixtures. **Failed; reframed as
   "the instruments exist but are not composed onto real scenes".**
3. **"We have never used `--write-movie`"** — `docs/face-animation.md` and
   `animation_lab.gd` use it. **Failed.**
4. **"Video gives the agent motion and sound"** — I cannot read an AVI.
   **Failed; replaced with PNG frames for the agent, audio for the director.**
5. **"About 500 lines", "capture.gd is 1,160 lines"** — 340 and 208. **Failed;
   re-estimated at 200–250.**
6. **"1,838 commits proves the workflow isn't paralysed"** — mixes merge and
   non-merge commits, and commit count measures neither productivity nor churn.
   **Dropped as evidence in both directions.**
7. **"#436: 32 commits in one night"** — 13 on `main`, 32 across all branches,
   and several are the tool and the hand-over, not retries. **Qualified.**
8. **"No Python on this machine"** — `py -3` is Python 3.14.3. **Failed.**
9. **Missing from the draft entirely**: frame-time and draw-call measurement,
   export health, save migration, art-less CI, bus factor, human onboarding.
   **All added.**
10. **"Two green branches merge into a red main"** — true for 1 of 5 main
    failures (#513, a stale base merged without a re-run); the other 4 are one
    known islander non-determinism. **Qualified, and the fix reassigned to #592.**
11. **"Flakiness is genuinely low"** — 6 of 29 failures. **Failed.**
12. **"Content-snapshot tests are the problem"** — too blunt. The suites carrying
    those snapshots are also the ones catching the real bugs. **Reframed as
    "keep reachability, cut snapshots", including within one file.**
13. **"Talos/Argus is unverifiable"** — a research subagent hit a 402 and
    reported it as a single unfetchable post. I opened it in the browser pane
    and read both the announcement and `talosengine.ai`. **Failed; §4 rewritten
    from the primary source.** A reminder that "the agent could not fetch it" is
    not the same as "it is not there."

## Appendix B: method

Co-change analysis over all 1,359 non-merge commits by bucketing
`git log --name-only`. CI statistics over the last 300 `tests.yml` runs via
`gh run list`; failure classification over all 29 failures. PR statistics over
the last 60 merged PRs (316 merged in total). Per-suite timings read from
`reports/suite_times.txt` in the main checkout (418 suites, written by the
sharding balancer). Timings measured in this worktree on 16 December 2026 with
Godot 4.7.2, one run each, with other work on the machine — indicative to ±20%,
not benchmarks. **The 4.7 GB of third-party art is absent from this worktree**,
so the cold-import figure is a lower bound and no visual judgement here rests on
a rendered frame. Test classification came from a subagent over a hand-picked
stratified sample (~18% of cases); I verified the headline examples by reading
the lines. Research on Talos/Argus and engine capabilities came from a second
subagent with per-claim labels; I re-verified every Godot CLI claim against our
own binary, and re-read the Talos announcement and `talosengine.ai` in the
browser pane after the subagent was blocked. A third subagent attacked the draft
(Appendix A); a fourth classified the CI failures (§2a).
