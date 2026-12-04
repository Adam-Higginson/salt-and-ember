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
- **Workers** (Sonnet): at most two at once (CLAUDE.md's cap), each in its own worktree, one PR at a time. They use Haiku subagents for read-only searching.
- **Codex and CI** review the code. The coordinator doesn't re-review what they cover.
- **Screenshots** go to `C:\Godot\Projects\salt-and-ember-notes\workspace\shots\<issue>\`, named for what they show.

## Order

| Phase | Worker A | Worker B |
|---|---|---|
| 1 | #349 Foundation | #352a Lossless dialogue model (pure logic, no UI) |
| 2 | #350 Frame | #351 Direct |
| 3 | #352b Script panel | #353 Audio |
| 4 | #354 Quests | #355 World |
| 5 | #356 Polish and end-to-end acceptance (one worker with the coordinator) | |

Why this order:
- Everything waits on the foundation.
- The dialogue model needs no UI, and it is the one piece with no fallback.
- The Script panel uses Direct's pickers.
- Quests need Frame's way of starting from a moment.
- World depends on the least.

A large increment goes in two or three PRs, each usable on its own.

## Progress

| Issue | Piece | PRs | State |
|---|---|---|---|
| #349 | Foundation: plugin, dock, kit, services, test driver, workshop | | Starting |
| #350 | Frame: playtest, live link, problems, Studio, story overview, Home | | Waiting on #349 |
| #351 | Direct: shots, pictures, monitor, placement, performances, timelines | | Waiting on #349 |
| #352 | Script: (a) lossless dialogue model, (b) the panel | | (a) starting |
| #353 | Audio: library, auditioning, persistent music, fades | | Phase 3 |
| #354 | Quests: stages, conditions, interaction points, stage previews | | Phase 4 |
| #355 | World: locations, characters, props, assets, light and weather | | Phase 4 |
| #356 | Polish and end-to-end acceptance | | Phase 5 |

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

## Decisions made

- 4 Dec 2026: two Sonnet workers beside the coordinator.
- 4 Dec 2026: programme PRs merge after CI and Codex (the standing approval above).
- 4 Dec 2026: changes are proved in a workshop location, not in the user's unpublished session-0 demo (design.md, "Proving ground").
