# Experiments — what was tried, what failed, what I got wrong

Written to stop you repeating any of it. I have been deliberately candid; a
handover that flatters the work is worth nothing.

## The pattern you should know about first

**Adam found three of the biggest faults before I did, and on each one I had
already looked and concluded it was fine.**

| He said | I had concluded |
|---|---|
| *"is it just me or is the animation really terrible here? Like the player character floating?"* | The pose was sound. I had filmed it and seen contact shadows. |
| *"they always seem to be hunched"* | The heads were fine; I had "raised the gaze weights". |
| *"I also want the bench to be facing towards the sunset, not just towards the cliff"* | The bench was square to the view. It was square to a vector whose components I had swapped. |

The lesson I would pass on: **measure, do not look.** Every time I resolved one
of these by taking a number out of the scene — bone positions, an AABB, a
light's Z column — I got the right answer in one step. Every time I judged by
eye from a render, I was wrong and confident.

## Seating: four versions before one worked

1. **Standing.** Adam's choice on 11 December, after the sitting clip was found
   to put both children bent double in mid-air. Correct at the time.
2. **Sitting on grass.** When sitting was revisited, the children played the
   sit clip on open ground. Measured: hips **0.535 m** above the floor — a
   bench-height sit with no bench. This is the "floating" Adam had flagged in
   his very first message, and I had twice concluded it was fine.
3. **A bench placed along the line between the two marks.** Geometrically
   correct, creatively wrong — it was a prop placed for a camera. Adam called
   this out directly: a bench *"should make sense from imaging its a real bench
   placed in a useful spot, rather than just for the cutscene"*.
4. **A bench square to the sunset, marks moved onto its plank.** The one that
   works. Verified by measurement, not by eye: bench plank AABB x 34.94–36.26,
   y 1.62–2.12, z 16.64–18.76; hips at (35.78, 2.17, 17.36) and
   (35.41, 2.17, 18.03) — **5 cm above the plank, within 2 cm of its centre
   line.**

**No credits were spent.** A suitable bench model already existed in the art
repo at `assets/third_party/meshy/bench/model/model.glb`, used by
`scenes/prototype/props/crew_table.tscn`. Adam had approved 6 credits for
seated idles; they were never used, because `Sitting_Talking_Loop` turned out
to be already retargeted onto these children inside `ual1.glb`. **That approval
still stands and is unspent.**

