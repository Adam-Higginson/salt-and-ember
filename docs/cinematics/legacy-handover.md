# The opening cinematic: where it got to overnight

> **Superseded, 12 December 2026.** This was the handover written after the
> first overnight pass. Parts of it are now stale — section 5 in particular
> describes a version in which nobody sits and both children stand, which is no
> longer true. The current truth is
> **[HANDOVER.md](HANDOVER.md)**, and where the two disagree, that one wins.
> Kept because its detail on the cue sheet, the merges and the workspace is
> still accurate and not repeated elsewhere.


Written through the night of 11–12 December 2026 and finished before 07:30.
This is the honest account. Everything described here was rendered and looked
at unless it says otherwise, and where something was reasoned about rather than
seen, it says so in those words.

The production backlog and the reasoning behind every timing are in
`production.md` beside this file. The brief you wrote is kept verbatim in
`brief.md`, because this session was compacted twice and needed to reread it.

## 1. How to watch it

The quickest way, in the editor:

1. Open `scenes/prototype/intro/home_waters.tscn`.
2. Go to the **Story** tab, pick the moment **Home: opening cinematic (draft)**
   and play it. It runs about two and a half minutes and hands you the island
   at the end.

To jump to one shot, open `data/dialogue/opening_cinematic.dlg` in the Script
panel, put the cursor in a section and use **Play this section**. The music
cannot be started part-way through a track, so a single section plays silent
and holds each shot for the fallback time written on its `@sync` line - the
second number. That the fallback is taken when no music is playing has a test;
the Script panel's own button was not exercised tonight, so if it misbehaves,
that is where to look first.

To get the pictures out of it without watching, there is a tool:

```
C:/Godot/godot.exe --path . res://tools/cinematic/film.tscn -- \
    --scene res://scenes/prototype/intro/home_waters.tscn \
    --beat res://data/beats/opening_cinematic.tres \
    --size 1280x720 --log-cuts \
    --at "4,14,22,28,34,40,44,48,52,56,60,65,70,77,82,88,92,97,102,107,110,115,119,124,128,132,137,141" \
    --out <a folder outside the repo>
```

then

```
py -I tools/cinematic/contact_sheet.py <that folder> <out.png> \
    --cue tools/cinematic/cues.txt
```

`--log-cuts` prints which second of the music each cut lands on, which is how
the timing in this document was checked. `--skip-at <seconds>` holds the skip
button at that moment, which is how the skip was checked.

**Where the pictures are.** Two sheets were made from the last film and sent to
you in the conversation: a contact sheet of all 28 frames with the track second
and the shot on each, and a before-and-after of the three shots that were
re-aimed. They are **not committed**. They are frames of the running game, so
they contain the third-party art, and this repository is public; the commands
above remake them in a minute. The frames themselves are in this session's
scratchpad, which gets cleared, so if you want to keep a sheet, save it
somewhere of your own.

## 2. What is in it

Twelve shots and a hand-over, in order: the beacon at sunset; the colossal
chain running away over the water; the island revealed as the camera pushes in,
with the game's name over it; the village on the hill with three islanders in
it; the whole cliff top from out at sea, with you small on it outside your own
door; you close on the grass with the whole sunset in front of you; a close
moment of stillness; your twin coming along the grass to fetch you; the two of
you sitting together; the evening bell; the beacon far out, waiting; your twin
standing and calling you on; and then the camera glides back into yours and the
island is yours to walk around.

You are **sitting** from the first frame and stand up at the hand-over, as both
opening paintings have it. The seat is back from the lip of the cliff: at the
edge itself a seated pose puts the legs over the drop and reads as floating.
The mark is `cine_lookout`; moving it moves the whole second half, so every
camera from shot 5 on has to be re-aimed with it.

The old shot 4, the push across the cottage's door and flowers, is **cut**. Its
job is done by shot 5, which holds the door, the bunting, the lamp posts and
the boy in one frame; cutting it is what brings the protagonist in at 64
seconds instead of 77.75.

The whole of it is built out of the Director workspace you already have:
cameras in a group, marks, a `.dlg` script, and timeline clips. No part of the
opening is written into a script of its own, and nothing new was built to hold
it except one cue, `@sync`, which is what makes the cuts land on the music;
section 4 says how closely they do.

