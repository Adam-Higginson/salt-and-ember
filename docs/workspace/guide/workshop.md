# The workshop

A small place for trying things: a walled floor with a bench, a table, a window frame, a bell, your twin and the lantern. It isn't part of the game, and builds leave it out. Break it however you like.

## What's in it

| What | Names | Where |
|---|---|---|
| Marks (where people stand) | Workshop start, By the bench, By the window, Middle of the room | `Marks` in the Scene panel |
| Shots (camera places) | The whole room, Twin close, At the window, Low and wide | `Shots` |
| A move | `bell_swings` | `Clips` |
| A conversation | Your twin's welcome | `data/dialogue/workshop.dlg` |
| A moment | "Workshop: try things out" | `data/beats/workshop.tres` |

**Low and wide** is a real camera, so Godot can show you its view: select it and tick **Preview** at the top left of the 3D view. The other three shots are plain points.

## Play it

- **From the editor:** open the workshop (click the location at the top of the Salt & Ember panel, type `work`, press Enter), then press **F6**.
- **From the game:** press **F3** and pick the moment under **Workshop**.
- Press **E** for the next line. Talk to your twin afterwards for a shorter second conversation.
- To hear the first one again, press **F4** (the console) and type `beat workshop`. Don't press F8: Godot closes the game on it.

## Try it (about five minutes)

1. Open the workshop and press **F6**. Your twin welcomes you, the lantern mentions the bell, it swings, and your twin walks to the window. Close the game.
2. In the **Scene** panel, open `Marks` and click `ByTheWindow`. In the 3D view, drag it a couple of metres with the gizmo.
3. Press **F6** again. Your twin walks to the new spot. Close the game.
4. Press **Ctrl+Z** until the mark is back, then **Ctrl+S**.
5. Open `data/dialogue/workshop.dlg` in a text editor, change one of your twin's lines and save. Press **F6** to hear it.

F6 saves the scene before it runs, so a moved mark stays moved until you undo it and save again. Changes stay in your workspace until you ask Claude to publish them.
