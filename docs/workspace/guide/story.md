# Story

The Story tab of the **Salt & Ember** panel (**Alt+Shift+2**) shows the story as chapters and moments, says what leads nowhere, and lists the conversations.

## What's on it

| Part | What it does |
|---|---|
| The card at the top | Whatever you've chosen: a moment or a conversation, and what you can do with it |
| **Chapters** | Click a chapter to fold it. Each moment's icon says whether it's a cutscene, a conversation, play or a quest (hover for the word; a wide panel writes it too). Click one to choose it, double-click to open its location, **▶** to play from it |
| **Problems** | What leads nowhere, in plain words. Click one to go to it. Hover for the exact wording |
| **Conversations** | Every conversation. Click to show its sections, double-click to open it. Type in the box to find one |

A moment's card has four buttons:

| Button | What it does |
|---|---|
| **Play from here** | Starts the game at that moment. If something isn't saved, it's listed and you press **Save all and continue** (or **Cancel**) first |
| **Open location** | Opens the place it happens in, with the spot you start at selected |
| **Open conversation** | Opens what it says. Greyed out if the moment plays no conversation |
| **Show timelines** | Opens the location and shows its move in Godot's **Animation** panel |

Just after Godot opens it is still reopening your scenes. A button that opens a place waits, says so on the line at the bottom, and goes there by itself.

## A new moment

**New moment…** (beside **Chapters**) makes a place to play from, without typing anything. It starts from what you're on: the open location, a mark you have selected, and the chosen moment or conversation. Change any of the five by clicking it:

| Field | What it picks |
|---|---|
| **Location** | Where it plays |
| **Start at** | The mark you stand on. **The usual spot** leaves you where the location puts you |
| **Runs** | The conversation or section that starts, or **Nothing** |
| **Quest stage** | Puts a quest at that stage, running none of its rewards |
| **Story so far** | Which moment's story flags it starts with, or **A fresh start** |

The line underneath says what it will be called and which chapter it goes under (its location's). **Make moment** writes it, chooses it, and opens it in the Inspector, where you can rename it (**Title**) or move it (**Chapter**, **Order**); press **Ctrl+S** after. **Undo** takes it away again, to the recycle bin; Ctrl+Z does too. A moment you've changed since making it is left alone.

## Problems

The story is checked on its own, in the background: when Godot opens, two seconds after you save, and when you come back to Godot after editing a conversation in another program. **Check** does it now. You can carry on working while it does.

- A **red** line stops the story working. Click it.
- **Things worth a look** are harmless, such as a flag nothing checks yet.
- A conversation opens in the [Script panel](script.md) along the bottom of Godot, at the line in question. Put it right there and press **Ctrl+S**.
- An **interaction point** whose **Then** list has something missing or misspelt is listed too. Click it, or the pencil on its row (**Fix in the Quest panel**): the location opens with the point selected and the **Quest** panel shows it. Under **Then**, press the bin beside the broken line (an empty slot reads **Do something**), add it again with **Add**, and press **Ctrl+S**.

**Home** says the same in one line, with the chapters.

## Try it (about ten minutes)

Everything here is in the workshop or only looked at. Don't save any scene.

1. Press **Alt+Shift+2**. Under **Chapters** you see **Home**, **Workshop** and **Other**.
2. Under **Workshop**, press **▶** beside **Try things out**. The game starts and your twin welcomes you. Close it.
3. Click **Try things out**, then **Show timelines** on the card. The workshop opens and the **Animation** panel shows the bell swinging.
4. Click **Open location**. The 3D view shows the workshop with **WorkshopStart** selected.
5. Click **Open conversation**: the **Script** panel opens along the bottom. Now make a mistake from outside Godot: open `data/dialogue/workshop.dlg` (in the project's folder) in Notepad, change `@play bell_swings` to `@play bell_swing`, save, and click back into Godot.
6. In a few seconds **Problems** says: *A move called “bell_swing” is played, but no location has it. Did you mean “bell_swings”?*
7. Click that line. The Script panel goes to the card, with **⚠** on its chip. Click the chip, choose **Bell swings** and press **Ctrl+S**: the problem goes.
8. Under **Home**, click **The opening cutscene**, then **▶**. (Close the game when you've seen enough.)
9. Click **Try things out**, then **New moment…**. Click **Start at** and choose **By the bench**; click **Runs** and choose **Nothing**. The line underneath says **Will be called “Workshop: By the bench”**.
10. Click **Make moment**, then **Play from here**: you start beside the bench. Close the game.
11. Click **Undo** under the card: the moment goes from the list.

## If something is wrong

- **"The story couldn't be checked."** Press **Check again**. If it keeps happening, tell Claude.
- **A problem you don't understand.** Hover over it and send Claude what it says.
- **The lists look out of date.** Switch to another tab of the panel and back.
