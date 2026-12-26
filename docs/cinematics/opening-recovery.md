# The last ordinary evening

12 December 2026 / local review cut / #436 / Adam's acceptance pending

The test is whether the view of the green door, the sound of the piano and the person waiting at the bench make the player want to go home. The next action should be clear without a controls card.

## What to play

1. Use this branch in a separate copy with the matching private art. Start with a fresh user profile. Keep existing saves intact. F5 starts Boot. Enter opens the choice. Choose either child.
2. Let the opening finish. The name should appear once, above the island. The twin should cross the path in front of the bench, sit, exchange a glance and leave. Look for the cottage ahead as the HUD returns. Walk towards the twin and interact. The first request is for fish and herbs. Return across the jetty and check the boat still waits for the rest of the round.
3. On a fresh run use the other child. Hold skip during the film. Check the same companion, light, HUD, control and errand state. Check the garden on the terrace at Cottage 2 and walk down to the boat again. Try both sides of the last steps.
4. In the editor open scenes/prototype/intro/home_waters.tscn. Expand Shots, select FaceClose, enable Preview and inspect the lens. Open the Moves animation player to scrub village_drift or cottage_push. Use F3 and the bench rehearsal to see the moving actors. F6 alone and the standalone Story moment have different startup state. Only Boot exercises the fresh-game handover.

## Authority and integration

Adam's direction in the #475 handover and the current brief takes precedence over trial frames. Retain the piano, wordless dusk, human poses, shared bench, green door, colossal chain and distant beacon. Do not make the spirit a spectator in the intimate scene. The creative choice in this cut is to retain the lantern menu and silhouette for the choice, reserve the lettering for the swell, and bring the companion back on release. The old speaking wake sequence is still available for explicit use. Adam should decide whether any part of that introduction needs to return later.

The baseline for this pass was 2dcedddc with the runtime work from #475 through 7557be7b reconciled locally in 1bfdfb55. The recovery assessment C1 described an older main. The film preset already knew the first quest flag, but real Boot ran the separate wake. The live code already targeted a person's head via FacePerformer. Direction handling, a stale gaze, clip alignment and a hidden animator were still wrong. The #475 vision, boards, experiments and production notes remain historical evidence on that branch. Keep the original worktrees intact. No new private art.

