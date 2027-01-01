# The Imperial Watch: shared design

The working design for the harbour garrison. Everybody building a part of it reads this first.
Progress is in [progress.md](progress.md). Lore that players meet goes in `docs/gdd/imperial-watch.md`.

## The idea
Follow any one of three people for a whole day and come away knowing who they are, what they care
about, who they know and why they are there. They protect people and they make people uneasy, and both are true.
No quest, no arrests, no fights, no XP. Nobody explains the politics: it shows in a flag, a form, a pause.

## Lore (what may be said, and what may not)
- 117 years ago the mainland was given up to the fog. The people who ran the evacuation kept running it:
  the harbour office became the **Admiralty**, and the Admiralty became the **empire**. It still sends oil,
  rope and letters to every beacon, writes down every sail, and knows how many of you there are.
- The garrison's badge is a gold **lighthouse under an arch** on dark blue. The Returners' flag is a **white arch** on
  blue: the old harbour gate. Same gate. One kept the light, the other kept the way back. Nobody says so outright, bar Bram, once.
- The Returners have an **old right** to call at an island and ask for volunteers. The Admiralty cannot stop them. It wants to be told.
  The signal book's page for their pennant reads: *White arch on blue. Report at once. Do not answer.*
- Three people can keep a light, log a ship and send a signal. They could not stop anybody from doing anything.
- Vale's news stands: the old lighthouse has answered, and the eleven islands Vale called at say their beacons are dimmer.
- **Never settle:** who made the chains, why the light fails, whether the Admiralty or the Returners are right.
  Never say what the single knock down the chain is.

## The three
| | Commander Imogen Sarr | Bram Tully | Wilf Ames |
|---|---|---|---|
| Node and timetable name | `Sarr` | `Bram` | `Wilf` |
| Speaker and person id | `sarr` | `tully` (`bram` is the blacksmith) | `wilf` |
| Art folder (`assets/third_party/characters/`) | `watch_sarr` | `watch_bram` | `watch_wilf` |
| She/he | she, 46 | he, 63 | he, 18 |
| Height | 1.74 m | 1.68 m | 1.80 m |
| Watch | 12:00 to 20:00 | 04:00 to 12:00 | 20:00 to 04:00 |
| Voice | Exact. Finishes every sentence. Asks real questions and waits. Says "the light", never "the beacon service". | Slow, neighbourly, talks about work in his hands and other people's families. Never in a hurry to answer. | Quick, starts again halfway, over-reports. Corrects himself. Kind without noticing. |
| History | Commanded the cutter *Steadfast*. Once logged a failing light as sound because its keeper begged one more night. She has never written a kind figure since. | Sent for two years, nineteen years ago. The recall got lost, or he lost it. Taught Kit to swim. | Five weeks here. From Lowmoor, a crowded harbour town. First in his family to get a posting. |
| Private concern | Her returns say our light burns lower each month. The Admiralty's replies thank her for reporting it *steady*. Three letters now. | A letter with the Admiralty's seal, unopened, under his mug. He knows what it says. | Terribly homesick, and sure everybody can tell. Writes home that he is settled. |
| What is theirs | A brass compass in a lidded case, from the *Steadfast*'s crew | A white enamel mug with a blue band | A red book, half signals and half letters he hasn't sent |
| Who they know | **Nell**, who corrects her ledger and makes her wait | **Tom**: nets, silence, nineteen years of suppers. He lets the boats out past the line before first bell and doesn't write it down | **Tess**, who keeps back a heel of bread; **Ivo**, who teaches him one bell from another |
| Between them | Trusts Bram's eyes more than the log. Is gentler with Wilf than she means to show. | Teaches Wilf signals. Has to decide how much to tell him. | Wants Sarr's good opinion. Saves Bram the crust. |

Everybody on the island already knows them. Clem and the player have known Bram all their lives.

## The day (First Voyage, `VoyageClock`; an hour is 75 real seconds, people walk about 80 m in it)
Exact minutes may move to fit real walks. What must hold: somebody is always on watch, everybody sleeps about eight hours and eats.
- **Bram** sleeps 19:10 to 03:20 · on watch 04 to 12 · lunch on the quay with Tom, Kit and Otis · mends nets beside Tom ·
  carries stores home · teaches Wilf signals on the terrace about 16:30 · supper with Wilf 17:45 · his mug on the bench · bed.
