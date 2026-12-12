# Opening cinematic, second art pass (#436) — hand-off

Branch `436-cinematic-art-pass`, PR #475 into `cinematic-clip-snap`.
Latest commit `3e10f542`. The recoverable first cut is PR #447,
frozen at `ec79c677`.

## Done
- **CliffBench** in `home_waters.tscn`, square to the visible sunset
  `(-0.370, 0, -0.929)`, using the bench model we already had. The two
  seat marks sit on its plank (measured: hips 5 cm above it).
- **`@watch <who> <target> <0..1>`** (`scripts/cutscene/actor_cues.gd`) turns
  the Head bone through `HeadLook`. `@gaze` only moves eyes, so it could
  never answer the sitting clip's forty-degree bow. Wired through the
  opening: horizon, then an exchanged look in the two-shot, then back.
- **Dusk's key-to-fill.** Dusk is the scene as built, so it never used the
  evening look files. Sun 1.6→2.2, Fill 0.65→0.27, ambient 0.85→0.36 —
  the end of the same ladder as `data/art/evening/*.tres`.
- The twin has her own seated idle (`Sitting_Talking`, already in the pack,
  free). The knife is hidden while a cutscene holds the body.
- Five cliff cameras re-derived. **I had the sun vector's components the
  wrong way round** for several passes; `SUN = (-0.373, 0, -0.928)`.
- `data/dialogue/check_bench.dlg` + `data/beats/check_bench.tres`: a 25 s
  render of just the bench, so the pose can be judged without the whole film.

## Left
1. **Four failing tests** in `tests/scripts/cutscene/face_cues_test.gd`
   (the `@watch` ones). The cue demonstrably works in game — heads lift in
   the renders — so it is the harness: a bare `CharacterModel.new()` added
   under `_player` is not found by `_models_of()`. Deferred at the user's
   instruction to get the look right first. **CI will be red until this is fixed.**
2. `./run_tests.sh` has not been run since the dusk lighting change.
   `painted_dusk_test.gd` and `evening_light_test.gd` are the ones to watch:
   the lamps must stay at 0 in the evening looks (two tests assert it).
3. The lamp post stands between the bench and the sun in shot 6. It reads as
   a framing vertical now, but if it should be clear, move the bench ~1.2 m
   along `(-0.928, 0, 0.373)`.
4. Still open from the reviewer: the untextured bell, a pink blob in the grass
   at t=135, the title across the village, aerial perspective under 100 m.
5. The bell cut lands +0.55 s late and worsening — `SoundClip.load_stream()`
   loads synchronously on the frame `@sound bell` fires. An audio pass.
6. PR #475 now changes scripts, so **it needs `@codex review`**.

## Art
`assets/third_party/` is unchanged except two failed clip candidates I
deleted. Nothing needs backing up.

## Tools
Shot generator (not committed):
`C:\Users\adamh\AppData\Local\Temp\claude\282614021770\scratchpad\make_shots.py`
Run `py -I <that path>` from the worktree; it rewrites the cameras and marks.