**One writer per file.** Codex owns the director script, shot table, Home Waters, island dressing, jetty, twin model binding, visual rig and contact calibration. Treat HomeWalk, OpeningFlow, ActorCues, CrewAnimator, Player camera, shared character resources and grass placement as exclusive integration files while this cut is pending. The inherited visual changes also suppress held equipment while posed and change evening lighting. Review those effects in gameplay. Claude owns the quest, inventory, save and simulation contracts. Coordinate the saved-game New route (#497), island solidity (#502), unpublished Studio edits and any changes to NPC marks, camera or actor control before porting. Compare the actual scene trees. Never replace Studio with these files. Do not stack #475 on top of this branch.

## First pass experiment register

| Pass | Defect and intervention | Evidence and remaining risk |
| --- | --- | --- |
| Recovered cut | Compare fresh play with the rehearsed director moment. Keep the seaward beacon and chain. | The film originally ended on state supplied by the rehearsal. A rehearsal cannot prove progression. |
| fc14c235 | Replaced the high square edge over the jetty steps with two convex walking surfaces fitted to the actual planks. Cleared doorstep pots, moved the eastern post and rope together, separated terrace props. | Original straight returns 1/8, revised 8/8. The full bidirectional and diagonal matrix went from 10/22 to 22/22. Mean centreline surface error 7.67 to 1.74 cm over 101 rays. A lateral step off the left edge can still dip before recovery. |
| 6fcbdba5 | Preserved the Enter clip's horizontal travel in the seated loops and rise. Stopped the one-shot loop bounce. Bound the visible twin, matched speed and routed around the end. Reused the existing head modifier and interpolated between directions. | Sampled horizontal jump was about 21 cm and the vertical bounce about 16 cm. Boot clearance on the two approved bodies improved from roughly 8-11 cm to 0-3 cm in standing samples. No universal toe adjustment. Garment, step and foot contact still need checking in motion. |
| 6fcbdba5 | Reframed village life against the chain, moved the focus past the cottage, matched the camera keys to their actual durations and wired Boot to the director cut. | The new angle exposed an inappropriate field animation. The gardener now uses her own harvesting clip. The bell ringer waits without miming a rope. |
| b7468a65 | Thin the title glow, clear the lamp silhouette, aim the listening turn above the path and ease the eyes back. Face home before releasing the camera and delay the spirit. | Reel 1 showed a missing iris and a fast swing through the lantern. Reel 2 keeps the iris visible on the call and the door visible through the release. Inspect bright eye reflections and the neck seam at full resolution. |
| 1df8fdb9 | Shorten the seat and its collision rail to clear the lowest stair. Move the three soil beds under their unchanged gathering anchors and clear the tall grass there. | Side, overhead and seated checks. Soil used to be 0.9 m off centre. New coverage checks the stems against each surface. The planting still reads as simple shapes. |

## Geography and score

The half-metre terrain grid peaks at 40.86 m. The principal climb rises from 1.60 to 39.97 m over 116.9 m in plan, with a maximum local grade around 61%. The garden shortcut has a 4.37 m rise over roughly 5 m. A worked switchback or retaining steps deserve a separate study. No terrace, chain, doorway, quest or navigation anchor has been moved. The offshore chain intersects the sea about 22.6 m from the existing ChainFoot barrier. Verify by rowing before changing that footprint. Test the store from either side of the bank. The survey alone cannot prove access.

Historical timing for the second pass, superseded below. First entry 2.75, chain 21.25, reveal 34.70, title starts 41 and reaches strength at 44.20, village 54.45, cottage 64, sunset 77.75, face 89 before the 90.1 crest, arrival 100.35, shared seat 110.25 and look at 118.6, bell 123.6, beacon 128.55, walk home 133, player rises 137.50. The file lasts 139.688 seconds. The first pass reached the beacon late. The second pass below compares instrumented runs without recording. A missing track follows the existing fallback durations.

## Reproduce and challenge

Run the 300-frame headless boot, story checks, home walking and ridge suites, camera, head, character, actor, crew and grass suites. Then repeat steps 1-3 with art. Re-run tools/cinematic/make_shots.py only on a separate copy after comparing any editor-authored changes. It regenerates camera and mark nodes. Adjust position keys in the scene too. The two seat marks use SEAT_CENTRE in the shot generator. The physical bench is offset slightly from that centre. Keep the actors more than one metre apart so the walker's personal space rule does not stop the approach.

Use the actual title, arrival, listening turn, first stride and first conversation as the acceptance gates. The first pass videos use real rendered frames and a separately aligned piano track. They cannot validate the ambience mix or real frame pacing. Smoke and selected checks do not replace the full suite, CI, a saved-game pass or Adam's approval.

Technique references include [Pixar's sets and cameras](https://sciencebehindpixar.org/pipeline/sets-and-cameras), [Godot's post-animation modifiers](https://docs.godotengine.org/en/stable/classes/class_skeletonmodifier3d.html) and [camera focus controls](https://docs.godotengine.org/en/stable/classes/class_cameraattributespractical.html). Treat rendered evidence in this project as the measure of whether a technique works.

## Second director pass after Adam's playthrough

The first pass missed a genuine contact fault. A good seated still hid the crossing through the steps. The revised approach starts on the cottage path. The twin follows cine_lamp_side, cine_stand and cine_bench_front before turning to cine_lookout_twin. The two seats keep their old world positions. The plank and collision rail move together roughly 12 cm along the bench and 2 cm across it. The old uphill waypoint is retired. The separate exit uses cine_step_out. Leave the stair, lamp and all quest anchors in place.

An independent rehearsal sampled the skinned boots at 24 fps for 323 frames per casting, including the approach, turn, sit and rise. It compared projected mesh outlines and tested potential overlaps against triangles. Sampled minimum horizontal clearances were about 4.5 cm from plank to step, 11 cm from approaching boot to step and 41 cm from boot to lamp. The near pass at the player is tight at 1.04 m against the walker's 1 m stop. These figures describe this art revision and this route. A different bench mesh, character radius or lower stair changes the result. The final held gesture was changed after the geometry rehearsal.

The opening push now lasts all 18.5 seconds of its phrase. The listening shot favours the eyes. The reverse moves across the path as the twin passes, then the shared shot narrows after landing. The two glances lead their head turns. One hand clasp settles into a held pose. Keep random wind ribbons away from faces from the close-up to the bell cut. Grass and waves still move. The old bell cue had no local recording. The evening_strike key in Moves calls the existing tower once at about 124 seconds, with the bells separated against the sky. The first attempt also rang during skip. The guarded method now requires the active bell section and ignores skipping. It never calls the sundown errand.

### Why the cuts stalled

Both grass layers streamed around the moving camera. On the isolated bell cut, grass generation took 4.88 of 4.99 seconds, even though that shot looks up. HomeWalk now prepares the existing layers near the first walking view during scene load, keeps them resident through the film, and releases them on normal or skipped handover. Only enabled, self-processing layers belonging to this scene are taken over. No terrain script, procedural seed, island scene, project setting or persistent data changed in this pass. The per-frame shader still follows the lens. The distant edges of the village carpet can thin differently. Recheck it after changing the cameras.

The uncapped 960 × 540 New Game timing probe on the 4090 measured gaps between completed draws, with dummy audio and no image readbacks during the film. Compare ed54be28 to 5fb7b9d1 on this machine. The peak village frame dropped from 672 to 16 ms, bell from 857 to 12 ms, beacon from 628 to 11 ms. The original beacon cut landed at 129.85 seconds and the revised cut at 128.64 against a target of 128.55. No gap exceeded 50 ms from first shot through release on the final timing run. An intermediate run still showed one 326 ms gap at the beacon. These are individual runs, not a frame rate guarantee.

There is an upfront cost. The final process reached HomeWaters at 14.0 s, scene ready at 31.0 s and first island draw at 42.6 s. That includes scene, asset and renderer startup. There is no matched original first-draw timestamp, so the extra cost of the meadow alone is unknown. Profile initial load and the cost of path sampling in grass placement separately before extending this approach.

The 300-frame headless boot and story checker completed with no errors on the revised cut. Four unused story values and the existing terrain warnings remain. One earlier smoke run reported resources in use on shutdown, which did not recur on the final boot. The 144 targeted tests passed before the last shot-only, wind visibility and pose edits. After those edits both full rendered runs reached the twin interaction, restored both grass layers and left the later bell task open. The final sampled recording includes live Godot mix data but has held frames during capture. The silent 95–119 s excerpt has all 288 samples. No claim of full CI, an audible mix review, or a test of the other chat's island edits.

### Recheck on the integration branch

1. Start a fresh New Game through Boot. Check both character choices. Watch the crossing from 99.83 to 110.25 seconds, the sit, hands, reciprocal glance, tower and transition back to walking. Try the direct path to the twin. Check one errand starts and the sundown flag is still unset.
2. Hold skip before arrival and again on another run during the tower cut. A skipped strike should stay silent. Check HUD, spirit, walking, both grass layers, wind ribbons and the first interaction. A skip after a strike has begun need not silence its tail.
3. In the isolated editor open home_waters.tscn. Select Moves in the scene tree and scrub follow_arrival, shared_look and evening_strike in the Animation panel. Expand CinematicMarks and compare the seat marks with CliffBench. Check the last stair from the bench side and the stair side. Use F5 from Boot for the whole performance.
4. Run the HomeWalk, ClipCues, ActorCues, CameraRig, OpeningFlow and code standards suites. The timed and recorded checks use real art. The targeted tests also run without it. Check play with the actual soundtrack, listen for the bell level and compare frame times without saving images. Repeat when the island work returns.

**Historical observations from pass two.** The pivot read as a planted swivel. One supporting boot briefly rose about 9.5 cm above the sampled ground. Fingers are limited by the rig, and a resting hand can overlap the thigh. Bright eye reflections remain. The tower is still a simple model. The next useful animation pass is a planted turn and a relaxed seated hand pose. Check them against both bodies before changing shared animation code. Keep the sister's route and performance under one writer.

For parallel island work start from ed54be28 or a later agreed checkpoint in a distinct copy. The environment owner can inspect and repair building models and their immediate props. This pass owns home_waters.tscn, opening_cinematic.dlg, make_shots.py, HomeWalk and its tests. Agree changes to the stairs, lamp, bench footprint, terrain, shadow casters, camera obstructions, entrances and NPC routes before either side integrates. Claude retains quest and save ownership. Studio remains separate.

## Third director pass — the piano and the bench

Local checkpoints e6d36192, 73fc9be7 and 6f916b7c on 436-opening-recovery. Adam asked for the performance to fit his piano. The precise beats and the four-step turn are implementation choices awaiting his creative review. Keep the original 139.688 s stereo recording intact. The score clock in opening_cinematic.dlg is authoritative for the cut. Use the scene animations in home_waters.tscn for the camera paths. An isolated section uses each sync cue's second value as a relative wait.

| Music or action | Direction | Recorded run, seconds |
| --- | --- | --- |
| First piano attack at 2.82 | Bring the picture out of black | Fade begins about 2.79 |
| Low chain then rise | Cut into the two phrases | 21.83 and 35.30 |
| Accent at 44.12 | Finish the 3.2 s title rise | Starts 40.96, full strength expected at 44.16 |
| Village, cottage, sunset | Come closer to the twins in stages | 54.71, 63.53, 79.04 |
| Close-up then 96.70 attack | Settle before the crest, eyes lead the head | 89.07 and 96.69 |
| Crossing and seat | Complete the turn before taking the weight | 99.85, turn 108.12–109.14, sit 110.25 |
| First and answering smiles | Let the second build into the 118.59 accent | Starts 116.47 and 117.96, second ramp ends about 118.56 |
| Bell and beacon | Leave room for the swing before the 124.24 note | One strike at 123.90, beacon 128.64 |
| Last attack at 132.75 | Sibling rises on it, player follows in the decay | 132.73 and 137.56 |

**What changed after watching.** In the first recording a stall shortened the turn to 0.93 s. Cut into the approach on the earlier 99.88 attack. Wait for the actual mark and allow 1.10 s before the score cue. A severe hitch can delay the sit, so the next gaze resynchronises to the recording. The four alternating foot lifts use the existing two-bone solver on the sibling's rig. Only the approach changes clip cadence. The walker owns the route, speed and collision. The turn drops on a skip, new walk or directed pose. Direct highlights and forearm lift are cast settings for both twins, including outside the film. The lift applies to their copied Sitting_Idle keys. Recalibrate if the clip, rig or clothing changes. Both models keep the original fingers.

**Evidence.** In the separate 60 Hz rehearsal, summed horizontal toe travel within 2 cm of the nominal ground fell from 82 to 17 cm for the girl and 98 to 17 cm for the boy. No sampled boot or shin vertex entered the bench during the last stride and pivot. This leaves some slide at the walk-to-idle blend. Review the real bend and contact again on changed ground.

The full New Game capture (reel7, girl selected) used Forward+ at 960 × 540 and a silent output driver. The game mix matched the source at ten windows from 3 through 132 seconds with the same 91 ms start offset. The capture starts about 96 ms into playback. Sound and picture are aligned by that start time. Cue readings are quantised by the mixer and sampled frames are 12 fps. The final run logged no gap over 50 ms between draws. An earlier capture under load had several longer gaps. Recheck cold launches on the integrated build. The other casting (d3boy) sought ahead to 87.5 s before the close-up, then ran through the handoff. Both restored the HUD, camera and one companion, started one errand, left the sundown bell open and allowed a walk to the twin and a conversation.

**Local validation.** The 300-frame headless boot returned zero. A repeat reported 11 leaked objects and one resource still in use at shutdown. The verbose rerun and the two final rendered runs did not reproduce that error. The previous pass also reported intermittent shutdown leaks. Their cause remains open. The story checker reported zero errors and four unused values. The seven focused suites passed all 165 cases in the validation copy without private art. They cover HomeWalk, CharacterModel, HeadLook, ActorCues, FaceCues, CrewAnimator and project code standards. The tests include early release of the turn and preservation of wrist motion. They cannot judge the performance. The full project suite and CI were not run.

**Try it in the editor.** Open the isolated game project, press F5, start New Game and choose either twin. Listen from the title through the last note. Watch the final stride and foot plants, the hand contact and the interval between the smiles. Walk up to the sibling and interact. Repeat with the other twin, then hold Skip during the approach and verify the same single errand and free movement. Check skin and sleeves under daylight as well as dusk.

**Integration handoff.** The separate environment copy at 8f5fabbd and this branch have no overlapping changed paths from ed54be28. They still share sightlines. Recheck the cottage post at 75.33 s, the lamp-side walk, green door, bench and bell camera after reconciliation. The perched gull appears suspended above the post with raised wings. The island owner should check its contact and folded pose in scripts/life/gull.gd. The clasped fingers still read as a single shape in places. Do not transfer the recorded timing verdict to Studio or to an untested combined scene.

## Fourth director pass — island camera review

Local camera checkpoint 01ce0ab0 follows ed691f17. The isolated combined preview used the ten changed paths between ed54be28 and island checkpoint 8f5fabbd, with the original cinematic art and cache. No source branches were merged. The camera checkpoint contains no island assets or terrain. Later shop edits in the environment workspace and unpublished Studio changes are outside this comparison.

The aim was to recognise the community on the way to the bench. Two full New Game runs used the girl as the player on that same island. The first used the previous cameras (island8), the second the revised ones (island9). The intervening lens tests compared several heights and directions, including the large bell at rest and tilted. The retained edits live in home_waters.tscn and make_shots.py. The first keys of the travelling shots are scene data. Keep them in sync with the camera end positions when reframing.

| Passage | Observation and choice |
| --- | --- |
| Village, 54.71–63.53 s | The fisherman masked another silhouette and the ridge hid much of the gardener. Look across the path to separate all three and connect them with the chain beyond. A dark foreground edge clears as the shot moves. |
| Cottage, 63.53–79.04 s | Move in lower past the lamplight so the flowers, waiting child, bench feet and green door read together. The post top leaves the crop. |
| Bell, 123.63–128.64 s | The revised diagonal timber almost touched the moving rim in projection. Raise the lens 0.90 m and tighten from 30 to 28 degrees. Both bells read through the return swing. The last three seconds hold almost still. Keep the rest until Adam judges the timing with his piano. |

**Verification.** Independent frame review supported all three choices. The recording and cue file are unchanged. The captured mix had a stable start offset at ten points from 3 to 132 seconds. Both runs handed control back once, left the later bell quest open and allowed walking to the twin and interacting. The second capture had two draws over 50 ms, about 55 ms near 40.96 s and 92 ms near 122.70 s. Neither coincided with the three revised cuts. A 300-frame headless boot passed. Story check found four existing unused values and zero errors. No gameplay code changed. The full project suite and CI were not rerun for these cameras.

**Island handoff.** Inspect Lamp3 from the bench path in play. The perched gull still has a gap underneath and upright wings. In bell_tower.tscn, the two 45-degree braces at local x of plus and minus 0.60 m leave about 12 mm between the nearest upper corners. Give the top ends a real bearing or joint, checking the moving rim from both sides. These remain physical defects even though the new crops avoid them. The island owner retains both changes. After the shop work, recheck the right edge of the cottage and the backdrop behind the twins.

**Try the combined scene.** In the disposable preview project, press F5 and choose New Game. Watch the three villagers and the first bell swing, then walk to the twin and interact. Check the opposite casting and a skip on the eventual integration build before publication.

## Fifth director pass - the twins and the piano

Local checkpoints d9eec115 and 4ec501bc. The comparison used the same island in both takes, including shop checkpoint 314287ee. The newer doorstep and gull changes on the separate island branch (7efc3e5b and 200dba20) arrived after this preview was assembled. Recheck those sightlines at integration. The game branch contains no new art or music.

**Correction to earlier timing evidence.** The previous timing check measured the command. A partial smile used to finish early because ShapeFace applied the requested seconds to a change from zero to full weight. In the old rehearsal the answering smile was already at 0.68 by 118.25 s. Explicitly timed moods now ease from the current weights through the requested duration. A replacement cue starts from the interrupted pose. Spontaneous reactions retain their rate. This affects timed shape faces in other scenes too. Check any short partial expressions during integration.

| Piano passage | What to look for |
| --- | --- |
| 96.70 to 98.82 s | A neutral face, a brief glance, then a turn towards the path. In the girl take the largest sampled sideways eye rotation during the initial glance fell from about 22 to 14 degrees. |
| 113.65 to 120.80 s | The sibling looks first. The player answers, then dips their head slightly. In the full girl run, the first samples at the two smile targets were 117.22 and 118.58 s. In the boy rehearsal they were 117.22 and 118.62 s. The piano accents are near 117.18 and 118.59 s. The score clock advances in roughly 93 ms steps, so these are observations within its resolution. |
| 132.75 s | The sibling begins rising at 132.73 s. The player looks up, follows the crossing, then stands. No route or seat marks changed. |

**Evidence.** The earlier girl rehearsal (act5base) and revised boy rehearsal (act5b) sought into the final minute. The revised girl run (island10) played uninterrupted from New Game. The captured stereo mix matched the piano source with the same 91 ms recording offset across ten windows. The preview accounts for recording start. Both revised runs handed back control once, left the bell quest available and reached the sibling on foot for conversation. An independent review of the boy frames favoured keeping the departure and understated smile. The clasp still has limited finger articulation.

The full take included two frame intervals above 50 ms. About 57 ms at 40.96 s repeated at the title fade, and about 87 ms at 131.06 s occurred during the beacon hold. Neither was on a camera cut. Profile title rendering with capture disabled before attributing a cause. A 12 fps recording cannot certify smoothness. A 300-frame boot passed and the story checker returned zero errors and four unused-value warnings. Nine focused gdUnit suites including the skip path and code standards passed all 188 cases. Full CI remains outstanding.

**Try in the editor**

1. Open the isolated combined preview in Godot, press F5, choose New Game and select the girl.
2. Watch the glance at 1:37, the answer at 1:58 and the turn towards the standing sibling at 2:13. Listen for the second smile to land on the piano accent.
3. When the camera settles, walk to the sibling and interact. Check for a single errand. Repeat as the boy and hold Skip during the exchange to check the return of the controls.

## Sixth director pass - physical acting and first draw

Local checkpoints 086d7c53 and 20940827. The full take (island11) used the girl as player. The boy rehearsal (boy6) sought into the last minute. Both used an isolated overlay of island work through 84b08d21, including the doorstep, perches and creels. The branch contains no new island art. The overlay still reports resource UID fallbacks for the terrain and shop counter and the existing terrain collision mode warning.

**Contact.** At 111.50 s a hand used to disappear into the trouser leg, then both hands jumped into a clasp. The existing seated lift now also eases the arms past the knees in the entry and exit clips. Only actors with a positive seated lift receive those offsets. The directed transition from Sitting_Enter to Sitting_Talking now blends over 0.42 s instead of 0.12 s anywhere this pair occurs. Recheck the bench preview as well as the film when replacing these clips. Both casts showed visible hands settling on the lap and a slower clasp. The screen-right fingertips still graze the trouser silhouette around 110.9 s. The hand clasp needs more individual finger posing. No new piano, gaze or walking cues.

**Title.** With recording disabled the old title still took a 27.8 ms frame at 40.96 s. Preparing glyphs alone was ineffective. The first render of the four label layers is now done transparently on load. The menu is untouched. Keep the fade container limited to these labels. If additional art is added, include it in the first-frame invisibility check. The isolated test returned identical pixels before and during preparation. In matched recordings the interval at the cue fell from 56.6 to 24.1 ms. The largest interval in the new captured run was 38.4 ms. With capture off, the new run peaked at 10.6 ms across 26 draws at the 40.96 and 41.06 s clock readings. A separate 231 ms interval appeared when holding Skip at 46 s. Control returned once and the sibling conversation worked, but the skip pause needs profiling. The earlier 87 ms pause on the beacon hold did not recur. Its cause remains unknown. These observations include recording overhead and do not guarantee smoothness at all resolutions.

**Validation.** Nine suites passed 189 tests, including the new check that the two arm corrections meet at the seat and leave the standing pose alone. A 300-frame headless boot and story check passed with four unused story values. Both runs handed control back once and allowed walking to the sibling and interacting. The captured stereo mix had the same start offset against the original at ten points. The title comparison and both casts had independent frame review. Full suite and CI still outstanding.

### Authoring decision for the next performance

Use Blender for deliberate body and finger posing. Keep the live island, score timing, camera, blinks, gaze, route, skip and handover in Godot. Use a reference seat and the actual clothes for contact checks. Export just the edited action with its original rest pose, sample rate and travel. Test both bodies after the existing humanoid import. If authored corrections replace runtime offsets, gate those offsets out for the replacement clip and measure again. Never apply both corrections blindly.

**Evidence from the isolated Blender test.** The game rigs have 56 bones including articulated fingers. Older notes about the fingerless rig are historical. Blender 4.4.1 opened the 65-bone source in ual1.glb. We exported the unedited Sitting_Enter and a separate left wrist study as active actions with 30 fps sampling. Both came back named Animation. Map the take explicitly. Use non-looping playback for this test. A looping alias returned to standing on the last sample and gave a false 38 cm discrepancy.

With the original Godot bone map and identical seated correction, the largest joint position difference in an unchanged round trip across 40 poses was 0.083 mm for the boy and 0.074 mm for the girl. A ten-degree wrist adjustment centred on frame 18 raised the left middle finger's distal joint by 20 and 18 mm respectively. The close-up improved at that point. These are joint measurements, not a mesh collision guarantee. The separate trial lives outside the game and is absent from the recorded take. It has no approved replacement status. Keep the existing animation approval workflow and check the source rig before choosing the importer.

**Try in the editor**

1. Open the combined preview in Godot, press F5, choose New Game and check for a clean title fade at 0:41.
2. At 1:50 watch the approach to the seat, both wrists, the clasp and then both rises. Walk up to the other twin and interact.
3. Swap roles and repeat. Hold Skip during the reveal and check that the title clears and control returns once.

### Pass 7 · The bench answer (#436)

**Performance candidate, pending Adam.** The arriving twin lifts a hand from the lap to the scarf as they turn, holds it while the other smiles and releases it on the answering phrase near 1:58.6. It reads as a small hand-to-heart gesture. One independent reviewer preferred it to the clasp but found the hold a little posed in close-up. Check the intention with Adam before adopting it. The new actions and earlier wrist study are only present in the isolated study launcher. The normal cast still plays the approved clips.

**Authoring boundary.** Bench-Answer-v6.blend contains two 12-second actions at 30 fps on the source mannequin. The individual shoulder, forearm, wrist and finger keys allow the two costumes to differ. Both return to the reference pose by frame 360. Use the existing humanoid mapping to check the exported actions on the dressed twins. In this study the launcher substitutes Sitting_Enter and Sitting_Talking in memory only. Before any adoption, audit the other uses of those names and scope this moment to the opening. Use the character clip review process for approved assets. Keep the source and previews private.

**Evidence.** Full New Game runs boy7F and girl7F used the real mix with silent output. At ten windows per run the piano offset was 91.4 ms from the start of the recording. Both reached player control, walking and interaction. One 6.66 s stall near the title coincided with a second Godot process starting. The title fired at 40.96 s in the solo repeat. This does not rule out intermittent hitches. The capture also read back meshes, so its frame times are unsuitable as a performance benchmark.

A depth check sampled fingers against the front of the dressed torso at 13 instants per role around contact. The closest projected separation on the sister was approximately -0.1 mm for one sample (-0.2 mm in the later rehearsal), down from about 3 mm of apparent penetration in the preceding study. The brother's minimum was about +1.9 mm. These measurements only cover the sampled surfaces. Review the full movement, including the release and rise, in engine.

**Change retained in the opening dialogue.** The eyes still move before each head turn. Let them settle into the new head direction at 113.26 and 116.42 seconds. Keeping the gaze target at full deflection after the turn hid almost the entire iris in profile. Splitting the wait preserves the fallback duration with the score absent. No camera, animation code or music changes. Review found the softer look warmer in both faces. The seated twin's exact sightline is a compromise. The iris can still become briefly foreshortened during the turn.

Both revised rehearsals crossed into the bell shot at 123.63 s and restored control once. The 300-frame headless boot passed. Story validation found zero errors and four unused values. No full suite or CI run for this pass.

**Try it in the editor and study**

1. In the combined preview press F5, select New Game and choose either twin. At 1:52 watch the arriving twin's eyes lead their head. Check for visible blue eyes through the smile and reply, then a shared turn out to sea. The normal launch still has the clasp.
2. For the candidate, launch Bench-Study-Silent.cmd in the local evidence directory. It creates an isolated save profile. Choose New Game and watch the wrist clear the leg, the hand rise to the scarf and the fingers relax back to the lap. Swap roles on a second launch.
3. Compare both versions against the same mix in Bench-Performance-7.html. The 12 fps comparison uses the two later rehearsals eye7boy and eye7girl, which jump ahead to 87.5 seconds. It covers 1:47 to 2:05. Use real-time playback in the game to judge motion and walk over to the sibling after handover.

### Pass 8 · Sitting down, standing up and walking home (#436)

**Change retained.** The return walk used a lamp mark facing back towards the bench. The sibling would reach it, turn on planted feet and then turn again to go home. Return control of that walk to the existing island routine 0.37 s into the player's rise instead of 1.52 s. Keep the remaining 1.15 s before the light and camera change. The entrance still uses the original mark. The timing assumes the current marks and walking speed. Check this again if either changes.

**Private study only.** Bench-Step-v5.blend has four 30 fps actions, one entry and one rise per costume on the source mannequin. They keep the weight over the left boot, take a smaller right step and lead with the chest before standing. The rise now takes 39 frame intervals, up from 31. The onset at 132.70 and the walk cue stay in place. Bench-Step-Silent.cmd loads the clips and pass 7's scarf gesture for that process only. No change to the normal cast, art repository or animator. Do not promote the global clip aliases. Use the clip review process and scope the approved performance to the opening.

**Measurements.** Compare scan8 with study8e in the local evidence. At 30 fps in the first 21 entry poses and last 21 rise poses, the greatest height of the lower boot above the reference plane went from 33.2 to 1.4 mm for the girl and 26.8 to 2.9 mm for the boy. These are isolated samples of the dressed mesh. They exclude the idle blend, terrain and stones. The first trial allowed the right ankle to slide sideways by over 6 cm after the step. On entry that range fell below 4 mm from frame 14 onwards in the final take. The seated hold still buries the lowest edge of a boot roughly 2 cm below the reference plane. Retain the existing seated handoff until the seat height and ground are checked together.

The first leg correction exposed fingers crossing the trousers. After the arm passes a six-direction ray check of the hands against the posed hip and leg triangles estimated up to 1.3 mm of residual overlap. It is a sample-based check and can miss thin, open or folded surfaces. An independent review of the second trial preferred the weight shift and continuing walk. Minor trailing-foot shuffle and a long stride over the stone remain. Trials three to five adjust the arms.

**In-engine check.** Both final rehearsals (step8eboy and step8egirl) used New Game, jumped to 87.5 seconds and played through handover, walking and conversation. All 21 recorded movement samples per run from 137.5 to 139.5 were walking. Both reached the gameplay cue at 137.565 s. One capture stalled for 1.64 s during the bell, outside the comparison. Investigate stalls independently of the readback and measurement tools. Headless normal and study boots passed 300 frames. Story validation had four unused values and zero errors. No full suite, CI or fresh skip run in this pass.

**Try the change**

1. Press F5 in the combined preview. Choose New Game. At 2:17 watch the departing twin keep walking past the lamp while the player rises. Walk over to the sibling and interact.
2. Run Bench-Step-Silent.cmd in the local evidence folder to add the proposed poses. Repeat with reversed roles. Check the sit at 1:50, the scarf gesture, the rise with the piano at 2:12.7 and the first stride over the stone.
3. Bench-Performance-8.html compares 1:46 to 1:54 and 2:12 to 2:22 with the same piano recording. Its separate slow replay uses isolated 30 fps poses sampled every other frame. Judge the actual cut at normal speed too.

### Lookout and grass study (provisional)

The bench faces the sea, jetty and chain. Its nearest sampled vertex-to-surface clearance to the rendered stair stones is only about 7 cm. The lamp also cuts across the sunset from the middle of the seat. Sliding the bench 68 cm along its length away from the stairs yielded about 72 cm of clearance with a better view, but crossed a strip of path. Terrain samples near the four feet in that trial were 1.8 to 6.5 cm above the nominal base plane. These are terrain samples, not a collision audit. Keep the location provisional. Prepare a level shoulder beside the landing and test a worn approach free of raised stones. Coordinate both sitting marks, the turn, the camera, the player's start and return route before moving anything in the shared island.

Island-Bench-and-Grass.html compares ten views with two temporary shader trials. The near blade default is 40 cm before variation, the far setting is 55 cm and separate meadow clumps can be 60 to 90 cm. In four busy areas the trials scale both grass layers and their associated flower stems to 44% or 26%, fading out towards wild ground. The softer setting reveals garden work without losing the verge. The close cut works around the jetty treads. Preserve taller grasses on the banks. Author the eventual edges against the actual paths, stairs and yards, avoiding the circular test masks. The scene, shader and terrain are unchanged.

### Pass 9 · The walk home (#436)

The changes here concern grass. The bench still needs a decision about the landing. The original stairs, path, quest positions, seating marks, collisions, animation and piano cues remain in place.

**What shapes the verge.** IslandGrass now computes a height multiplier alongside the existing density using the same path distance and cached clearings. The grass carpet starts at 28% of local height by the track and returns to full height at 2.45 m from the centreline. The yard edge starts at 42% and blends back over the next 1.85 m beyond each clearing. Use the lower multiplier once where they overlap. Both carpet layers retain tuft seeds and position. The jetty has a Landing marker shared by both grass layers, covering the corners of the existing stair collision shape. Keep it centred if the treads move. No collision or navigation changes.

The first version exposed grass through the landing. The second cleared a 1.62 m radius and left too bare a bank. The retained radius is 1.43 m with a 31 cm fade. Twenty nearby path pebbles and stepping stones sampled in verge9c had vertices on both sides of terrain height. That limited check excludes the separate jetty model. The hard edge of a dark block beside the top step is still distracting.

**The second source of grass.** An isolated tall meadow clump behind the sister remained 1.26 m tall with the carpet alone shortened. IslandMeadow now applies the same verge rule just to grass clumps, returning to full height at 3.8 m. The sample at (36.01, 19.14) in XZ is 1.97 m from the path. Its nominal height fell to 0.50 m. The separate shrubs and wildflowers keep their original sizes. Flowers within the procedural grass carpet still follow their tufts.


**Rehearsal.** The private comparison The-Way-Home.html covers seven matched cameras, four extra views and two silent excerpts. The local preview also includes the environment branch's painted gull (ba347285) and the earlier provisional bench poses. Neither is part of this grass change. In land9final the boy was selected, the probe advanced to 87.5 s, the sister sat beside him and control returned once at 137.57 s. Walking and interacting started twin.dlg. The shortened clump stays below her head. The cut into the bell shot still needs a separate uninterrupted timing check. The 12 fps excerpts cannot establish frame pacing.

**Validation.** All 49 focused gdUnit cases passed across island grass, meadow, stair path and gull in the combined preview. The three additions check both carpets against the landing corners, compare tufts before and after adding a path, and compare meadow plants at fixed locations. This preview excludes the separate work in progress on cottage fittings. Recheck thresholds and paths when the households are ready.

**Try the change**

1. In the FileSystem dock open `scenes/props/home/jetty.tscn`. Select Jetty → Landing and press F in the 3D view. Check that the marker sits over the bank steps.
2. In the combined preview press F5 and choose New Game. For a silent run with the preview performances, use Bench-Step-Silent.cmd instead. Choose the boy and watch the space behind the sister as she sits at 1:50. Check that the flowers survive the trim.
3. After control returns, walk to the green cottage door and turn back towards the sea. Check the boots, approach and jetty boards from ankle height where possible. Follow the path uphill to the garden and look across to the taller banks. Check the change from near to far grass as you walk.

### Pass 10 · The twins’ lookout (#436)

**Place.** This supersedes the provisional bench position from the grass study. The old bench almost met the first stair, and the lamp interrupted the player's sunset. A move of 84 cm along the shore cleared the stairs but put the lamp beside the sun for the other child. The retained position is 1.82 m along X and 10 cm towards the water along negative Z, on the existing worn shoulder. In the local survey the nearby stair meshes ended at X 35.00 and the bench began beyond X 36.65. That is a horizontal separation between sampled meshes, not a measurement of walkable width. Keep the lamp, steps, terrain, paths and home routine where they are.

**Contact.** The ground at the two standing marks differs by about 3 cm. A level board left daylight under one child. The retained bench follows the slight rise along its length (1.89 degrees), has a 40.8 cm fitted height and a matching rail and stand-ins. Each of the four clusters of low leg vertices reaches the ground. At the seated hold in walk10d, projecting the dressed meshes onto the seat triangles found up to 15 mm of overlap for the boy and 8 mm for the girl. The lowest boot edges still sit 21 and 27 mm below sampled terrain. These checks are limited to the local fitted model and preview poses. The reverse cast completed the rehearsal before the final adjustment to the board. Repeat both with any replacement performances.

**Path.** The tuft through the sibling came from IslandPath edge dressing. Its worn patch follows the local axes of a node in the path_bench group, with +Z towards the boots. The check runs after the random draws so the rest of the scatter keeps its seed sequence. Rebuild the path or reopen the scene after moving the bench. The grass carpet and meadow rules from pass 9 are unchanged.

**Direction.** Keep the seat, both standing marks, the turn, approach and exit together. The cottage push and the shared look were reframed after review to separate the child's head from the crate and the profile from the flowers. All score cues remain intact. In walk10d the turn ended at 109.37 s, the sit started at 110.30 s and the sibling rose at 132.78 s. The player rose at 137.51 s. Control returned once, the player walked towards home and talking to the twin worked. The tan block by the cottage still catches the eye. Cold-start hitching remains open.

**Validation.** The combined rehearsal used the environment snapshot through ba347285 and private, provisional performances. The separate household pass 09bcd10d was not overlaid. The private comparison The-Twins-Lookout.html and Lookout-Rehearsal.html show sampled Godot output. The latter follows the game mix from 1:04 to 2:22 at 12 fps after a rehearsal jump to 62 s. Six excerpts of the captured mix from 66 to 130 s matched the original piano at a consistent time offset. These clips cannot establish real-time frame pacing. All 62 focused path, stair and home walk cases passed. The 300-frame boot succeeded and story validation reported four unused flags and no errors.

**Try the change**

1. In the isolated editor open `scenes/prototype/intro/home_waters.tscn`, select CliffBench and press F. Orbit to see the gap to the stairs and the four supports. Check both lookout marks under CinematicMarks in front of the rail.
2. Press F5 and choose New Game, or use the local Bench-Step-Silent.cmd for the provisional poses with no speaker output. Watch the sunset at 1:19, the approach at 1:40 and the turn before the sit at 1:50.
3. At 2:13 watch the sibling leave. Once controls return, follow them home, speak to them and walk back past the bench to the stairs. Repeat with the other child.

### Pass 11 · Opening frame times and grass preparation (#436)

**Question.** The earlier bell pause happened in an instrumented capture. Repeat from New Game without seeking, texture readbacks, mesh probes or audio recording. The private pulse11 probe records elapsed microseconds between Godot frame_post_draw signals, plus the conversation section and score time. These are engine frame intervals, not a GPU present trace. Use the combined preview at 1440 × 810, 90 fps cap, VSync off, dummy audio, boy selected, existing game clips. The provisional Blender overrides are excluded. Keep other Godot launches separate. Use the same settings on both sides.

**What changed.** Every near and far carpet sample was finding the closest path even on distant banks. The density transition ends at 1.45 m and the height transition at 2.45 m. The carpet now asks for distance capped at 2.45 m. The existing cell index stores each segment at its midpoint. Pad the search by the largest horizontal half-span so an endpoint can still be found across a cell boundary. Moving a path rebuilds that bound with the cells. If the density transition is ever widened beyond the height transition, widen the search too. The full nearest query, meadow and path heights remain unchanged.

**Placement check.** The local profile11 probe instantiates home_island and calls growth for every cell returned by squares_near at the opening walk anchor, 2.4 m behind the seated player away from CottageStep. It times generation alone. The SHA-256 comparison includes cell order and the transforms, colour, slope, greenness and ranks emitted by each layer. It excludes drawing, asset import and shader animation.

| Layer | Cells | Tufts | Flowers | Before | After | Matching digest prefix |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Near | 54 | 26,268 | 1,084 | 3,945 ms | 1,062 ms | 40882cfbf5fd |
| Far | 122 | 8,357 | 128 | 1,104 ms | 297 ms | 8d973686af23 |

Full digests matched. Single-pass totals fell from 5.049 s to 1.359 s. The slowest individual near patch still took 57 ms in isolation. Check streaming during longer walks separately. The test suite covers a moved endpoint, a midpoint across a cell boundary, negative coordinates and empty ground. All 49 focused path, stair, grass and meadow cases passed.

**Full opening.** The first logged island frame occurred at 39.56 s in baseline11 and 33.31 s in after11. This includes boot and the scripted title wait. One pair cannot assign the entire difference to grass. From the first shot to the end of the director sequence the 99th percentile was 17.42 versus 17.54 ms, and the maximum was 29.65 versus 34.84 ms. Within four frames either side of the bell cut the peak was 16.91 versus 16.95 ms. The beacon peaked at 13.38 versus 13.62 ms. Keep the change for faster generation. Neither run reproduced the intermittent long pause. Both returned control once and reached the sibling conversation. The 300-frame headless boot passed. Story validation reported four existing unused flags, zero errors.

**Try the change**

1. In the isolated project open `scenes/prototype/intro/home_waters.tscn`. Press F5, choose New Game and the boy, and let the score run without seeking.
2. Watch the change from the twins to the bell at 2:03.6 and the beacon at 2:08.55. Check that the player rises at 2:17.5 and that walking towards the cottage works.
3. Follow the path uphill, then turn back to the jetty. Look for a change in verge height or missing patches at distance. If a pause recurs, record the cut, resolution and any concurrent imports or launches.

## Pass 12 — Beyond the Fog (#436)

Adam chose the two cards on black. “Nobody remembers what lies beyond the fog.”
Then “But every year, we send people back.” The second clears before the first
piano notes. The score starts 7.5 seconds later in the scene. The thirteen
existing shots, title swell and all score-relative cuts keep their timings.

A single ship closes on the island while the fisherman and bell-ringer look out.
The three silhouettes around the beacon give the twin something specific to
count. The first render showed overlapping masts, so the final dialogue counts
ships. The twin calls the player over and suggests cooking for company.
The annual crossing is the premise of the cards. Who returns and the fate of
past crews remain open. Coordinate any replacement of the call and first
conversation with the recruitment quest author. The current objectives and
save flags are unchanged. No arrival, recruitment or supper quest is added here.

1. Open home_waters.tscn in the isolated preview. Select Titles in the scene
   tree and scrub opening_words in Animation. Check the clear gap between lines.
   Select Clips and inspect inbound_sail at its beginning and end.
2. F5, New Game, select a twin. Watch the beacon appear after the words.
   Check the title on the swell, the shared look, the three ships beyond
   the chain and the return of control. Walk to the twin and talk.
3. Replay with the other twin and hold skip during the second line. Both
   cards must disappear, controls return once and the twin call still play.

Local evidence in island-evidence/flow: opening12a (full, before the noun
correction), card12skip (other body, second card skip and corrected line).
Both passed the walk and interaction checks. Boot passed. Story checker
reported four existing unused flags, zero errors. Beyond-the-Fog.html is a
12 fps mono review copy resampled to the recorded score at the cuts, not
a frame-time benchmark. Bench performances remain provisional.

**Superseded by #851 (22 December 2026):** the two cards and `opening_words` are gone. Five
moving woodcut pictures, the legend, play in their place, with a sound for each. They are the
`legend` section of `opening_cinematic.dlg` and `scenes/prototype/intro/legend_stage.tscn`. The
score starts a second after it ends, and every score-relative cut is unchanged. Holding skip in
the legend goes to the first shot; holding it again skips the film.

## Pass 13 — Home Waters, 13 December 2026 (#436)

Adam approved a visual pass with the piano and cut held. The girl wears sea
green and the boy keeps the red scarf. Freckles and colour follow the face
through expressions. Movement is limited to loose areas of the existing
short curls and fringe. The current girl mesh has no animated braid. The
surface masks depend on the present rest pose and material names, so check
them again on any new rig or replacement outfit. No private assets changed.

* Blender 4.4 generates our own three hulls and rigging with
  `tools/ship/make_far_fleet.py`. The canvas and pennant take the world wind.
  The ship coming in has a more oblique approach. An early escort overlapped
  the chain, then a small ship overlapped the flagship. Review the spacing
  on BeaconFar. No extra wake strip at these distances.
* Rebuild the mail balloon with Blender in background mode, passing
  `-P tools/art/mail_balloon.py -- assets/placeholder/sky/mail_balloon.glb`
  from the repository root. Flight starts at spawn. All three are actual
  scene objects. The cloud volume retains 18 view steps and 3 light steps.
  Finer curls travel faster than the body of the cloud.
* The home span alone has 0.48 m maximum lateral travel and a 12.8 s period.
  Pressure acts across the chain. The attachment region is fixed. The same
  pooled links are posed on physics ticks. This is visual sway, not a rope
  simulation. Wind also ripples the bunting and releases small groups of
  leaves and petals from named plants. Check those paths if moving the garden.
* The moths stay outside the glass. The wings now fold at the body.
  The fish now start below the surface and respect a conservative wave
  trough. They have no new obstacle avoidance around pilings.

### Review in Godot

1. In the isolated preview press F5 and choose New Game. Watch the balloon
   pass the beacon, check chain sway from the low view and read the title.
2. Watch the lantern, garden and bench, then check both cheeks and hair.
   Repeat with the other twin. Check the scarf, eyes and collar when turning.
3. Count the sails after the bell. Walk up to the twin, then look over the
   jetty. Repeat using skip. Confirm the call and first interaction still work.
4. In the editor open home_waters.tscn, inspect Chain > Sway Metres and
   FarWorld > Ships > ShipRight. Preview BeaconFar from Shots. The game
   advances wind, cloth and chain motion at runtime.

### Evidence and ownership

Local evidence folders under island-evidence/flow include breeze13a (girl),
life13b (skip, walk, lamp and fish inspection), breeze13c (first tower and
uninterrupted title) and breeze13d (final placement and bronze). The HTML
is a 12 fps mono review copy with the title from take C. Take D had a 731 ms
stall at piano time 36 s while a second rendered Godot test was starting.
Take C had no recorded gap over 50 ms. These are capture runs on the 4090,
not isolated benchmarks. Playback uses the recorded mix and cut marks.

The belfry is a separate preview on the environmental team's timber frame.
The handoff in island-evidence/tower13/bells-candidate.zip contains the
Blender generator, three original meshes, a clapper script and a patch for
that team's scene. Leave the scene with that owner. Its BronzePatina override
enables mesh colours which the default importer ignored. The tower still
owns both strike pivots, all audio, collisions and the carving interaction.

Take D also logged shorter gaps (including 96 ms during the protagonist
shot). The 159-case initial pass and subsequent 40-case focused passes
overlap. The latter ran both rendered and headless, including the final
bell candidate, link poses, moth clearance and first-frame depth. Headless
uses the school centres because the dummy renderer returns identity for
instance transforms. The rendered test also checks every fish. Test logs
include material teardown errors and a parenting error in the larger
character suite despite passing assertions. These did not occur during
the full rendered run. Do not treat the test logs as clean or as full CI.

## The lookout and the evening bell

Integration for #511, following #436. The island team also worked on this prop.
Compare their current bell_tower.tscn before integrating. The combined
preview retains their elevated ship carving at 3.65 m. Keep its reach
area, the four posts, slab collision and BellTower strike signals intact.
The two generator scripts in tools/art produce only our own meshes.
The visual tongue follows the bell within a limited arc. It cannot
trigger a second sound. The cord is static.

The first route went past the turn and doubled back. The new marks
shorten the crossing and leave room for three weight transfers. The twin
looks at the other child first, checks the seat and begins to sit at
109.79 s. The cut at 110.25 s now falls during the same animation.
The private art commit 77fdcced contains Enter, Talking and Exit for
both casts. Refresh salt-and-ember-assets before starting the game. These
clips also apply in the bench preview and director demo. Neither character
model changed. Earlier notes on trial-only clips and a wake-up on release
are historical. With #509, the film and skip both lead into home_sail.
The companion stays asleep until the home tune plays.
On the revised Enter, sampled vertices near the end of the left hand
were within about 5 mm of the nominal seat plane during the hold.
This is a proxy for contact and excludes the blend into the next clip.

1. In the isolated preview press F5, start a new game and select the boy.
   Check the sister clears the steps, rounds the bench and lowers herself
   through the cut. Repeat with the girl selected.
2. Watch the first bell swing after the shared look. Confirm
   control returns and walk up to the sibling.
3. In scenes/props/home/bell_tower.tscn, select the frame and press F
   in the 3D viewport. Orbit to see the curved knees, roof tiles, small
   sailing vane and higher rear stones. Inspect the base in the island
   scene too, since the terrain slopes across the footprint.

The full silent Forward+ preview (step14f) reached the last mark at
108.208 s, cut at 110.251 s and struck once at 123.812 s. Player control
and the approach to the sibling passed. The reverse casting rehearsal
(step14e) used a seek in the early music and the prior wrist position.
The right seat is darker and speckled on both casts. The far boot looks
light briefly, with no conclusive sole clearance measurement. Follow up
in motion. The title-screen inspection cameras have a dark overlay.

51 focused tests passed across bell_tower, home_errand_ashore, actor_cues
and clip_cues. Debugger connection to port zero failed at test startup.
Story check reported four unused flag warnings, no errors. Headless boot
completed. The island preview still reports terrain UID fallback and a
terrain collision mode warning. This is a local combined preview, not CI.
