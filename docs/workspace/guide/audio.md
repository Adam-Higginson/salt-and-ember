# Audio

The **Audio** tab of the Salt & Ember panel (**Alt+Shift+4**): hear the game's music and sounds, put them into a conversation or onto a timeline, and name a sound file as new music or a new sound.

## What's on it

| Part | What it does |
|---|---|
| **Search** | Narrows all three lists as you type |
| The card (once you pick something) | What it is, how long, where it's used. **Listen** or **Stop**, **Details** (in the Inspector), **Show file** |
| **Use it in a conversation** | Which conversation, which line it goes just before, and how it comes in. **Add music here** or **Add sound here** |
| **Stop the music here** | Silence is a choice too: ends the music before the chosen line, with the fade you pick |
| **Or on a timeline** | For a sound: puts it on one of this location's timelines, at the playhead |
| **Music**, **Sounds** | What conversations can play, by name. ▶ listens, one at a time |
| **Sound files** | The recordings themselves. Press **Show**, or search |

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
14. Press **F6** and play through with **E**. Listen for the tune, the bells taking over, then quiet. Close the game.

**A sound on a timeline**

15. Under **Sounds** click **Low ring**.
16. Under **Or on a timeline**, click **Bell swings** and choose it: the **Animation** panel opens at the bottom. Click its time ruler at about 0.5 s.
17. Press **Add to the timeline**. A new sound track appears in the Animation panel, and the bottom line says the scene is unsaved.
18. Press **Ctrl+Z**: the track goes. (To keep one, press **Ctrl+S** instead.)

**Put it back**

19. Press **Ctrl+Z** until the three conversation cues are gone. Each cue is one step.
20. Click the **Island bells** row under **Music**, press **Show file**, then in the FileSystem dock right-click the file and choose **Delete**.

If you closed Godot before step 19, open `data/dialogue/workshop.dlg` in a text editor and delete the lines starting `@music`.

## What a cue is

A cue is a line in the conversation file, such as `@music island_bells 2.0`. Adding one **saves the conversation at once**, so playing hears it straight away; Ctrl+Z takes it out and saves again. A cue put before a line that has replies goes ahead of the whole set of replies.

## New music or a new sound

Press **New track…** beside **Music** (or **New sound…** beside **Sounds**), or pick a sound file and use **Make music** or **Make a sound**. Choose the file, a name, how loud it is and, for music, whether it loops and gets quieter while people talk.

## Known limits

- **Now playing** (what the running game is playing) and playing from the panel aren't here yet. Play with **F6**.
- A third-party recording can't go on a timeline.
- **Where it's used** finds cues in conversations, calls in the game's code, and recordings named by scenes and resources. A path typed as plain text inside a scene isn't found.
- The first time you pick a sound file it can take up to a second to find where it's used.
- The **Sound files** list shows 40 at a time; search to find the rest.

## If something is wrong

- **Add music here is greyed out.** Pick something under **Music** first (**Add sound here**: under **Sounds**), and choose a conversation and a line.
- **It says the file has changed since, so it can't be undone here.** The conversation was edited elsewhere after the cue went in. Take the `@music` or `@sound` line out of the file yourself.
- **Nothing is heard.** Check the row doesn't say **missing**, and that your computer's volume is up.