## 3. Where each shot lives, and how to change it

Everything is in `scenes/prototype/intro/home_waters.tscn` and
`data/dialogue/opening_cinematic.dlg`. Nothing about the opening is hard-coded
in a script: the Director workspace you already have is the whole of it.

- **The shots** are `Camera3D` nodes under `Shots`, each in the group `shots`,
  each with a line in its Inspector saying which shot it is. Move one in the
  viewport and the cinematic uses the new framing next time it plays. To add
  one, put a camera in the group and name it; `@shot <its_name_in_snake_case>`
  picks it up.
  **Six of them are driven by a clip and will ignore where you put them:**
  `SunsetLowAndWide`, `ChainLow`, `IslandReveal`, `CottageDetails`,
  `VillageEvening` and `TwinSeatWide`. Each has a
  timeline clip that moves it, and the clip's keys win. Change those in the
  Animation panel instead. Each clip ends on the camera's own authored
  position, so what you see in the Inspector is where that shot settles.
- **The marks** are `Marker3D` nodes under `CinematicMarks`, in group `marks`.
  `cine_lookout` and `cine_lookout_twin` are the two places on the grass,
  `cine_path` is where your twin starts walking from, `cine_stand` is where
  they arrive.
  Moving `cine_stand` moves where your twin ends up in shot 8, which is the
  quickest way to change that shot.
  A mark's blue arrow (−Z) is the way the person faces.
- **The timing** is `data/dialogue/opening_cinematic.dlg`. Every shot ends on
  an `@sync`, which is its cut, and the comment above each shot says which
  seconds of the track it covers. To make a shot longer, change its `@sync` to
  the second you want the next cut on. The cue sheet in section 4 is the same
  list of numbers written out, so change that too or it will go stale.
- **The camera moves** are timeline clips on the `Moves` AnimationPlayer:
  `sunset_push_in`, `island_reveal_rise`, `chain_drift`, `cottage_push`,
  `village_drift` and `seat_drift`. Open
  one in the Animation panel to change how far or how slowly it goes.
- **The title lettering** is `Screen/OpeningTitle`. It rests invisible; the
  `opening_title` clip fades it up, holds it and takes it away. Move or resize
  its `Name` child to move the words. That clip is on a player of its own,
  `Titles`, because an AnimationPlayer plays one clip at a time: while it sat
  on `Moves` beside the camera moves, bringing the name up stopped the reveal
  camera rising.

### How closely it actually lands

Measured on the last film, with `film.gd --log-cuts` reading the music's own
position:

| Cut | Composed for | Landed on | Out by |
|---|---|---|---|
| 2 The chain | 21.25 | 21.28 | +0.03 |
| 3 Island reveal | 34.70 | 34.74 | +0.04 |
| 4 Village evening | 54.45 | 54.47 | +0.02 |
| 5 Home and boy | 64.00 | 64.01 | +0.01 |
| 6 Our protagonist | 77.75 | 77.77 | +0.02 |
| 7 Stillness | 89.00 | 89.01 | +0.01 |
| 8 The twin arrives | 100.35 | 100.45 | +0.10 |
| 9 Together | 110.25 | 110.26 | +0.01 |
| 10 The evening bell | 123.60 | 123.62 | +0.02 |
| 11 The beacon awaits | 128.55 | **129.10** | **+0.55** |
| 12 Time to go | 133.00 | 133.02 | +0.02 |

**Cut 11 is the one that is wrong, and it has got worse.** It is the cut out
of the bell shot, the only shot that plays a sound of its own (`@sound bell`),
and it has drifted from +0.19 to +0.37 to +0.55 across three renders while
every other cut stayed inside a frame and a half. That pattern says the stream
is being loaded on the frame it is asked for and the whole game stalls for it,
not that the beat is written wrong. The fix is to load the bell before the
shot rather than on it; it was left alone in this pass because it is an audio
change, not an art one, and the pass had to stay on the picture.

The hand-back to gameplay at 137.50 is a glide rather than a cut, so the tool
does not see it as one.

Before `@sync`, the same measurement read +0.0, +2.0, +3.0, +3.1, +3.2 and
+6.0: the picture fell steadily behind the music and never caught up.

