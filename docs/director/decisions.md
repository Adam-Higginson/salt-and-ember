# Creative decisions

What Adam has approved, what he rejected and why. Newest first. Only Adam's approval puts
an entry here; an agent's opinion does not, however confident.

A rejection with its reason is worth as much as an approval: it stops the next session
proposing the same thing.

## The form

```
### <date> — <scene / shot> — <what was decided>

**Approved:** what it is, concretely. Camera values, a line, a cut.
**Because:** Adam's reason, in his words where possible.
**Rejected along the way:** what was tried and turned down, and why.
**Still open:** anything deliberately left undecided.
```

An approved camera arrangement is written into the scene file with
`py tools/live/live.py send 'save {"shot": "<shot>"}'` in the same session, so the decision
and the game agree. Record the values here as well — a scene file can be changed by
anything, and this is the record of what was *meant*.

---

### 23 December 2026 — Scene 1 — the twins on the bench (`together` to `rise`, #865)

**Approved:** the twins sit side by side in the middle of the bench, 0.4 m apart. On the
piano's own beats Clem glances over and bumps your shoulder, you rock, look round and nudge
back, and Clem's head comes to rest against yours. They stay leaning through the ship talk and
sit up at Nell's shout. The moves are ours (`tools/anim/bench_clips.py`). The cameras follow
the new seat; their framing and the music's timing are as they were. Also: the beacon's small
hanging chain is put away, its fire keeps inside the bowl, and the far gulls are the herring
gull used elsewhere.

**Because:** Clem sat quite far from you. Sitting closer and sharing a moment shows their bond.

**Tried on the way:** a gentler lean, which couldn't be seen: the children's backs are so short
that 14 degrees moves the head 4 cm.

### 22 December 2026 — Scene 8 — the night in Nell's house (#834)

**Decided by Adam:** waking up shouldn't be sudden. Nell wakes you, says stay in and goes out.
Clem goes to the window and you look through it in first person. A knock turns out to be Otis,
wanting to hide. You make hot chocolate from what's in a creepy cellar, the lights go out, you
hide, and Vale comes in with a sword and a torch. Outside, the beacon is out, the fog takes Vale
and Otis from you, and Clem thinks of the stone. It should be really scary and unsettling, with
long drawn-out tension. The storyboard is approved. Nell's yellow raincoat is modelled by
hand, not bought, at Adam's word.

**Agreed on the way:** opening the door is the mistake, and nobody says so. Three sets of feet
from the cellar. One slow pour with no score. The thing is drawn to warmth. Vale comes late, and
the torch only holds it back. What you see from the window can be explained away.

**Changed after Adam watched the first cut:** the Returners' ships, the ones from the summit's
spyglass, lie offshore with their bow lanterns lit and send up red flares, instead of lamps
running along the quay. The same ships are behind the dead beacon outside, until the fog takes
them. The cellar is a real place under the house, down real stairs. You take the milk and the
chocolate off the shelves, cook them in the pot on the hob and pour with the washing-up game's
liquid. Its shadow crosses the window, the wind blows the door open, and the thing that walks
to the table in jerks is the Hollow from the later fights, not a new creature. You can't lean
out to look: not seeing is worse. Vale is the original model with modelled fingers, a real sword
and a real torch. All cutscene lines are on the banner.

**Changed after Adam played it:** a noise outside the bedroom wakes both twins, and it turns out
to be Nell. The front door stays shut until it bursts open. The player chooses where to hide, in
the cellar or under a bed, and has a set time to do it. Nothing appears meanwhile. When the time
runs out it has them, with a jump scare (this replaces "no game over"). Vale only shouts from outside, and the thing comes apart. The storm is muffled
indoors and extreme when the door opens, with rain on every window. Things hanging in the cellar
can be bumped into. The camera is free on the cellar stairs. Adam really likes the way the
player adds, shakes, tips and pours when cooking, and wants it used elsewhere.

**Changed after Adam's second play:** the view from the window never moves in, so the mask is there
for whoever is watching. When the door bursts open all three start, drop their mugs and turn. The
thing screams under the table and as it catches you. Vale speaks to you outside: the beacon is out,
run for the ships. Then the fog takes Vale and Otis. Vale's sword hangs straight down. The night
carries on into the crossing and the lighting of the beacon however it was opened.

