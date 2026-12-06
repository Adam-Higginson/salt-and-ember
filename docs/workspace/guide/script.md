# The Script panel

Writes conversations as cards instead of text. The `.dlg` file is still the real thing: the panel changes only the lines you change, and keeps everything else exactly as it was.

## Open it

- Click **◆ Script** in the row of tabs along the bottom of Godot (beside Output and Animation). Drag the panel's top edge up for more room.
- Choose a conversation with the **◆ name ▾** button at its top left: type part of the name and press **Enter**.
- The panel remembers the conversation and section you were in.
- The first time it's needed after you open Godot, there's a short pause while it loads: when you first click its tab, send it a conversation or use one of its commands. (If its tab was showing when you closed Godot, it loads as Godot opens.)

## What's on it

| Part | What it does |
|---|---|
| **◆ Workshop ▾** | Which conversation. Click for another |
| **↶ Undo**, **↷ Redo** | This conversation's own history (**Ctrl+Z**, **Ctrl+Y** while you're in the panel) |
| **● Save** or **✓ Saved** | Writes it to its file (**Ctrl+S**) |
| **▶ Play this section** | Starts the game at this section. Asks first if anything isn't saved. With the game already running, it starts again at this section, with your latest words |
| **↻ Replay** | In the running game, plays the last conversation again, as saved. Press **Ctrl+S** first to hear a change |
| The picture on the left | The monitor: the shot the selected line is seen from |
| The row of names | The sections. **+ section** adds one |
| The cards | A line, a choice ("You choose") or a jump ("Then"), in order. The chips under the words say what happens as it comes up |
| The buttons at the bottom | Add after the selected card |
| **⋯** on a card (or right-click) | Move up, move down, add after, remove |

## The monitor

The picture beside the cards. Click a card to see its shot.

- **Line's shot:** the camera the line is seen from, going by the camera cuts above it in the same section (a cut on the card itself counts). With no cut yet, it says so. A card with no words that ends by letting the camera go shows the shot it held on the way.
- **Live:** follows the camera of the game you're playing.
- A shot with a move has a slider under it: drag to look along the move.
- In a short panel the picture shrinks to keep the slider and the words under it in view, and those words keep to one line (hover to read them all). Drag the panel's top edge up for a bigger picture.
- It draws only the location you have open. For another, it offers **Open …**.
- It comes from the same place as Direct's monitor, so a shot looks the same in both.

## Writing

- **Change words:** click them, type, press **Enter** or click elsewhere. **Esc** keeps the old words. If the words can't be written in the file (a line ending in `[something]`, say), the box stays open with them and nothing else changes until you fix them or press **Esc**.
- **Change who says a line:** click the name on the card. People with lines in this conversation come first, then others standing in the location, then everyone.
- **+ Line:** adds one after the selected card, spoken by the other side of the exchange, ready to type.
- **+ Choice:** adds two replies. Click each to write it, then click its **→ The end** to say where it goes: another section, the end, or **A new section…**. **+ reply** adds another; right-click a reply to remove it.
- **+ Camera:** pick a shot. It cuts straight there; click the chip and choose **Glide there** to change that.
- **+ Pause**, **+ Move**, **+ Sound:** the same idea. In the sound list, ▶ plays one.
- **+ performance** (on the selected card): what the speaker does as the line comes up.
- **More…:** walk someone, put them at a mark, turn them, give them a mood, point their eyes, make them blink, music, fade, wait for a button, set a story flag, jump, new section.
- **Click any chip** to change it. Under **This one** are its other settings, **Happen earlier**, **Happen later** and **Remove**. A long one is cut short with **…**: hover to read all of it.
- **⚠ on a chip:** it names something the game can't find. Hover to see why.
- **Sections:** click one to go to it. Right-click to **Rename…** (everything that goes to it follows) or remove it.
- **When it asks for a name** (a section, a number of seconds): **Enter** takes it, **Esc** or **Cancel** doesn't.

Godot turns the bottom panel to its Output as a game starts; **▶ Play this section** brings the Script panel straight back. While the game runs, the card it is playing is filled in orange and scrolls into view. This shows only while the panel is on the conversation and section being played: it never switches for you.

Pickers list the shots, marks and moves of the place where the conversation plays.

Cards headed **As written** hold lines the panel doesn't edit. Grey text above a card is a comment from the file, or the condition on the line ("Only if …").

## Saving, undo and changes made elsewhere

- An unsaved conversation counts like an unsaved scene, from the first letter you type: words still in their box are unsaved work too, and the Salt & Ember panel's footer says so at once. Godot asks before closing and saves it with Save All. Before playing, making a checkpoint or getting updates, the panel lists what isn't saved: **Save all and continue** or **Cancel**.
- **Ctrl+Z** inside a box you're typing in takes back typing first, then the conversation's changes.
- If the file changes outside Godot while you have nothing unsaved, the panel just reads it again.
- If you do have unsaved work, a yellow bar asks what to do. Nothing is overwritten until you choose:
  - **Compare** shows your version against the file's.
  - **Take theirs** loads the file's. **Undo** brings yours back.
  - **Keep mine** lets your next Save replace the file's.

## Try it (about ten minutes)

In the workshop, which isn't part of the game.

1. At the top of the Salt & Ember panel, click the location, type `work`, press **Enter**.
2. Click **◆ Script** at the bottom. Click **◆ … ▾**, type `work`, press **Enter**.
3. Click **+ section**, type `Try it`, press **Enter**. Type the first line's words and press **Enter**.
4. Click **+ Line** and type a reply.
5. With a card selected, click **+ Camera** and pick **Twin close**: the monitor on the left shows it. Click the card above and the monitor says there's no cut yet. Then **+ performance** and pick one.
6. Click **+ Choice**. Write both replies. Send one to **A new section…** and write a line there.
7. Press **Ctrl+Z** a few times, then **Ctrl+Y** as many.
8. Click **▶ Play this section**. The Salt & Ember panel asks about what isn't saved: click **Save all and continue**. Press **E** to move on and watch the orange card follow. Click **↻ Replay** to hear it again, and close the game's window when done.
9. To put the workshop back, press **Ctrl+Z** until **↶ Undo** is greyed out, then **Ctrl+S**.

## Not there yet

- The monitor goes by one section's cuts: a shot left over from the section before isn't shown.
- Changing the words of the line being played takes its orange fill away until you save and press **↻ Replay**.
- A new conversation (a new file) still needs Claude.
- Conditions can be read but not changed. Files of things said in passing only take words and new lines.
- Cards can't be dragged: use **⋯** > **Move up** or **Move down**.
- Performances are only listed where the character art is.
- A mood or look shows on its card only as words ("Heron looks worried"): the monitor and Direct don't preview a face. Play the scene, or use the rehearsal room (`tools/rehearsal/rehearse.sh`).
- If you close Godot while a box holds words that can't be written, choosing to save can't save them.
