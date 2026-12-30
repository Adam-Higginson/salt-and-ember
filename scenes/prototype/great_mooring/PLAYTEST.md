# The Great Mooring: playtest

## Play it

1. In Godot's FileSystem dock open `scenes/prototype/great_mooring/expedition.tscn`.
2. Press F6 (Run Current Scene). You start in front of the waterfall with Clem.
3. Go in behind the fall and find your own way down. Nothing explains a puzzle, so note anywhere you
   were stuck for more than a minute or two.
4. The end is back out by the waterfall.

## Start again, or start in one room

Click the **Expedition** node at the top of the Scene dock and look at the Inspector.

- **Resume Trial** off: starts from the waterfall and replaces the dungeon's own save.
- **Preview**: starts in that room with everything before it done, and leaves the save alone. Set it back
  to `saved` afterwards. `end` is the finished dungeon.

## Try saving

1. Solve the sluices, close the game and run it again. You should be in the sluices or the hall with the
   wheel turning.
2. Do the same after the bridge falls, after the chest, in the nest and in the chain chamber.
3. Each time, carry on to the end. A half-made move starts again, but nothing solved is lost.

The dungeon keeps its own save (`user://mooring_trial_v2.cfg`), apart from the voyages.

## Worth looking for

- In the sluices, shut the two gates in the other order.
- In the well, drop off the walkway by the open rail gate, then find the way back up.
- In the nest, get past once with the fish and once with the two gold rings.
- In the chain chamber, cross back over the gap before pulling the lever.
