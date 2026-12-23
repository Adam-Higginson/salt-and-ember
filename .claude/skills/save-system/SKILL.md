---
name: save-system
description: Keep Salt and Ember's save system up to date. Use when planning or building any quest, mechanic, prop, minigame, collectable or place (anything a player could save partway through), even when the task never mentions saving, and for any change to SaveGame, VoyageSlots or the title screen's Voyages.
---

# Saving

A forgotten save costs a player their progress or leaves them stuck, and nobody sees it
until they quit and come back. So every plan answers for it, as it does for XP.

## In the plan
Say, in a line or two:
1. **What could be lost.** If the player quits here, or halfway through, what has changed
   that they would expect to find again?
2. **How each thing is kept** (the table below), or that it starts again on loading, and why
   that is fair.
3. **Whether they could be stuck.** What a load gives back must be enough to finish. The
   usual trap is a step whose flag is set while what it needs was only in their hands.
4. If nothing needs keeping, say so and why.

Build it in the same PR as the feature. It is never a follow-up.

## How to keep something
| What | How |
|---|---|
| Something happened, or a quest moved on | A story flag, listed in `data/story/registry.txt` |
| A tool you own | Its `has_<id>` flag; `Player3D.give_owned_tools` hands it back |
| Coins, keepsakes | `Game.pockets` |
| XP | `Game.crafts` |
| Picked or found once | A flag on the prop (`Gatherable3D.picked_flag`) |
| Anything new held by `Game` | Its own `to_dict` and `restore`, added to `SaveGame.capture` and `restore`, and reset in `GameState.new_game` |

A scene must look right from its flags alone: set it up from them as it loads and on
`Game.dialogue.restored`, not only when a flag changes.

**Not kept yet:** where you stand, loose items you carry, hearts, and food on counters and
in pots (#878 home island, #879 ship and cove, #880 storm night). Until those land, the
voyage is kept only when it begins, at the storm night's checkpoints, on waking in the
bunk and on arriving at the cove. Update this skill in each of those PRs.

## Where it lives
- `SaveGame` (`scripts/story/save_game.gd`): one voyage's file. Safe writing, the backup,
  the version, and where it carries on (`SaveGame.WHERE`).
- `VoyageSlots`: the three voyages, and which is being played.
- `VoyageSummary` and `ui/voyage_cards.gd`: what the title screen shows of each.
- A new place to carry on from needs a `SaveGame` place, its words in
  `VoyageSummary.place()`, and a way back in `OpeningFlow._beats_from_the_save()`.
- Never write a save file any other way, and never add a second file for one voyage.

## Changing what a save holds
- **Something new with a sensible default** needs nothing else: read it with
  `data.get(key, default)`.
- **Anything that changes meaning** (a flag renamed or reused, a quest's steps reordered so
  an old save would land somewhere broken): raise `SaveGame.VERSION`, and say in the PR that
  voyages from before can't be continued. Don't write code to convert old saves.
- **This ends when a build goes to players whose progress must be kept** (a demo, early
  access). From then on every older save must load, with a sample of each version kept in the
  tests. Ask Adam before publishing such a build, and change this section when it happens.

## Check it
- A test where the rule is logic: capture, write, read and restore, then the thing still holds.
  Suites use `use_test_saves()` and `erase_test_save()` from `GameTestSuite`.
- In play: save partway through, quit to the title, Continue, and finish it.
- Put those steps in the PR's test steps.
