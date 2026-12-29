# The Great Mooring · puzzle playtest

1. Open this worktree as a project in Godot. In the FileSystem dock open
   `scenes/prototype/great_mooring/expedition.tscn` and run the current scene.
2. Follow the stones to the lit doorway. Walk up to a mechanism or doorway and
   use the action shown. In Mill Hall either wing can be first.
3. Try quitting after solving a wing, then run the scene again. The trial saves
   the room and completed mechanisms separately from the campaign. Unfinished
   movements and puzzles can reset. Quick Load retries the current room.
4. Follow the bridge route down. Try stepping off the moving cradle and
   boarding again. At the lake row forward and steer for the far landing.
5. Find a way past the guardian, secure the chain with Clem and take the
   lift back to the mill. Return through the entrance to finish the trial.

For a fresh start select the Expedition root and untick **Resume Trial**.
This overwrites just the local trial on launch. Tick it again to resume.
**Preview Room** from 1 to 13 starts a practice run with the necessary
equipment and leaves the trial save alone. Set it back to 0 for normal play.
The separate `great_mooring.tscn` is the original Room 02 preview.

Rooms load individually. The two wheel views use the same mechanism in
separate spaces. The clawshot uses assisted shots at marked stations.
Clem's lower route is implied by the gate response and reunion. The guardian
is a puzzle with two solutions, without combat. No campaign progress,
inventory rewards, XP, journal entries or new sound assets are involved.