### The lenses

Field of view in the Inspector, vertical degrees. Lower is a longer lens.

| Shot | Fov | Why |
|---|---|---|
| 1 Beacon at sunset | 26 | the beacon large, the sun large behind it |
| 2 The colossal chain | 38 | the links pile up on each other |
| 3 Island reveal | 33 | low over the water, the chain across, the sky open for the title |
| 4 Village evening | 38 | three islanders at three distances up the path |
| 5 Home and boy | 34 | the whole cliff top from out at sea, you small on it |
| 6 Our protagonist | 30 | you small, the sun big; the lamp post at the right edge |
| 7 A moment of stillness | 26 | far enough back that a face is not bent |
| 8 The twin arrives | 36 | |
| 9 Together | 34 | a two-shot that holds both faces |
| 10 The evening bell | 26 | |
| 11 The beacon awaits | 18 | the longest lens here; the islands loom |
| 12 Time to go | 36 | |

### What they sit on, and why it had to be there

`Sitting_Idle` was authored for a seat. Measured on the skeleton mid-shot, it
puts the hips **0.535 m** above the ground with the ankles at the same height
they stand at, which is a bench sit with the feet flat, not a sit on the floor.
We had it playing on open grass, so for the whole of the first cut the two of
them were squatting over a half-metre of air with the grass hiding it. That is
the floating you could see and I twice could not: a contact shadow under a
seated child proves nothing when the grass is 40 cm tall.

The seat is `CliffBench` in `home_waters.tscn`: the Meshy bench we already owned
from the ship's galley (`assets/third_party/meshy/bench/model/model.glb`, 2.2 m
long, 0.5 m seat), so it cost nothing to make and the island's carpentry turns
up again when you eat aboard. It is turned to run along the line between
`cine_lookout` and `cine_lookout_twin`, which is what puts both of them on the
plank rather than one in front of it. Three greybox boxes stand in for it where
the art isn't cloned, as `ThirdPartyModel` always wants.

**If you move either seat mark, turn the bench to match**, or one of them will
be sitting beside it.

### Turning a head: @watch

`@watch <who> <a person or a mark> [0..1]` turns the whole head, on top of
whatever the clip is doing. It drives `CharacterModel.watch` and `head_turn`,
which drive a `HeadLook` skeleton modifier that was in the game all along and
that no cue could reach. The neck stops where `HeadLook.most` says, so it can't
crane. A cutscene hands the head back at the end, like a pose.

Use it wherever somebody sits: `Sitting_Idle` bows the head about **40 degrees**
and `@gaze` cannot answer that, for the reason in the next section.

**How fast it turns.** The fourth number is seconds to settle, easing in and
out; leave it off and you get 0.45 s. It matters more than it sounds. The first
version set the angle straight onto the modifier, so a head reached a
forty-degree turn **in one frame** and the whole shot read as mechanical. In the
two-shot the two turns are deliberately different speeds — she looks over in
0.4 s, he has been staring at the sea and takes 0.8 s to come back, and both
linger 1.1 s on the way out to it again — so it isn't one movement played twice.

**Where it aims.** A person's node origin is at their feet, so the first version
of this aimed one child's head at the ground in front of the other and the
eyeline in the two-shot never landed. It now goes through
`FacePerformer.look_point()`, the same place `@gaze` aims: the watched body's
**animated Head bone**, read fresh each frame, so the head follows a moving
head. A `Marker3D` is still used exactly where it stands, which is what
`cine_horizon` wants.

### The gaze, and a trap in it

`@gaze <who> <what> <n>` — **`n` is how many seconds the eyes take to settle on
the new place, not how hard they look.** There is no strength to turn up. The
second art-direction review read the bowed heads in the two-shot as a weak
gaze; raising those numbers only slowed the glances down and changed nothing,
which is how we found out.

The bow itself comes from the `Sitting_Idle` clip, which drops the head a long
way. `@gaze <who> ahead` lifts it, because "ahead" is a point far off at head
height. Gazing at another actor aims at their **head bone**, not their feet, so
that lifts it too — just not as far, because the other child's head is only a
metre away and slightly lower. Shot 9 was answered by dropping the camera below
their eyeline instead, which turns a bowed head into a face.

