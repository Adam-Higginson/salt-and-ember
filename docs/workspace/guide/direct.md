# Direct

Direct is where you compose a scene: the camera shots, where people stand, what they do, and the moves over time. It works on the location that is open. Open it with its tab in the **Salt & Ember** panel, or **Alt+Shift+3**.

It stages what is already there. Putting new things into a place is World's job.

The first time you use it after opening Godot, there's a short pause while it loads.

## What's on it

| Part | What it does |
|---|---|
| The card at the top | What you have selected, where a conversation uses it, and what you can do with it |
| The screen under it (**This shot** / **Live**) | What the shot sees, at the game's shape. A shot that moves has a slider to scrub it. **Live** follows the running game's camera while a moment plays |
| **Shots here** | A picture of each shot. Click one to select it; double-click to look through it. The ↻ takes the pictures again |
| **Marks here** | The spots people stand on. **→** moves your view there. **New mark here** adds one |
| **People here** | Who is in the place. **▶** previews something they can do |
| **Timelines here** | The moves. Opening one shows it in the Animation panel. With one selected, **Add music or sound** on the card takes you to the [Audio](audio.md) tab to put it there |
| **Hide game frame**, at the bottom | The ember frame over your view |

### The ember frame

While Direct is open, a **16:9** frame sits over your 3D view. The game's screen is that shape, whatever shape your editor window is. What is inside the frame is what a new shot holds.

## Try it (about five minutes)

Use the workshop, which isn't part of the game. Don't save: step 11 puts everything back.

1. At the top of the panel, click the location, type `work` and press **Enter**. Then click the **Direct** tab.
2. Under **Shots here**, click **Low and wide**. The card says it is used in **Workshop, line 4**, and the screen above shows what it sees.
3. Press **Look through**. Your view shows the shot. Press **Stop looking**.
4. Fly your view somewhere you like (hold the right mouse button and use **W A S D**). Press **New shot from my view**, type `Over the bench` and press **Enter**. A new picture appears, holding exactly what was inside the ember frame.
5. Move your view a little and press **Set to my view**. The shot and its picture move. **Ctrl+Z** takes it back; **Ctrl+Shift+Z** does it again.
6. Click **At the window**, then **Look through**. It is an older kind of shot (a plain point), so your view goes there and its picture stays until you move. Press **Stop looking** without moving: you are back where you were.
7. Under **People here**, press **▶** beside **Your twin** and choose **Chop**. They do it in the view. Press **Stop preview**: they are exactly as they were. A preview changes nothing in the scene.
8. With your twin still selected, press **Put at a mark…** and choose **By the window**. They are there now. **Ctrl+Z** puts them back.
9. Click the **Low and wide** picture, press **New push-in**, type `Slow push-in` and press **Enter**. The move opens in the Animation panel.
10. Drag the slider under the screen in the panel: it shows the shot at each moment of the move.
11. Press **Ctrl+Z** until the bottom line says **All saved**.

## Changing a shot

- **A new shot** is a real camera. To fly it directly instead of using **Set to my view**: **Look through**, tick **Pilot** at the top left of the view, then **Shift+F** and **W A S D**. **Ctrl+Z** undoes the whole flight.
- **Set to my view** works from your own view. If you are looking through a camera, press **Stop looking** first.
- **A marker shot** (most of the older ones) can be moved the same way, but it always uses the game's own lens, so it may hold a little more or less than your frame did. The screen in the panel shows what it really sees.
- **A shot a clip moves ignores where you put it.** Some shots are flown by a timeline clip on an `AnimationPlayer` rather than standing still, and the clip's keys win over the camera's own position. In the opening cinematic those are `SunsetLowAndWide`, `ChainLow`, `IslandReveal` and `TwinSeatWide`. To reframe one, open the clip in Godot's **Animation** panel and move its keys. Each clip is keyed to finish on the camera's own saved position, so the Inspector still shows you where that shot settles.
- **One player plays one clip.** An `AnimationPlayer` runs a single clip at a time, so starting a second clip on the same player stops the first. If two things have to move at once, they need a player each: in the opening cinematic the game's name has its own, `Titles`, because while it sat beside the camera moves on `Moves`, bringing the name up froze the camera mid-rise.

## Keys

| Key | What it does |
|---|---|
| Alt+Shift+3 | Show Direct |
| Ctrl+Z / Ctrl+Shift+Z | Godot's own undo and redo; everything here uses it |
| Double-click a shot | Look through it |
| Double-click a mark | Go there |
| Double-click a person | Choose something for them to do |

## If something is wrong

- **No ember frame.** It shows only while Direct is the open tab. Scroll to the bottom of the panel: **Show game frame**.
- **"You're looking through a shot."** Press **Stop looking**, or untick **Preview** at the top left of the view (Godot can leave it ticked after a restart). Then move your view and try again.
- **"Tick Preview at the top left of the view".** Do that: the workspace couldn't find the box itself (a newer Godot may have moved it).
- **A person "can't be previewed".** Their art is missing here; they show as a plain shape.
- **The pictures look old.** Press **↻** beside **Shots here**: moving a wall or changing the light doesn't retake them.
- **"Open … to see this shot".** The line you picked is somewhere else; press the button.
- **"The game is in … Open it to follow its camera".** **Live** shows only the place you have open; press the button.
- **"The game has no shot called …".** The script names a shot the place hasn't got. Check its spelling in the `@shot` line.
- **A shot won't stay where you put it.** A timeline clip is flying it; see "A shot a clip moves" above.
- **You didn't turn when put at a mark.** Only your position is saved with a place. A script's `@place` turns you too.
