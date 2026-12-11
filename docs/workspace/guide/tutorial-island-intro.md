# Tutorial: an island intro in several shots

You build a short tour of the home island: four or five camera shots, some still and some slowly pushing in, cut together with pauses, music and a fade. You use three parts of the workspace:

- **Direct** to make the shots.
- **Script** to cut them together.
- **Story** and **Studio** to check your work and keep it safe.

About 40 minutes. Work in your own workspace, `C:\Godot\Projects\salt-and-ember-studio`.

## Two things to know first

- **Where it plays (for now).** A camera cut doesn't show during the opening cutscene yet, because the opening runs its own cameras. So you build the tour as a new section of the demo conversation (`cutscene_demo`), which plays with you on foot by the cottage, where cuts do show. Once Claude has fixed the opening, the same cards go in front of the lantern's wake-up (step 6).
- **Saving the island scene.** Saving `home_waters.tscn` also writes the chain and the far sea into it. Until that's fixed, tell Claude before you run **Get updates** or ask to publish, and Claude cleans it out. Nothing is lost.

## 1. Get ready (2 minutes)

1. Open the workspace in Godot. If you haven't done this before: in the **Play** tab, press **Use F7 and F8 for Restart and Replay**.
2. **Studio** tab: **Save checkpoint**. Call it `Before the island intro`.
3. At the top of the **Salt & Ember** panel, click the location, type `home wat` and press **Enter**. Home waters opens in the 3D view.

## 2. Make the shots (15 minutes)

1. Click the **Direct** tab (**Alt+Shift+3**). An ember frame appears over the 3D view: that's the game's screen shape, so what's inside it is what the shot will hold.
2. Fly your view to the first picture. Hold the **right mouse button** and use **W A S D** (and **Q E** for down and up). Scroll while holding the right button to fly faster or slower.
   - **Suggestion:** a wide one from out at sea, the whole island small against the sunset.
3. Press **New shot from my view**, type `Island from the sea` and press **Enter**. Its picture appears under **Shots here**.
4. Make three or four more the same way. Some ideas:
   - `Cottage roofs`, low over the roofs, looking down the hill.
   - `The great chain`, looking up the chain from the water.
   - `Bell tower`, the bell against the sky.
   - `Jetty at dusk`, along the jetty to where the boat is tied.
5. Check each one: click its picture and press **Look through**. To adjust it, press **Stop looking**, move your view a little and press **Set to my view**. **Ctrl+Z** undoes it.
6. **Width of the lens:** select the shot in the **Scene** panel. In the Inspector, **Fov** is how wide it sees. Lower is tighter, like a long lens; 30 to 40 is good for faraway things.
7. **A slow move:** click the `Island from the sea` picture and press **New push-in**. Type `Toward the island` and press **Enter**. The move opens in the **Animation** panel along the bottom. Drag the slider under the picture in Direct to watch it creep forward.
   - **To change how far it goes:** in the Animation panel, click the last key (the diamond on the right) and change its position in the Inspector. Or drag the key left or right to make the move faster or slower.
8. Press **Ctrl+S** to save the scene.

## 3. Cut them together (10 minutes)

1. Click **◆ Script** in the row of tabs along the bottom of Godot. Click **◆ … ▾** at its top left, type `demo` and press **Enter**.
2. Click **+ section**, type `island_intro` and press **Enter**. Type the first line's words, something short such as `There it is. Home.`, and press **Enter**. If the name on the card isn't the lantern, click the name and choose **lantern**. This line closes the tour.
3. Keep that card selected and add the tour to it, in this order. Each one becomes a **chip** on the card: it happens before the line comes up, left to right.
   - **More…** > **Fade**: fade out, half a second.
   - **+ Camera**: `Island from the sea`.
   - **More…** > **Fade**: fade in, 2 seconds.
   - **More…** > **Music**: `sunset_sit`. Or choose one in the **Audio** tab, where you can hear them first.
   - **+ Move**: `Toward the island`. The script waits until it ends.
   - **+ Camera**: `Cottage roofs`, then **+ Pause**, and click the pause chip to make it 3 seconds.
   - **+ Camera**: `The great chain`, then **+ Pause** for 3 seconds.
   - **+ Camera**: `Bell tower`. Click its chip and choose **Glide there** for a smooth move instead of a cut. Then **+ Pause** for 3 seconds.
4. **Wrong order?** Click a chip and use **Happen earlier** or **Happen later**. **Remove** is there too.
5. **The monitor** on the left of the panel shows the shot the line is seen from: the last cut before it.
6. Press **Ctrl+S**.

Not yet tried by Claude: steps 3 and 4.1 were written from the panel's guide and code, not done by hand. If a button doesn't do what this says, tell Claude what you saw.

## 4. Watch it, change it, watch it again (5 minutes)

1. Press **▶ Play this section**. If it asks, press **Save all and continue**. The game starts at the cottage and plays your tour; the playing card is lit orange in the panel. It uses the demo's moment ("Demo: sit and talk"), whose own camera cuts already work this way.
2. Change something: a pause length, a shot, the order of cards. Press **Ctrl+S**, then **↻ Replay** (or **F8** in the game). It plays again with your change, without restarting.
3. **F7** starts the whole moment again from clean.
4. When the tour ends, the camera comes back to you on foot. That's expected while it lives in the demo.
5. The music carries on after the tour, until something else changes it. That's how music works everywhere in the game.

## 5. Check and keep it (2 minutes)

1. **Story** tab (**Alt+Shift+2**): look at **Problems**. A misspelt shot or move shows here in plain words. Click it to go to the card.
2. **Studio** tab: **Save checkpoint**, `Island intro, first cut`.
3. To get it into the real game, tell Claude, for example "publish the island intro". Mention that you saved home waters (see "Two things to know first").

## 6. Into the opening (after Claude's fix)

Once the opening shows camera cuts, Claude moves your `island_intro` cards to the start of the lantern's wake-up (`home_wake`), or you can rebuild them there with the same buttons. Then **Story** > **Home: the opening cutscene** > **▶** plays the game's real opening with your tour first.

## If something goes wrong

- **A camera card shows ⚠:** the shot's name changed or it's in another place. Click the chip and choose the shot again.
- **The picture in Direct looks old:** press **↻** beside **Shots here**.
- **"You're looking through a shot":** press **Stop looking**, or untick **Preview** at the top left of the 3D view.
- **You made a mess:** **Ctrl+Z**, or in PowerShell `.\studio go-back <number>` to a checkpoint (close Godot first; `.\studio checkpoints` lists the numbers).