### The light the film plays in

The film used to say `@evening dusk` and hand back to a sunset four steps
brighter, which is why the hand-over looked like a different time of day. It
says `@evening low_sun` now, one step from where the errand opens, so the
hand-over is a nudge rather than a climb.

The evening's own light was rebuilt in the same pass, from the second
art-direction review's finding that the key light was barely brighter than the
fill. Every step of `data/art/evening/` now runs a sun of 2.5 to 4.2 against a
fill of about 0.3 and an ambient of about 0.4, the bloom threshold is below the
sun instead of above it (1.15, was 1.8), and AgX works at a white point of 4.8
instead of 6. The lamps still stay out until the sundown bells, which is a
story beat with tests behind it; the cottage windows glow from sunset on, which
is new and is a change to how the island looks in the errand as well.

## 4. The cue sheet

Seconds into `piano_intro`. The recording opens with 2.75 s of silence, so the
first shot starts at 2.75, not at 0. Every one of these is a measured phrase
end or a strong onset in the recording, not a round number picked by eye.

| # | Shot | In | Out | Length |
|---|---|---|---|---|
| 1 | Beacon at sunset | 2.75 | 21.25 | 18.50 |
| 2 | The colossal chain | 21.25 | 34.70 | 13.45 |
| 3 | Island reveal, and the title | 34.70 | 54.45 | 19.75 |
| 4 | Details of home | 54.45 | 64.00 | 9.55 |
| 5 | Island life | 64.00 | 77.75 | 13.75 |
| 6 | Our protagonist | 77.75 | 89.00 | 11.25 |
| 7 | A moment of stillness | 89.00 | 100.35 | 11.35 |
| 8 | The twin arrives | 100.35 | 110.25 | 9.90 |
| 9 | Together | 110.25 | 123.60 | 13.35 |
| 10 | The evening bell | 123.60 | 128.55 | 4.95 |
| 11 | The beacon awaits | 128.55 | 133.00 | 4.45 |
| 12 | Time to go | 133.00 | 137.50 | 4.50 |
| 13 | Gameplay begins | 137.50 | - | - |

The title begins to appear at 41.0 and takes 3.2 seconds, so it is fully up on
the first climax at **44.2 s**. It holds until 50 and is gone by 54, just before
the cut. The two bigger peaks, at 90.1 and 113.6, were deliberately left to you
and your twin rather than given to a logo.

## 5. What is placeholder, and what is wrong with it

Everything here was seen, not assumed. Where a thing was not checked, it says
so.

**The seven faults the first cut left, and what #438 did about them:**

1. **The lenses were the biggest single change.** Every shot had been composed
   at 38 to 55 degrees vertical, which is wider than any lens a film would
   use, and it is what made the whole thing read as a game. They are now 18 to
   38. If a shot looks wrong to you, the field of view in the Inspector is the
   first thing to try.
2. **Nobody sits, and that is now a decision rather than a fault.**
   `Sitting_Enter`, `Sitting_Idle` and `Sitting_Exit` all point at the same
   Meshy file and it is not a sit: both of them were bent double in mid-air.
   #438 kept the pose and lifted the head with `@gaze player ahead 0.9`; on 12
   December you chose standing instead, so the pose and that gaze are gone. A
   real sitting animation would need buying, and shots 6 to 9 would then want
   re-staging around it.
3. **Shot 8, your twin arriving, is #438's framing, not this branch's.** Both
   were filmed side by side after the merge. #438's - from behind and above,
   the sun dead ahead over the water, your twin walking in past the lens from
   the right - puts the sun in frame and reads as a composed shot; the one
   from this branch stood off their path and had neither. It is still not the
   over-the-shoulder the art-direction brief asks for, which would want the
   near shoulder in the foreground, but it is the best of the dozen framings
   the two branches tried.
4. **Shot 6 holds you as its subject now.** The camera is close behind you and
   eases in (`seat_drift`); you fill the lower third, the lantern post anchors
   the right, the sky and chain are above.
5. **The standing idle is all they do.** They breathe and look about; nothing
   is choreographed beyond the gaze, blink and mood cues. In shot 9 they stand
   a little stiffly side by side.
