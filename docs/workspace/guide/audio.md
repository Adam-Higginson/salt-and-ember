# Audio

The **Audio** tab of the Salt & Ember panel (**Alt+Shift+4**): hear the game's music and sounds, put them into a conversation or onto a timeline, and name a sound file as new music or a new sound.

## What's on it

| Part | What it does |
|---|---|
| **Now playing** | What the running game has playing, with the music's time and any sounds. **Play** (the moment chosen in the Play tab), **Stop**, **Replay this part** |
| **Search** | Narrows all three lists as you type |
| The card (once you pick something) | What it is, how long, where it's used. **Listen** or **Stop**, **Details** (in the Inspector), **Show file** |
| **Use it in a conversation** | Which conversation, which line it goes just before, and how it comes in. **Add music here** or **Add sound here**. **Play this section** starts the game there, to hear it |
| **Stop the music here** | Silence is a choice too: ends the music before the chosen line, with the fade you pick |
| **Or on a timeline** | The same for one of this location's timelines, at the playhead: **Add to the timeline** (music or a sound), or **Stop the music there** |
| **Music**, **Sounds** | What conversations can play, by name. ▶ listens, one at a time |
| **Sound files** | The recordings themselves. Press **Show**, or search |

**Just before** follows the line you select in the Script panel, when both are on the same conversation. You can still pick another line here; it stays until you select one there.

A row marked **missing** has no recording on this machine, so it's silent here.

## Try it (about ten minutes)

Everything here can be undone. It uses the workshop, which isn't part of the game.

**Listen**

1. At the top of the panel click the location, type `work` and press **Enter**.
2. Open the **Audio** tab.
3. Under **Music**, press ▶ beside **Sunset sit (placeholder tune)**. Under **Sounds**, press ▶ beside **Low ring**: the tune stops, because only one thing plays at a time.
4. Click the **Sunset sit** row. The card says whether it loops, how long it is, and where it's used.

**Add music to the conversation**

5. Under **Use it in a conversation**, check **Conversation** says **Workshop** and **Just before** says your twin's first line.
6. Leave **Fade in over 2 s** and press **Add music here**. A note below says what was added and before which line.
7. Press **Ctrl+Z**: the note says **Taken out again**. Press **Ctrl+Y** to put it back.

**Crossfade to a second piece**

8. Type `bells` in **Search**, and click **Island bells** under **Sound files**.
9. On the card press **Make music**. Press **Listen** if you like, then **Create the track**. Then empty the search box.
10. Click **Just before** and choose **The lantern: See? Somebody always rings it.**
11. Open the fade list, choose **Crossfade over 4 s**, and press **Add music here**.

**End on silence**

12. Click **Just before** and choose your twin's **There. Your turn.**
13. In the list by **Stop the music here** choose **Fade out over 4 s**, then press the button.
14. Press **Play this section**. (If it asks to save first, press **Save all and continue**.) The game starts at this conversation, and **Now playing** at the top of the tab names the tune and counts its time.
15. Play through with **E**. Listen for the tune, the bells taking over, then quiet: **Now playing** follows. Press **Stop** there.

**A sound on a timeline**

16. Under **Sounds** click **Low ring**.
17. Under **Or on a timeline**, click **Bell swings** and choose it: the **Animation** panel opens at the bottom. Click its time ruler at about 0.5 s.
18. Press **Add to the timeline**. A new sound track appears in the Animation panel, and the bottom line says the scene is unsaved.
19. Press **Ctrl+Z**: the track goes. (To keep one, press **Ctrl+S** instead.)

**Music on a timeline**

20. Under **Music** click **Sunset sit**.
21. Under **Or on a timeline**, leave **Bell swings** and **Fade in over 2 s**, and press **Add to the timeline**. A **TimelineAudio** track appears in the Animation panel with `play_music` on its key, and the card says the tune is used on that timeline.
22. Press **Ctrl+Z**: the track goes, and the TimelineAudio node with it.
23. Now from the other side: click **Clips** in the Scene dock, open the **Direct** tab and press **Add music or sound** on the card. You land back here, at **Or on a timeline**.

A key is heard when the game runs that timeline, so the location has to be saved first. Don't save the workshop just to try this: see the wiring limit in the [editor guide](../../working-in-the-editor.md)'s Known limits.

**Put it back**

24. Press **Ctrl+Z** until the three conversation cues are gone. Each cue is one step. (If the Script panel has the conversation open, press **Ctrl+S** there afterwards.)
25. Click the **Island bells** row under **Music**, press **Show file**, then in the FileSystem dock right-click the file and choose **Delete**.

If you closed Godot before step 24, open `data/dialogue/workshop.dlg` in a text editor and delete the lines starting `@music`.

## What a cue is

A cue is a line in the conversation file, such as `@music island_bells 2.0`. A cue put before a line that has replies goes ahead of the whole set of replies.

- **The conversation isn't open in the Script panel:** adding a cue **saves it at once**, so playing hears it straight away. Ctrl+Z takes it out and saves again.
- **It is open there:** the cue appears as part of that card at once, and is **not saved** until you press Ctrl+S there, or play. Ctrl+Z, here or there, takes it out.

## What goes on a timeline

- **Music, and stopping it:** a key that calls the location's **TimelineAudio** node (made for you the first time), as `@music` does in a conversation. A second music key at the same moment takes the place of the first.
- **A third-party sound:** the same kind of key, naming the sound, so the location still loads where the file is missing.
- **The game's own sounds:** an ordinary sound track, which you can hear while scrubbing.

A call key happens only in the game: nothing sounds while you scrub. Move or delete a key in Godot's Animation panel.

## New music or a new sound

Press **New track…** beside **Music** (or **New sound…** beside **Sounds**), or pick a sound file and use **Make music** or **Make a sound**. Choose the file, a name, how loud it is and, for music, whether it loops and gets quieter while people talk.

## Known limits

- **Now playing** only hears a game started from the editor.
- A third-party **file** needs **Make a sound** (or **Make music**) before it can go on a timeline, so the timeline can name it.
- **Where it's used** finds cues in conversations, keys on timelines (a key you move or delete by hand in the Animation panel shows once the location is saved), calls in the game's code, and recordings named by scenes and resources. A path typed as plain text inside a scene isn't found. A game sound put on a timeline as a sound track shows under its file, not under the sound.
- The first time you pick a sound file it can take up to a second to find where it's used.
- The **Sound files** list shows 40 at a time; search to find the rest.

## If something is wrong

- **Add music here is greyed out.** Pick something under **Music** first (**Add sound here**: under **Sounds**), and choose a conversation and a line.
- **It says the conversation or the file has changed since.** Something else was edited after the cue went in, so it won't undo over that. Use the Script panel's undo, or delete the `@music` or `@sound` card there.
- **It says the conversation has unsaved work in the Script panel.** You opened it there after the cue went into its file, and have changed it since. Delete the `@music` or `@sound` card there instead.
- **Play this section says no moment plays the conversation.** Open a location that has one (the workshop is one). Otherwise ask Claude for a moment that plays it.
- **Add to the timeline is greyed out.** Pick something first, and open a location that has a timeline.
- **Nothing is heard.** Check the row doesn't say **missing**, and that your computer's volume is up.
