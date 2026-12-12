# HANDOFF (#438: the opening cinematic's seven faults)

Pictures (full paths; before/after pairs and sheets):
- C:/Users/adamh/AppData/Local/Claude-Data/claude_pzs8sxrjxfjjc/side-session-notes/local_578f1856-ff97-477f-9c6f-63ea86ccbbcf/438-pictures/ba_8.png  (shot 8)
- C:/Users/adamh/AppData/Local/Claude-Data/claude_pzs8sxrjxfjjc/side-session-notes/local_578f1856-ff97-477f-9c6f-63ea86ccbbcf/438-pictures/shot8_options.png  (framings D, E, G tried for shot 8; D chosen)
- C:/Users/adamh/AppData/Local/Claude-Data/claude_pzs8sxrjxfjjc/side-session-notes/local_578f1856-ff97-477f-9c6f-63ea86ccbbcf/438-pictures/ba_6.png  (shot 6)
- C:/Users/adamh/AppData/Local/Claude-Data/claude_pzs8sxrjxfjjc/side-session-notes/local_578f1856-ff97-477f-9c6f-63ea86ccbbcf/438-pictures/ba_sky_sign.png  (sky bands, laundry)
- C:/Users/adamh/AppData/Local/Claude-Data/claude_pzs8sxrjxfjjc/side-session-notes/local_578f1856-ff97-477f-9c6f-63ea86ccbbcf/438-pictures/ba_handover.png  (the cut into gameplay)
- C:/Users/adamh/AppData/Local/Claude-Data/claude_pzs8sxrjxfjjc/side-session-notes/local_578f1856-ff97-477f-9c6f-63ea86ccbbcf/438-pictures/chain_zoom.png  (fault 7 close-up)
- C:/Users/adamh/AppData/Local/Claude-Data/claude_pzs8sxrjxfjjc/side-session-notes/local_578f1856-ff97-477f-9c6f-63ea86ccbbcf/438-pictures/base_sheet.png and C:/Users/adamh/AppData/Local/Claude-Data/claude_pzs8sxrjxfjjc/side-session-notes/local_578f1856-ff97-477f-9c6f-63ea86ccbbcf/438-pictures/after_sheet.png  (whole film, before and after)

## What changed, shot by shot
- Shot 6 (TwinSeatWide + seat_drift): camera 3 m behind you, fov 36, eases in.
- Shot 8 (TwinArrives, cine_path, cine_stand): camera behind/above, sun ahead; twin walks past the lens to your left.
- Shots 1-9: `@gaze player ahead 0.9` lifts the bowed head (island_wide section).
- Hand-back: `@evening errand 3.5` before `@shot free` eases the light dusk to the errand's step. New cue form, `EveningLight.ease_to` (goes backward, unlike `step_to`), tests added.
- Sky: streak_cover 0.2, streak_length 3.5 in home_dusk_sky.tres (this sky is shared with gameplay).
- Washing line: no near-white cloth, darker hem.

## Judgement calls on shot 8
Rejected: low cameras at 1.9-2.6 m (inside flower beds, grass fills the frame); a long lens from (38.8,3.6,23.8) (sun held but pair tiny, a barrel in front); E at (37.4,3.5,20.4) fov 32 (good, but the post hid the sun). Chosen D (36.8,3.4,21.2, fov 36). The twin's walk is now about 6.5 m; it arrives by about 107 s.

## Not fixed / only partly
- 3 (hunch): only gaze; no better clip exists in the packs.
- 4: the cut is eased, but gameplay is still paler than the film. Making the start of the errand match the film means editing 0_sunset.tres, a gameplay-design call for the user.
- 7: left as is; it reads as going under.

## Found wrong in the tooling
- `tools/story/check.sh` does not compile here: "Identifier not found: Game" in player_3d.gd, lantern_spirit.gd, conversation.gd. Same on main without my changes. The story tests inside ./run_tests.sh pass.
- Cut 10 to 11 lands at music 130.20 (also 130.06 before my changes), not 128.55 as handover section 3 says; I did not touch it.
- film.gd takes about 2.5 minutes in real time. A scratch dialogue file plus a scratch beat (copy of opening_cinematic.tres with another run=) previews a few shots in 40 s.
- A new worktree needs the art clone with core.longpaths=true then --import.
