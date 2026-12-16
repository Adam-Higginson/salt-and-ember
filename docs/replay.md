# Playing it twice (#599)

For reproducing a bug: run the same situation again and see where two runs
part company.

**This is repeatability under the conditions tried, not guaranteed
determinism.** Seeding makes our own random choices repeat. Whether a whole run
repeats has been checked only for the scenes, lengths, machine and engine build
listed under "What repeated" below; anything else may well differ.

## The seed

`--repro-seed=<n>` after the lone `--` turns reproducibility mode on
(`Seeding`, `scripts/replay/seeding.gd`). It is off unless asked for, and
ordinary play stays as random as ever. While it is on:

- Each thing that rolls dice gets its own seed, from the master seed, a site
  name and the node's place in the tree. A seed set by hand in the inspector
  still wins.
- The global generator (`randf()` and friends, and the engine's particle seeds)
  is seeded from the master seed. It is one stream shared by all of them, so
  code that must not be shifted by a new particle burst needs its own seed.
- Clocks that read the machine's time count physics ticks instead.
- The opening loads scenes on the main thread, so that how long the loading
  screen lasts no longer depends on a loading thread.

One thing we know is left unseeded: the customer spawner of the old 2D layer.

**Adding something random?** `RandomNumberGenerator.new()` is already random
when it is made, so it needs seeding too, even if you never call `randomize()`:
`Seeding.apply(_rng, self, &"my_site")` in `_ready`.

Only debug builds read the argument. A seed that isn't a whole number stops the
run (exit 2): it never carries on unseeded.

## Comparing what happened

`tools/replay/trace.tscn` plays a scene with scripted input and writes one line
of JSON per physics tick: positions, velocities, what the player is touching,
what is being said, what is in each toolbar slot and which is selected, and the
story's flags. If the game changes scenes, it follows the new one. What a pan or
pot holds, and what is left on counters, isn't recorded.

**The trace doesn't see particles.** A difference that is only in particles, or
in anything else drawn on the GPU, won't show in a state comparison at all, and
particles are among the likeliest things to differ between runs. For a visual
bug, compare the frames too.

It also compares two
such files and prints the first tick that differs, with what differs (exit 0
the same, 1 different). It gives no verdict (exit 3) when the two weren't told
the same scene, beat, input and seed, or when either watched nothing. A beat
that can't be loaded or set up in the scene, or an option it doesn't know, stops
the run (exit 2) and leaves no trace file; `film.gd` stops on a bad `--beat`
too. It runs headless:

```bash
G="C:/Godot/godot_console.exe --headless --path . --fixed-fps 60 res://tools/replay/trace.tscn --"
$G --repro-seed=7 --scene res://scenes/prototype/intro/home_waters.tscn \
   --beat res://data/beats/home_ashore.tres --ticks 3600 \
   --input "move_down:200-600,interact:640-642" --out C:/path/a.jsonl
# ...again with --out C:/path/b.jsonl, then:
$G --compare C:/path/a.jsonl C:/path/b.jsonl
```

`--input` holds an action from one tick of the trace to another, counting from
0: down at the first number, up at the second. A press that doesn't end after it
starts, two overlapping presses of one action, or an action the game hasn't got
stops the run. Keep `--fixed-fps 60`:
without it the number of frames between two ticks is up to the machine.

## Comparing what was drawn

`--write-movie out/f.png --fixed-fps 60` saves every frame; compare the files'
checksums. Don't pass `--headless`, which draws nothing.

## What repeated, and what hasn't been shown

Measured on one Windows PC with one build of Godot 4.7.2, 16 December 2026,
seed 7, at commit `92daff8f`. Each row says what those runs did. It is not a promise about another
run, scene, length, machine, GPU or engine build.

| What | Result |
|---|---|
| `sea.tscn`, 120 frames, 3 runs | every frame identical (6 of 120 without a seed) |
| `boot.tscn` to the menu, 600 frames, 3 runs | every frame identical |
| `sea.tscn`, 600 frames, 3 runs | **not all identical:** 589, 590 and 597 the same between pairs of runs. The rest differ by 1/255 in the bottom-right corner, cause not found |
| The same with no GPU particles drawn | 599, 599 and 600 the same: the same corner still differs, so GPU particles aren't the whole cause |
| `sea.tscn`, state, 600 ticks, 3 runs | identical on every tick (splashes and particles aren't recorded) |
| Home island: walking, talking, bumping, a jump, six islanders walking, 3,600 ticks, 5 runs | state identical on every tick |
| `boot.tscn` into the opening flow, 600 ticks, 2 runs | state identical on every tick |

- **Physics** is Jolt, which its authors don't promise to be deterministic.
  These runs repeated; a scene with many loose bodies might not.
- **Music-timed cutscenes** (`@sync`) read the audio's position. With
  `--write-movie` that follows the frames; in a headless or ordinary run it
  follows the sound card, so expect those cutscenes to differ. *Not tested.*
- **The mouse.** In a run with a window, moving the real mouse over it should
  turn the camera. Headless runs can't be disturbed. *Not tested.*
- **Saved games** are part of the starting state: the menu offers Continue if
  there is one, and playing can write one.
- A scripted press is an `InputEventAction`. The things that wait for "any
  button" (`@wait_for any`) listen only for real keys and buttons, so it
  doesn't move them on.

## Filming

`film.gd`'s `--at` and `--skip-at` are game seconds. In a real-time run that is
a little behind the wall clock (about 1.5 s on the opening film, the time lost
while it loads), though cuts still land on the same places in the music.
