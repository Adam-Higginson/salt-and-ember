---
name: journal-artist
description: Create, revise and integrate Salt and Ember voyage journal spreads, illustrated discoveries and unread HUD notifications. Use for new quests, mechanics, tutorials, scripted introductions and discoveries even when the request does not mention the journal.
---

# Voyage journal

Read the relevant GDD section and the live-authoring skill. Check which quest stage and
which optional discoveries are possible at the instant of writing. Ask Adam to review
the words and a draft spread together before treating a new visual direction as settled.

## Decide during quest and mechanic design

Read the relevant script, dialogue and quest stages before planning. Include the journal
decision in the plan and PR. Follow the story as experienced by the player.

- New task or changed goal? Write down what the player means to do and the useful clue.
- New mechanic? Record the first lesson in the player's words, including how to use it
  again. For example, if a character teaches a tune, wait until the player learns it.
  Leave the tune out if the player walks away before the lesson. Check both controller
  and keyboard paths before mentioning controls.
- Optional encounter? Use the player's actual discovery. Test it before and after the
  main objective and before acquiring the journal if possible.
- Repeated practice, a hidden setup flag or a purely technical change normally adds
  nothing. State why if no entry is appropriate. Avoid repeating a notification.

Connect the accepted writing to the relevant script or story transition in the same
change. Use the shared saved journal and book icon below. Do not send a second toast.
If the moment precedes pickup, remember the discovery and wait for book ownership
before notifying. Opening a different spread must leave this one unread.

## Write for this moment

- At the chest in Nell's house the book already belongs to both twins. In passage.png
  the player uses fine slanted graphite, Clem rounded light blue pencil and Nell brown
  cursive. The twins earned 11 gold mending fishing nets and 4 selling blackberries.
  Nell added one coin. Gold coins bear an embossed lantern.
- Once picked up, only the player writes. Report what Clem does or says in the player's
  voice. Keep the observant maritime vocabulary and sibling humour. Work directions
  into a thought. Check the playable route against the current scene and quest.
- The fog is dangerous. A small brass beacon like the Guardian hangs by its handle
  under the bowsprit and keeps fog off the ship. Only after the spyglass reveal may
  the player sketch the Returners' triangular blue pennant with an open white arch
  and no bar underneath. Optional discoveries must make sense in every order.
- Never call Clem he, she, him or her, on a page or in dialogue. Clem is whichever twin
  the player didn't choose.
- Never assume a prior encounter, weather, or knowledge just because a quest is active.

## Recipes

A recipe the player learns goes in the Recipes section at the back, never among the
story pages. Story pages may say what cooking it was like, but not how it's made.
Give its file in `data/recipes/` a drawn `spread`, the `note` on the right leaf, and three
flags declared in the registry: `learned_by` (the story moment), `page_flag` and
`unread_flag`. `scripts/reading/recipe_notes.gd` does the rest. The left leaf is the
method: `steps` must say what the drawing says.

**Every new recipe must flash the pot icon** (Adam's rule, 22 December 2026).
`assets/journal/new_recipe.png` swells under the hearts when `unread_flag` is set, waits out
any conversation or film first, then stays until the page is read. The book icon is for
story writing only. Setting the three flags is all it takes: `first_watch.gd` flashes the
`UnreadBadge` (`ui/unread_badge.gd`). Check in play that it flashes at the moment the
recipe is learned, and put that in the PR test steps.

In the book the bumpers turn one page at a time, on into the recipes. R (Y on a
controller, the `journal_recipes` action) jumps straight there and back.

## Draw and review

Use imagegen with the full approved scans in assets/journal as visual references.
Inspect them before editing. Use passage.png for the shared book, lookout.png and
returners.png for a before/after pair, starback.png for an independent observation.
Start from the before image when adding to a spread. Keep earlier marks in place.
Use a full-bleed 3:2 scan of two facing warm cream leaves, centre fold halfway,
slightly uncertain young observer's graphite studies, rubbed-out lines and sparse dry
coloured pencil. Leave room at the gutter and edges. Avoid typeset titles and polished
paintings. Check every word, symbol and sum at actual reading size. Use a new filename
for experiments. Keep drafts outside the repo. Only original game art goes in assets/journal.
Never publish private reference files.

## Make the writing discoverable

1. In scripts/reading/voyage_notes.gd register a stable page key and its unread flag
   in UNREAD. Declare both in data/story/registry.txt first. Call record at the actual
   discovery. Optional sightings need visible evidence during play. Never award them
   just because the map loaded. For a revision keep its position and set the existing
   unread flag once on the story transition. Do not mark anything new on a routine load.
2. Use _pair to supply a spread and short text equivalents. Select art from saved facts.
   Keep both leaves together and old saves usable. Never sort by quest list or store
   texture paths in a save. Put gameplay choices outside the UI.
3. Use the shared unread HUD icon. It should appear when new writing is available,
   wait through dialogue and the book, survive saving, and clear only for spreads
   actually shown. Test multiple unread pages and both discovery orders. Keep optional
   notes out of the objective banner.
4. Check in a running game with real art. Open with J and from the map, turn both ways,
   check the flat view and held book, and compare before and after at gameplay scale.
   Verify no future clue leaks. Update behavioural tests, run tools/verify.sh and follow
   the project PR workflow. Record new design rules here and in the GDD.
