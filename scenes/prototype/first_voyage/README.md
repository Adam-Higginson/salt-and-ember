# First Voyage · Woodland Bay · local preview

Open this worktree’s project in Godot 4.7. Open `scenes/prototype/first_voyage/island.tscn` and run the current scene. Running the project opens the regular game.

1. At the summit use the spyglass or head straight downhill. Go through the wood gate and follow the twins’ flags through the trees to their upturned boat roof. Take the path down from the hut, cross the bridge and go down the stone stair to the beach. There is no timer.
2. Walk onto the west jetty beside Clem and inspect it. The book icon should flash. Read the new spread using the journal action.
3. Try any one source. They work before inspecting the boat too.
   - Find the sticky stump above the mill. Touch the sap and walk away to stretch it until it snaps. Stop and let go to leave it behind.
   - Look in the broken crate on the west beach. Creep behind the rocks or scatter bait and slip past the crab while it eats.
   - Ask the people near the nets for help. At Tom’s pot, scrape a lump from any side, then pull down to fold it in. Try cancelling and returning. Finish all three in any order.
   - Take the berries above the flowers downhill from the hives. Set them beside the swarm. Reach for wax while the bees feed.
   - At the high post above the hives, hook the line and ride through the amber drops. If you let go early, return to the post and try again.
4. Quick-save, quick-load, return to the stern and patch the hull. The first material collected is used. The spray should stop and boarding should be available.
5. Take the oars. Reopen the same spread to see the new pencil note. Row towards the lights between the stacks. Turn to see them curl alongside the boat. Check the book for the golden shoal. Quick-save and quick-load offshore and check you resume afloat with the patch.
6. Steer towards the sail beyond the shoal. Land on the jetty, save and load. Walk up the stairs and turn left or use the grip on the rock. Take the lens and check the new journal note. Reload and check the lens stays gone.
7. Return to the jetty. Row back, or hold the indicated action in open water to come home. From the west jetty retrace the lit steps across the bridge to the hut. The old cove is still a secondary landing. Fit the lens and use the glass again. Pan up to find the pennant. Close the glass, reload and check it still works.
8. Try crossing by swimming. There is a submerged flight of steps beside the jetty. If the repaired boat is at the other shore you can call it over. A save in the water resumes on the last safe ground.

The scene keeps a separate local checkpoint on each milestone and periodically during play. To start over, untick **Continue Voyage** on the scene root before playing. This replaces the prototype checkpoint as you play. Restore the tick for subsequent runs. The original game slots stay separate.

This local prototype uses the reef, clawshot and mill crossing in one copy of the island. The journal has one spread. The island, its sail and the chart table are draft scenery. Distant ships are visible through the glass. They have no landing yet. Campaign interactions remain inactive.


## Handoff for the parallel prototypes

The runtime island adds TwinsDen and WestBay under the world in island.gd. The terrain cut stays in memory. Keep the campaign terrain and old rowing lab untouched. Use the local first_voyage_woodland checkpoint for this layout.

TwinsDen has shelf_1 through shelf_3, window, draught, roof_drip, bed, seat, arrival, plot, stove and water_butt markers. The porch_light is a light. These mark possible homes for discoveries, weather, sleep and future cooking. The lens and spyglass work now. Trading, a garden, placing finds, the clock and schedules are separate work. Before adding trade, save the purse, carried goods, stall stock and placed objects together to avoid duplicating them on reload.


## Woodland Bay checks

The bay is laid out from its painting. Places in the scripts are metres right and ahead of
where the painter stood (`BayFrame`). The land's shape comes from `tools/terrain/bay`.

1. Walk from the shrine wood to the hut, over the bridge, down the stair and onto the jetty,
   then all the way back. Turn the camera right round as you go: nothing should block it.
2. Brush the middle of a rope span on the hut's porch. It should swing and settle.
3. Stand still among the ferns and long grass: they sway, and gusts travel through them.
   Run through: they part round you, spring back behind you and rustle.
4. Meet the wildlife. Walking lets you get nearer than running, and everyone comes back
   once you have gone.
   - The squirrel on the bridge's seaward rail scolds you, then races off along it.
   - Rabbits graze under the oak by the stair and beside the path above the bridge. They sit
     up, thump and bolt into cover.
   - The frog on the mossy stone at the water's edge croaks, and leaps in with a plop.
   - The kingfisher on the jetty posts dives for fish, or whistles off low over the water.
   - Hermit crabs on the sand shut their shells, then peep out.
   - Dragonflies dart over the shallows. Butterflies settle on the foxgloves.
   They are only company: nothing about them is saved and the journal has no page for them.
5. Swim out from the beach, save and reload in the water to check the return to safe ground.

Private art: the `bay_*` folders under `assets/third_party/tripo`, and the sounds in
`assets/third_party/elevenlabs/woodland_bay`. Without them the bay shows plain shapes and is
quieter. The creatures are our own (`assets/placeholder/bay_life`), built and animated in
Blender by `tools/props/bay_creatures/build.py`.
