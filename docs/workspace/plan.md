# The Salt & Ember editor workspace: programme plan

The single plan for building the workspace. The coordinator session keeps it: worker sessions read it, and report what they finished in their PR and hand-off instead of editing the progress table. How things are built (shared pieces, look, words, rules) is in [design.md](design.md).

The agreed mockup is at `C:\Godot\Projects\salt-and-ember-notes\workspace\mockup.html`. Open it in a browser and click the three states. It is not in the repo.

## Standing approval (the user, 4 December 2026)

The user's words:

> I want you to build the complete Salt & Ember editor workspace, covering all six increments, rather than stopping after the first three. [...] You have my approval to proceed with the entire programme.
> I don't want to approve another detailed plan before every increment or repeatedly reconsider whether individual tools are worth building.
> Make sensible implementation decisions independently within the agreed design principles.
> Only interrupt me when:
> * A decision materially changes the agreed creative experience.
> * There is a significant architectural trade-off.
> * There is a risk to my existing work or assets.
> * You genuinely need my subjective creative input.
> * A technical blocker requires my involvement.
>
> Otherwise, proceed. [...] Please proceed with implementation rather than returning another proposal for approval.
>
> I will turn off mandating pull request reviews before merging, but please use my github account to request codex reviews as you have in the past.

**For the issues below (#349 to #356) this replaces two rules in CLAUDE.md:** "Plan and discuss before writing code" and "Only merge after the user's approval".
- **No plan to approve.** Decide within design.md and list your decisions in the PR body. A question that isn't one of the five reasons goes to the coordinator, not the user.
- **Merging.** A PR merges when:
  - CI is green;
  - Codex is clean on the latest commit, asked from the user's login as `pr-flow` describes;
  - every review thread is resolved.
- **If GitHub refuses the merge,** stop and tell the coordinator. Never force it, and never use the user's login for anything but the `@codex review` comment.
- **Everything else in CLAUDE.md stands:** the Studio workspace rules, the public repo and art rules, Meshy credits, typed GDScript, tests with every change, and "Try it in the editor" steps in every PR.

## Sessions and models

- **Coordinator** (Opus): keeps this plan and design.md, starts workers, checks direction, and reports to the user after each increment. It acts on finished work and doesn't watch.
- **Workers** (Sonnet): as many at once as there is independent work. On 4 December the user lifted CLAUDE.md's two-session cap for this programme. Each worker has its own worktree and works on one PR at a time, using Haiku subagents for read-only searching.
- **Codex and CI** review the code. The coordinator doesn't re-review what they cover.
- **Screenshots** go to `C:\Godot\Projects\salt-and-ember-notes\workspace\shots\<issue>\`, named for what they show.

## Order

**Phase 1: everything that doesn't need the dock (now, in parallel)**

| Session | Piece |
|---|---|
| ws-foundation | #349 Foundation: plugin, dock, kit, services, Home, Driver, workshop |
| ws-dlg-model | #352a Lossless dialogue model (pure logic) |
| ws-frame-game | #350a Frame, game side: the F7/F8 spike, launch requests and one-load start, the game end of the link, moments with chapters, the per-run errors |
| ws-studio | #350b Studio tooling: what `studio.sh` needs for the dock, with its tests |
| ws-direct-engine | #351a Direct, engine side: `@shot` takes Camera3D shots and their FOV; spikes for pictures, look-through and performance preview |
| ws-audio-runtime | #353a Audio runtime: the persistent music player, `@music`, track data, fades |

**Phase 2: the areas, once #349 has merged (in parallel)**

| Piece | Uses |
|---|---|
| #350c Frame areas: Play, Story, Studio, Problems, Home completed | 350a, 350b |
| #351b Direct area and the monitor | 351a |
| #352b Script panel | 352a, plus Direct's Catalog queries (whoever arrives first adds them) |
| #353b Audio area | 353a |
| #354 Quests | 350a (stage launch) |
| #355 World | |

**Phase 3:** #356 polish and end-to-end acceptance (one worker with the coordinator).

**Why:**
- Phase 1 is everything that needs no dock: runtime, tools, logic and spikes.
- Phase 2 builds the areas on the kit the foundation sets, so they look and behave alike.
- Catalog is split into one file per domain so parallel areas don't collide.

A large increment goes in two or three PRs, each usable on its own.

## Progress

| Issue | Piece | PRs | State |
|---|---|---|---|
| #349 | Foundation: plugin, dock, kit, services, test driver, workshop | #365, #366, #369 | Done |
| #350 | Frame: (a) game side, (b) Studio tooling, (c) the areas | #360, #363, #364, #367, #373, #378, #379, #382, #385, #386 | Done |
| #351 | Direct: (a) engine side and spikes, (b) the area | #359, #368, #370, #376 | Done |
| #352 | Script: (a) lossless dialogue model, (b) the panel | #362, #375, #380, #383, #390, #399 | Done |
| #353 | Audio: (a) runtime, (b) the area | #361, #372, #381, #384, #388, #397 | Done |
| #354 | Quests: stages, conditions, interaction points, stage previews | #371, #377, #387 | Done |
| #355 | World: locations, characters, props, assets, light and weather | #374 | Done |
| #356 | Polish and end-to-end acceptance | #389, #391 to #396, #398, #400, #402 to #406 | Done (6 Dec 2026) |

## Increment reports

After each increment the coordinator sends the user a short report with:
- screenshots;
- what works now;
- what is still limited;
- the decisions made.

The reports are summarised here.

## Final acceptance (#356)

Done in the editor workspace, in the workshop location:
1. Open a location, then place characters and cameras.
2. Compose and sequence shots.
3. Write and direct a conversation, previewing performances.
4. Add music and sound.
5. Create a first quest with interactions.
6. Play the cinematic into gameplay, change the sequence, and replay it.
7. Validate the content and checkpoint it safely.

This is recorded with screenshots as evidence that the parts work together. After it, the user directs the real opening with the workspace.

**Result (5 Dec 2026, on `main` after #404, at half width):** all seven steps pass. The screenshots are `acc-*.png` in the notes folder (`workspace/shots/356/`).
- **Step 2:** a conversation's camera cuts set the order of shots, and a timeline holds one shot's moves.
- **Not repeated in the walk, but shown in their own increments:**
  - the performance preview needs the art, which the walk's worktree didn't have. It was shown with the art in #351 (`shots/351/16-preview-sitting-half.png`);
  - walking up to the quest's interaction point in the game was shown in #354 (`shots/354/game-01-stage-two-at-the-crate.png`).
- **Not verified:** a real checkpoint, which is refused outside the Studio workspace, as designed. F7/F8 and Studio's checkpoint and Get updates have yet to be tried in the user's own workspace.
- **Start-up:** the panel opens in about 0.48 s, down from about 1.4 s (the budget is 0.5 s).
- **Found on the walk:** a save in Godot drops nodes and overrides inside an instanced scene that has no `[editable path=...]` line. #405 fixes the workshop, cove and sea. Six more scenes have the same pattern and wait for a decision.
- **Left for the user to decide:** these are outside the agreed design.
  - several shots on one timeline;
  - a new conversation file from the Script panel.

## Decisions made

- 5 Dec 2026, overnight: the user asked for autonomous work through the night ("continue until the entire programme is complete").
  - Workers merge `main` into their branch instead of rebasing, with no force-pushes.
  - Programme PRs still merge under the standing approval above.
- 5 Dec 2026: when Codex is at its usage limit, a fresh Claude reviewer stands in: Opus for saving and Studio, Sonnet otherwise.
- 5 Dec 2026: Audio's music cues on timelines were built rather than dropped, because the agreed scope isn't cut.
- 5 Dec 2026: start-up is brought under budget by thin area scripts that load their pages when first wanted.

- 4 Dec 2026: two Sonnet workers beside the coordinator. Later the same day the user lifted the cap: as many as there is independent work.
- 4 Dec 2026: programme PRs merge after CI and Codex (the standing approval above).
- 4 Dec 2026: changes are proved in a workshop location, not in the user's unpublished session-0 demo (design.md, "Proving ground").