- **Sarr** sleeps 22:00 to 04:50 · breakfast and letters · up to look at the great chain by the summit from about 07:10 ·
  harbour entries with Nell at the Needle & Net from about 09:20 · the washing and the garden · on watch 12 to 20 · late supper, the report, bed.
- **Wilf** sleeps 05:00 to 13:00 · bread from Tess · the bell lesson with Ivo about 15:00 · signals with Bram · supper with Bram ·
  writes home · fusses with his jacket · on watch 20 to 04.
- **On watch** is varied: telescope, rail, signal lamp, the ledger at the desk, oiling the lamp, the stove on a cold hour.

## The relief
The guard on the post never leaves it empty. The relief sets off in time, comes to the post, the two face each other, the watch is
reported in a line or two that fits the hour, the log or lamp key changes hands, the relief takes the post, and only then does the old guard go.
- The one **on duty** comes from the clock. The one **holding the post** is a fact of its own. They differ while a relief is late.
- A late relief just means the old guard waits, as long as it takes, and says so once. If even the next person's watch comes round first, they relieve whoever is there.
- After a time jump, a sleep or a load, whoever the clock says is on duty is at the post, and nobody is halfway through a handover.

## The watch house
One reusable scene, `scenes/props/home/watch_house.tscn`, in `home_island.tscn` so that First Voyage and the campaign share it.
One storey and a loft's height of roof, whitewashed stone, low slate roof, copper chimney, ochre plank door, blue window frames, a timber lookout.
One walkable plan: door on the side nearest the path, a walled bunk room at the far end and the commander's cabin built on beyond it, joined by a passage along the front wall (Adam's blueprint, 1 January 2027; `NarrowWay` lets one through at a time), stove in the middle of the back wall, table in the middle, desk under
the harbour window, a way straight from the room to the deck. **Roots, marks and names other parts rely on:**
- `Marks/` (Marker3D, -Z is the way they face, on the floor): `Telescope`, `Rail`, `RailNorth`, `SignalLamp`, `Handover` (relief) and `Post` (guard, facing it),
  `Desk` (at the desk chair), `CabinDesk` (at the commander's own), `CapHook` and `CapPeg` (in the cabin), `DeskStand`, `Shelf`, `Hooks`, `Stove`, `Table1` `Table2` `Table3` (on each stool, facing the table),
  `BunkSarr` `BunkBram` `BunkWilf` (standing beside the bunk, its back to it), and `LieSarr` `LieBram` `LieWilf` (on the mattress, -Z towards the feet, Y at the mattress top),
  `Bench` (outside, sitting), `Garden`, `Washing`, `Terrace1` and `Terrace2` (signal lesson, facing each other), `Doorstep`, `Inside`.
- `Ways/` (`Waypoint`s joined by name): room, deck, door, terrace and the spur to the painted path.
- `Floors/` (`RoomFloor`) for the room and for the deck.
- `Door`: opens for anybody who comes up to it, player or not, and closes behind them; never traps or shoves anybody. Real hinged leaf.
- Script `scripts/props/watch_house.gd` (`class_name WatchHouse`): `mark(name: StringName) -> Marker3D`, `set_hour(minute: float, dark: float)`,
  `set_lamp(on: bool)`, `flash(pattern: String)` (dots and dashes on the signal lamp, signal `flashed`). `BedRest` moves each bunk's `BunkBlanket`.

## The signal
First Voyage: when the player picks out the arch through the hut's glass (`hut.gd`), the garrison sees it too. Campaign: the Returners' arrival flags.
The one on watch stays on watch. Sarr sends whoever is free to the lamp; if Wilf has the watch he signals from the deck. Afterwards, for good:
Sarr writes the ships down and talks to Nell more carefully, Wilf is thrilled and then unsure why he mustn't wave back, and Bram goes quiet.

## Rules of the work
- Shared worktree. Commit only your own files by name, never `git add -A`, never switch branch, never push.
- Two entry points: First Voyage has the clock and timetable. The campaign has story flags only: no second clock.
- Everything in CLAUDE.md holds: typed GDScript, no button names in text, registry for flags, saves, art stays out of the public repo.
