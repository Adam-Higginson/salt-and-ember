# Salt and Ember

## Stack
- Godot 4.7, GDScript only (no C#).
- Use Godot 4 APIs only: CharacterBody3D, `await`, AnimatableBody3D. Never Godot 3 APIs (KinematicBody, `yield`).
- Typed GDScript everywhere: type every variable, parameter and return value (enforced as errors; see Code style).
- 3D, Forward+ renderer (switched from Compatibility in #61). See `docs/look.md` for the painted environments and stylised character materials.
- The 2D world layer (2D player, props, customers, tilemap) is legacy, being replaced by the 3D prototype in `scenes/prototype/`. Don't extend it.
- Godot binary: `C:\Godot\godot_console.exe`

## The game
A 3D adventure in the spirit of Ocarina of Time, about carrying a small light through a frightening sea, and how warm a kitchen feels when you get back. You are the kid who woke the lantern, a small light spirit who is now your friend, and together you bring light back to places that have lost it. When the great chain that holds your island breaks, the sea sweeps you away into the Grave of the Lanterns and a ship finds you. Home hasn't gone anywhere you can't follow: like all the islands it has drifted off through the fog (you lose no memory), so you join a crew sailing between fog-wrapped islands to find it, guided by each island's cooking and songs and by the taste of your twin's fish stew. Ashore: exploring, gathering, puzzles and OoT-style duels against fog-touched creatures. Aboard: the ship is a safe hearth, and the galley, where you cook for the crew, is its heart. The hands-on cooking system carries over from the earlier restaurant design.

Use greybox placeholder shapes until real art is added.

The full design lives in `docs/gdd/`, split by topic. Before a gameplay task read `docs/gdd/README.md` (the index: one line per file, and every heading mapped to its file), then only the sections you need; never read the whole design. Keep it up to date when the design changes: edit the file that holds the section, and the index if you add or rename a heading. (`docs/GDD.md` is only a pointer to it now.)

Before a design or creative task, read `docs/studio.md`: what the game should feel like, the tests for a new idea, how the user and the agents work together, the current focus and the friction log. Use its principles when proposing or challenging a feature.

## Architecture
- Dish and ingredient definitions are Resource files under `res://data/`.
- Before adding a recipe, station or cooking interaction, read [The fireside cooking foundation](docs/gdd/crew-cooking-storage.md#the-fireside-cooking-foundation). Build on the shared session and existing reactions. Use `data/cooking/garden.tres` as the working example.
- Keep gameplay logic out of UI scripts.
- **Everybody reacts to the knife, thrown things and fly-pasts (#949).** A new `Crewmate` does by default, and a new weapon, throwable or fast way to move announces itself through `Commotion`. Read `docs/gdd/conversations-and-books.md`, "Startles", first.
- **Things to smash (#1209).** Pots, barrels and crates the knife breaks are in `scenes/props/breakables/` (`Breakable`): drag one in and set what's **Inside**. Use these rather than making another, and never put hearts or endless money in one. Live physics throws the pieces. A new one is cut by `tools/props/break_up.py`, and a new weapon calls `Breakable.swept` where its blow lands. Read `docs/gdd/architecture.md`, "Things to smash", first.
- **Everyone in the world leaves its mark, and the water leaves its mark on them (#1210).** Every character, creature and animal leaves prints in soft ground (`Treads`) and is wet up to wherever the water came, then drips and dries (`Soaking`). A person gets both by being a `CharacterModel`; a new creature calls `Traces.give` (`scripts/ground/traces.gd`) once its model is on. One that truly can't is listed with its reason in `data/ground/no_traces.txt`. A test checks. New standing water joins the group `Traces.WATERS`; a new soft surface goes in `GroundPrints.SOFT`.
- **Animals (#1238).** Every animal is a scene in `scenes/wildlife/` whose script extends `WildAnimal` (`scripts/life/wild/`): drag one in, move its markers, set its hours and nerve. A near call always comes from a body: use `WildVoice`, never a `BedShot`. Places fall quiet through `Hush`, and anything loud goes through `Sneaker.noise` or `Commotion`. What an animal remembers is a story flag, never `Kept`, which First Voyage doesn't save. One that goes on its feet extends `WalkingAnimal`, which has the walking, turning, hopping and bolting. One with a day of its own gets a `DailyRound`, and one that warms to people a `Trust`. Nothing in `scripts/life/wild/` may name an island. Tests check. Read `docs/gdd/architecture.md`, "Animals", first.
- Dialogue in a cutscene always uses the full dialogue banner. Speech bubbles are only for lines said while the player has control.
- **What the player's character says is always a reply to pick** (`- text -> section`), even when there is only one. Never a `hero:` line. A test checks it.
- **Never type a button name into a script, a scene, a `.dlg` or a `.tres` (#1050).** Prompts must match the controller in the player's hands (Xbox, PlayStation, Nintendo, or keyboard and mouse). In code ask `InputGlyphs` (`scripts/input/input_glyphs.gd`); in words that are written down, name the action: `{button:lock_on}`.
- **Shops show real 3D goods, never a list or menu (#843).** A shop is a `ShopCounter` with a `ShopGood` on the counter for everything it sells or buys, and the player picks things up from there. A new item for sale needs a 3D model. The steps are in `docs/working-in-the-editor.md`, "Shops".
- Every story flag and fact is listed in `data/story/registry.txt` (new flags start with `home_`, `ship_` or `cove_`). Add a flag there before using it. `tools/story/check.sh` (and the tests) fail on a name that is misspelt or missing: flags, cutscenes, marks, shots, clips, animation tracks.

## Public repo
- This repo is public. Third-party art and audio go in `assets/third_party/`, which is gitignored: never commit anything from it, and never commit keys or tokens.
- **The art is backed up in a private repo (#142)** (`Adam-Higginson/salt-and-ember-assets`, cloned as `assets/third_party/`). Say when a task changed the art, so the user knows to back it up. The backup steps and how to clone it into a new worktree are in the `.claude/skills/art-assets/SKILL.md`.
- Our own placeholder art (generated, not third-party) lives in `assets/placeholder/` and is committed. Its cloth, paper and painted textures are painted soft by `tools/textures/paint_placeholders.sh` from the pixel-art originals in `tools/textures/originals/` (#135): change an original or a recipe and run it again; don't hand-edit the painted PNGs.
- Two exceptions are committed because the game needs them to look and sound the same for everyone, each with its licence file beside it: fonts under the SIL Open Font Licence in `assets/fonts/`, and CC0 sounds in `assets/audio/`. Anything else third-party still needs asking first.

## Find a model first
Before making, downloading or paying for a model, search the [local model dictionary](tools/art/MODELS.md) with `py tools/art/models.py blue pitcher` (substitute your keywords). Try broader words and synonyms too. Check the actual model and where it is used. A result marked `main` is only in the main art library, and `missing` is a reference with no file. If the library is unavailable, check the art setup before concluding we need a new model. All approval rules still apply.
- Give new private models a neighbouring `<stem>.model.json` with a description and useful tags, then run `py tools/art/models.py --refresh` and verify a search. Keep models, private metadata, images and the generated index out of the public repo.

## Meshy and Tripo (3D models)
We pay for two generation services. **For both: credits are real money.** Before any paid step, say what it is and what it costs, and wait for the user's go-ahead. Generated files go under `assets/third_party/`, which is gitignored: never commit them. Checking Meshy's balance is free (`meshy balance get`); do that rather than guessing whether there is money to spend.
- **Meshy** is a paid subscription for crew and creature models. Costs in credits: a picture 9, an edit 12, a model 15, a rig 5. We don't buy its animations (see "Characters"). Show the concept picture and get it approved before making the model. Files go in `assets/third_party/meshy/<name>/`. The recipe and gotchas are in `.claude/skills/art-assets/SKILL.md` and `docs/meshy.md`.
- **Tripo** means the user's **Tripo Studio** account, always: the `tripo-studio` MCP server (tools named `mcp__tripo-studio__*`). **Never use the `tripo` server** (`mcp__tripo__*`): it bills a separate developer account that the user doesn't keep credit in, so its balance of 0 says nothing about whether there is money to spend. Studio spends the user's Studio credits. Its tools can't show the balance or cap the spending, so say that instead of guessing. They can't confirm what a step will cost either: give the credit rule in the tool's description if there is one, or say the cost is unknown, and still wait for the go-ahead. The steps are `tripo_text_to_model` or `tripo_image_to_model`, then `tripo_get_model_task` until it finishes, then `tripo_export_model`, `tripo_get_model_task` again for its `export_id`, and `tripo_get_model_export` for the download link. Files go in `assets/third_party/tripo/<name>/`, never anywhere else in `assets/`, which would commit them to a public repo.

## Reading the docs
- Read `docs/gdd/README.md` then only the files you need. `docs/godot-notes.md` is about 190 KB: grep it by heading, never read it whole.

## Voyage journal
Use the [journal-artist skill](.claude/skills/journal-artist/SKILL.md) when planning
a new quest, gameplay mechanic, tutorial, scripted introduction or discovery, even when
the task never mentions the journal. Also use it for any change to a journal entry.

- In the plan, identify what the player learns, the exact moment they learn it and
  which spread to add or revise. If nothing needs recording, say why.
- When a script introduces something the player should remember, include the entry
  and its trigger in the same work. Use `scripts/reading/voyage_notes.gd`
  and the shared unread book icon under the hearts. Never invent a separate popup
  or mark a page read just because the journal opened elsewhere.
- **A new recipe always announces itself.** Whenever the player learns one, the pot icon
  (`assets/journal/new_recipe.png`) flashes under the hearts beside the book icon, then
  waits until its page is read. It happens by itself for a recipe set up as the skill's
  "Recipes" section says: never teach one any other way.
- Check discovery order, saves, the reveal and the HUD in play. Include the trigger
  and how to see the new writing in the PR test steps.

## Crafts and XP
When you plan a quest, job, fight or dish, the plan says whether it should pay Cleaning,
Combat or Cooking XP: recommend it where the work is real practice, or say why not. The
rules are in `docs/gdd/player.md` ("Crafts and XP"): pay at the deed with `Game.crafts.grant`,
with a source id per job in `data/crafts/<craft>.tres`. Better work pays more, and repeats
pay less. A level brings an ability, never a stat.

## Saving
Every plan for a quest, mechanic, prop, minigame or place says what the player could lose by
quitting there and how it is kept, or why nothing needs keeping. The steps are in the
[save-system skill](.claude/skills/save-system/SKILL.md).

- Build the saving in the same work as the feature, never as a follow-up. After loading, the
  player must still be able to finish.
- If a change alters the meaning of something a save already holds, raise `SaveGame.VERSION`: older voyages
  then can't be continued. Don't write conversions. This ends, and old saves must load, once a
  build goes to players whose progress must be kept.
- The player can save anywhere on the home island, so a prop there whose state no flag remembers
  joins `Kept`, or is listed with a reason in `data/story/not_kept.txt`. A test checks.
- The PR's test steps include saving partway, loading, and finishing.

## Characters
- **New movement is made with Kimodo (free, from words, on this PC) or by hand in Blender** (Adam, 2 January 2027). Never buy a motion clip, from Meshy or anywhere else. Kimodo does whole bodies, not fingers or faces. Read `docs/kimodo.md` first; the tool is `py tools/kimodo/moves.py`.
- **Any change to how a body moves** follows `.claude/skills/animation-artist/SKILL.md`, whatever the task is about: measured on every frame (`py tools/anim/motion.py check NAME CLIP`), looked at, and scored against `believable.md` beside it. Clean numbers alone don't pass it.
- A person's body and moving face are built by one command from a recipe: `python tools/character/character.py build <name>` reads `data/characters/recipes/<name>.json`. The fields, options and fault list are in `docs/characters.md`; the step-by-step is the `character-artist` skill (`.claude/skills/character-artist/SKILL.md`). A new body clip for an approved character goes through `python tools/character/clip.py` (`add`, `watch`, `approve`); the step-by-step is the `animation-artist` skill (`.claude/skills/animation-artist/SKILL.md`).
- A build only ever makes a numbered candidate. **Never run `approve --replace`, or point a scene or `Person` at a new model, without the user's say-so.**

## Task tracking (essentials)
The full flow (branch, PR, Codex, merge, board commands) is in `.claude/skills/pr-flow/SKILL.md`: use it whenever you start a task, open or update a PR, or merge.
- The backlog is GitHub Project #1 owned by `Adam-Higginson` (columns Todo, In Progress, In Review, Done). Each task is an issue in `Adam-Higginson/salt-and-ember` on the board.
- The coding agent works on GitHub as the user's own account, `Adam-Higginson` (8 December 2026: the `adam-higginson-claude` machine account was dropped, because Codex refuses review requests from it and the desktop app's Auto-fix only works on a PR the signed-in account opened). Before the first GitHub write in a session, verify the account on the connection you will use. For the CLI, run `gh api user --jq .login`. If the CLI is unavailable, unauthenticated or unable to reach GitHub, use the connected GitHub app’s authenticated-user lookup (`get_user_login`) and perform the authorised operations through that app. The login must be exactly `Adam-Higginson`. Stop and tell Adam if the login differs or cannot be verified. Recheck when changing connections. A verified fallback needs no separate approval. The same repository scope, branch protections, private art separation, review and merge permissions apply. CLI examples below also permit equivalent GitHub app operations. Never print or handle the token. This account can write wherever the user can, so keep every `gh` call to this repo, `salt-and-ember-assets` and the board. The `Co-Authored-By` line on each commit is now the only thing marking the agent's work.
- Each task runs in its own git worktree on its own branch, usually as a separate Claude session the user can open and steer. The main chat coordinates from a clean `main` and doesn't do task coding in its own folder.
- The user chooses which task to work on. If none was given, list the Todo items and ask.
- **A direct request authorises the work.** When Adam asks for a fix, implementation or iteration, briefly explain the approach and proceed. Do not ask him to approve the same work again. This includes routine technical and creative decisions within the requested scope, even when a local skill or Director Mode workflow calls for a plan check. For substantial work, cover the affected areas, edge cases and verification. Mention meaningful assumptions at handoff.
- Keep brainstorming, review and plan-only requests advisory. Ask when a consequential choice is genuinely unresolved or the work would materially change direction. Keep explicit safeguards for spending, destructive actions, new issues, plugins, project settings, replacing approved assets and the user's Studio workspace.
- **Standing approval: the editor workspace programme** (#349 to #356, 4 December 2026). Its issues skip the plan-approval step and merge once CI is green and Codex is clean, as `docs/workspace/plan.md` sets out with the user's own words. Everything else here still applies.
- Each task goes through a branch (`<issue-number>-<short-slug>`, or `docs/<slug>` for docs) and a PR the user reviews. Reference the issue in commits (`... (#12)`). The PR body has `Closes #<n>`, how it works, and the test steps; open it with plain `gh pr create` (no `--reviewer`: the user is the author now, so GitHub won't let them be asked to review it, and it shows under their own pull requests), then, for code PRs, ask Codex to review (details in `.claude/skills/pr-flow/SKILL.md`). **Codex reviews every PR that changes code** (scripts or tools). PRs that only change docs, layout or cutscenes (`.md`, scenes, `.dlg`, data; no scripts) get CI only. For code PRs:
  - The command is `gh pr comment <n> --body "@codex review"`. Check Codex didn't refuse it.
  - Triage every comment.
  - Ask again after each pass's push (see "One gate per pass" under Three loops), until Codex gives the go-ahead on the latest commit, before calling the PR ready. Then move the card to In Review and tell the user.
- **Merge your PR yourself when it is ready; you don't need the user's say-so** (their decision, 23 December 2026). Nothing on GitHub enforces the checks, so they are yours to make, on the latest commit:
  - CI is green (`gh pr checks <n>`). Wait for it, then use plain `gh pr merge <n> --merge`: `--auto` merges at once here.
  - For a code PR, Codex has given the go-ahead. When Codex is at its usage limit, a fresh Claude reviewer who hasn't seen your reasoning stands in.
  - No review comment is unresolved, and any art the PR needs is backed up.
  - **Leave it open** if the user asked to see or try it first, or if someone else is still working on it.
  - Merge permission does not extend the scope of the work or waive the explicit safeguards above.
  - Tell the user what you merged and how to try it. Then clean up the branch and worktree (steps in `.claude/skills/pr-flow/SKILL.md`).
- Never commit directly to `main`: it is protected and only accepts PRs. This includes changes to `AGENTS.md`, `CLAUDE.md`, and docs, which go on a `docs/<slug>` branch.
- `CLAUDE.md` is the Claude Code copy of these rules. Change it with this file.
- Open issues only when the user agrees to them (use the `Prototype` or `MVP: Prologue` milestone); otherwise suggest follow-ups and bugs to the user.

## Reviews on request
When the user says **"get reviews from ..."** (design, feel, art, animation, audio, code), follow `.claude/skills/reviews/SKILL.md`. Each reviewer's brief is `.claude/agents/<name>-reviewer.md`: give it to a separate agent, or if you can't start one, say so rather than reviewing your own work. A verdict counts only for the version that was reviewed: if what it judged changes, ask again before calling the work done.

## The user's workspace
- `C:\Godot\Projects\salt-and-ember-studio` (and its `-staging` copy) is the **user's own**: where they author in Godot, run by `tools/studio/studio.sh` (`docs/working-in-the-editor.md`, "Your workspace"). You may read it and `git fetch` from it.
- Write there only when the user asks in this conversation, only after they have saved in Godot, with a checkpoint before and after (`.\studio checkpoint "..."`).
- Never switch branches, reset, clean, stash, pull, rebase or push there (`studio` itself sends checkpoints to the private backup). Never run Godot on it except to read the user's open editor, and never `project_run` it (it saves open scenes).
- **One exception, to back up art:** when the user authorises it in the current conversation, you may commit and push inside the workspace's `assets/third_party/`, to the private art repo (`salt-and-ember-assets`) and nowhere else, staging only the files meant to be backed up. It never lets you push the workspace's game repo: nothing from the game workspace goes to the public repo except through a pull request.
- **Enforced:** it's a separate clone, pushing from it to the public game repo is disabled, and `studio` sends checkpoints only to a private repository of the user's. **Everything else is only this rule.**
- Publishing their work is in `.claude/skills/pr-flow/SKILL.md`. Before a task changes a scene, check the workspace for unpublished changes to it and agree the order with the user.

## Three loops
Keep them apart (#598).
- **Experimentation** (props, cameras, light, dialogue, staging, tuning): experience a change the cheapest way, usually by rendering and looking. Try twenty camera positions without twenty checks: no tests or `tools/verify.sh` after each adjustment, no new tests for artistic changes, no review of single experiments.
- **Verification**, when a piece of work hangs together: play or photograph that part of the game, check its behaviour with targeted tests and `tools/verify.sh` (boot and story check; `--render <scene>`, `--play <suite>`), keep the evidence, and judge whether the experience got better. Passing tests alone don't finish a player-facing task.
- **Integration**, for what you're keeping: the full suite green **in CI** on the latest commit, Codex on code PRs, then merge. Validate what you merge against the current `main`, and don't rerun the suite on an identical revision that has passed it (a new commit is a new revision).
- **One gate per pass** (21 December 2026: a single visual pass was taking hours, because every small commit ran the full suite, a push and a Codex round). While a PR is still in a creative pass, push once per coherent pass, not per commit. Before that push, run the headless check and the suites for what you changed (plus a windowed look at any shader you changed), and let CI run the full suite. Ask Codex once per pass, after that push, and fix its findings in the next batch instead of stopping the look work to run a suite for them. A green CI run and Codex's go-ahead, both on the latest commit, are what make the PR ready. If waiting on tests or reviews is taking longer than looking and changing, stop and say so. Auto-fix wakes a session on every Codex comment; on a visual PR the user may turn it off for the pass.

Work matures from experimentation through creative refinement and stabilisation to production readiness. A creative task may rightly need no new test.

## Workflow
- After changing scripts, run the project headless to catch script errors:
  `C:/Godot/godot_console.exe --headless --path . --quit-after 300`
- **Heavy jobs take turns.** An import, or a test run over several copies of Godot, waits for any other to finish (`tools/turn/turn.py`), because several at once all crawl. The graphics card has its own turn, which Kimodo, filming (`motion.py`, `cut.py`) and speed measuring (`tools/perf/`, run through `tools/quiet/godot.py`) take by themselves. Import with `py tools/art/art.py import`, never by calling Godot with `--import` yourself, and run both in the background, since the wait can outlast a command's time limit. `py tools/turn/turn.py status` says whose turn it is.
- Commit after each working step with a clear message.
- Ask before adding plugins or changing project settings.
- When you hand work over, tell the user:
  - **What changed:** the files and behaviour, in plain terms.
  - **How to test it manually:** numbered steps in the game or editor (e.g. "Press F5, walk into a wall, you should stop"), what they should see, and anything not testable yet.
  Put the same testing steps in the PR body.

## Keeping the user in the loop
The coding agent writes the code, all of it: nothing is left as an exercise. The user learns by doing in the editor, not by reading (decided 1 December 2026), so every code PR includes:
- **Try it in the editor** (in the test steps): click-by-click what to open, select, change and play, and what they should see. Make it easy: the user tries it before approving.
- **At most one short concept** in plain terms, when the PR brings a Godot idea the user will meet in the editor. No "How it works" essay.
- `docs/godot-notes.md` is reference only. Add an entry only for a concept the user will meet in the editor.

## The editor guide
`docs/working-in-the-editor.md` is the user's guide to building in the editor: landscape, cutscenes, quests, triggers, beats and the checker, with a first exercise. Every PR that changes an editor tool updates its section of the guide in the same PR, and its "Known limits" list. Read only the section you need.

## Testing
- **Test rules, not content.** Add or update a gdUnit4 test when gameplay logic or a rule changes. Protect invariants: saves, quest progression, inventory, established rules, story and data consistency, essential interactions, traversal and reachability (walking somewhere, something being buried), physical correctness, build integrity. Don't copy provisional creative choices into tests (object counts, positions, exact wording, draft balance values, lighting, camera composition, animation timings still being tuned): test behaviour and relationships, not copied constants, and never enumerate authored content. **Never weaken a test to get a green build.**
- Unit tests use the gdUnit4 plugin (`addons/gdUnit4`, v6.2.1). Don't edit third-party add-ons: `addons/gdUnit4` and `addons/godot_ai`. Our own plugin, `addons/salt_ember`, is ours to change like any other code.
- Tests live in `tests/`, mirroring the script path: `scripts/player.gd` → `tests/scripts/player_test.gd`. Each suite `extends GameTestSuite` and has typed `func test_<behaviour>() -> void` cases.
- A suite that walks the home island calls `hold_islanders_still(world)` once the scene is running, so nobody's random round wanders into it. Islanders on the move are `islander_test.gd`'s job, on a seeded clock.
- Test gameplay logic directly (storage, arms, money, recipes, the clock). Use `scene_runner(...)` with the `GameTestSuite` helpers for behaviour that needs a running scene. Don't test visuals.
- Suites extend `GameTestSuite` (`tests/game_test_suite.gd`), not `GdUnitTestSuite` directly. Use its helpers: `physics_ticks(runner, n)` to wait, `walk(runner, action, ticks)` to move the player, `place_player(runner, pos)` to position it. Add new shared helpers there rather than copying them between suites.
- When a test waits for movement or physics (areas, collisions), wait on physics ticks (`physics_ticks`), never `simulate_frames`. Rendered frames vary with machine speed, so frame-based waits can pass locally and fail in CI.
- **The full suite runs in CI, not on the user's machine** (22 December 2026, #857). Locally, run: the headless check; the suites for what you changed (`./run_tests.sh -a res://tests/scripts/sea`, a folder or a suite); any suite that needs the real art, which CI doesn't have; and the suite that failed, to reproduce a CI failure. Run the full `./run_tests.sh` locally only when CI is down or the change is to the test runner itself. **A targeted run that fails to start a suite can leave no new report, or the last one**, so open the report and check the suites it lists are the ones you ran: "0 failures" alone does not show a suite ran. `./run_tests.sh --changed --list` suggests which suites a change could affect; it often says all of them, and it can miss some, so it is a hint and never the evidence. **Keep new suites under 20 seconds:** starting the home island costs seconds each time, so a quest gets one or two full walks, and other checks share one running scene or use a small one. CI warns about a suite newly over that. Never run `-a res://tests` for the whole suite (over twenty minutes). Anything else tests write to `user://` must have a name unique to the shard and process. How sharding, the fixed frame rate and the reports work is in `.claude/rules/testing-details.md`.
- CI (`.github/workflows/tests.yml`) runs every test on every PR and on pushes to `main`, shared between four machines. A PR is only ready for review when the `gdUnit4` check is green on its latest commit. A PR that changes only Python tools (`tools/**/*.py`, except `tools/ci/`), `.md` files, `docs/` or `.claude/` skips the game's tests: `gdUnit4` then shows as skipped, which counts as passed when `Game tests needed` and `Tools` are green. Look: GitHub doesn't enforce it, and a push cancels the run before it. If CI fails with "Godot hung", read the backtrace it prints before re-running (details in `.claude/rules/testing-details.md`).

## Director Mode
When the user says **"Enter Director Mode"** or **"Resume directing"**, or asks to work on a scene, a shot or the screenplay, read `docs/director/workflow.md` and `.claude/skills/director-mode/SKILL.md`. He directs scene by scene, at his pace, and keeps final creative authority.
- **Never advance through the screenplay on your own** or iterate until an agent is satisfied. Adam's direction to build or revise a scene authorises staging, dialogue, timing and other ordinary revisions within that brief. Ask before changing the story direction or moving beyond the requested scene.
- The screenplay is his unpublished writing: it lives in private storage (`salt-and-ember-notes/director/screenplay/`), **never in this public repo**. Read a scene with `py tools/director/director.py scene <n> --work <work>`; don't quote it at length anywhere committed. The tool finds the store by walking up from the project, which does not reach it from a worktree under `C:/Users/adamh/.codex/worktrees/`: set `SALT_EMBER_SCREENPLAY_DIR=C:/Godot/Projects/salt-and-ember-notes/director/screenplay` there.
- **Anything that moves** is reviewed as a sequence, not a still: the footage is recorded and sampled onto one labelled contact sheet. You cannot see video, and cannot hear audio through this CLI — both were tested, not assumed. So **never claim sampled stills show smooth motion, frame pacing or audio synchronisation**; the recorder also draws at a fixed step, so the original footage cannot evidence pacing either. Say a judgement would need them, rather than making one. Sampling starts sparse and is densified only where it matters: if you want a closer look at a stretch of time, end your reply with one line, `MORE FRAMES: <from>-<to> @ <frames per second>`, and stop. The user decides whether to send them; nothing is sampled automatically. Camera readings marked MEASURED come from the recording run itself; values marked AUTHORED are only what somebody asked for. Never treat one as the other.
- In this workflow you are the **art and cinematic director** ("Astra"), asked to judge real captured frames: composition, staging, lighting, plausibility, continuity and emotional impact. Say which points are evidence from the frame and which are your preference — the user decides, and needs to know which is which. Preserve genuine disagreement rather than averaging it away. You are read-only during a visual consultation.
- Durable state is `docs/director/`: `creative-direction.md` (standing rules, including lore that must stay unresolved), `progress.md`, `decisions.md`, `scenes/<work>/`. Frames and consultations stay under `reports/`, never committed.

## Seeing and changing the game
**For anything a player sees — a shot, a camera, a prop, a line, a pose — keep one game running and change it inside that game.** Relaunching Godot costs 20 to 40 seconds; a live change costs milliseconds. `.claude/skills/live-authoring/SKILL.md` has the loop, the commands and the limits; read that file before the first change, not after.
```
py tools/art/art.py check                          # can this session judge the look?
py tools/live/live.py run --moment new_game_film   # leave running, in the background
py tools/live/live.py send 'jump_shot {"section": "together"}' 'picture {"path": "<scratchpad>/baseline.png"}'
```
- Take a baseline picture before you change anything, use the cheapest mechanism that works (live property → reread → `reload_scripts` → `restart` → `relaunch`), and **don't run tests between creative adjustments**: judge by looking, and check once the piece is coherent.
- **No art, no visual judgement.** `py tools/art/art.py check` says whether this session can judge a look; `link` brings the art in from the main checkout in seconds, as hardlinks, costing almost no disk. Deleting a linked worktree never harms the original. `live.py run` prints the verdict as it starts.
- **Writing to a linked file writes to the original**, and through it to the private art repo: a hardlink is one piece of data under two names. In-place writes (`open(path, "wb")`, `r+b`, append, `shutil.copy2` over an existing file) all reach it; only an atomic rename over it and delete-then-create do not. **Before changing any file under `assets/third_party/`, run `py tools/art/art.py unshare <path>`** (a file or a folder), which gives this worktree its own copy. Creating a NEW file there is always safe.
- Stuck session? `py tools/live/live.py status`, then `release`, which stops only what this worktree recorded. Never hunt for Godot processes to kill.
- Working beside another agent (Claude or local Codex)? The lock makes one game per worktree, but the port is machine-wide: pass your own `--port`.
- **Never start a windowed Godot directly** (#1178): it takes the user's screen, keys and mouse. `py tools/quiet/godot.py <Godot's arguments>` runs it out of sight, and `live.py`, `cut.py` and the other tools already do. `--show` (or `QUIET=0`) is for when the user wants to watch, and for measuring speed. A hidden game is also silent (#1202), but its sound is still mixed: `--write-movie`, `cut.py` and an `AudioEffectRecord` all record it, so never turn the sound on to record.
- **Screenshots and comparison sheets:** `tools/capture/capture.gd`, run with `py tools/quiet/godot.py --path . -s ...` (not `--headless`: it draws nothing). Write `--out` under your scratchpad, never in the repo. `.claude/skills/seeing-the-game/SKILL.md` has the details.
- **How fast it runs:** press F1 twice in a debug build for the performance page (frame times and a stutter graph, draw calls, triangles, memory, node counts; #688). `.claude/skills/seeing-the-game/SKILL.md` says how to photograph it with no editor and how to compare a before and an after fairly.
- **Playing the game** (feel, interactions): godot-ai (`addons/godot_ai/`). **Look and play only**: changes go through files on a branch. Open your own editor with `tools/godot_ai/open_editor.sh` (out of sight; `--show` for when the user wants to watch), pass your own `session_id` on every call, never call `session_activate`, and close only your own editor (`tools/godot_ai/close_editor.sh`).

## Builds
- The user publishes a build by hand (*Actions > Publish build*); never start a publish run yourself unless asked.
- Every file the game loads by a path in a string is found by `ExportList` (`scripts/build/`) only if the full `res://assets/third_party/...` path is written in a scene, resource, script or `.dlg` file. A path built up in code isn't seen: add it to `ExportList`.
- A new kind of plain-text (non-resource) file the game reads, like `.dlg`, must be added to both presets' `include_filter` in `export_presets.cfg`.
- Add a credit to `CREDITS.txt` whenever a new pack, font or sound comes in. Trying a build locally is covered in `.claude/rules/builds.md`.

## Code style
Follow the official GDScript style guide. Godot enforces some of it: in project settings, missing types and unsafe calls/casts are **errors**, and unused or shadowed variables are warnings. `tests/code_standards_test.gd` loads every script under `scripts/`, `ui/` and `tests/`, so CI fails if any script breaks these rules. It also fails on a tab after a line's indent: a long line whose `\` and line break were lost when it was edited by a script, joining the next line on.
- **Naming:** `snake_case` files, variables and functions. `PascalCase` for `class_name` and node names. `CONSTANT_CASE` for constants and enum values. Prefix private members with `_`.
- **Signals** are named in the past tense: `order_placed`, `dish_served`, `money_changed`.
- **Script order:** `class_name`, `extends`, a `##` doc comment, signals, enums, constants, `@export` vars, public vars, private vars, `@onready` vars, built-in callbacks (`_ready`, `_physics_process`, ...), public functions, private functions.
- **Formatting:** tabs for indentation. Two blank lines between functions. Lines under about 100 characters.
- **Types:** type everything explicitly (`var speed: float = 80.0`), including loop variables (`for item: Ingredient in items`) and typed arrays (`Array[Dish]`). Avoid `Variant` unless something truly can be any type. Cast with `as` from a concrete type, not from a `Variant`.
- **Comments:** `##` doc comments on classes and on public members that aren't obvious. Otherwise comment why, not what.
- **Nodes:** reference child nodes with `@onready var _x: Type = $X`, not `get_node` scattered through the code. Connect signals in code, not the editor, so wiring is visible in scripts.
