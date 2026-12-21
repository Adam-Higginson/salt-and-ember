# World

World is where you build up a location: open one, put people and things in it, see it in other light and weather, and get to the ground's tools. Open it with its tab in the **Salt & Ember** panel, or **Alt+Shift+5**.

Everything you add is an ordinary change to the open scene: **Ctrl+Z** takes it back, and nothing is kept until you save.

## The four pages

| Page | What it's for |
|---|---|
| **Places** | The open location, the ones you had open lately, and its ground |
| **Add** | The library: people, props and materials, with pictures |
| **Look** | The painted look, skies, time of day and weather |
| **Cast** | Your characters: compare, watch them move, leave notes and approve ([its guide](cast.md)) |

## Adding something

Pick a heading on the left of the library (**Characters**, **Greybox props**, **Nature** and so on) or type in **Search**. Click a picture, then:

| How | What happens |
|---|---|
| **Place at view centre** | It goes where the middle of the 3D view meets the ground or a floor. People turn to face you |
| **Place at a mark…** | It goes on the mark you choose, facing the way the mark faces |
| Drag the picture into the 3D view | It goes where you let go. This is Godot's own drag, the same as from the FileSystem panel |
| **Show file** | Finds the file in Godot's FileSystem panel |

- If you have a plain group selected (a **Node3D**, such as one you made to keep props together), the new thing goes into it.
- Something that hangs, like the lantern, is placed resting on its bottom so you can see it. Dragged in, it hangs from where you let go (put that on a beam or a post).
- **Materials** can't be placed: drag one onto a shape.
- Some people (the fisherman, the gardener, the bell-ringer) are set up from where they already stand, so use the buttons for them: they can't be dragged.
- **Already here** on a person means the location has one: placing adds another.

Moving and posing people who are already there will be in Direct.

## Light and weather

Click a look to **preview** it: the 3D view changes, the scene doesn't. A box at the top says what you're looking at, with:

- **Apply to this location** makes the game use it (Ctrl+Z undoes it).
- **Stop previewing** puts the view back. So does clicking the look again, or opening another location.

What you apply is what the location **starts** with. The story still has the last word while you play: sleeping and loading a saved voyage set morning or night, and cutscenes can change how clear it is and how hard it rains.

**Show in the 3D view**, under Painted look, shows the game's painted look while you build (**Alt+Shift+L**). **Turn on in this location** is the saved setting.

On the home island the weather is the night and the storm (#747): **Dusk, dry and clear** (as built), **Night**, **Night, pouring**, **Night, the fog rolling in** and **The beacon out: storm and fog**. The preview shows the night's light; the rain, the fog and the lamps show when you play. Applying one sets the island's **IslandStorm** dials (Night, Rain, Fog), which the island then **starts** with, so put **Dusk, dry and clear** back before you leave it, or the last evening opens in the dark. A cutscene sets them for a scene instead (`@night`, `@rain`, `@fog`, `@beacon out`).

The time of day exists only at sea, so elsewhere **Open the sea** takes you there. The time of day eases the rain off: with **Clear day** applied nothing falls, so the harder rains can't be applied until you apply another time of day.

## The ground

On **Places**, under **Ground**, **Terrain tools** selects the sculpted ground and brings up its brushes. Where the ground belongs to another location, or there is none, a button opens the location that has it.

## Try it (about ten minutes)

Nothing here changes the game, as long as you don't save.

1. At the top of the panel, click the location, type `work`, press **Enter**. Click the **World** tab.
2. On **Add**, click **Your twin**, then **Place at a mark…** and choose **Middle of the room**.
3. Press **Ctrl+Z**: the new twin goes.
4. Change the heading from **Characters** to **Greybox props**. Aim the 3D view at an empty bit of floor, click **Crate**, then **Place at view centre**.
5. Search `lantern`, and drag the **Lantern** picture onto the post with the bell.
6. Press **Ctrl+Z** twice. The line at the bottom says **All saved**.
7. On **Look**, click **Home dusk**, then **Golden cabin**, then **Stop previewing**.
8. Press **Alt+Shift+L**, and again, to see the painted look come and go.
9. Click **Open the sea**. Click **Clear day** and watch the sky, then **Stop previewing**.
10. Open the workshop again. On **Places**, click **Open Home island** under Ground. The brushes appear down the left of the 3D view. Don't paint, or if you do, press **Ctrl+Z**.

## If something is wrong

- **A clapperboard instead of a picture.** The thing has nothing to see (an area you walk into, say).
- **Pictures are missing for a moment.** They are drawn one a frame the first time, then kept.
- **A picture is out of date.** It is redrawn when its file changes; or close Godot, delete the folder `.godot/salt_ember/asset_thumbs` and open it again.
- **A preview shows no falling rain.** Rain and the moving sea only show when you play.

## Keys

| Key | What it does |
|---|---|
| Alt+Shift+5 | Show World |
| Alt+Shift+L | Painted look in the 3D view, on and off |