Also worth knowing: I twice tried to add that pack clip through
`tools/character/clip.py` and it refused both times (`--take=Sitting_Talking_Loop`
→ "no clip called…"; `--take=Sitting_Talking` → "1 of its tracks drive this
skeleton's bones"). `clip.py` is the wrong tool for a clip that is already in a
pack: list it in the cast `.tres` instead. Two dead candidates were deleted.

## The sun vector, and several passes built on it

`SUN` is `(-0.373, 0, -0.928)` — nearly due south. **I had been treating it as
`(-0.891, -0.452)` for several passes**, with the components effectively
swapped. Consequences: the bench was square to a direction nobody looked in,
and five cliff cameras were aimed from a sightline that did not exist.

How it was finally settled, and how you should settle anything like it: read the
`SkySun` node's transform out of the scene and take its `Z` column. A
`DirectionalLight3D` shines along `-Z`, so the **visible disc** sits along `+Z`.
That gives `(-0.370, 0, -0.929)`, confirming the constant. The azimuth is also
**the same at every evening step** — only the elevation changes — so a facing
derived from it is safe across `sunset` → `dusk`.

## Gaze: a whole pass that changed nothing

I "raised the gaze weights" to lift the bowed heads. The third argument of
`@gaze` is **seconds to settle, not strength**, so the change was inert. An
independent reviewer caught it. Every value was reverted to its original and
the trap is now written into `TECHNICAL_GUIDE.md` and the editor guide.

The real fix needed a different system entirely: `@gaze` drives `FaceRig` and
moves eyes within a face. Nothing could lift a head until `@watch` reached
`HeadLook`.

## Head aiming and head speed

- **Aiming at the feet.** `@watch` set `HeadLook.target` to
  `watch.global_position`, which for a person is their feet. The two children
  turned their heads toward the ground in front of each other. Fixed by routing
  through `FacePerformer.look_point()`.
- **Snapping.** `HeadLook.amount` is a plain float and `@watch` wrote straight
  to it, so a 40° turn completed **in one frame**. The snap, not the angle, was
  what made the shot read as mechanical. Fixed with an eased
  `CharacterModel.turn_head(to, seconds)`.

Both of these were invisible in stills and obvious in a dense render. If
something looks "stiff" rather than "wrong", suspect the speed before the pose.

## Lighting

- **Raising the lamp values in the four evening looks** (0 → 0.18/0.34/0.52/0.74)
  broke two tests that assert the lanterns are unlit at sunset and last light.
  Reverted; window glow was raised instead.
- **Over-correcting the grade.** Pushing saturation to 1.08 and aerial
  perspective to 0.8 washed the island pastel. Pulled back to 1.14 / 0.62.
- **The dusk blind spot.** Dusk is the scene as built and reads no look file, so
  a whole lighting pass across `data/art/evening/*.tres` never touched the state
  the film plays in. Found only when Adam asked for the dusk sun back.
- **Aerial perspective under 100 m is still open.** A test caps `fog_density`
  below 0.001317. It needs a second fog profile or height fog.

## Framing experiments that failed

- **Title anchor 0.2** (up from 0.5): rendered clearly worse — lettering big and
  low across the island. Reverted.
- **A three-quarter two-shot at (32.9, 2.85, 19.9)**: put a large boulder across
  frame. Reverted.
- **`HomeAndBoy` from the north-east**: the cottage stood between the camera and
  the boy, so the shot could never see its subject. Redesigned as a wide from
  over the water.

## A measurement method that was simply unsound

To prove the eased head turn, I compared frame-to-frame pixel change between two
renders. **The numbers came out backwards.** The cause: the film's cut timing
drifts slightly between runs, so the two takes were not time-aligned and nothing
could be compared frame by frame.

Related, and useful: within a single shot the framing **is** reproducible. Two
runs of identical code gave a best-fit shift of exactly `dx=0, dy=0`, with
background residual 5.2 and 6.8 of 255 — *larger* than the before/after residual
of 4.3 and 4.1. So a before/after still comparison is valid; a cross-run
*timing* comparison is not.

I abandoned the pixel metric and proved the easing with unit tests instead,
which was cheaper and actually rigorous.

## Outstanding hypotheses

1. **The late bell cut.** Shot 11 enters +0.54 s late and the lateness grows
   across successive renders (+0.19, +0.37, +0.55). My hypothesis, untested:
   `SoundClip.load_stream()` performs a synchronous `load(recording)` on the
   frame `@sound bell` fires, and something is accumulating across runs within
   a session. The growth is the part I cannot explain.
2. **The pink blob at t≈135.** Never traced to a node. A prop or a particle.
3. **Hair through the girl's face**, reported by the independent reviewer before
   the bench change and not re-checked since.
4. **Performance from the pack.** `ual1.glb` holds 43 retargeted clips and four
   are used. I believe a convincing seated performance can be built from free
   material without spending a credit, but I never got to try it.

## Where I could not reach the quality wanted

Stated plainly:

- **The seated performance.** Composition, lighting, timing and eyelines are all
  where I want them, and the shot still does not move me, because the two
  children are mannequins with moving necks. This is the single largest gap
  between the current film and Adam's bar — *"would make someone watching the
  opening want to explore this world"*.
- **The sea and sky grade.** I fixed a wash by making a different wash. Shots 1,
  2, 3 and 11 are measurably less clipped and measurably too bright.
- **I have never seen or heard this cinematic play.** No tool here captures
  video or audio. Every judgement about pacing rests on stills against a
  measured waveform. If you can close that hole, do it before trusting any of
  my pacing conclusions.
