# A whole day at home: integration and hand-off note

One clock, a sky for every hour, and a village with a timetable, for First Voyage only. The campaign's `GameClock`, its scenes and its saves are not used or changed.

**Start it:** `C:\Godot\godot.exe --path . res://scenes/prototype/first_voyage/island.tscn`. In a debug build **Page Down** goes on to the next hour.

## The pieces

| Script | Job |
|---|---|
| `voyage_days.gd` | Owns the rest. The only thing `island.gd` talks to. |
| `voyage_clock.gd` | The one clock. 30 real minutes a day (`real_minutes_per_day`). |
| `voyage_sky.gd`, `sky_day.gd`, `sky_hour.gd` | Light, sea and reef for each hour, from `data/first_voyage/days/sky_day.tres`. That file is painted by `tools/first_voyage/paint_the_day.py`: change the recipe, not the file. |
| `day_lamps.gd`, `day_life.gd` | Lamps, sunbeams, smoke, windows; gulls, bees, crickets, lantern fish. |
| `village_day.gd`, `day_plan.gd`, `day_block.gd`, `day_door.gd`, `day_paths.gd`, `day_bell.gd` | The timetable (`scenes/prototype/first_voyage/days/village_day.tscn`), doors, footpaths, bells. |
| `rowing_mate.gd` | When Clem belongs to the boat, and when to their own day. |
| `day_rest.gd`, `rest_spot.gd`, `stick_step.gd` | Sleeping and waiting; one push of a stick is one step. |
| `day_story.gd` | Lending the day to the story and having it back. |
| `day_pages.gd` | The journal: every page, their order and the picture behind each. `tools/first_voyage/pencil_pages.py` draws the pictures from views of the game. |

## For the economy (`1154-the-shelf`)

- `island.days.clock` is the `VoyageClock`: `day()`, `morning_day()`, `minutes()`, `part()`, `says()`, `wait_until(minute)`.
- `morning_came(day)` is told once for every morning crossed, however far a wait goes. `day_rolled(day)` is the same for midnight. Loading tells nobody.
- Jo is in: `island.days.village.is_at_work(&"Jo")`. Jo gets to the counter about 08:00 and leaves at 19:15.
- The save section is `"clock"`: `total`, `stories`, `clem_along`, `pages`. `logbook.gd` has the same `sections` code as your branch.
- **Two owners of Clem.** Your `home.clem` and the timetable both place Clem. Call `days.village.lend(&"Clem", self)` before you stand Clem at the hut, and `give_back(&"Clem", self)` after. Each lender gives back only its own loan, so Clem stays lent while the boat or a story still has them. Don't use `_clem_ashore()`: it is gone.
- Both branches change `_action`, `_use`, `_save`, `_load_checkpoint` in `island.gd`, and `_greet` in `supplies.gd`. Expect to merge those by hand.
- Journal: `field_notes.read()` and `_discovery()` are gone. To add a page, add its words (and picture, if it has one) to `day_pages.gd` and call `days.pages.write(&"name")`.

## For the new hut and landing (`1154-hut`)

Everything that depends on where they are is a marker in `village_day.tscn`:

- `Rest/HutBed` (where you wake; its -Z is the way you look), `Rest/HutPorchLight`, `Rest/Cove`, `Rest/JettyEnd`, `Rest/GullsRest`.
- `Clem/Boat`, `Clem/Lunch`, `Clem/BoatAgain`: where Clem works. `Links`: the way down to the cove, and along the shore from there to the quay. Waypoints in `Links` meet painted paths by themselves, but not each other: link those by name.
- `rowing_mate.gd` has `AT_THE_COVE` and `ON_THE_JETTY`, worked out from `DayRowing`'s own points.

## The inn (`scripts/first_voyage/inn`)

- `needle_and_net.tscn` is the building. Its models come from `tools/props/needle_and_net.py`. `setup(world)` opens the hill for it, cuts the gully and lowers the rock off the quay, on the loaded island only: nothing is saved into the terrain, and the campaign never has it.
- `RoomFloor` tells walkers which floor they're on, as the terrain under the house can't.
- **Sitting down:** give a block a `Sitting_Idle` or `Sitting_Talking` clip and put its marker on the stool, facing the table. They sit when they arrive, stay seated through a talk, and stand up to leave; after a time jump or a load they are already seated. Only Kit, Fern and Bea have the clips. `tools/anim/seat_clips.py` makes them for somebody else.
- **Talking:** `ResidentTalk.offer(who, body, tree, allowed, section)` gives anybody in the timetable a proper conversation. `InnTalk` is one, and the garrison are added to it, so there is one dialogue box.
- `_load_checkpoint` settles the village again after the flags are back, because story schedules move people as their flags return.

## The harbour garrison (`scripts/watch`, `watch_day.tscn`)

