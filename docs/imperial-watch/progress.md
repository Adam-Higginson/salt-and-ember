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
| Timetable, relief, meetings, talk, signal, save section | done: `scripts/watch/`, `watch_day.tscn`; campaign talk and signal not yet played by hand |
| Clips | done, 148 (`tools/anim/watch_*.py`); things in hand `WorkProps`, blankets `BunkBlanket` |
| GDD page | done |
| Editor guide, merging `main` in | done |
| Art backup | to do |
| Whole days in play, five reviews, PR | to do |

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
