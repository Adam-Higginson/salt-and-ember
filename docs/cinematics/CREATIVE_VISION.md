# Creative vision — the opening cinematic

**The most important document in this folder.** The implementation is further
along than the look is, and the look is the whole point.

Throughout, **Adam said** marks his own words or decisions. **I inferred**
marks my reading, which you should feel free to overturn. Where I am unsure
which it was, it says so.

## The game this opens

A cosy 3D adventure in the spirit of Ocarina of Time. You are your island's
chain-tender, with a lantern spirit for a friend. When the great chain that
holds your island breaks, the sea sweeps you away and a ship finds you. Home
hasn't gone anywhere you can't follow: like all the islands it has drifted off
through the fog, so you join a crew sailing between fog-wrapped islands to find
it, guided by each island's cooking and songs and by the taste of your twin's
fish stew.

The fuller design is in `docs/gdd/` (read `docs/gdd/README.md` first — it is an
index, and the rule is to read only the sections you need). `docs/studio.md`
holds what the game should feel like and the tests a new idea has to pass.

## What this cinematic has to do

It is the first thing a player ever sees. Its job is not exposition. Its job is
to make someone want to live on this island, so that losing it hurts.

**Adam said**, as the acceptance test for the whole second pass:

> whether the finished shot would make someone watching the opening want to
> explore this world

That is the bar. Not "does it play", not "do the cuts land".

**Adam said**, setting the pass's objective:

> Our objective for the next pass is not more functionality. It is beauty,
> atmosphere, emotional connection and genuine cinematic artistry.

And:

> I want you to apply a director pass to each shot; we should be aiming to feel
> like a feature quality epic in each shot

## The emotional journey

**I inferred** this shape from the brief, the concept paintings and the music,
and Adam has not contradicted it:

1. **Awe, from far off** (shots 1–3). The beacon, the colossal chain, then the
   island revealed whole with the title. The scale is the point: this place is
   held up by something enormous and old.
2. **Warmth, closing in** (shots 4–5). The cottage, bunting, flowers, washing
   on a line, a villager going about the evening. Somewhere lived in.
3. **A person** (shots 6–9). The boy alone at the cliff edge watching the sun
   go down, his twin coming to sit with him, a look exchanged and nothing said.
   This is the emotional centre and the reason the rest exists.
4. **A gentle summons** (shots 10–12). The evening bell, the beacon waiting,
   time to go in. Control passes to the player.

The whole thing runs under one evening, about 2 minutes 20.

## Visual identity

- **Painted, not photographic.** The look target is `docs/look.md` and the
  concept paintings in `docs/concept/opening/`. Stylised character materials,
  painted environments, Forward+ renderer.
- **One evening, one light.** Everything plays under dusk, continuous, no
  per-shot relighting. **Adam said** on 12 December, reversing an experiment of
  mine: *"I actually want the dusk sun, can we get that back"*.
- **Film lenses.** 18–38° vertical. The first cut used 38–55°, and that width
  is most of what made it read as a video game rather than a film. **I
  inferred** this; it was the single biggest improvement in the first pass.
- **Greybox placeholders are acceptable** anywhere real art has not arrived.

## Adam's explicit decisions

These are his, in his words or clearly his call. Do not quietly reverse one.

| Decision | His words or the gist |
|---|---|
| **No dialogue over the music.** Faces only. | *"Can we not have dialogue whilst the music is playing? Just face animations of the characters?"* |
| **The dusk sun**, not a brighter evening step. | *"I actually want the dusk sun, can we get that back"* |
| **The bench faces the sunset**, not the cliff. | *"I also want the bench to be facing towards the sunset, not just towards the cliff"* |
| **They sit on something real**, and the bench must make sense as a bench. | *"it should make sense from imaging its a real bench placed in a useful spot, rather than just for the cutscene"* |
| **Bodies must read as human.** | *"we need to look at our animations as if they were real humans. I think at the minute they always seem to be hunched?"* and *"I want you to really, I mean really, think what humans actually look like when sitting down naturally"* |
| **The lantern spirit is out of the intro.** | *"I'm actually tempted to remove the lantern from the intro entirely, I'm thinking we'll meet him later"* |
| **Look and feel before tests.** | *"Please focus on getting the look and feel right before spending time fixing the tests."* |
| **Depth of field** was his idea, not mine. | *"what about a depth of field effect for the camera?"* |
| **Field of view** was his question, not mine. | *"is it just me or is the animation really terrible here? Like the player character floating?"* and *"whether we're making the best use of the camera field of view to be the most cinematic?"* |
| **No credits spent** without his explicit go-ahead, per step, with the price named. | Standing project rule, repeated in the brief |
| **A bench built by us**, not bought. | Chose *"You build it. Request a mesh from meshy and place it"* — in the event an existing bench model was already in the art repo, so nothing was spent |

Note the pattern: **three of the faults in this cinematic were spotted by Adam
first, not by me.** The floating characters, the hunched bodies and the bench
facing the wrong way. On each I had looked and concluded it was fine. Weigh his
eye heavily.

## Preferences about how to work with him

From project memory and `CLAUDE.md`:

- He learns by doing in the editor, not by reading. Every code change should
  come with click-by-click steps to try it. No "how it works" essays.
- He will not write the code. Nothing is left as an exercise.
- He wants to be pushed back on. Give real objections in design talk rather
  than agreement.
- Static faces bother him.
- He runs Godot at half screen beside the chat, so editor UI wants to work at
  about 1280 px wide.
- Send screenshots often. Judge against the painting.

## Where I think the work currently falls short of the vision

Candidly, and this is **my own assessment**, not his:

- **The people are not performing.** They sit correctly and their heads aim
  and turn correctly, but they are two looping clips. Nobody shifts their
  weight, fidgets, or does anything a bored child on a bench does. The shot is
  composed, lit and timed well around two mannequins.
- **The sea and sky shots are too bright and too desaturated** against the
  paintings. I over-corrected a wash into a different wash.
- **Single-frame defects** (an untextured bell, a pink blob, hair through a
  face) cost more credibility than their size suggests, because a viewer sees
  one frame at a time.
- **I have never seen this run with its music.** No tool here records video or
  audio. Every judgement about pacing is from stills against a measured
  waveform. That is a real hole in the evidence and you should close it if you
  can.
