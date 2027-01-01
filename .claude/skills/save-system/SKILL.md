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
| What an animal remembers | A story flag, never `Kept`: First Voyage doesn't save `Kept` |
| Picked or found once | A flag on the prop (`Gatherable3D.picked_flag`) |
| Anything new held by `Game` | Its own `to_dict` and `restore`, added to `SaveGame.capture` and `restore`, and reset in `GameState.new_game` |

A scene must look right from its flags alone: set it up from them as it loads and on
`Game.dialogue.restored`, not only when a flag changes.

### Saving where you stand
On the home island the player can save at almost any moment (#878, #880), so ask what happens if they do
it **between any two steps**, not only at the end.
- **A prop whose state no flag remembers** (a pot half cooked, a crate carried off) joins
  `Kept`: `Kept.join(self)` in `_ready`, with `to_dict()` and `restore(data)`. Give one made
  in code a name of its own, because it is found again by its path.
- **A new prop the player can use** must join `Kept` or be listed with its reason in
  `data/story/not_kept.txt`. `not_kept_test.gd` fails if it does neither.
- **What the player carries, their hearts and things lying loose** are kept already
  (`HomeKeeper`). If a step hands something over as it sets up, check it isn't already in
  their hands: loading runs that set-up again.
- **Something that can't be stopped halfway** (a duel, a chase, a hands-on job that takes the
  controls) needs no saving, but must block it. Taking away `controls_enabled`, or a
  conversation, already does. Otherwise add it to the group `HomeKeeper.BUSY` with
  `is_busy() -> bool`.
- **A new place to save in** has a node in the group `HomeKeeper.GROUP` with `why_not()`,
  `capture()`, `where()` and a `reached` signal for autosaves.

### The storm night
`Night` (`scripts/night/night.gd`) says when it is calm (`is_calm()`) and where a save goes
back to; `HomeKeeper` asks it. A save's `here.night.stage` is one of the places in
`night_checkpoint.gd`.
- **Out of doors** a save comes back to the spot. A new part needs its line in `is_calm()` and
  `_jump()`.
- **In Nell's house** it comes back to the start of the beat, because too much is in people's
  hands. A new beat needs its place in `NightHouse.BEATS`, what came before it in `_set_out()`,
  and to be in `CALM` if the player has time to themselves in it.
- **Before a new danger or film,** call `_keep()` so quitting in it costs only that.
- Tests: `NightKeeperSuite`.

### The cove
`CoveKeeper` (`scripts/islands/cove_keeper.gd`) keeps where you stand on the shore, what you
carry, the props, loose items and which crabs are beaten. Not while a crab is fighting.
Going back opens the cove itself (`OpeningFlow.cove_beat`).

### After a game over
`VoyageKeeper.go_back(tree, file, true)` goes back with full hearts (#903). **Before a fight
that can be lost, autosave**, or the player walks back to it every time. `VoyageCover` covers
the change of scene; nothing may save while `OpeningFlow.straight_back` is on.

**Not kept yet:** the ship (#879), which keeps the voyage only on waking in the bunk. Update
this skill in that PR.

## Where it lives
- `SaveGame` (`scripts/story/save_game.gd`): one voyage's file. Safe writing, the backup,
  the version, and where it carries on (`SaveGame.WHERE`).
- `VoyageSlots`: the three voyages, and which is being played. Each has a main file (where it
  is now) and its saves: ten of the player's own, a quick one and three of the game's.
- `VoyageKeeper`: the quick keys, the Voyage page and the game's own saves.
- `HomeKeeper`: what is saved of the home island, and the way back to the spot.
- `VoyageSummary` and `ui/voyage_cards.gd`: what the title screen shows of each.
- A new place to carry on from needs a `SaveGame` place, its words in
  `VoyageSummary.place()`, and a way back in `OpeningFlow._beats_from_the_save()`.
- Save with `VoyageSlots.keep(kind, data, where)`, never by writing a file yourself: it
  numbers the save, so Continue finds the newest.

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
- For a step at home: `HomeKeeperSuite.holds_together()` saves, loads a fresh island and
  checks that every quest, every prompt and what's carried are the same.
- In play: save partway through, quit to the title, Continue, and finish it.
- Put those steps in the PR's test steps.