6. **The light at the cut: the jump is gone, the lightness is not.** The film
   ends in dusk and the errand starts in the paler sunset. `@evening errand
   3.5` eases across the closing glide instead of snapping at the end (#438).
   The gameplay light itself is unchanged, so the island still ends up paler
   than the film.
7. **The pale sky bands: reduced** (#438). `home_dusk_sky.tres` streak cover
   0.45 to 0.2 and length 6 to 3.5.
8. **The "white sign" was the washing** (#438, #442). A cream cloth hanging
   square to the camera on the line by the cottage. The cloths are faded dyes
   with a darker hem now and none is near white.
9. **The chain at the waterline: checked, left alone** (#438, #435). The last
   links dip under with a foam rim; it reads as going under. Making it plunge
   more steeply means changing `bottom` on the Chain node, which is yours.
10. **The lantern spirit is out of the whole film.** He follows you about, so
   in a close-up he hung over your head wherever the camera stood. The hide
   has to come after the fade starts: `home_walk`'s `_swap_to_spirit()` shows
   him in the first frames and silently undid an earlier one. He is back at
   the hand-over, so the game is unchanged.
11. **One cut lands 0.19 seconds late, every time.** The cut out of the bell
   shot at 128.55 is consistently +0.19; the other ten are within 0.03. It is
   the only shot with a `@sound` in it (`@sound bell`), which is the first
   place I would look. It is consistent rather than random, so it is not
   machine speed, and it could be compensated for by writing 128.36 in the
   script - but that would be papering over whatever is actually late.
12. **The fisherman wanders, and he is hidden for the whole film because of
   it.** He walked across the lens of the cottage shot and stood with an arm
   up behind your head in the close-up, and when he was shown again at the bell
   his routine walked him into the front of shot 12, filling a corner. He comes
   back at the hand-over now. The gardener is placed deliberately for shot 5
   (`cine_gardener`), so that shot has someone in it; every other shot of the
   island has no villagers at all.

**Not done, and why:**

- **The village dressing is in** - bunting, flower clusters and painted pots
  were merged in before the last film, so the bunting over the cottage door in
  shot 4, the flowers along its wall, and the line of flags above the steps in
  shot 5 are all from PR #434.
- **No recording of the cinematic with its soundtrack.** Our capture tools
  write PNGs; nothing here records video or audio, and building a recorder was
  not worth the night when a numbered contact sheet answers the same question.
  So: there is no video. The contact sheets are real and were produced from
  real playthroughs.
- **No performance pass on the faces beyond gaze, blink and mood.** The twins
  look where they should and smile where they should; nothing is choreographed
  beyond that.
- **Nothing was tried at any size but 1280x720.** The title is centred and
  scales with the screen, but a very wide or very tall window is unchecked.

### What was run, and what it said

- **Skipping, played.** Skipped at 45 seconds, in the middle of the title: five
  seconds later the name is gone, the HUD is back, both of you are standing,
  the camera is yours, and your twin says "There you are! Come here a minute."
  It is the same state the cinematic leaves you in when you watch it all the
  way through - the two frames are all but identical. `film.gd --skip-at
  <seconds>` is how that was filmed, and it works on any cutscene.

  Worth knowing: **skipping is a one-second hold, not a press**
  (`Conversation.SKIP_HOLD_SECONDS`). The first attempt tapped the button and
  nothing happened at all, which is easy to mistake for a broken skip.
- `./run_tests.sh` - the whole suite: **4031 cases, 0 failures**, including
  `code_standards_test`, which is the one that fails CI on an untyped variable
  or an unsafe cast.
- `tools/story/check.sh` - **0 errors, 1 warning**, and that warning is one
  that was there before this work (`recipe_book.dlg` sets `ship_said_a_cook`
  and nothing reads it).
- `C:\Godot\godot_console.exe --headless --path . --quit-after 300` - **no
  script errors**.
- CI on the pull request: **green**.
- Four new tests cover `@sync`: that it is a cue the wait handler answers, that
  it is written with a time and an optional fallback, and that a silent track,
  a track too short to reach the mark and no music at all are each treated as
  nothing to wait for. That last group is what stops a cutscene hanging for
  ever in a clone that has no art repository.

Two tests that pinned this cinematic's own contents were written and then
deliberately deleted: retiming a shot in the Script panel should not fail CI on
a GDScript file you would never open.

## 6. Pull requests and what was merged

| PR | What it did | Merge commit on `main` |
|---|---|---|
| #435 | The great chain painted as dark wet iron, its moss cards dropped | `2a5ad132` |
| #434 | Village dressing: bunting, flower clusters, painted pots | `d577359d` |
| #436 | The opening cinematic itself: thirteen shots, the title, the cue system work | `47eee26d` |

All three are on `main`. #436 carried #434's commits, because the village
dressing was merged into the cinematic branch first so that the film would show
the dressed village.

Both #434 and #435 were built by their own sessions, reviewed by Codex until it
raised nothing, and checked by eye in the film before being taken in.

Section 28 of your brief granted merge approval, and the gates you set were met
for each: CI green, every Codex finding fixed or answered, each shot verified
by rendering it, no conflicts.

Your workspace has no unpublished changes to any file any of this touches. The
two edits of yours sitting there are to `data/art/evening/0_sunset.tres` and
`data/terrain/home_island/assets.tres`, and `git diff` confirms that neither
appears in #434, #435 or #436. So `.\studio get-updates` should bring all of
this to you cleanly, which is what makes it something you can open and change
rather than something you have to merge first.

If you would rather any of it had not landed, `git revert -m 1 <the merge
commit>` on a branch undoes it - the whole cinematic is `47eee26d`.

The one finding worth repeating is from the chain session: the chain is **not**
broken where it meets the sea. It crosses the surface at a shallow angle near
z -90 and continues beneath it.

## 7. Updating your own workspace safely

**Nothing was written to `C:\\Godot\\Projects\\salt-and-ember-studio`.** It was
read once, at 23:30 on 11 December, and not touched again.

What was found there, so that you know what to expect:

- Nothing uncommitted: you had saved and checkpointed.
- It is **behind `origin/main`**, so you will need `.\studio get-updates`
  before anything here reaches you.
- It carries two unpublished edits of your own, and **neither was touched**, on
  purpose, to keep the clash small:
  - `data/art/evening/0_sunset.tres` has a mauve `sky:horizon_color`
    (`Color(1, 0.734, 0.969, 1)`) where `main` still has gold.
  - `data/terrain/home_island/assets.tres` gains a backlit
    `StandardMaterial3D` for the vegetation.
  Both look deliberate and both are yours to publish when you want to. The
  cinematic was composed under `main`'s gold horizon; if you publish the mauve
  one, shot 1 and shot 3 will want another look.
- `scenes/props/home/home_island.tscn` is touched too, by the village dressing:
  the bunting, the flower clusters and the painted pots are placed in it. You
  have nothing unpublished in it today, so it should come through cleanly; it
  is only a clash risk if you dress the village yourself before updating.
- `scenes/prototype/intro/home_waters.tscn` **is** touched by this work and
  could not be avoided: the shot cameras, the marks and the title all live in
  it. Every edit to it is additive - new nodes, new sub-resources, nothing
  removed or re-pointed - so the update should merge, but it is the one file to
  watch when you run `get-updates`.

Leave the files this work published alone until after the update, or the update
may report a clash on them.

## 8. What I would do next

In the order I would do them:

1. **Watch it once, straight through, with the sound on.** Everything below is
   from stills and a cut log. Nothing substitutes for sitting through it.
2. **Look at shot 8 again.** It holds both of you with the sea behind, but it
   has no sun in it. The trouble is that your twin walks in from the side the
   sun is not on. Moving `cine_path` round to the seaward side, so they come
   towards you out of the light, is where I would start.
3. **A sitting pose that reads as resting rather than slumped,** which would
   lift shots 6, 7 and 9 together.
4. **A sitting animation**, if you want shots 6 to 9 sitting again. Nothing
   in the project sits, and that is why they stand.
5. **Then the small things:** the blank washing on the line, and whether the
   sun's rays want softening.

What I deliberately did not do: build anything new to hold the cinematic. The
only addition to the engine is the `@sync` cue, which is about forty lines in
`scripts/cutscene/wait_cues.gd` and is useful to any cutscene cut to music, not
just this one. Everything else is cameras, marks, clips and a script, which is
to say: things you can move.
