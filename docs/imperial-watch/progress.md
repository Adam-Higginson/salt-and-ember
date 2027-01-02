# The Imperial Watch: progress

Branch `imperial-watch`, worktree `.claude/worktrees/imperial-watch-garrison-d0dc8e`. Design: [design.md](design.md).
The brief is Adam's private pack (`ImperialWatch/CLAUDE-GOAL.md` and seven pictures); never copy it or its pictures here.

## Permissions given (1 January 2027)
Tripo Studio models and ElevenLabs sounds are approved. Merge without a playtest once CI, Codex and the five reviews
(design, feel, art, animation, code) are satisfied. No GitHub issue was agreed, so the PR closes none.

## State
| Part | State |
|---|---|
| Repo, lore, story and art survey | done |
| Sarr, Bram, Wilf: Tripo models, rigs, fingers, faces | done; `tools/character/watch/`, sources in each private `watch_*/src/` |
| Sarr's cap, Wilf's satchel | done (`carried.py`); the cap hangs on its peg at home and is carried out (`OfficersCap`) |
| Sounds: shutter, flag, quill, net, snore | made (`tools/audio/watch_sounds.py`); `WorkSounds` plays the last three |
| Site trials | done, [site.md](site.md) |
| Watch house | done: `scenes/props/home/watch_house.tscn`, private art listed in [art.md](art.md) |
| Timetable, relief, meetings, talk, signal, save section | done: `scripts/watch/`, `watch_day.tscn`; campaign arrival played by script, watched, skipped and reloaded: talk and signal finish each way |
| Clips | done, 151 (`tools/anim/watch_*.py`); things in hand `WorkProps`, blankets `BunkBlanket` |
| GDD page | done |
| Editor guide, merging `main` in | done |
| Art backup | done, 395 files, checked against the originals; back up again if a clip changes |
| Whole days in play | done again with the new rooms: three reliefs and seven meetings, all whole; also at the balcony opening's 7.5 times speed |
| Speed, with the new rooms | measured at 1920x1080, house and people shown or hidden: about 0.3 ms of graphics time at most, under 1 ms of processor time, 150 to 650 draw calls |
| Reviews, round 1 (design, feel, art, animation) | all four NOT YET. Talk, hours, slate, light, walls, blankets, bed turn: fixed. Clips: fixed since |
| Separate bedrooms | approved by Adam and built, 1 January 2027: Sarr's cabin added on, Bram and Wilf's bunk room walled off, a passage (`scripts/props/narrow_way.gd`) |
| Reviews, round 2 | design SHIP; feel (camera caught in doorways), art (orange inside doors) and animation (ten clips) NOT YET; all fixed |
| Reviews, round 3 | design, feel and art SHIP; animation NOT YET (Wilf's jacket tug, Sarr's cap), both redone since with the telescope, crate lift, letter, net and rising from tables, code SHIP in its second round, to be asked again on the final commit |
| Reviews, round 4 (animation only, allowed by Adam) | NOT YET for one clip: Bram's `Sleep_Up`, 1.07 to 2.00 s, both legs held up with no hand pushing. It wants a roll to the side and a push off the arm. Adam chose to merge with it as it is and try Kimodo on another branch |
| Kimodo trial of `Sleep_Up` (2 January 2027) | Animation reviewer: SHIP, second round. **Not in the game: waiting for Adam to say yes to the before and after film.** Candidate and its take: `assets/third_party/kimodo/watch/` (`bram_sleep_up.glb`, `bram_sleep_up_take.bvh`), not backed up yet. Made by `tools/anim/watch_kimodo.py` on `watch-kimodo-trial`. To adopt it: unshare and replace `characters/watch/clips/bram/Sleep_Up.glb`, import, check it in the bunk room, back up the art, then a PR with the tool |
| Boots held up while a bed carries the body | Fixed and merged, #1255 |
| PR | Adam-Higginson/salt-and-ember#1247, open; Codex's findings so far fixed. Main merged three times: people look who is near ten times a second and edge past on every tick |
| Whole day after the merge | 25 game hours traced: three reliefs, seven meetings, the post never empty. One fault, Sarr through the quay lamp when stepping round Otis about 10:20: the quay path now bends round both |
| Known small faults | Sarr's cap goes up to 4 cm into the sleeve's cuff; Bram's net runs just ahead of the hands for a tenth of a second; thumbs sink about 1 cm into the letter's edge |

## Decisions
- First Voyage is what New game starts, and has the clock. The Returners' speech is only in the campaign (older saves and rehearsals);
  First Voyage has only the sighting through the hut's glass. The garrison answers both.
- The characters are rigged by our own Blender scripts (`tools/character/watch/`) on the same bone names as Nell and Jo, so they take the cast's clips.
- Vale said the *eleven islands he called at* report dimmer beacons. Keep to that.
- The inn stands just downhill of site A in First Voyage (x 5.9 to 14.2, z 12.7 to 19.2, top about 7.6 m).
- The Studio workspace had no unpublished changes on 1 January 2027.

- Bram's person and dialogue id is `tully`, because `data/people/bram.tres` is already the blacksmith.
- Their `sole_depth` is measured and set in the cast files. The guess from the mesh left them 10 cm off the ground.
- Keep `.blend` files inside a folder with `.gdignore`: one in the open stops the whole headless import.

- The flag comes in at last light, which also keeps it out of the twins' promise. Don't move the pole for that.
- `Doorstep` and `Inside` are marks in the doorway itself: one person at a time on each.

## Evidence
Kept in the session scratchpad and, for the PR, in comments. Nothing under `reports/` or the private pack is committed.

## Which island (1 January 2027)

Adam asked for this to be on the new island. It is. A new game opens `first_voyage/supper_watch.tscn`,
which loads `first_voyage/home.tscn`; the garrison's clock, rota and meetings live only there. The
older `intro/home_waters.tscn` underneath is the shared ground, so the campaign evening has them too.

The balcony opening runs the first day's clock up to 7.5 times faster. Played at that speed, two of
them met in the deck door and stuck. The handover now stands clear of the way out, and a doorway no
longer keeps somebody waiting for a person who is being kept waiting at another.
