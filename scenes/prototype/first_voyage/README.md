# First Voyage · M1 · local preview

Open this worktree’s project in Godot 4.7. Open `scenes/prototype/first_voyage/island.tscn` and run the current scene. Running the project opens the regular game.

1. At the summit use the spyglass or head straight downhill. Follow the cove bearing around the slopes. The distance is straight-line distance. There is no timer.
2. Wade out to the boat beside Clem and inspect it. The book icon should flash. Read the new spread using the journal action.
3. Try any one source. They work before inspecting the boat too.
   - Find the sticky stump above the mill. Touch the sap and walk away to stretch it until it snaps. Stop and let go to leave it behind.
   - Look in the broken crate on the west beach. Creep behind the rocks or scatter bait and slip past the crab while it eats.
   - Ask the people near the nets for help. At Tom’s pot, scrape a lump from any side, then pull down to fold it in. Try cancelling and returning. Finish all three in any order.
   - Take the berries above the flowers downhill from the hives. Set them beside the swarm. Reach for wax while the bees feed.
   - At the high post above the hives, hook the line and ride through the amber drops. If you let go early, return to the post and try again.
4. Quick-save, quick-load, return to the stern and patch the hull. The first material collected is used. The spray should stop and boarding should be available.
5. Take the oars. Reopen the same spread to see the new pencil note. Row towards the lights between the stacks. Turn to see them curl alongside the boat. Check the book for the golden shoal. Quick-save and quick-load offshore and check you resume afloat with the patch.
6. Return to the cove to land, or hold the indicated action for a return from open water. Board again. The book should stay read.

The scene keeps a separate local checkpoint on each milestone and periodically during play. To start over, untick **Continue Voyage** on the scene root before playing. This replaces the prototype checkpoint as you play. Restore the tick for subsequent runs. The original game slots stay separate.

Scope is the island, five ways to get three different materials, one repair and free rowing. The prototype has a single flat journal spread. Other campaign interactions are inactive. The repair daub, mixing stick and offshore lights are draft visuals.

## Trying the other experiments together later

Use this scene as the owner of the start, controls and isolated checkpoint. Each other experiment sets up its own free-play start. Instancing all three worlds would duplicate the player and overwrite the story setup.

1. Introduce the clawshot and mill traversal together. Check the grip and release on the existing resin line, and preserve a downhill route on foot. Keep the traversal exercise's challenge logic optional.
2. Bring across the reef ground, sea, look and swimming components from a coordinated revision. At the time of pass two, both branches declared CameraRig.look_up. Keep one setter that restores the land pitch limit and check upward aim in both states. ClawShoreGuard already offers swims and entered_water. Only one controller should own a fall from a swing.
3. Exercise a swing into deep water, dive, return to the boat, land, then reload at each transition. The day boat currently only lands at the cove. Add a second safe berth and a saved boat position ashore before testing a separate island. Each trip needs a way back without a restart.