**Drafted, for Adam to judge:** every line of the scene; the timings; Vale's "Nell sent me. Come
out to the light. Now!"; the storm falling almost silent before "It's gone quiet"; Otis leaving with Vale instead
of running on the jetty; "It's only the wind" and "You shut it. I watched you." The sounds are
placeholders.

### 21 December 2026 — Scene 1, shot 4 (village life) — push in on the hoop children

**Approved:** Shot 4 (`VillageEvening`, clip `village_drift`, 8.83 s, ease in-out) pushes
along the promenade from the jetty end, past Tom at his fish stall, onto Dot and Otis rolling
their hoop. Camera turned −12.5° pitch, 79.4° yaw; it travels from (40.15, 5.35, 11.82) to
(30.4, 3.2, 10.0) while the lens closes from 40° to 30°. Kit now mends at the nets at the
back of the promenade, behind their frame (16.6, 1.6, 13.8), out of view in both shots,
because his old spot by the jetty lamp put him in front of shot 5's camera once the film
stopped hiding everyone (#761). Adam let his "buttons" exchange with Otis go: Otis is too
far away for it now.
**Because:** Adam wanted the village-life shot to zoom in nicely on the two kids playing with
the hula hoop on the promenade, and the other villager moved a little onto the promenade.
**Rejected along the way:** zooming from the old garden position (the promenade is hidden
behind the hill and a cottage from there); pushing in from the sea (the quay lamp Lamp2
stands in front of the middle of the hoop run); looking down from the slope behind (the
cottages block it); the first eastern line along the quay (it ran through Lamp1's glow); Kit at the
promenade's west end (on a drop, and out of earshot of Otis); Kit by Tom's stall (inside Tom);
Kit at the nets beyond the bench (always in shot 5: big at its edge, behind the boy, or
small in the background); Kit in front of the back nets (still at the top left of the
village shot's last moments).
**Still open:** judged from recordings, not yet watched by Adam in the running game.


### 19 December 2026 — Scene 2 — Nell's cottage, the set

**Approved:** the set for Scene 2: Nell's kitchen (Astra's round eight-d) and the upstairs
above it (landing and gallery, the twins' room, Nell's room), as built in
`nells_kitchen.tscn`, `nells_kitchen_dressing.tscn` and `nells_upstairs.tscn`. Adam closed the
kitchen at eight-d, then gave Astra "free reign to … polish the scene off" upstairs before
moving on. Upstairs furniture is Tripo, generated to Astra's prompts: both beds, the round
table, Nell's chest of drawers, the sea chest, a chamberstick, folded blankets and the writing
desk. Its wall art is thirteen images Astra painted: the twins' crayon drawings, framed oils
and prints for Nell and the landing, and the twins' sketchbook pages.
**Because:** Adam found the KayKit beds and furniture "quite basic and … not fitting the
aesthetic of the game", then that the walls were "a bit bare"; and throughout, "make sure
we're being economical": existing props before new models, image-tool art before Tripo.
**Rejected along the way:** a new hanging lantern (the kitchen's lantern serves); a generated
sheepskin and knitting basket (a braided runner and the existing yarn basket and knitting bag
serve); the bright KayKit books (five tinted copies of the Meshy book instead); the blocky
fiddle (a book); the greybox pinned map and the greybox fishing net; the plaster speckle,
traced to the plaster relief and floor normals rather than SSIL/SSAO.
**Still open:** the set is built but Scene 2 is not staged: no shot, blocking or line has
been directed. Parked in the kitchen: the stiff towel, and stair-step stubs through the
stringer. Upstairs: the overhead plan camera still doesn't give a usable plan; the landing
print of two children waiting for a boat touches the game's theme of home, and a twin's
lighthouse drawing touches the beacon. Both are pictures only, and Adam's to keep or cut.
The cottage's art is not yet backed up to the private art repo.

## Decisions

### 20 December 2026 — Scene 2 (Nell's cottage) — the door, both ways

**Approved:** Adam's three choices for going into the house: the kitchen stays in the
island's world, out of sight, and Nell's door is a fade both ways; the room only, with Nell
at her table and your twin in the kitchen and no lines (Scene 2 is staged later); and a way
out through the same door onto her step.

**How:** two cutscenes (`into_nells`, `out_of_nells`) and two story triggers. The follow
camera needed nothing: the fade covers the jump.

**Implementation choices (not directed; Adam may overrule):**
- Your twin and Nell are put in the kitchen only until your twin has asked you about supper
  (`home_asked`), so going in later never pulls them away from wherever the story has them.
- The cottage is hidden while you're outside, so it never hangs lit in the sky, and a wall
  closes the doorway behind the inside door.
- The island's walkers kept Nell and your twin on the terrain 300 m below the kitchen; the
  cottage's floor bodies are now `walkable`, like the mill bridge's deck, in the builders too.
- The set loaded its art directly, so the island failed to load without it (CI, a fresh clone).
  Adam chose to make it load its art by path the way the rest of the game does: the builders
  now write it so (`soft_art.py`), and the set draws exactly as approved.

**Open for Scene 2:** talking to your twin in the kitchen plays their supper lines, including
that Nell is at the jetty while she stands beside them.

**Rejected:** a separate kitchen scene with a scene change (it loses the live portal
windows and the island's evening outside them).

### 20 December 2026 — Scene 3 (the shrine wood) — the forest floor, a dirt track and a thicker sea edge

**Approved:** after round 4, the wood's ground made to read as woodland rather than meadow:
- the forest floor (#656), two understory planters over the wood: small ferns, clover,
  plants, mushrooms at the trunk feet and pebbles in the shade, kept 1.6 m clear of the
  walk; taller ferns and a few bushes only in deep shade 2.5 m or more from it;
- under the canopy the grass thinner and shorter (`shade_thins` 0.82, `shade_shortens` 0.75
  on the island's near grass, so this holds wherever the island is shaded) and the soil
  tinted more strongly (`soil_tint` 0.85);
- a trodden dirt track from the meadow to the stone's shoulder, painted into the island's
  terrain as worn earth (texture 5) with a ragged fringe, on the ground as it is: nothing was
  reshaped. (Built first with the island's footpath tool, which carves stairs and level
  walkways; the island's path rules failed on an uncarved slope and its step stones blocked
  the walk, so the earth was painted instead, losing the scattered pebbles.)
- the cliff-top where the wood meets the sea thickened with two staggered rows of trees and
  olive bushes at the lip, leaving one gap to the sea.
Then, at Adam's word, everything set on the ground: a check of every tree, rock and plant
against the terrain found trees and ferns on near-vertical banks with their downhill side in
the air. Fifteen trees moved to gentler ground within 5 m, four with none removed (one of the
new lip trees among them), the planters kept off banks steeper than about 45 degrees, and the
fallen log lowered 15 cm.
**Because:** Adam watched the walk and said it looks great; he asked for the track and the
thicker edge, and that nothing float.
**Rejected along the way:** low plants in pockets against the stone (Astra's suggestion; in
that flowered grass they read as more grass); a planter rule for slopes (exclusion squares
did it without code).
**Still open:** the stone still sits on the grass until the real stone and a moss treatment
come; the wind ribbons still cross the wood although it counts as sheltered.

### 20 December 2026 — Scene 3 (the shrine wood) — Astra's round 4 dressing kept

**Approved:** the shrine wood as it stood after round 4 of a bounded loop: Astra painted
three concepts (the entrance, the first bend, the stone), then reviewed four built rounds
against them as a 53-second walk at a child's eye height. Astra's final scores: entrance 7,
first bend 8, stone 8.5, walk 8 (from 5.5, 7, 6.5 and 6 in round 1). What it is:
- a threshold of scrub on the wood's edge with a 1.8 m opening, a stump and ferns by the
  stream, younger trees and saplings on the meadow side, and two small turquoise pockets
  beyond the opening;
- the island's old twisted tree that hung over the entrance path moved 4 m left and uphill,
  turned and at 85% (its trunk sits low in the hill to keep the crown where it was approved);
  six more island trees moved about 1.2 m off the route, one removed (its crown hid the
  stone);
- at the first bend a fallen log lying across the view, ferns behind it, a warm shadowless
  light on the big trunk and a warm patch on the grass farther along;
- at the stone, a cool soft light from camera-left above, a slate stand-in material (the
  island's leaf look left it black in the wood's shade), quieter footing in front of it,
  turquoise either side, a sapling at its foot;
- the haze tuned (cooler, thinner in front, brighter deep in the wood), the path paler and
  carried to the stone's shoulder, the fireflies greener and smaller;
- the island's wind ribbons fainter (opacity 0.45) and never in sheltered places.
**Because:** Adam watched the round 4 walk and the round sheets and said to keep round 4.
**Rejected along the way:** removing the old entrance tree outright (round 2; Astra wanted
its weight back); a haze pocket on the path itself (the camera walked into it); raising the
stone's old light (the leaf look ignored it).
**Still open:** the entrance never shows the turquoise wood from the meadow, as the painting
does; opening the wood's edge or turning the path's approach are Adam's calls. The real
shrine stone, a proper earth path, closer leaves at 32 s, and the understory planter's
rules for this wood (#656) are not decided.

### 19 December 2026 — Scene 1 (and all play) — the beacon burns as a great fire

**Approved:** the offshore beacon is a real fire in an iron brazier on top of its lamp cage,
in the film and throughout play. The fire is Astra's design, applied as written: one
camera-facing card, 4.2 m × 4.8 m, 0.35 m above the flame origin, drawn by
`shaders/beacon_flame.gdshader` as a golden furnace breaking into three unequal swaying
tongues, solid and outside the haze so it holds against the sunset. Under it: a dark
plum-iron bowl (rim 1.22 m), a soft glow (`beacon_halo.gdshader`), a few pale-gold sparks,
and a stronger lamp light. It burns only while the lamp is lit (`BuoyLamp.flame`).
**Because:** Adam wants it clear the beacon is lit, and grand: in the lore it is the last
defence against the encroaching fog, and its going out is what sets the prologue's trouble
off.
**Rejected along the way:** a flame inside the cage (hidden by the cage and the sky); five
side-by-side flame cards (read as streaks, then as a steeple); one wide body with a dark rim
(read as a tent or sail at distance).
**Still open:** Astra's second note, putting darker sky behind the fire in the beacon
close-up and keeping the ship clear of it in the bench shot, which would move the sunset
composition. The brazier is built from greybox shapes; a modelled one is undecided.

### 21 December 2026 — Scene 10, the shrine — the storyboard, and Clem stays

**Approved:** the ten-beat storyboard, with Claude's changes, as the target. Clem isn't lost
at the stone: the fog takes hold of her, the player hangs on, and she goes with them to the
boat. The pull itself is six quick close shots, always towards the right of the picture.

**Because:** losing her there "feels a bit cheap here" (Adam).

**Rejected along the way:** one wide shot of the whole pull (the bodies looked unnatural);
the search for her afterwards; the white wipe.

**Changed the same day, on Adam's word:** no creature in this scene. The fog itself is the
enemy, because meeting one here "only for them to get immediately killed" is lame, and
the lantern's rescue needs the storyboard's weight. Clem no longer takes the player's hand
when the stone lights.

**Drafted overnight on 22 December, for Adam to judge (#802):** the goodbye on the jetty.
Clem stays because somebody has to find Nell. The lantern lights her lamp from his own
flame, so the light Adam's screenplay takes away later is partly his. The promise is made
on the tune. She walks off with the lamp low, so that raising it still belongs to the
breaking. The lines are drafts. "Just a little. Doesn't hurt." is reused on purpose: the
ship's stove pays it off, and the storm crossing had lost its setup.

**Also drafted overnight, for Adam to judge (#805):** Clem runs a few steps ahead on the way
down, in sight, and hangs back from each fight. The lantern talks on the crossing, in the
caption panel because bubbles are lost in the fog. At the beacon there are five seconds of joy,
framed with the chain, home and the boat, before the hum stops. When the chain goes, we see
Clem close once, lamp raised. After that Clem is only a light, which goes out after the village,
and everything is silent for two seconds. Nothing says what became of Clem.

**Also drafted overnight, for Adam to judge (#807):** the promise. The game has the stew before
Vale's speech, so it comes on the way to bed and Clem says "after breakfast". The twins hum the
three notes together where the screenplay has them link little fingers, because close shots of
joined hands have looked wrong, and so that the jetty can ask for the same thing again. After
the storm, two screenplay beats come back: the lantern calls out and says they'll find the
others before he sees the lights, and at the ship he says "You always wanted one of those."
**Different from the screenplay, left alone:** the ship arrives dark, because bringing light
back aboard is the next thing you play.

**Also drafted overnight, for Adam to judge (#811):** Gran's story is back as the reason the twins
go to the shrine: whoever is asleep there has to be found if the island ever loses its light.
Humming Nell's song there is still the hero's idea.

**Decided by Adam, 22 December (#812):** the hero underwater is the twin you play, dressed as they
were at the oars. The undressed model was a holdover from an earlier version.

**Also drafted, for Adam to judge (#818):** the old shrine by daylight, in the screenplay's words.
It comes after the walking stump and before the flag, because that's when the twins are at the
stone, so there's no line about thyme. The big carved stone now stands there by day as well as at
night, and the lantern isn't seen until the storm. It replaces Clem's line about marks neither of
them remembered, which made the stone a clue instead of a memory.

**Also drafted, for Adam to judge (#823):** the "terrible stew" talk, said over the player's head
between the board and the pot so it never stops the cooking. Vale's "Can you read a chart?" is the
player's question instead of Clem's, because Clem has already gone ahead by then. On the storm
night, the talk about Gran's story is filmed face to face in three shots.

**Still open:** Adam hasn't yet approved the reworked rescue (kneeling together, the failed
spark, the fog pushing back, the lit ring). The new lines are drafts.

### 18 December 2026 — Director Mode — how we will work

**Approved:** Adam directs scene by scene, at his pace. Claude operates Godot and
implements. Astra (Codex `gpt-6.3-astra`) is consulted on real frames, read-only, on
request. Durable state lives in this folder; the screenplay stays in private storage.

**Because:** in Adam's words, "I think I'd want to work through the scenes, with you bit by
bit, rather than all together", and he retains final creative authority throughout.

**Rejected along the way:** keeping all production state in the un-backed-up private notes
folder (no history, invisible to a new worktree); and a separately billed API for the
visual critique, when the existing ChatGPT subscription already covers it.

**Still open:** everything about the screenplay itself. Nothing in Chapter One has been
directed yet.

### 22 December 2026 — The opening legend (#851)

**Approved:** five woodcut pictures that move, in place of the two cards before the film. Adam
chose the woodcut look, asked for the last line to say where people go back to and the fourth to
say they fled to the islands, and asked for fitting sound on every picture, with the fog the most
atmospheric.

**Because:** a new player should know about the fog, the lights and the chains before the first
shot, as The Wind Waker's opening does it.

**Still open:** Adam hasn't yet watched it in the game or heard the sounds.

### 23 December 2026 — Jump scares are allowed (#876)

**Approved:** the game can use jump scares. Claude had proposed the Hollow's fight with "no jump
scares" as a rule, and Adam doesn't agree with it. The first one outside the house is the Hollow
at Nell's door: the player keeps control, sees it knocking through the fog, and its head turns
right round to look before it screams and charges. Running away doesn't save them.

**Replaces:** the close-up camera on the mask as it turned.

**Still stands:** no strobing light.

### 28 December 2026 — The game has fear in it

**Approved:** the guide changes from "a cosy 3D adventure" to one where fear and warmth need each
other. Adam's words: "Sometimes cosiness comes because of fear." Frightening places are designed as
pairs with a homecoming. The ship stays safe once her stove is lit.

**Replaces:** "cosy" in the pitch, and *Safe hearth, dangerous shore* as pillar 2.

**Where it lives:** the principles in `docs/studio.md` and the pillars in `docs/gdd/overview.md`.

---

*No shot has been approved yet. The `our_protagonist` work on 18 December was a
demonstration of the workflow: the experimental camera was reverted and nothing was saved.
Scene 2's approval above is for its set, not its shots.*
