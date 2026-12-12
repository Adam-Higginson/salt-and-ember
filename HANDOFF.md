# HANDOFF (opening cinematic, overnight 11-12 December 2026)

Done: the whole opening cinematic as a first cut. Thirteen shots in
`data/dialogue/opening_cinematic.dlg`; eleven new shot cameras, four marks, the
title (`Screen/OpeningTitle`) and four timeline clips in
`scenes/prototype/intro/home_waters.tscn`. New cue `@sync` in
`scripts/cutscene/wait_cues.gd` lands each cut on the music's own position.
Tools: `tools/cinematic/film.gd` (plays a cutscene and saves frames;
`--log-cuts` prints the track second each cut lands on) and
`contact_sheet.py`. Full tests, headless and story check pass.

Checked: every shot rendered and looked at. Cuts land within 0.18 s of the cue
sheet, most within 0.03. Title fully up on the 44.2 s climax. Hand-off to
gameplay works (HUD back, player standing, twin talkable).

Left: nothing blocking. Shot 8 was re-staged onto the open grass after seven
framings and now holds both of them, but it has no sun in frame; shot 6 leaves
the player small. Both written up in `docs/cinematic/handover.md` section 5
with everything else that is imperfect.

Watch out: a walk that runs into someone stops there. The twin's first walk
passed 0.28 m from the seated player and so never reached its mark, which only
showed up as a framing that would not match the arithmetic.

Not done: no video with sound - our tools save PNGs only. Skipping was read in
`ClipCues` but not played. The user's workspace was never written to.

12 December, from the user's own instructions that morning: no spoken lines over the music, both of them
standing (nothing in the project sits - Sitting_Idle is not a sit), a lens pass
on all thirteen shots (18-38 degrees, was 38-55), and a real fix for a cut to a
clip-driven camera showing its settled framing for a frame first. PR #447.

Merged to main: #435 `2a5ad132`, #434 `d577359d`, #436 `47eee26d`.

Read first: `docs/cinematic/handover.md` (for the user),
`docs/cinematic/production.md` (backlog and what was learned the hard way),
`docs/cinematic/brief.md` (the user's own words, kept verbatim).
