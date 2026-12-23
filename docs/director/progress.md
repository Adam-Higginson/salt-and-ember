# Production state

Where directing has got to. Updated when Adam approves something, when we move on, and when
he says to save progress. A session entering Director Mode reads this second, after
`creative-direction.md`.

**Current work:** `chapter-one` — first narrative draft, 14 December 2026, 17 scenes.

**Current scene:** 3, opened 19 December 2026 at Adam's word, after Scene 2's set.

**Current shot:** none.

**Next intended action:** read Scene 3 with Adam and agree what it needs. Scene 1's
dialogue decision and Scene 2's staging still wait for him (below, and Scene 2's record).

Scene titles are not listed here: they are a contents page for an unpublished screenplay.
`py tools/director/director.py scenes --work chapter-one` prints them from the private
store.

## Where the screenplay and the game stand against each other

The screenplay is the intent. The game is what exists. Nothing below is a plan to make them
match — that is Adam's to direct.

| Scene | In the game |
|---|---|
| 1 | **Built.** The scene's shape matches; its dialogue has since been rewritten in the screenplay. See its scene record |
| 2 | **Set built and approved** (Nell's kitchen and upstairs). Not yet staged. See its scene record. `nell.dlg`, `home_errand.dlg` and the `home_asked` flag exist |
| 3 | **Drafted, awaiting Adam** (#818): Gran's old stone, visited after the stump. The knock, the three replies and the three notes are the screenplay's. The twins are fetching their flag, not thyme |
| 4 | **Partly in, awaiting Adam** (#823). Cooking is play. Nell and Clem talk about the grandparents' stew over your head while you carry the fish (`supper_talk.dlg`) |
| 5 | Not built |
| 6 | **Partly in, awaiting Adam** (#823). The game's own speech on the jetty, in `vale.dlg`. Asking Vale about becoming a Returner is the screenplay's, on the way to bed |
| 7 | **Drafted, awaiting Adam** (#807). The promise, `twins_promise.gd`: on the way to bed, after the stew, not before it |
| 8 | **Built as play** (#771): bed, the dead beacon and the storm. Not checked against the scene. Awaiting Adam |
| 9 | Not built |
| 10 | **Built, awaiting Adam** (#801). The shrine: the pull, the fog, the lantern waking |
| 11 | **Drafted, awaiting Adam** (#802). The goodbye on the jetty, `night_goodbye.gd` |
| 12 | **Drafted, awaiting Adam** (#805). The storm crossing (`home_waters.gd`), with the lantern's talk |
| 13 | **Drafted, awaiting Adam** (#805). A few seconds of joy at the beacon, in `storm_break.gd`. No jetty crowd or music |
| 14 | **Drafted, awaiting Adam** (#805). `storm_home` in `the_break.dlg`: Clem raises the lamp, and it is the last light the fog takes |
| 15 | Built with the player's swim added, waiting for Adam to watch it: `into_the_grave.tscn`, F6 |
| 16 | Built with scene 15, in the same scene file, waiting for Adam to watch it |
| 17 | Not built as a scene. `ship_finds_you.dlg` exists |

"Not built" means no scene implementing the screenplay as written. Several have dialogue
files and story flags from earlier work that may or may not be what the screenplay now
wants; **none has been checked against it**. Checking one is a directing session, not a
background task, and the entries above are from file names, not from reading each one.

## What the built opening contains

`opening_cinematic.dlg`: thirteen shots, about 132 seconds, cut to the piano score, then a
short seated conversation and the hand-off to play. `py tools/director/director.py shots`
pairs each section with its camera.

Only `bench`, `wager`, `rise` and `seat` carry spoken lines. Everything before them is
wordless.

## Open questions for Adam

1. **Scene 1's conversation** — rewrite it to the screenplay, keep what is built, or take
   parts of each.
2. **The sibling's name and gender** — the screenplay says sister; the game says twin and
   ships a boy and a girl.
3. **Where the spyglass hand-off belongs**, if Scene 1's conversation changes. It currently
   starts the `home_errand` quest.

## Session log

- **20 December 2026** — Scene 2 wired into the island: Nell's door fades you into the
  kitchen and back onto her step; your twin and Nell wait inside, with no lines. Not staged.

Newest first. One line each.

- **22 December 2026** — Scene 8: third pass, on what Adam found playing it (see decisions): choose
  where to hide, or be caught. Next: Adam plays it again.
- **22 December 2026** — Scene 8: second pass on Adam's 24 notes (see decisions). Next: Adam plays it.
- **22 December 2026** — Scene 8: the night in Nell's house, from Nell waking you to Vale's torch,
  built as a rough first cut against the approved storyboard (#834). Next: Adam plays it.
- **21 December 2026** — Scene 10: the shrine built against the storyboard. Adam likes the
  six close shots of the pull; the rescue was reworked with the fog as the enemy and waits
  for Adam to watch it. Next: the walk down, the three fights and the boat with Clem.
- **20 December 2026** — Scene 3: the forest floor, a dirt track to the stone and a thicker
  sea edge kept on Adam's word, then every tree, rock and plant checked against the ground
  and the floating ones moved, removed or kept off the banks (see decisions).
- **20 December 2026** — Scene 3: Astra's bounded loop on the shrine wood (concepts, four
  rounds) ended; Adam kept round 4 (decisions.md). The canopy shade (#655) and understory
  planter (#656) merged first.
- **19 December 2026** — Scene 2's set built and approved: Nell's kitchen closed at Astra's
  eight-d; upstairs furnished from Tripo and dressed with thirteen pieces Astra painted, then
  polished by Astra at Adam's word. Builders kept in the private notes. Moved on to Scene 3.
- **18 December 2026** — Temporal review added: record a beat, sample it onto one labelled
  sheet, densify only where it matters. Proved on the bench `rise`, where Astra revised its
  reading under a leading question and the revision did not survive a look at the frames.
  Astra cannot see video, and cannot hear through this CLI; both were tested. Per-frame character and ground-contact telemetry deferred to its own task.
- **18 December 2026** — Director Mode built and validated on `our_protagonist`. Astra
  consulted three times on real frames; one experimental camera tried, compared, recovered
  in a fresh game and reset. No creative change persisted, no screenplay work begun.
