# Play

The **Play** tab starts the game at any moment, shows what is playing while it runs, and lists what went wrong. Open it with **Alt+Shift+6**, or **Play from a moment** on Home.

## What's on it

| Part | What it does |
|---|---|
| **Start from** | The moment Play starts. Click it to choose another, by name |
| **Play** | Starts the game at that moment. With the game already running, it changes moment where it is |
| **Stop** | Closes the game |
| **Replay this part** | Plays the last cutscene or conversation again, reading your saved edits |
| **Restart the moment** | Loads the location again and starts the moment from clean |
| **Picture** | Saves what the game shows to your Pictures folder, in **Salt and Ember**. **Show it** opens the folder |
| **Game inside Godot** | Ticked: the next game opens in Godot's **Game** tab. Unticked: in its own window |
| **Now playing** | The line, the shot, any move and how far along it is, music, sounds, and whether it is waiting for you |
| **This run** | What went wrong since the game started, in plain words. **Open** takes you to the line of code |
| **F7 and F8** | One button that makes F7 restart and F8 replay, and one that puts Godot's keys back |

While the game runs there is a **▶** at the top of the panel, and the bottom line says what is playing, whichever tab you are on.

If something isn't saved, Play asks first, at the top of the panel: **Save all and continue** or **Cancel**.

## Try it (about five minutes)

It uses the workshop, which isn't part of the game.

1. Open the **Salt & Ember** tab, then **Play** (Alt+Shift+6).
2. Click the box under **Start from** and choose **Try things out** (under **Workshop**).
3. Press **Play**. The game opens at your twin's welcome. **Now playing** says **Line 1 of 5**, the words, **Shot · The whole room** and **Waiting for you**.
4. Click in the game and press **E** a few times. Watch **Now playing** follow: the shot changes, and on the bell line a **Move · Bell swings** bar fills.
5. Open `data/dialogue/workshop.dlg` in a text editor (VS Code or Notepad) and add this line on its own, just above `@shot the_whole_room cut`:

   ```
   @music sunset_sit
   ```

   Save.
6. Back on **Play**, press **Restart the moment**. The tune fades in, and **Now playing** says **Music · Sunset sit** and how far through it is.
7. Change what your twin says on the first line, save, and press **Restart the moment** again. The new words are there.
8. Press **Picture**, then **Show it**.
9. Press **Stop**.
10. Put the file back: take out the `@music` line and your new words, and save.

**Replay this part, or Restart the moment?** Replay starts the part again with the story as it is *now*. The workshop's first part begins with "have you heard this already?", so once you have, Replay gives you the short "Back again?" instead. Restart starts clean.

## F7 and F8

Godot uses F7 to pause and F8 to stop the game, so pressing F8 closes it. The button **Use F7 and F8 for Restart and Replay** moves Godot's two to **Shift+F7** and **Shift+F8**. Then F7 and F8 work both in the game and in the editor.

- It changes Godot's settings for **every project** on this PC, which is why only you press it.
- It takes effect from the next game you start.
- **Put Godot's keys back** undoes it.

## Keys

| Key | What it does |
|---|---|
| Alt+Shift+6 | Show Play |
| Alt+Shift+P | Play |
| Alt+Shift+X | Stop |
| Alt+Shift+R (F8 once the keys are moved) | Replay this part |
| Alt+Shift+T (F7 once the keys are moved) | Restart the moment |
| Alt+Shift+C | Picture |

These work while the editor has the keyboard. Inside the game, F7 and F8 are the ones that work.

## If something is wrong

- **Play is greyed out.** The line under the buttons says why, with a button that fixes it.
- **"The game stopped on an error."** The game is frozen. The **Debugger** panel at the bottom of Godot says where. Press **Stop**.
- **Game inside Godot is greyed out, or doesn't take.** In the **Game** tab's **⋮** menu, tick or untick **Embed Game on Next Play** yourself.
- **Yellow messages about an "id" on the home island** ("The scene's id for assets.tres doesn't match it..."). Nothing is broken: in the published copy of the game those two files have no id of their own, so Godot finds them by name. Your own workspace's copies have ids, so you shouldn't see these there.
- **"known message hidden".** Notes Godot prints on every run of the opening that don't matter. **Show** lists them, with why.
- **The Debugger tab shows a yellow count** while This run says all is well. Those are notes for programmers about the code, not about your run.

## Known limits

- **Use F7 and F8** hasn't been pressed in a real editor yet. The first time, restart Godot afterwards and check **Editor Settings > Shortcuts** shows Shift+F7 for Pause Running Project and Shift+F8 for Stop Running Project.
- Close any other Godot windows before pressing it: each saves its own settings as it closes, so one that was already open could put the old keys back. If that happens, press the button again.
- Choose **Replay this part** while a move is still playing and the move carries on from where it was. Restart starts it from the beginning.
- A changed resource (a `.tres` you edited in the Inspector) isn't in the "Not saved yet" list. Save it first.
- Home's list of keys shows F7 and F8 only after it is next opened.
- A very long name in a chooser, or on the location button at the top, is cut short; hover over it to read it all.