Sarr, Bram and Wilf live in a room you can walk into, so they have no `DayDoor`: they lie down in bunks and sit on stools. `watch_day.tscn` is instanced in `village_day.tscn`. With no `Island/WatchHouse` in the world they aren't there at all.

| Script | Job |
|---|---|
| `watch_day.gd` | Sets the rest up, answers the dialogue's facts (`sarr_on_watch`, `tully_on_watch`, `watch_hour`, ...), the murmur from a bunk, and the save section `"watch"`. |
| `watch_relief.gd` | Who has the post. On duty is the clock's answer (`on_duty()`); `holder` is who really has it, and only changes when the log has gone across. `holder` isn't saved: after a load or a jump it is whoever is on duty. |
| `watch_signal.gd` | The white arch: who goes to the lamp, once. Flags `home_watch_seen` and `home_watch_sent`. |
| `watch_evening.gd` | The campaign instead, which has no clock: what the three do comes from the story's flags. |
| `../../people/bed_rest.gd` | Into a bunk, asleep, and out again. |
| `../../people/meetings/` | `DayMeeting`s: something two residents share. `DayMeetings` runs them, `Exchange` is the lines. |

What a `DayPlan` and `DayBlock` can also do now:

- `DayPlan.house` is a building with `Marks/`. `DayBlock.mark` and `HouseStop.mark` put a part of the day, or a stop on a round, at one of them, so the house can move. If the building isn't in the world, the plan is left out.
- `DayBlock.lies_on` is the mark on the mattress; `mark` is then where they stand beside it.
- `DayBlock.post` is a place somebody may not leave until they're relieved (`VillageDay.post`). The old guard's next part starts on the hour; the relief's own part starts earlier, by the time it takes to walk there.

`VillageDay` has a light touch for anything that wants two people still without borrowing them: `hold`, `release`, `stand_at`, `has_come`. A startle, a talk or a story still gets through. `taken(who)` says when a story has had somebody.

Tests stand in for the house with `WatchHouseStandIn` when the real one isn't there.

## The animals and the fire (#1239)

| Script | Job |
|---|---|
| `home_hens.gd`, `home_goats.gd` | Where they are by the clock. Never saved: `place()` works it out. That the goat was fed or milked today is a flag holding the morning. |
| `chore.gd` | Something for your hands that takes over the picture: `goat_milking.gd` and `hearth_cooking.gd`. `island.gd` offers it, gives it every button and lets nobody save until it is done. Say how far off it is with `away()`, or a chair beside it takes its button. |
| `morning_find.gd` | Something put out again some mornings later: sea kale, the egg in the basket. Kept with the island's finds. |
| `passing_word.gd` | A line an islander says once a morning as you go by, while it is still of use. |

A dish cooked at the inn goes on the recipe pages at the back of the journal (`DayPages.RECIPES`) and flashes the pot icon the first time.

## For the story

```gdscript
island.days.story.offer(&"returners")               # may be chosen now. Kept in the save. Never starts itself
island.days.story.begin(&"returners", 19 * 60, [&"Clem", &"Bea"])   # clock stops, that light, those people lent
island.days.story.finish()                           # the day goes on from where it was
island.days.story.finish(21 * 60)                    # or from nine at night, if hours went by
```

`finish(minute)` puts the village where it should be at once, so call it behind a cut or a fade. Do the same with `begin` and `finish()` if anybody in the cast is indoors at that hour: they appear on their own step, and go back in at once if nobody moved them. A voyage put away in the middle offers the story again when it is loaded, first in `waiting`. Loading over a running story sends `cancelled(id)`, once the loaded voyage is all in place: whatever was directing it must stop there. It has only been tested with a stand-in: nothing in the story uses it yet.

## Edits to shared files

- `island.gd`: `VoyageSky.prepare(world)` before the world starts, `days` set up after `supplies`; Clem and Tom are no longer switched off or pinned; `_clem_ashore()` and `_ground()` removed; resting, the page turning and the save section added; Clem's lines are only Clem's when Clem is there.
- `gulls_rest.gd`: the jetty's deck is in the `walkable` group, so Clem can stand on it. **If the landing moves, keep that**.
- `logbook.gd`: `sections`. `field_notes.gd`: `read_pages`, `turn`, the date. `supplies.gd`: Tom isn't pinned to the pot, it works without Tom, and sleeping bees don't guard the wax.
- Shared with the campaign, and changing nothing there by default: `ReefSchoolPlan.calm` and `patient`, three uniforms in `reef_fish.gdshader`, and `ReefWaters.shoals` (empty means the reef's own).

## Rules it keeps

- Late is never hurried. Somebody held up goes from where they are to what they should be doing by now; what they missed is missed.
- Nobody walks off in the middle of a line or with something in their hands (they put it down after 90 seconds at most).
- Clem comes rowing only if within 9 m when you take the oars. Otherwise you go alone. Left on Gull's Rest, Clem rows home once you can't see it, or while you sleep.
