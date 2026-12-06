# Hand-off: Stage 2, facial performance (#415)

Branch `415-face-performance`, cut from `409-vroid-character-artist` (PR 413). Do not merge before 413.

## Done
- `FacePerformer` (base), `FaceMoods` (words + per-face table); `FaceRig` and `ShapeFace` extend it: `set_mood`, `gaze_at`, `gaze_ahead`, `blink`, `release`.
- Cues `@mood who word [0..1] [secs]`, `@gaze who target [secs]`, `@blink who` in `CueList`, handled in `ActorCues`, checked in `StoryCheck`, offered in the Script panel (More…), worded in `ScriptCue`/`ProblemWords`.
- `CharacterModel._wire_face` adds a `ShapeFace` to characters with VRoid blend shapes (game only, not the editor).
- Rehearsal room: `--rehearse=` in `character_compare.gd`, `RehearsalScript`, `tools/rehearsal/rehearse.sh` + `strip.py`.
- Tests: face_performer, face_cues, rehearsal_script, shape_face, story_check additions. `./run_tests.sh` green (2709).

## Not verified (no art here)
- `assets/third_party/vroid/` isn't in the art repo clone, so `boy_tucked` etc. weren't run: ShapeFace gaze direction/sign and the auto-attach on a real VRoid model are tested only with stubs. Run `tools/rehearsal/rehearse.sh <out> boy_tucked` and look at `rehearsal_boy_tucked.txt` and the strip.
- Painted faces: `kid_boy`'s face spec has no art here, so the room reports "no face" for it.

## Left / follow-ups
- No Direct-area preview of moods (needs the faces as `@tool`).
- Painted characters get no FaceRig automatically.
- Checker can't know a face kind per person; the runtime and the room's report say what a face lacks.
