# The Living Reef (#1143)

A prototype: free swimming, and a reef under the sea off the home island's north shore. It is a **separate playable
copy** of the island. The campaign doesn't load any of it, and it isn't merged into the story.

## Play it

1. Open `scenes/prototype/intro/home_waters_reef.tscn` and press **F6**. You stand on the jetty at sunset.
2. Run and jump off the end: it turns into a dive. Walk off and you drop in feet first.
3. In the water: move where you look. The game shows the button for each new thing the first time it matters.

| To do | Action |
|---|---|
| Swim | move, towards where you look |
| Go up; leap out at the top | jump |
| Duck under; go down | sneak, or lock on (the left trigger) |
| Crawl on top; kick hard below | sprint, or use tool (the right trigger) |
| Leave the water | swim at a beach, rock, jetty or boat |

In the **Inspector**, on the scene's root: **Start At** (jetty, beach, cliff, surface, in the reef, the edge, the dark cut), **Hour**
(midday, late afternoon, sunset, overcast, moonlight, unsettled) and **Feel**.

**F6 while it runs** opens the dials: the hour, where you are, the breath setting, the water, the swimming, and how much
is drawn. They work at once and save nothing. To keep a number, put it in `data/reef/feel.tres` (swimming) or the hour's
file in `data/reef/looks/` (light and water).

## What is down there

The annotated map is drawn from the real heights by `tools/reef/draw_map.py`.

- **The shallows** (0 to 3 m): sand, seagrass and small bright fish that swim along with you if you are gentle.
- **The reef** (3 to 12 m): a gate, a coral garden, a ravine. Anemones fold when you rush at them and open when you keep
  still. Thrown food brings the shoals. A shoal of lantern fish leads whoever is patient to the drowned landing.
- **The hidden coast:** a cave under the falls whose breathing hole throws you up onto the hill, 9 m above the sea.
- **The drop:** the bed ends, and the great chain goes down out of sight. The sea turns you back; there is no wall.
- **The edge:** past the drop the fish leave you and the swell gets up. On top, fog gathers ahead; below, the blue goes
  cold and black that way and the chain groans once. Then the current turns you, and the view with you, to face home.
  How far out it starts, how thick it is and how quickly it gathers are the numbers at the top of `scripts/reef/reef_edge.gd`;
  the push itself is in `scripts/reef/reef_currents.gd`. Nothing is lost and nobody is hurt.

- **The Dark Cut** (18 to 27 m): a slot in the ravine's east wall, and something very big asleep at the end of it. It
  goes quiet, then dark; those numbers are at the top of `scripts/reef/reef_cut.gd`. Hang still by the lantern to wake her. If you
  went in by day, night has fallen when you come up, and the lamps on the shore show the way home.

