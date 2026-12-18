# Chapter One, Scene 1

`chapter-one` · scene 1 · an exterior on the home island, at sunset

Read the scene with `py tools/director/director.py scene 1 --work chapter-one`. It is not
quoted here: the screenplay is Adam's unpublished writing and stays out of this public
repository.

**Status:** built, and differing from the screenplay in its dialogue. Not approved.

## What the moment is for

The player sits above the sea at sunset; their sibling joins them; they talk; something
sends them back down to the village. It establishes ordinary home life, the beacon, the
chain and the pull of the horizon — so that losing all of it later costs something.

## Where the screenplay and the build agree

More than first appearances suggest. Both are: **a long wordless passage over the piano
score, then a seated conversation with a player choice, then the sibling gets up and the
player stands to take control.** The screenplay's opening action paragraphs describe
essentially what the montage shows — the score starting, ships crossing, the camera
following the chain past the cottages and gardens, the player seated, the sibling arriving,
the music ending. Both conversations are about counting ships.

So this is not a silent treatment against a spoken one. It is one scene, built, whose
dialogue has since been rewritten.

## Where they differ

1. **What the two of them say.** The built exchange is a small wager about how many sails
   were counted. The screenplay's is about how many ships, where they are all going, and
   what lies beyond the fog — and it gives the player a three-way choice rather than a
   single aside.
2. **Where it sends the player.** The build hands off to a spyglass up past the garden,
   starting the `home_errand` quest. The screenplay hands off to dinner at the cottage,
   called by the village bell.
3. **The bell.** The screenplay uses it as the trigger to leave. The build rings a bell as
   shot 10 of the montage, earlier, as a beat of its own.
4. **Scope.** The screenplay's version plants the fog and the guardian in Scene 1; the
   build plants the spyglass and the flag, which the screenplay now uses in later scenes.

## What Adam decides

Whether to rewrite the conversation to the screenplay, keep what is built, or take parts of
each — and if it changes, where the spyglass hand-off goes instead. Nothing proceeds on
the dialogue until he says.

The montage itself is not in question unless he puts it there.

## The shots as built

Thirteen shots, about 132 seconds, in `data/dialogue/opening_cinematic.dlg`, cut to the
score. `py tools/director/director.py shots` lists section and camera together.

The sections carrying the conversation are `bench`, `wager`, `rise`, `seat` and `gameplay`;
they keep the camera of `time_to_go` before them. Everything earlier is the wordless
montage.

## `our_protagonist` — looked at on 18 December

A demonstration of the workflow. **Nothing here is approved**, and the camera was reset.

The camera `twin_seat_wide` is **not static**: the timeline clip `seat_drift` eases it
forward across the shot, from `[40.4963, 3.0339, 20.8560]` at the start to the scene file's
own `(39.7, 3.014, 19.99)` — about 1.19 m of travel over roughly ten seconds. fov 32
throughout. The scene file records where the drift *ends*, not what you see when the shot
begins.

Measured: the player sits at `[37.774, 1.648, 17.081]`, torso centre `[37.531, 2.498,
16.478]`, so the camera starts 4.86 m away and 0.54 m above the torso.

Adam's own note on the camera, in the Godot editor: *"Shot 6: The sunset over the shoulder.
Keep clear sky between the head and the lamp."*

**Astra** (session `01a28b34-d1d1-7a42-80d3-d6c25c077f14`) called it "a beautiful sunset
shot, but a slightly weak introduction to our protagonist", tracing its own eye path as
ship → chain → lamp posts → foreground flowers → *then* the seated player, fifth. It wanted
to keep the sunset, the chain, the backlighting, and the empty bench beside the player,
which it read unprompted as a place kept for someone who has not arrived yet.

It proposed lowering the camera, settling on Y 2.73 so the crown of the head breaks the
horizon into warm sky instead of sitting against textured water.

**Tried, and it did not hold.** The head did lift onto the sky as predicted, but lowering
the camera pulled a large dark foreground object into the lower right — the opposite of the
clear foreground Astra was aiming for. Shown the comparison and the corrected measurements,
it withdrew the recommendation: the authored frame is stronger, and Y 2.93 would be the
compromise if one were wanted at all.

**Two cautions this produced**, both worth carrying into other shots:

- A critic given one still will propose things the shot already does. Astra suggested a
  slow push-in from the music's lift; `seat_drift` is exactly that, and it could not see it.
  Tell it what moves.
- A measurement you did not take is a measurement you must not state. Its first figure was
  computed from a camera-to-player distance that was guessed at and about 28% short.

**Unresolved:** whether the protagonist being fifth in the eye path is a fault at all. It
is a montage about a world, and the person in it may be meant to be discovered rather than
announced. Astra's own closing position was that Adam's instinct is "entirely defensible".

## The bench beat (`rise`), reviewed as a sequence

**Not a decision.** Adam has not directed this beat; these are notes from proving the
temporal review, kept because they are about the shot he is about to work on.

The beat is `@anim twin Sitting_Exit`, then `@walk twin cine_step_out`: the twin finishes
the ship-counting exchange, stands, walks a few steps uphill, and the player is offered
"(Stand up)". Recorded whole it runs 6.47 s.

**What is established from the recording.**

- The camera is **exactly still**: measured once a drawn frame, net movement 0.000 m,
  fov 40 throughout. This beat is carried entirely by the performance.
- The twin rises cleanly, walks away in clear stride to about 3.4 s, then **stops with
  their back to the camera** and holds that way until the prompt appears at about 4.5 s.

**What Astra said, and why only part of it can be relied on.** At two frames a second it
called the stand clear and the invitation the weak link: the twin is close to square-on
from behind, so the intent is hard to read. It wanted a three-quarter turn and a beckoning
gesture.

Asked again over 2.8-4.6 s at eight frames a second, it softened that, saying the twin had
"stopped and turned towards the seated player" at 3.43 s and that the pose already said *I
am waiting for you*.

**Looking at that sheet myself, it does not.** The twin's back is to the camera from 3.43 s
through 4.43 s; what the denser sample adds is the *stop*, not a turn. The revision also
followed a question of mine that asked whether it read "better than the sparse sample
suggested", which invited agreement.

So the sparse reading stands and the revision does not. **The lesson is about the method,
and it is the one this project keeps relearning: a critic will move towards you if you let
it, and its claims have to be checked against the frames rather than quoted.** The frames
are the evidence; Astra is a second pair of eyes on them, not a source.

**Open for Adam:** whether the departure wants a turn at all, and whether this beat
survives in its present form once Scene 1's conversation is settled -- it is the same
exchange the screenplay rewrites.
