# The Great Mooring: playtest

## Try a small fight

1. In the FileSystem dock open `scenes/prototype/great_mooring/foe_trial.tscn`.
2. Select **Expedition**. Leave **Preview** on **bristlebacks** and press F6.
   Cut a rolling shell towards another one. Watch for the second shell to tumble.
3. Stop, set **Preview** to **wickwings** and press F6. Watch the light on the
   boards brighten before a dive. Try a spinning cut or catch one with the clawshot.
4. Repeat with **guttergob**. Let it puff its cheeks up, then sidestep the three bubbles.
   Return one with the pan. The death bubbles should float up harmlessly. Restart the preview.
   Interrupt the next shot with the clawshot and switch to the knife.

The three fight previews give you the pan and clawshot and leave the trial checkpoint alone.
In the full expedition the small fights are optional. Walk past one and carry on.
Quit halfway through another and resume. That group starts afresh. Clear the group,
quit and resume again. It should stay gone and the puzzles should still work.

## Fight the Gullet by itself

1. In the FileSystem dock open `scenes/prototype/great_mooring/gullet_trial.tscn` and press F6.
2. Walk on to the round dais. Watch the gate ahead of you.
3. When it opens wide, a ring on its face lights green. Hang from a gold ring on a pillar with one hook,
   then catch the green ring with the other and pull.
4. Step out of the two light lines before an arm lands between them. It sticks for a moment: cut it.
5. Fall in the water once on purpose. You should be put back on the stone for half a heart.
6. Lose once on purpose. You should start the same part again, with any plate you tore still off.

To start further in, click the top node in the Scene dock and set **From Part** to 2 or 3.

Worth noting down: how long until your first good pull, what hit you and whether you saw it coming,
and any time you waited with nothing to do.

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