**One ring (#1186)** is spent by sprinting on land, crawling on top and breathing under the water. It is the player's own
`Stamina`, drawn beside them:

| | Speed | A full ring |
|---|---|---|
| Float, or climb out | | comes back in 3 seconds |
| Paddle | 1.6 m/s | comes back in about 9 |
| Crawl | 2.6 | lasts 15 |
| Swim under, or hang still there | 2.0 | lasts 40 |
| Kick hard | 3.2 | lasts 16 |

Spend it all and you drown (#1207). Below, the edges have closed in, the heart is heard, you can't kick, and every couple of seconds
costs half a heart until you come up, when one gasp gives a quarter of the ring back. On top, swimming on costs the same, riding
lower in the water, until you stop and float for a moment. **Breath** has three settings to compare: *endless*; *generous* (the sea
brings you up and no heart is lost); and *drowns* (the default, as above). How soon and how often are **Drown After** and **Drown Every** on **Feel**. Leaping out of the
water is no quicker than swimming.

**How far you may go (#1186).** Early on the sea lifts you from 12 m down and lets nobody past 18 m, which shuts the Dark Cut,
and the fog and the current home begin at the lip of the reef. **Diving gear** opens the deep, the drop and the Dark Cut, and makes a
breath last two and a half times as long. For now it is a tick in the F6 dials, or `diving_gear` on **Feel**; starting at the dark
cut puts it on. The two sets of limits are `EARLY` and `GEARED` in `reef_currents.gd` and `reef_edge.gd`. How it is earned is for the
story to say.

## The waves on the shore

Swell comes in from the open sea, bends to face the coast, stands up as it gets shallow, breaks, and runs up the sand.
They come in sets, one about every six and a half seconds. The place to see them is the beach by the falls: set
**Start At** to beach. Swim towards the sand as one lifts you and it carries you in.

- **How big:** `surf_height` in `scripts/reef/reef_sea.gd`, in metres, for the biggest of a set. 0 turns them off.
- **What they do:** `scripts/reef/reef_surf.gd` (what you float on and ride) and `shaders/reef/reef_surf.gdshaderinc`
  (what you see) are the same sums twice. Change both together, or you will float beside the wave you see.
- **Spray:** `scripts/reef/reef_surf_spray.gd`. `DROPS` and `PUFFS` are how much a crest throws; `ROCKS` are the places it slaps up.
- **Where they go:** `data/reef/surf.res`, baked from the shape of the bed. If the bed changes, or how fast they travel,
  run `tools/terrain/reef/surf_map.py` and then `tools/terrain/lay_reef.gd` with `surf`; both say how at the top.

## How it is kept apart

- The scene inherits `home_waters.tscn`; its seabed is its own copy (`data/terrain/home_reef`).
- Three files of the game's own change, each doing nothing unless the reef asks: `camera_rig.gd` (`look_up`),
  `first_watch.gd` (`show_objective`) and `water.gdshaderinc` (everything inside `#ifdef REEF_WATER`).
- The swimmer is its own node. It borrows the player's body in the water and hands it back on land.
- **Nothing is saved**, on purpose: the prototype never writes to a voyage. If it joins the game, what must be kept is
  where the player is (a save made in the water puts them on the nearest shore), the lanterns woken, and anything
  picked up.
- **No journal pages or XP yet.** Swimming (with its breath), the drowned landing and the way up through the falls each deserve a page if
  this joins the story. Swimming itself shouldn't pay XP: it isn't one of the crafts.

## Changing it

| To change | Do |
|---|---|
| Where things are | `tools/reef/compose_reef.py` writes `reef_garden.tscn`; don't edit that scene by hand |
| A coral, rock or fish | `tools/reef/model_reef.py`, in Blender |
| A swimming clip | `tools/anim/reef_clips.py`, then `py tools/anim/reef_build.py` for each twin |
| How the Starback sleeps, stirs, turns and rises | `tools/anim/starback_clips.py`, in Blender |
| A sound | `tools/reef/make_sounds.py` |
| Swim a route by script, with pictures | `tools/reef/journey.gd` (its header lists the steps) |

## The Dark Cut

Steps 1 to 5 are built, and the lamp from step 6. **Not built:** somebody waiting on the jetty. The rules are the first two principles in `docs/studio.md`.

A side cut off the deep end of the ravine, so that going in is a choice: the ravine itself is the main road.

1. **The mouth**, about 18 m down in the east wall. Fish won't go near it. One lantern glows faintly far inside.
2. **Going in:** the reef's crackle fades, then the light. The mouth stays blue behind you.
3. **The chamber**, about 27 m down. Gold specks along one wall like stars; then the wall breathes. It is the Starback, asleep.
4. **How you move matters.** Swimming is safe. A hard kick makes her stir; a second puts the lantern out, and the swell of her
   turning carries you back towards the mouth. About 20 seconds after she settles the lantern has an ember again and you can
   try again. Nobody is hurt. What counts, and for how long, is at the top of `scripts/reef/reef_sleeper.gd`.
5. **Hang still by the lantern** and it wakes. She opens an eye, and rises out through the open roof. You can follow her up.
6. **The homecoming:** you come up cold at dusk and see the lamp on the jetty. Somebody is waiting there with a blanket and
   something hot. So far there is only the lamp.

To watch: breath (with the gear, a scripted swim down to her, 14 seconds still and back up took 44 seconds and under half the ring, without getting lost), always leaving something to steer by, and her ordinary crossings
pausing while you are near. If the reef joins the game: save the lantern and her having gone, and add a journal page. No XP.

## Known limits

- The Dark Cut has been swum by script only, along one route, and nobody has judged its sound by ear. The Starback is a
  third-party model, so without the art the room is empty, though the lantern and the swell still work.
- Rising or turning over, the Starback goes through a swimmer in her way instead of shoving or pinning them.
- Nobody has judged the slower swimming or the early limits by hand (#1186), only by scripted swims.
- No person has played it with a controller or judged the sound: every run so far is scripted input.
- In overcast and unsettled weather the fog banks far out keep the story's purple.
- The clawshots don't fire under water.
- Measured on one fast PC (RTX 4090) only. The usual frame takes 11 to 14 ms on five views from the shore and the sea, so it fits 60 a second there; the slowest frames, 17 to 32 ms, don't, there or on the original island. The waves and their spray are at most half a millisecond of it. With other work running on the same PC, the view back from the sea averaged 20 ms.
- For a frame, as the eye crosses the surface, a strip of the water can be paler than the rest.
- Only the beach by the falls has real breaking waves. Elsewhere the swell laps, or slaps up the rocks.
- The edge's fog is for a swimmer: a boat out there would go through it.
- The spray was looked at from fixed cameras and on film, not from the swimmer's own view.
- No reviewer has seen the waves, the spray or the newest clips. Before them, the animation reviewer found the hanging poses (hover, glide, sink) too still.
- The breathing hole only throws somebody who has been down in the passage under the falls since they were last near the top; dropping into it from above, you sink through into the cave and can swim out. Tried by scripted swimming only.
- Pressed hard into a coral bank, the camera sees through the corals in a jumble of dots.
- Load and quick load on the pause screen still load your real voyage, as in any scene opened with F6. The reef itself never saves.
- The story's first deep water is the Grave. A reef before it would change that beat: a decision for the story.
