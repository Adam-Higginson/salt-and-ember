# Quests

Make a quest, say what finishes each stage by choosing it from a list, and put "press E here" points on things in a location.

## Where it is

- **The list:** the **Salt & Ember** panel > **Story** > **Quests**. Click a quest to see its stages, or **Open** to edit it.
- **The editor:** the **Quest** panel along the bottom of Godot. **Open** brings it up. Drag it out to float it if you want it bigger.

## The Quest panel

On the left: **The quest**, its **Stages**, and the **Interaction points here** (in the open location). Click one; its details are on the right.

| On the right | What it's for |
|---|---|
| **Title**, **Journal** | What it is called, and what the journal says |
| **Starts when** (the quest) / **Complete when** (a stage) | **Add** and choose from the list. Several must all be true |
| **Then** (a stage) / **When finished** (the quest) | What happens: set a flag, give or take back an item, play a section, the lantern says something |
| **The lantern** | Which lines it uses, where it leans, what it says if you dawdle |
| **Priority** (the quest) | Who gets the lantern when two quests want it: the higher number |
| **The boat waits for this** (the quest) | You can't row out until every stage of it is done |
| **Advanced** | The condition as written, and the id. You shouldn't need it |

**Complete when** offers:

| Choose | The stage finishes when |
|---|---|
| **Talk to someone here** | You have finished talking to that person |
| **Use something here** | You have pressed E on that interaction point |
| **Walk in somewhere here** | You have walked into that trigger |
| **Reach a mark here** | You have reached the mark (a trigger is made there for you) |
| **Finish a conversation** / **Hear a section** | That conversation ends / that part of it has been heard |
| **Have an item** | The item is on your toolbar |
| **A flag** | The flag is set. **New flag…** makes one and registers it for you |

"Here" means the open location: open the place first.

## Play this stage

On a stage, press **▶ Play this stage** (or the ▶ on its row in **Story** > **Quests**). The game starts with the quest at that stage, so you can try one part without playing up to it.

- It asks you to save first, if anything is unsaved.
- **Plays from** is the moment the game starts at: where you are and what has already happened. One is picked for you (the open location's, or one about the quest). Press it to choose another; your choice is remembered for that quest.
- The moment's own opening cutscene is left out, unless the moment was made for that very stage.

## Interaction points

A point is a spot where the player can press E: a crate to look in, a thing to ring.

1. In the **Scene** panel, click the thing it belongs to.
2. In the Quest panel, press **New interaction point**. It appears on that thing, as an orange box with its prompt.
3. Set its **Prompt**, and what it does: **Plays** (a conversation or section), **Sets a flag**, **Then**. A point that only finishes a stage needs nothing here; set **Plays** or a **Then** if you want pressing E to do something you can see.
4. Save the location with **Ctrl+S**. The point is part of the location, not of the quest.

The box is how close the player must be. To make it bigger, change **Reach Size** in the Inspector.

## Saving and undo

- A new quest is a file straight away (`data/quests/`). Changes after that show **● Not saved** until you press **Save quest**. Godot's **Ctrl+S** saves it too, words you are still typing included.
- **Ctrl+Z** takes back one change at a time, in the panel or in the location.
- If the quest's file changes outside Godot while you have edits, the panel asks first: **Take theirs** (the file) or **Keep mine** (then press **Save quest**). After the file is read again, **Ctrl+Z** can't take back changes made before that.
- Points and triggers belong to the location: **Ctrl+S** saves them.
- A flag made by **New flag…**, or for a point or a mark, stays in the registry if you undo: something else may be using it by then, and one nothing uses does no harm.
- A stage kept in a file of its own is changed there, not in this panel.

## Try it (about ten minutes, in the workshop)

Don't save at the end if you don't want to keep it. The quest file itself is written as soon as you make it: delete it in the **FileSystem** panel (`data/quests/fetch_the_lantern_oil.tres`) when you've finished.

1. Open the **workshop** from the location at the top of the Salt & Ember panel.
2. **Story** > **Quests** > **New quest**. Type `Fetch the lantern oil` and press **Enter**.
3. On the left, type `Ask your twin` under the stages and press **Enter**.
4. Beside **Complete when**, press **Add** and choose **Your twin** under **Talk to someone here**.
5. Add a second stage: `Look in the crate`.
6. In the **Scene** panel, click **Crate**. Back in the Quest panel, press **New interaction point**.
7. Click **Look in the crate** on the left, press **Add** beside **Complete when**, and choose your new point under **Use something here**.
8. Press **Ctrl+Z**: the condition goes. **Ctrl+Y**: it comes back.
9. Press **Save quest**, and **Ctrl+S** for the location.
10. With **Look in the crate** still chosen, press **▶ Play this stage**. The game starts in the workshop with the first stage already done. Walk to the crate and press **E** (the prompt on screen names the right mouse button; both work): the stage finishes, and the quest with it. **F1** shows what the quest did.

## Known limits

- The panel can't rename a quest's or a stage's id (titles can change freely).
- **Give** only offers items in the game's catalogue; **Have an item** offers every item.
- A quest can't be deleted from the panel: delete its file in the **FileSystem** panel.
- Points and triggers are only listed for the open location.
- Playing from a later stage marks the earlier ones done and sets what they were waiting for, but doesn't run their **Then** actions: an item an earlier stage gives you isn't in your pockets.
- Playing a stage of one quest only does as much of the other quests as its **Starts when** asks for.
- Playing a stage always starts a new game, closing one that is running.
