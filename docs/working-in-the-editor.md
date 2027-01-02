# Working in the editor

How you build Salt and Ember yourself in the Godot editor: the ground, cutscenes, quests and triggers. Start with the first exercise below. It takes about 15 minutes and touches every tool once. "Making anything new" and its second exercise then show how a new thing goes from an idea to the game. The sections after that are for looking things up.

**Keeping this page true:** every PR that changes an editor tool updates its section here, and its picture if it has one. How the pictures are taken is in `docs/img/editor-guide/README.md`.

## Words used here

| Word | What it means |
|---|---|
| Scene | A file ending `.tscn`: a place or a thing, made of nodes |
| Node | One item in a scene: a tree, a light, a trigger |
| Scene dock | The list of the open scene's nodes, at the top left of the editor |
| FileSystem dock | The project's files, at the bottom left |
| Inspector | The panel on the right. It shows the settings of whatever is selected |
| Prefab | A ready-made scene you drag into another scene |
| Resource | A data file ending `.tres`, such as a quest or a beat. You edit it in the Inspector |
| `.dlg` file | A text file holding a conversation or a cutscene |
| Flag | A named number the story remembers, such as `home_fish`. 0 means "not set" |
| Trigger | An invisible box that goes off when you walk into it |
| Mark, shot | A named point where someone stands, or where the camera sits |
| Beat | A story moment you can start the game at |
| Stand-in, greybox | A plain shape used until the real art exists |
| Lever | A setting you can change yourself in the editor, with no code |
| Checker | A tool that lists every misspelt or missing name |

![The Godot editor with its main parts numbered](img/editor-guide/editor-map.jpg)

In the picture: **1** the Scene dock, **2** the FileSystem dock, **3** the 3D view, **4** the Inspector, **5** the bottom panel (Output, and the ground's textures), **6** the run buttons.

## Who does what

- **You** design, wire, play and tune.
- **Claude** builds the tools, the checks and new commands, does look passes, and moves existing story onto these tools when you ask.
- **A missing lever.** If you'd have to ask Claude to change a coordinate, an order, a number or a name, a lever is missing. Ask for the lever, not the change. One line is enough: what you tried, where, and what you expected.
- **A look pass.** Tell Claude which view, which reference picture, and what's wrong in your own words. Judge the result in the running game, not from a still.
- **Tool PRs** come with a "try this". Do it in the editor before you approve.
- **Saving your work.** Ctrl+S in Godot, then a checkpoint (below). No need to ask Claude.

## Your workspace

Your own copy of the game, with the art: `C:\Godot\Projects\salt-and-ember-studio`. Open **that** folder in Godot. Claude works in other copies, and only writes in yours when you ask.

Three words, kept apart:

| Word | What it does | How to undo it |
|---|---|---|
| **Save** (Ctrl+S in Godot) | Writes your edits to the files | Godot's undo, while it's open |
| **Checkpoint** | A named snapshot of the whole workspace, also sent to a private backup | `go-back` to any checkpoint |
| **Publish** | Changes you choose go into the real game, through a pull request you approve | Ask Claude to revert it |

In PowerShell, in the workspace folder:

| Command | What it does |
|---|---|
| `.\studio checkpoint "Moved the rocks"` | Snapshots the workspace and backs it up. Save in Godot first |
| `.\studio checkpoints` | Lists your checkpoints, newest first, with their numbers |
| `.\studio go-back 3` | Makes the workspace as it was at checkpoint 3. Where you were is checkpointed first, so nothing is lost. Close Godot first |
| `.\studio go-back 3 data/dialogue/cutscene_demo.dlg` | Brings back one file |
| `.\studio get-updates` | Brings in the latest game and art. Close Godot first. It takes a few minutes, and checks that the project imports, the story checker passes and the opening scene starts |
| `.\studio status` | What you've changed, and what isn't backed up |
| `.\studio updates-waiting` | Says what `get-updates` would bring in, without bringing it. Takes a few seconds and leaves your files alone |
| `.\studio backup` | Sends any checkpoints the backup doesn't have |

`updates-waiting` answers in short `name=value` lines, written for the workspace panel: `waiting=2` and a `change=` line for each, `art_waiting=yes` for new art, `checked=no` if GitHub couldn't be reached.

- **From the workspace panel**, the [Studio tab](workspace/guide/studio.md) has these as buttons:
  - **Save checkpoint** saves everything in Godot, then makes the checkpoint (`checkpoint --from-editor`). It refuses whatever `checkpoint` refuses.
  - **Get updates…** asks first. **Update and reopen** then opens a window of its own and closes Godot (`get-updates --reopen`). The update runs there with every check, then Godot opens again, updated or not. **Keep that window open**; closing it while it's still waiting for Godot cancels. If Godot hasn't closed after five minutes, or another Godot is still open that might have your workspace, nothing is updated, and the window says which.
- **Publishing:** ask Claude, for example "publish the twin's new lines". Claude lists what you've changed and you choose. It goes file by file: two changes in the same file go together. Until the pull request is merged and you've run `get-updates`, leave those files alone, or the update may report a clash.
- **Going back across an update:** a checkpoint from before an update can't be restored whole, because that would undo the update. Bring back single files, or ask Claude. A file the update also changed is refused too.
- **If an update fails:** your workspace is as it was. Show Claude the message.
- **If an update was interrupted** (a power cut, a closed window): `.\studio status` says so, and `.\studio get-updates` puts things back.
- **Close Godot** for `go-back` and `get-updates`. They also refuse when a Godot is running and `studio` can't tell which project it has open (a Project Manager window, say): close every Godot window.
- **One command at a time.** A second one started while another is running is refused.
- **Where checkpoints go:** only to a private repository of yours on GitHub, checked before every send. If it can't be checked (no internet), the checkpoint is still saved, and says it isn't backed up.
- **Art isn't in checkpoints.** New or changed art is only safe once it's in the art repository: ask Claude to back it up (it does that from your workspace only when you say so). `go-back` tells you if the art has moved since, and leaves it alone.
- **Godot tidies other files when you save.** Saving a scene also writes every material, sky and the like that Godot has open and that has parts of its own. The project now keeps them as Godot writes them, so nothing should change; until your next `get-updates` (or for a file written by hand since), a checkpoint may list more files than you changed. It's harmless. When you publish, Claude says which files are your work and which are Godot's tidying.
- **Not covered:** edits you haven't saved in Godot; ignored folders (`.godot` is rebuilt, and new art is as above); your save games (Godot keeps them outside the project); anything since the last successful backup, if the PC is lost.
- **A new PC, or a broken workspace:** Claude can rebuild it from the backup (`studio setup <folder> --from-backup <address>`).

## The loop

Edit, play from a beat, look, replay, check, save, checkpoint.

| Key | What it does (debug builds only) |
|---|---|
| F6 | Run the open scene. With a beat on its `StartAtBeat` node, it starts there |
| F1 | Overlay: scene, where you are, what's playing, flags, quests and a log. Press again for the performance page (frame times, a stutter graph, drawing, memory), and a third time to hide it |
| F3 | Moment picker, by chapter: press a moment's key (1 to 9, then A to Z), use arrows and Enter, or click |
| F4 or ` | Console. Type `help`. `crafts` lists the crafts' levels; `crafts give cooking grans_stew` pays one as the work would, to see the XP and the level-up ribbon |
| F7 | Restart: the last moment you started, from clean |
| F8 | Replay: the last cutscene or conversation, in place, re-reading its `.dlg` file |
| F2 | Painted look on or off, to compare (home waters, the cove and the sea; it was F7) |
| E | Interact, and next line in a conversation |

### Free up F7 and F8 (once)

F7 and F8 are also Godot's own Pause and Stop keys. As Godot comes, **F8 closes the game**. Move Godot's two keys and both are the game's. In the **Salt & Ember** panel's [Play](workspace/guide/play.md) tab, press **Use F7 and F8 for Restart and Replay**. Or by hand:

1. In Godot, **Editor > Editor Settings**, then the **Shortcuts** tab.
2. Search `Running Project`.
3. **Pause Running Project:** change its key from F7 to **Shift+F7**.
4. **Stop Running Project:** change its key from F8 to **Shift+F8**.
5. Close the window, then start the game again.

- **You should see:** F7 restarts, F8 replays, and the game stays open. Shift+F8 stops it.
- **To undo:** set the two back to F7 and F8.
- **Without moving them:** F7 works; for replay press F4 and type `run cutscene_demo`.

## First exercise (about 15 minutes)

You will paint the ground, move a path, change a line, make a tiny quest with a trigger, play it from a beat and run the checker. Everything is thrown away at the end.

### Before you start

1. Close Godot. In PowerShell, in your workspace folder, get the latest game and mark where you start:

```powershell
.\studio get-updates
```
```powershell
.\studio checkpoint "Before the first exercise"
```

2. Open the workspace in Godot and wait for the import bar to finish.

### 1. Paint and sculpt the ground

![The island scene with the ground selected](img/editor-guide/terrain-tools.jpg)

In the picture: **1** `Terrain` in the Scene dock, **2** the tools on the left edge, **3** the textures, **4** hints and brush settings.

1. In the FileSystem dock open `scenes/props/home/home_island.tscn`.
2. In the Scene dock click `Terrain`. It has a padlock, so clicks in the 3D view pass through it; pick it in the dock.
3. In the Scene dock click `JettyCottage`, move the mouse over the 3D view and press F to fly there (or use **View** > **Focus Selection** above the 3D view), then click `Terrain` again.
4. On the left edge of the 3D view, click **Paint Texture** (hover to see the names).
5. In the **Terrain3D** panel at the bottom, click **Worn earth**.
6. Drag on the grass behind the cottage (the side away from its door).
7. Click **Raise** on the left edge and drag there to lift a small mound. Hold Ctrl to lower, Shift to smooth. Keep the mound behind the cottage: the demo in step 5 sits you by the door.
8. Press Ctrl+S.

- **You should see:** a brown patch and a mound. Brush size and strength are in the bar along the bottom of the 3D view.
- **If nothing happens:** `Terrain` isn't selected. The tools only show while it is.

### 2. Drag a path point

![A path selected in the island scene](img/editor-guide/path-points.jpg)

In the picture: **1** the path in the Scene dock, **2** its points (the small squares), **3** its settings and buttons in the Inspector.

1. In the Scene dock open `Lines` > `Paths` and click `JettyToJettyCottage`.
2. In the 3D view, drag its middle point about half a metre sideways.
3. Press Ctrl+S.

- **You should see:** after a moment, the path's stones follow the point. Ctrl+Z undoes it.
- **If a yellow triangle appears on the path:** a point is off the ground. In the Inspector press **Snap points to ground**.

### 3. Change a line

1. Open `data/dialogue/cutscene_demo.dlg` in a text editor such as VS Code or Notepad.
2. Change the twin's first placeholder line to anything you like.
3. Add these two lines at the very end, then save:

```
twin: Go and stand on the path for me, would you?
@quest start first_steps
```

### 4. Make a tiny quest with a trigger

**The flag.** Every flag must be listed before you use it.

1. Open `data/story/registry.txt` in the text editor.
2. Under the line for `home_stew`, add this line and save:

```
flag home_first_steps You stood where your twin asked (the editor exercise).
```

**The quest file.**

3. In Godot's FileSystem dock, right-click `data/quests` > **Create New** > **Resource...**, pick **Quest**, and save it as `first_steps.tres`.
4. Double-click the file. In the Inspector set **ID** to `first_steps` (it must match the file name).
5. Open **Stages**, press **Add Element**, click the empty slot and choose **New QuestStage**, then click the new stage to open it.
6. Set the stage's **ID** to `walk` and **Done When** to `home_first_steps`.
7. Press Ctrl+S.

Leave **Remarks**, **Nudge** and **Hint Target** empty for now (see "Known limits").

**The trigger.**

8. Open `scenes/prototype/intro/home_waters.tscn`.
9. Drag `scenes/story/story_trigger.tscn` from the FileSystem dock onto the `CutsceneDemo` node in the Scene dock.
10. With the new `StoryTrigger` selected, open **Transform** in the Inspector and set **Position** to `31.7`, `3.5`, `22.5`. That is a point on the path, about ten steps up from the seats. Move the mouse over the 3D view and press F to fly there.
11. Set **Done** to `home_first_steps`.
12. Press Ctrl+S.

![The trigger selected, with its fields in the Inspector](img/editor-guide/trigger.jpg)

In the picture: **1** the trigger in the Scene dock, **2** the trigger on the slope (the arrows mark it), **3** **Done** in the Inspector.

In the editor this spot looks like grass beside the stone steps. In the running game it is an earth path.

- **You should see:** a wire box 4 metres wide across the path. **ID** has filled itself in. A yellow triangle beside the node goes away once **Done** is set.
- **Later, to place one by eye:** drag the prefab into the 3D view, or move it with W. Keep a trigger's box clear of where a beat puts you, or it goes off at once.

### 5. Start at the beat with F6

1. Still in `home_waters.tscn`, click `StartAtBeat` (the first node under the root).
2. Drag `data/beats/demo_sit.tres` from the FileSystem dock into its **Preset** slot in the Inspector.
3. Press F6.

![The Preset slot on the StartAtBeat node](img/editor-guide/beat-preset.jpg)

![The game started at the demo beat](img/editor-guide/game-beat.jpg)

The picture shows the first line of the demo talk. You are in the middle, seen from behind.

- **You should see:** no title screen. You and your twin sit by the cottage and the demo conversation starts.
- **If you start at the title or at the oars:** press F3 and pick "Demo: sit and talk".

### 6. Check it in the game

![The F1 overlay during the demo talk](img/editor-guide/overlay.jpg)

In the picture: **1** what is true now (the scene, where you are, what's playing, quests and flags), **2** the log of what just happened.

1. Press F1 for the overlay.
2. Press E to move through the lines. Your changed line and the new one appear.
3. When the talk ends, look at the overlay.
4. Walk up the path into the trigger.
5. Walk round the cottage to the patch and mound, and look at the path you moved.
6. Change a line in the `.dlg` again, save, and press F8 in the game (free up F7 and F8 first: see "The loop").

- **After the talk you should see** `quest first_steps: walk (0/1)` in the overlay, and `first_steps started` in the log. (`home_errand` is listed too. The beat starts it.)
- **In the trigger you should see** `flag home_first_steps = 1` and `first_steps finished` in the log, and the overlay line becomes `quest first_steps: done (1/1)`. The log can cover that line; the two log lines are enough.
- **If the quest never starts:** check the spelling of `@quest start first_steps`. The log shows each cue as it runs.
- **If the quest finishes the moment it starts:** the trigger's box is where the beat puts you. Check its position and press F7.
- **If walking in does nothing:** press F4 and type `flag`. If `home_first_steps` is already listed, it went off earlier. Press F7 for a clean start.

### 7. Run the checker

1. In Godot open `tools/story/check_for_problems.gd` and choose **File > Run** in the script editor (Ctrl+Shift+X).
2. Read the Output panel at the bottom.

- **You should see** a last line like `Checked 27 dialogue files, 388 scripts and 224 scenes: 0 errors, 1 warnings.` and `Check For Problems: no errors.` The one warning today is about `ship_said_a_cook`.
- **Ignore two lines** that start `ERROR: Failed to load script` and `ERROR: 2 resources still in use`. They are noise. A real problem has its kind in square brackets, like `ERROR   [quest]`.

3. Now break something on purpose. In `first_steps.tres` change **Done When** to `home_first_stps`, save, and run the checker again.

- **You should see:**
  `ERROR   [quest] res://data/quests/first_steps.tres: stage 'walk' done_when: 'home_first_stps' isn't in the registry (res://data/story/registry.txt). Did you mean 'home_first_steps'?`

4. Put the spelling back.

The same check from PowerShell, if you prefer:

```powershell
& "C:\Godot\godot_console.exe" --headless --path . res://tools/story/check_problems.tscn
```

### Put it all back

Close Godot first, so it doesn't save over what you restore. Then list your checkpoints:

```powershell
.\studio checkpoints
```

Go back to the one called "Before the first exercise", using its number (1 if you made no other checkpoint during the exercise):

```powershell
.\studio go-back 1
```

`.\studio status` should then say nothing has changed. If it lists a file, tell Claude before going on.

Then tell Claude what was wrong or unclear in these steps.

## Making anything new

An island, a dungeon, a new deck on the ship, a locked door, a creature: each goes through the same six steps. The second exercise below walks them once with something tiny.

**This part is a plan.** Nobody has taken a real thing through it yet. Change it when it turns out wrong.

### The six steps

```mermaid
flowchart LR
    A["Step 1: Brief<br/>you write"] --> B["Step 2: Sort<br/>Claude sorts, you agree"]
    B --> C["Step 3: Smallest playable version<br/>you build"]
    C --> D["Step 4: Fill the gaps<br/>Claude builds, you try"]
    D --> E["Step 5: Art<br/>you approve"]
    E --> F["Step 6: Look and proof<br/>both"]
    D -. "playing shows a new gap" .-> C
```

The sort in step 2 asks two questions of each part of the brief:

```mermaid
flowchart TD
    Q1{"Can I build it today<br/>with pieces in the editor?"}
    Q1 -- Yes --> T["Build today"]
    Q1 -- No --> Q2{"Is there a tool for it<br/>that doesn't reach here?"}
    Q2 -- Yes --> L["Missing lever:<br/>one line to Claude"]
    Q2 -- No --> N["New kind of thing:<br/>fill in the form"]
```

| Step | You | Claude |
|---|---|---|
| 1. Brief | Write half a page (the form is under "The forms") | Asks questions, and says what looks too big |
| 2. Sort | Agree the piles | Sorts the brief into three piles: **build today**, **missing lever**, **new kind of thing** |
| 3. Smallest playable version | Build the "today" pile with stand-in boxes and placeholder lines. Start it from a beat | Nothing yet |
| 4. Fill the gaps | Say yes or no to each plan. Try each piece when it arrives | A plan for each gap, then the piece |
| 5. Art | Approve each picture, then each model | Says the cost before every paid step |
| 6. Look and proof | Judge it in the running game | A look pass, the checker, a scripted play-through, and this guide updated |

- **A missing lever** is a tool that exists but doesn't reach: a command that does nothing here, a number you can't get at.
- **A new kind of thing** is something no piece does yet.
- **What you make pulls the tools.** Claude builds a piece only when something you're making needs it.
- **Art comes last,** because a model for something you later cut still costs credits.

### What changes with the kind of thing

| New thing | Who goes first | Smallest playable version | Claude's part |
|---|---|---|---|
| A place (an island, a dungeon, a deck) | You | A greybox scene | A blank place to start from, and gaps as you hit them |
| A kind of thing in a place (a door and key, a switch, a creature) | You say what; Claude builds | A demo beat with one of it | A piece you drag in, with fields you agreed first |
| A rule of the game (duels, sailing, saving, a change to cooking) | Claude, after you agree the design | A small test room | A plan, the build, and the numbers you'd tune |
| Story (a cutscene, a quest, lines) | You | F6 at a beat | Missing commands |
| Art and sound | You approve | A stand-in swapped out | Lists what's needed with the cost, makes it, brings it in |

- **Most new things are several rows at once.** A dungeon would be a place, plus a few new kinds (a locked door, a key, a switch), plus perhaps one new rule (how its rooms load). Sorting it into rows is step 2.
- **A rule is the one row you can't greybox,** because there is no piece to drag in until the rule exists. Claude builds a test room first and you judge how it feels. The nearest thing today is the duel arena, `scenes/prototype/islands/duel_arena.tscn`.

### Second exercise: the stuck gate (about 20 minutes)

Do the first exercise first. This one uses the same clicks, plus adding a box.

You will take one tiny new thing through steps 1 to 4: read its brief, sort it, build what you can, find the gaps by playing, and write the requests. Everything is thrown away at the end.

**The brief.** Step 1, written for you this time:

> **The stuck gate.** An old gate stands across the path above the jetty cottage. As you walk up to it, your twin calls out that it sticks. Your lantern looks worried. The gate swings open, and it stays open.

#### 1. Sort it

Put each of these in a pile before you open the answer: **build today**, **missing lever** or **new kind of thing**.

1. Something standing across the path.
2. Your twin's line as you walk up.
3. The game remembering that the gate is open.
4. The lantern looking worried.
5. The gate swinging open.

<details>
<summary>The answer</summary>

| | Pile | Why |
|---|---|---|
| 1 | Build today | A stand-in box |
| 2 | Build today | A trigger that plays a section of a `.dlg` file |
| 3 | Build today | A flag |
| 4 | Missing lever | `@look` is a real command, but nothing on the home island listens for it |
| 5 | New kind of thing | No piece you can drag in opens or moves when a flag is set. The treasure chest is the nearest: it stays open once its own flag is set |

You couldn't have known 4 and 5 without trying. That's normal. Sort by your best guess and let the build show you the rest. Claude's sort in step 2 is there to catch these early.

</details>

#### 2. Build the "today" pile

**Before you start.** Close Godot and mark where you start, as in the first exercise:

```powershell
.\studio get-updates
```
```powershell
.\studio checkpoint "Before the second exercise"
```

Then open the workspace in Godot and wait for the import bar to finish.

**The flag.**

1. Open `data/story/registry.txt` in a text editor.
2. Under the line for `home_stew`, add this line and save:

```
flag home_gate_open The old gate on the path is open (the second editor exercise).
```

**The line.**

3. In the text editor make a new file, `data/dialogue/old_gate.dlg`, with these four lines:

```
~ start
twin: Mind the old gate. It sticks.
@look lantern worried
set home_gate_open
```

**The stand-in.**

4. In Godot open `scenes/prototype/intro/home_waters.tscn`.
5. In the Scene dock right-click `CutsceneDemo` > **Add Child Node**, type `MeshInstance3D` and press **Create**.
6. In the Inspector click the empty **Mesh** slot and choose **New BoxMesh**. Click the box picture that appears, and set **Size** to `0.3`, `1.5`, `2`.
7. Open **Transform** and set **Position** to `31.7`, `4.3`, `22.5`. Move the mouse over the 3D view and press F to fly there.
8. In the Scene dock right-click the new node > **Rename**, and name it `GateStandIn`.

**The trigger.**

9. Drag `scenes/story/story_trigger.tscn` from the FileSystem dock onto `CutsceneDemo`.
10. Set its **Position** to `31.7`, `3.5`, `22.5`.
11. Set **Cutscene** to `old_gate`. Leave **Done** empty: the `.dlg` sets the flag this time.
12. Press Ctrl+S.

![The stand-in slab selected in the editor](img/editor-guide/gate-editor.jpg)

In the picture: **1** `GateStandIn` in the Scene dock, **2** the slab, **3** the **Mesh** slot with its box.

- **You should see:** a white slab standing on the path, inside the trigger's wire box.
- **If the slab lies along the path, not across it:** set its **Rotation** y to `90`.

#### 3. Play it and find the gaps

1. Click `StartAtBeat` and drag `data/beats/demo_sit.tres` into its **Preset** slot. Press F6.
2. Press F1 for the overlay, then E through the demo talk.
3. Walk up the path to the slab.

![Your twin's line as you reach the slab](img/editor-guide/game-gate.jpg)

- **You should see** your twin's line, with the white slab beside you. Press E. The log then shows `@look lantern worried` and `flag home_gate_open = 1`.
- **Gap one: no worried look.** The log shows the command ran, and the lantern's face didn't change. That is the missing lever.
- **Gap two: the slab doesn't move,** and you can walk straight through it. Nothing reads `home_gate_open`. That is the new kind of thing.
- **If your twin says nothing:** check the spelling of `old_gate` in **Cutscene**, and that the file is in `data/dialogue/`.

4. Close the game, then run the checker, as in step 7 of the first exercise.

- **You should see** no errors, and this warning: `warning [unused] old_gate.dlg line 4: 'home_gate_open' is set but nothing reads it`. The checker has found gap two for you. It can't find gap one.

#### 4. Write the two requests

Fill in the two forms from "The forms" below: one missing lever, one new kind of thing. Write yours before you open these.

<details>
<summary>How they might read</summary>

**Missing lever:** I tried `@look lantern worried` in `old_gate.dlg` on the home island and expected the lantern to look worried. The log shows the command ran, and the face didn't change.

**New kind of thing:**
- **What the player sees and does:** a gate that swings open when its flag is set. It is already open if you come back later.
- **Where I'd use it first:** the path above the jetty cottage.
- **What I want to set in the Inspector:** which flag opens it, how far it swings, how long it takes, whether it blocks you while shut.
- **What it must never do:** shut you in.

</details>

**Don't send these two.** They are practice. The `@look` gap is real, and it is listed under Known limits.

**What comes back for a new kind** is a plan that starts with the list of fields, before anything is built. For the gate it might read:

> A piece you drag in. Fields: **Open When** (a flag or condition), **Swing Degrees**, **Seconds**, **Blocks When Shut**. A yellow triangle if **Open When** is empty or misspelt. The checker reads **Open When**. The F1 log says when it opens. A demo beat, "Demo: the gate".

That reply is made up: no such piece exists. You change the list until it holds everything you'd want to tune, and say yes. Only then does Claude build it.

#### Put it all back

Close Godot first. Then find the checkpoint called "Before the second exercise" and go back to it:

```powershell
.\studio checkpoints
```
```powershell
.\studio go-back 1
```

Use its number in place of 1 if you made other checkpoints since. `.\studio status` should then say nothing has changed. If it lists a file, tell Claude before going on.

#### Now a real one

Your first real one is already agreed: the opening and the bells of the last evening (#329). Write its brief with the form below and send it to Claude. Half a page is enough.

### Check yourself

For each, say which row of the table it is and who does what first. Then open the answer.

1. A locked door that opens when you carry its key.
2. The jetty path should be wider.
3. A cave under the cliffs of a new island.
4. Crabs can be stunned by the lantern's light.
5. The fisherman says a new line once you have the fish.
6. Making a trigger's box wider took you six clicks.
7. A model for a new creature.

<details>
<summary>The answers</summary>

1. **A new kind of thing.** You say what it does and what you'd tune. Claude replies with the fields. Its first playable version is a demo beat with one door.
2. **Nothing new.** Select the path and change **Width**. Always look for a lever that's already there first.
3. **A place.** You greybox it. There is no blank place to start from yet, so the first request is for one.
4. **A rule of the game.** Agree the design first. Claude plans it, then builds it into a test room (the duel arena is the nearest today), and you judge how it feels.
5. **Story.** Try it today: a speech spot with **Who** `fisherman`, your **Line**, and **Only If** `home_fish`. If he stays silent, you've found a missing lever: send one line.
6. **A missing lever.** One line to Claude: what you tried, where, and what you expected.
7. **Art.** It comes after the greybox plays well. Claude says the cost first (a picture 9 credits, a model 15, a rig 5, each animation 3). You approve the picture before the model is made.

</details>

### The forms

Copy one, fill it in and send it to Claude. What comes back is a plan. Nothing is built until you say yes.

**A brief** (half a page):

```
Name:
What it's for in the story:
What the player does, in order:
What's new about it:
What I'd want to change later:
Reference pictures:
Not part of this:
```

**A missing lever** (one line):

```
I tried ... in ... and expected ...
```

**A new kind of thing:**

```
What the player sees and does:
Where I'd use it first:
What I want to set in the Inspector:
What it must never do:
```

**A look pass:** see "Who does what" at the top.

### What a new piece comes with

So that you can use a piece without reading its code, expect each new one to arrive with:

- a scene you drag in, with the fields you agreed;
- a yellow triangle when a field is empty or wrong;
- its names read by the checker;
- a line in the F1 log when it does something;
- a demo beat that shows one working;
- its own entry in this guide, and a "try this" on the PR.

If one is missing, say so on the PR.

### Not in place yet

- **A blank place to start from.** There is no starter scene with ground, sea, light and the story nodes. Today a new place begins as a request to Claude.
- **A home for test rooms.** The duel arena is the nearest thing to one, and nothing says where the next goes.
- **A real run.** These steps have not been tried on a real thing.

---

## Landscape

**Watch the Starback.** Open `scenes/prototype/intro/home_waters.tscn` and
expand **Starback**. Each marker is the centre of a crossing. Move it over deep
water, with a clear stretch on both sides. Rotate it around Y to change course.
The whale swims towards the marker's blue +Z arrow. Keep its height just below
sea level. Hide a marker to exclude it from automatic sightings.

On **Starback**, **First Delay** counts seconds of free exploration before the
first opportunity. **Interval** is the minimum wait after a passage, with up to
half as much extra at random. **Distance** is the maximum range in metres from
the player to a crossing. The centre must be in view with a clear sightline.

1. Choose a marker in **Preview Route**. Start a game and reach free exploration.
2. Face the route. For **Jetty**, stand near the end of the pier facing the sea.
3. In Godot's Scene dock click **Remote**, find **Starback** under **HomeWaters**
   and tick **Preview Now** once. Return to the game. Watch for the breath, roll,
   tail and fading wake. The checkbox resets itself. You retain control throughout.

Scene: `scenes/props/home/home_island.tscn`.

**Put a building on the local map (#563)**

1. Open the island. Drag `scenes/props/home/cottage.tscn` onto the island root or select a cottage and press **Ctrl+D**. Move it with **W**, turn it with **E** and give the copy its own name. Keep the original story buildings' node names as they are because other scenes refer to them.
2. Right-click the copy in the Scene dock and tick **Editable Children**. Expand it and select **MapLandmark**. Set **Display Name** for this copy. If blank, the map uses a matching **Instance Captions** entry or splits the building's node name into words. A new cottage already has a picture.
3. For a completely new prop, select its root, click **Add Child Node**, search for **MapLandmark** and click **Create**. Place it at the door. Pick **Picture** or drop a transparent texture into **Illustration**. **Size On Page** sets its drawing size. With **Follow Rotation** on, bridges and custom pictures rotate, while the built-in houses stay upright with stepping stones on the entrance side.
4. Keep **Discovery** on **Region** for an ordinary building. Entering its region reveals its picture and name. Choose **Approach** for a secret entrance. You need a clear view from inside **Discovery Radius** (3 metres by default). **Sight Height** is the point above the marker you need to see. Choose **Hidden** to leave the marker off the page entirely. Hiding the building hides the marker too.
5. Save and press **F5**. Stand up and press **M** or **Select/View**. Zoom all the way out to see the whole island. Close with **Esc** or **B**, walk into the next region and look again. Check that the clouds part, the paths rise over the painted slopes and Mill Bridge stays over the stream. Move the building and play again. Its current location determines which region reveals it. The shop lives under **GeneralStore** in `scenes/prototype/intro/home_waters.tscn`.
6. **A room built out of sight** (Nell's cottage and your twin's kitchen hang 300 m above the island) needs a **MapInterior** (#719), or the map draws you under the room instead of at the house. Select the room in `home_waters.tscn`, click **Add Child Node**, search for **MapInterior** and click **Create**. Put it in the middle of the room and size **Bounds** (in the Inspector) to hold every floor. Then pick one spot twice: **Inside** is a node in the room, **Outside** a marker on the island at the same spot facing the same way. A portal window and its outside marker are such a pair already (Nell's uses the kitchen window). Press **F5**, go in, press **M**: the arrow should be at the house, pointing the way you face. `NellsCottage/MapInterior` and `Kitchen/MapInterior` are the examples.
7. **A floor built over the sea** (a quay or a deck that isn't terrain) needs a **MapGround** (#735), or the map paints the seabed under it and you stand in the water. Select the floor's **CSGPolygon3D** (the promenade's is `Promenade/Quay` in `scenes/prototype/shops/promenade.tscn`), click **Add Child Node**, search for **MapGround** and click **Create**. It reads the floor's outline and height itself, so reshaping or moving the floor moves it on the map. **Paved** fills it with grey setts; **Walled** draws a stone wall on the edges that face open water. Leave **Deck** empty when it sits under the floor; set it to point at a floor elsewhere. A rock or tree buried under the floor is left off the map. If a building's model hides its stand-in cottage (Tom's Fish House does), put the **MapLandmark** on something that stays visible and set the stand-in's to **Hidden**.
8. **Somewhere a person tells you about** (Nell and the hives, #792) can be drawn on the map before you've been there. Select its **MapLandmark** and set **Marked When** to the story flag their conversation sets. From then on its picture shows through the clouds, and the map opens with it on the page, until you've been to that region. To have the way there pencilled in as well, list the footpaths to follow in **Way There**, in order, by their names under the island's `Lines/Paths` (`ToCottage3`, `JettyToSummit`...). They're joined where they pass closest.
9. To adjust a boundary, double-click `data/maps/home_regions.tres` in the FileSystem dock. Expand **Anchors** and one region. Each pair is a world X and Z position in metres. Every metre of the survey belongs to the nearest point, so shifting a point moves the boundary. Keep the region keys unchanged for saves and keep at least one point per region on a walkable route. You can move buildings without editing these points.

| To do this | Do this |
|---|---|
| Sculpt or paint | Click `Terrain` in the Scene dock. Tools are on the left edge of the 3D view, brush settings along the bottom, textures in the **Terrain3D** bottom panel |
| Make plants grow | Paint **Meadow**. It looks like grass in the editor; the plants appear when you run |
| Clear grass | Paint **Worn earth** or any other non-grass texture |
| Move a tree, rock or cliff | Click it in the 3D view. W moves, E turns, R scales. It keeps its height over the ground |
| Add a tree, rock or cliff | Drag a scene from `scenes/props/home/nature/` onto `Objects/Trees`, `Rocks` or `Cliffs`. Ctrl+D copies one |
| Let one tree or rock be walked through | Click it and tick **Walk Through** under **Solid** in the Inspector. Trees, rocks and cliff pieces stop you; pebbles don't. **Solid Middle** and **Solid Half** set the trunk or body, in the model's own units; a cliff piece uses **Solid Shape** instead, its rock's outline, made by `tools/terrain/fit_solid_shape.gd` |
| Move a cottage or lamp | They are under the scene's root and under `Lamps` |
| Reshape a path, wall or stream | `Lines` > `Paths`, `Walls` or `Stream`. Drag the points |
| Sit a path into a hillside | Select it and press **Fit ground** in the Inspector. It carves the ground to the path, and Ctrl+Z undoes it. **Snap points to ground** moves the points instead of the ground |
| Change a path's width or stone layout | **Width**, **Bank Width**, **Edge Density** and **Seed Value** in the Inspector |
| Tune the grass | `Grass` and `FarGrass`: the **Look** group in the Inspector |
| Hang bunting | Drag `scenes/props/home/bunting.tscn` onto `VillageDressing/Bunting`. In the Inspector set **Start** and **End** (the two places it is tied, in the node's own space; a bunting parented to a cottage uses the cottage's space). Then **Sag**, **Flag Count**, **Colours**, **Sun Fade** and **Wind Strength**. It rebuilds as you type |
| Plant a clump of flowers | Drag `scenes/props/home/flower_cluster.tscn` onto `VillageDressing/Flowers` (or onto a cottage). Pick **Kind** (heather purple, foxglove pink, daisy white), **Count**, **Radius** and **Height**. One colour per clump reads better than a mix. The flowers stand on the ground; drag the clump and they settle onto the new ground |
| Add a painted pot | Drag `scenes/props/home/painted_pot.tscn` into the scene and pick its **Paint** (rust red, dusty teal, mustard ochre, cream linen). It carries its own small clump of flowers. A **Bunting Post** (`bunting_post.tscn`) gives a bunting something to be tied to |
| Add a warm haze, fireflies or a wood | Drag `scenes/atmosphere/warm_haze.tscn`, `fireflies.tscn` or `tree_planter.tscn` into the scene. **Haze:** the node is the middle of a box; set **Extents** (half size), **Density**, **Color**, **Edge Falloff**. **Fireflies:** **Count**, **Area**, **Height Band**, **Color**; for a rhythm (all off by default) **Group Size** (3 to 7), **Blink Cycle** (2 to 5 s, each its own), **Rising** (share that drift into the canopy), **Halo Sharpness** (small core, tight halo) **Thicken** (gather on the +X side); and **Near Fade** (from how close to the camera they shrink and dim; (0, 0) turns it off). **Understory Planter** (`understory_planter.tscn`): fill **Rules** (each a dictionary: `model`, `density`, `cluster`, `radius`, `height`, `likes` of `shade`, `open`, `trunks` or `any`, `solid`) and **Heroes** for pieces you place yourself; it keeps off grass paths and clearings. **Tree Planter:** fill **Placements** (a list of `tree`, `pos`, `yaw`, `scale`) and set **Draw Distance** (**Drawn On** is the render layer its trees are on: leave it alone unless a light must not shade them). Under its crowns the grass thins and cools and the soil gets a moss tint (**Canopy shade** group: **Shade**, **Shade Strength**, **Soil Tint**; the grass's own **Under Trees** group sets how much). Don't scale these nodes: use their size properties. Details and examples: `docs/atmosphere.md` |

- **Saved:** the ground, in `data/terrain/home_island/`, and the curves and pieces in the scene.
- **Not saved:** stones, steps, grass and plants, and the flags and flowers of bunting and flower clumps (you keep their settings). They are rebuilt each time.
- **If a piece shows as a plain box:** the art folder isn't in this copy of the project. The game still runs.

### Bees that lead somewhere (#792)

Open `scenes/prototype/intro/ask_the_bees.tscn`. `GreenLine` and `YellowLine` are paths with bees on them (**BeeLine**).

1. Select `YellowLine`. The line in the 3D view is the way its bees fly, from the hive to the flowers. Drag a point to bend it. The first point stays at the hive.
2. In the Inspector, **Flying** is how many go back and forth, **Foraging** how many fuss about at the far end and **Forage Area** how big a patch they cover. **Pollen** is the colour they carry home.
3. Start at the beat **Home: Nell asks for the thyme** (see "Beats"), talk to Nell again, then walk up to the hives. Use **Ask the bees** at the yellow one: the bees that leave follow your line.
4. The camera turns to watch them go. That view is `BeesToTheHeather` (and `BeesOverTheBrow` for the green hive), a camera you can move like any other shot.

**The swarm that keeps the thyme (#907).** Select `Patch/Swarm`. **Near** is how close you can come before it lifts, **Warning Seconds** how long it hums before it stings, and **Count** how many bees there are. What it would rather eat is `data/appetites/bees.tres`. How long the heather burns is **Burn Seconds** on `HeatherSmoke`. `WakeSpot` is where you wake if the bees win: drag it, and turn it so the blue arrow points away from what you want the player to see first. `MarasFire` is the fire by Mara and Ash's door, with heather on it (#1007): drag it anywhere level and clear of where people walk (a test checks Mara's and Ash's rounds), and it drops to the ground and keeps the grass off by itself.

The ledge the green bees go to was laid by `tools/terrain/lay_thyme_ledge.gd`. You can sculpt it by hand as well, but running the tool again starts from the ground before it.

A thing you look at (**Inspectable**) can say something other than "Look at": type it in **Verb**, like "Taste" on the honey.

### Launcher rings and slides (#904)

Open `scenes/prototype/intro/launcher_routes.tscn`. **Grips** holds the rings the chain launchers hook, **Slides** the ropes you ride down, and **Board** is where the launchers hang. To see them against the island, open `home_waters.tscn` and work on them under **Launchers**.

1. **Move a ring:** select it and drag. Turn it so the ring (its blue Z arrow) faces where you fire from. The post stands itself on the ground when the game runs.
2. **Say where it sets you down:** drag its **Landing**. It finds the ground under it.
3. **Add a ring:** duplicate one and move it. Keep it under 13 m from where you'd fire, with nothing solid between: the launchers reach 15 m.
4. **Move a slide:** open its children and drag **TopPost** and **BottomPost**. **Sag** is how far the rope hangs in the middle. Your feet hang about 2 m under the rope.
5. **Try it:** start at the beat **Home: Nell asks for the thyme**, talk to Nell, then ask Tom, who lends you the launchers. Hold right click and fire at the ring.

`launcher_routes_test.gd` fires at every ring and rides every slide. A new ring needs a line in its **FROM** list, saying where you'd stand. For a ring on a rock or a deck, turn off **On The Ground** on its **PostFoot** (right-click the ring, **Editable Children**) and set its height by hand. **Help** makes a ring easier to hit, for one everybody must manage. Known limits: nothing in the editor warns you when something blocks the line.

### Tom's crab pots (#1029)

Open `scenes/prototype/jobs/home_side_jobs.tscn` and look under **CrabPots**.

1. **Where a pot swims to:** select **Pot1** and change **Swims To** (metres from where it hangs). Keep it under 12 m from where you'd stand.
2. **How hard it is:** **Pulls** is how many good yanks land it.
3. **The way the big crab runs:** drag the markers under **RouteToTheRock**. The last is where it wedges, and must be in arm's reach from the rock and out of sight of the jetty.
4. **The rock** is **PotRock**, with **RockRing** on it and **JettyRing** to come back. If you move it, move the rings and the route too, and keep it out of the way of the rowing boat.
5. **Try it:** start at the beat **Home: Tom's crab pots**, walk to the end of the jetty and reach for the left pot.

**Show something only while the story says so:** add a Node under it, attach `scripts/story/shown_while.gd` and fill in **Condition** (`home_family_supper and not home_supper_cut`). It hides its parent, and makes it not solid, the rest of the time. **Hides** turns it round.

### Where Clem runs with you before supper (#1036)

Open `scenes/prototype/intro/home_waters.tscn` and select **ClemComesAlong**. Under it are three paths from the bend above Tom's steps: **ToHives**, **ToBeach** and **ToNells**.

1. **Move the way:** select a path and drag its points. Keep the first point of all three in the same place: that's where Clem changes from one to another.
2. **Move where Clem waits:** the last point of a path is where they stop. For Tom's, drag the **Toms** marker.
3. **What they say there:** `data/dialogue/supper_run.dlg`, a section for each place.
4. **Try it:** start at the beat **Home: Nell asks for the thyme**, talk to Nell, and go outside with Clem.

Known limits: Clem runs straight from point to point and doesn't go round things. `clem_comes_along_test.gd` walks a body along each path and names anything in the way.

### Stairs: boots on the steps

The player walks stairs on a smooth hidden slope. A **StairFlight** node says where the drawn steps are, so each boot lands on one. Any straight flight with even steps can have it. The ship's stairs built with a **Stairs** node make their own.

1. Open the scene with the stairs. Add a **StairFlight** node near them (Ctrl+A, type "StairFlight").
2. Move it to the floor at the front edge of the bottom step, in the middle, and turn it so its blue Z arrow points **away** from the stairs.
3. In the Inspector press **Fit To The Steps**. Green lines appear along the steps. They should sit on the front edges, and the last one on the floor at the top.
4. Set **Width** to how wide the steps are. Save.
5. Play and walk up and down it.

If you move or resize the steps, press **Fit To The Steps** again. To see one that's done, open `scenes/prototype/intro/nells_kitchen.tscn` and select **Room/StairFlight**.

The way they move their body on stairs is four clips made in Blender by `tools/anim/stair_clips.py`. They suit any flight: the game moves the feet to its steps. On a flight you slow to a brisk walk, a foot to each step, and take two at a time when you sprint. The pace is held so the steps come no quicker than on Nell's stairs, so flights of long shallow garden steps are taken a little slower than the ground around them, whatever their slope. Very long flights are let off some of this (up to 1.2 times as quick), so they don't drag. A sprint takes two treads where a leg can reach (treads up to 0.5 m deep), and one at a time beyond that. The rule is `pace_limit` in `scripts/player/stair_gait.gd`.

### The fishing cove (#905)

Open `scenes/prototype/intro/cove_shore.tscn` for what stands about there: the boards, the net rack, the fire, stones, kelp and the fish on the map. Each piece drops onto the ground when the game runs. The water and the fish are `fishing_cove.tscn`.

1. **Move a prop:** drag it anywhere. Only its place across the ground matters, except the **Boards**, which stay at the height you give them.
2. **Move the fish:** select **Shoal** or **Mackerel** in `fishing_cove.tscn`. **Home** is across and out to sea from the shoreline, **Roam** how far they wander.
3. **Lend another tool:** use a **LentTool** (`net_rack.tscn` is one). Set its **Tool**, what it's **Called**, and the two sections of `look.dlg` for looking at it and taking it. Tick **Handed Over** if somebody gives it in a conversation instead, by setting the tool's flag (Tom does both of his). Add the tool to `data/catalog.tres` too, or a loaded game won't give it back. **Back At** is the story flag at which it's taken back off you and hung up again: cooking starting, unless you say otherwise (the launchers say bedtime).
4. **Where the stream meets the beach:** on the island's **Stream**, **Runnel** is how many metres at the end run thinly over the sand.
5. **Something a shop shouldn't buy without end:** tick **Only Its Own** on the shop's want.
6. **Try it:** start at the beat **Home: Nell asks for the thyme**, go in and talk to Nell, bring Tom's crab pots in so that he lends you the net, then go through the gap by his stall.

The sand and paths were laid by `tools/terrain/lay_fishing_cove.gd`. You can sculpt them by hand; running the tool again starts from the ground before it. Known limits: the boards don't follow the ground if you sculpt it, and `home_cove_test.gd` walks the way in, so a moved path needs its points changed there.

### The crab's beach (#906)

Open `scenes/prototype/intro/crab_beach.tscn`: the crate, the rocks you hide behind, the packet, the crab and the way in.
1. **Make the crab sharper or duller:** open `scenes/prototype/creatures/guard_crab.tscn` and select **GuardCrab**. **Sight** is how far it sees, **Crouched Sight** the share of that when you creep, **Look Degrees** how far it looks to each side, and **Notice Seconds** how long you can be in view before it comes.
2. **Move its post:** in `crab_beach.tscn`, move **Crab**. It looks from side to side about the way its blue arrow points *away* from.
3. **Move where a nip puts you back:** move **WayIn**. Keep it further from the crab than its Sight.

The ground was laid by `tools/terrain/lay_crab_beach.gd`. Known limits: the crab walks in straight lines and can't find its way round a rock, and **Packet** doesn't drop onto the ground by itself, so set its height by hand. **Shallows** marks the middle of the still, clear water along the sand; the sea has room for two such places, and the cove has the other. `crab_beach_test.gd` walks the way in and the way round, so a moved rock may need its points changed there.

### Checking what can be seen

To check that a place hides (or shows) something, put a **Sight Target** (`scripts/sightline/sight_target.gd`) on the thing and a **Sight Viewpoint** (`sight_viewpoint.gd`) where the player's feet are, on empty `Node3D`s. Set the viewpoint's **Expect** to `hidden` or `visible`. Run the check from a terminal and read the verdict, or let `tools/render_loop/render_loop.py` write one picture sheet with the view from each viewpoint. These nodes do nothing in the game. Steps, commands and examples: `docs/sightline.md`. `scenes/tools/sightline_demo.tscn` is a tiny example.

## Cutscenes

A cutscene is a `.dlg` text file in `data/dialogue/`. The file says what happens in order: lines, where people stand, which animation, which camera shot. `data/dialogue/cutscene_demo.dlg` is a working example; the beat "Demo: sit and talk" plays it.

```
~ start                          a section
twin: Evening.                   someone speaks
twin: Promise, {name}?           {name} is what the player called themselves
@place twin demo_seat_right      put someone on a mark
@anim twin Sitting_Idle loop     play an animation (add hold or loop)
@shot demo_wide cut              move the camera to a shot (cut, or glide without it)
@music sunset_sit 2.0            start a music track, fading in over 2 seconds
@sound confirm                   play a sound once
@wait 1.5                        wait
@sync 34.7 13.45                 wait until the music is 34.7 seconds into its
                                 track, so a cut lands on the beat however much
                                 time the engine has lost; the second number is
                                 how long to hold when no music is playing, as
                                 when you play one section on its own
@walk fisherman some_mark        walk to a mark; the script waits
@lead twin nells_way             lead you along a route, stopping to look back
@lead twin nells_way run         the same at a run (their Lead Run Speed, 3.8 m/s)
                                 whenever you fall behind; the script goes on
@home twin                       hand someone back to their routine
@mood twin worried 0.6 0.4       a face's mood: smile, worried, angry, surprised, sad, neutral
                                 (or auto); how strongly (0 to 1); seconds to get there
@gaze twin player 0.2            the eyes look at someone, a mark, or ahead
@watch twin player 0.8 0.5      turn the head towards a person or a mark
@blink twin                      a blink
@break row 20.0                  the chain breaking (#229): hum_off, alarm, chain_falls,
                                 twin_runs, row, look_back, fog and end, each
                                 ending in seconds if it takes time. Only in
                                 the_break.tscn
@evening dusk                    the home island's evening light for this cutscene
                                 (a look's label, or dusk); it goes back to the
                                 errand's own light when the cutscene ends
@evening errand 3.5              hand the light back early: ease it over 3.5
                                 seconds to the step the errand is at. Unlike
                                 the evening itself, this can ease back to an
                                 earlier, paler step, so a dusk film can melt
                                 into the sunset the player starts in
set home_fish                    set a flag
? home_fish                      the next line only runs if this holds
- (Ask about the tide) -> tide   a reply the player can pick
-> END                           finish
```

| To do this | Do this |
|---|---|
| Add a mark (a place to stand) | In the scene add a **Marker3D**. In the **Groups** tab (beside Inspector and Signals), tick `marks`, or press **+** to add it. Its node name in lower case with underscores is the mark's name. People face along the marker's -Z; the two demo seats face each other, so select one to see which way that is |
| Add a route (for `@lead`) | In the scene add a **Path3D** and put it in the group `routes`, the same way. Its node name is the route's name. With it selected, use the **Add Point** tool at the top of the 3D view to click the way in order. The leader walks it from the first point, stops at the last facing the way the last stretch points (aim it at what they're bringing you to: Nell's door), and stays there until a cue sends them on. `NellsWay` in `home_waters.tscn` is one |
| Add a shot | Add a **Camera3D** and put it in the group `shots`, the same way. Its node name is the shot's name. Leave **Current** off |
| Frame a shot | Move your own view to the picture you want, select the camera, then the 3D view's **Perspective** button > **Align Transform with View**. Tick **Preview** (top left of the view) to check it. The camera's **Fov** in the Inspector is how wide the shot is, and the game uses it |
| A shot as a Marker3D | Older shots are Marker3Ds and still work. They have only a place and an angle (looking along -Z), no **Preview** and no **Fov** of their own |
| See every command | `scripts/cutscene/cue_list.gd` has one line of usage for each, near the top |
| Replay after an edit | F8 in the game (see "Free up F7 and F8"), or `run <file>` in the console |

- **The credit before the legend (#894)** is `scenes/prototype/intro/credit_stage.tscn`. Select **Clips** and open the clip `credit` to scrub it. The words are the `Words` label, their fade is the one track, and the length of the clip is how long the dark lasts.
- **The legend that opens the game (#851)** is `scenes/prototype/intro/legend_stage.tscn`. Select **Clips**, open the clip `legend` in the Animation panel and drag the playhead: the pictures move as they do in the game. A caption is a Label (`Words1` to `Words5`), and its fade is that Label's track. Each picture's sound is a block on its own audio track: drop another recording on it to replace it. The storyteller's five lines are the keys on the `View` method track (`tell(1)` to `tell(5)`): drag one to change when he starts. You hear him in the game, not while scrubbing. His recordings are on the players under `View/Voice`, and **Makes Room Db** on `View` is how far the picture's sound drops while he speaks. To change when a picture begins, change **Starts** on `View`, then move its caption's, its sound's and its line's keys to match. How the pictures themselves move is in `scripts/intro/legend.gd`. Scrubbing poses the pieces, so close the scene without saving if you were only looking.
- **The title's island is cut from home waters (#974).** Move a tree or change the sea in `home_waters.tscn` and the title follows. If you rename a part the title shows, or want a new one seen from there, add its name to the lists at the top of `scripts/intro/title_waters.gd`; a test names any that are missing. After New Game the First Voyage island is made behind the loading screen, and only then do the credit and the legend play, from their own two scenes, with the island resting until the last picture opens onto it (#1216). In the older opening (`legacy_opening`) they still play while its island is made, and the film goes on from `~ after_legend` in `opening_cinematic.dlg`: a new cue put before that section plays only when the film is started on its own.
- **The storm's island is home's own (#982).** `the_break.tscn` and `storm_break.tscn` hold the same `home_island.tscn` as home waters, so a change to the island shows in both. In the game the storm takes the stream, paths and walls home has already built, but only if every line is exactly the same in both scenes: change one in the storm scene alone and they're all built there as usual, and the dark before the storm is a little longer. How loud the sea is in that dark is `LAYERS` in `scripts/sound_bed/sea_across.gd`.
- **The player's name:** write `{name}` in any line or reply of a `.dlg` file, bubbles included. It can be up to 12 letters, so leave room, and don't rhyme or pun on it. Before anyone has been named (a beat started on its own) it says Robin. The checker lists a misspelt one. It isn't filled in for `@title` or `@wait_for` (the checker says so), nor in quests or the journal.
- **Buttons:** never write a button's name in a line. Write its action, as `{button:lock_on}`, and the player sees the button of whatever they are holding (`[LT]`, L2, ZL or Q). The actions are the ones in **Project > Project Settings > Input Map**, plus `back` (Esc or the right-hand button), `aim` (the chain launchers), `walk` and `look`. The checker reports one that doesn't exist. Like `{name}`, it is filled in for lines, replies and `@say` only.
- **Where a skip stops:** `@skip_to a_section` means a player who holds skip from here goes to that section and no further. They let go and hold again to skip the rest. The legend uses it so that skipping it still leaves the film.
- **If a command does nothing on the home island:** some commands have no handler there and are skipped without a word. The ones you might reach for are `@look`, `@read`, `@travel`, `@clear`, `@rain`, `@lightning`, `@muffle` and `@hush`. The other five belong to the sea and the title (`@grave`, `@leaping_fish`, `@title_drop`, `@who_are_you`, `@continue_voyage`).
- **`@break` works only in `the_break.tscn`** (the chain breaking, #229): it directs one scene, so the home island skips it. To direct that beat, press F3 and pick "Home: the chain breaks", edit `data/dialogue/the_break.dlg` (the order and the lantern's words) and the `Twin`, `TwinFrom` and `TwinTo` nodes in the scene, then F8 or F3 again. The oars are given by `@break row N`: N seconds is how long the sea takes to take the steering. It must never feel like you failed to catch the chain, so keep a gap between the chain being gone and the oars, and keep the line "It's not us. It's the sea." while they are still rowing.
- **`@quest` works only on the home island today.** The ship and the cove have no handler for it.
- **After a `@place player`, write `@shot behind`.** It puts the camera at the player's back, looking where they look. Without it the camera still faces the way it did before the move.
- **If `@shot` does nothing:** it only works while you're on foot, not in the boat.
- **If `@place twin` or `@anim twin` moves the wrong twin:** the island has two twins, one on the porch and one in the kitchen. The command takes whichever comes first.
- **If a mark or shot isn't found:** the node isn't in the group (a mark is a Marker3D; a shot is a Camera3D or Marker3D), or its name changed. The checker lists it.
- **The game uses only a shot camera's place, angle and Fov.** Its other settings (near, far, effects) stay yours in the editor.
- **Someone stays where the cutscene left them** until you write `@home <who>`.
- **A leader walks over the ground and over anything in the group `walkable`** (the mill bridge's deck), never more than a step up. Anything else in the way, a fence or a cart, they walk straight through: draw the route round it. They wait once you're 6 m behind and go on once you're within 3 m (the walker's **Lead Wait Distance** and **Lead Resume Distance**); you running on ahead doesn't stop them. Skipping a cutscene doesn't put a leader at the end of their route: you still follow them there.

### Faces: mood, gaze and blink

`@mood`, `@gaze` and `@blink` move a face next to the body's `@anim`: `@anim heron Sitting_Idle loop` then `@mood heron worried 0.6 0.4` and `@gaze heron player`. They work the same on a painted face and on a blend-shape face (a VRoid head), because both answer to one interface.

Use `@watch who target [amount] [seconds]` to turn the head. Use `@gaze` for the eyes. For example, after `@walk twin cine_stand`, try `@gaze twin player 0.2` and `@watch twin player 0.8 0.5`. The eyes reach the player first. The head follows over half a second, keeping some of the animated pose. Amount runs from 0 (the clip’s pose) to 1 (full turn within the rig’s limits). Defaults are 0.8 and 0.45 seconds. Use a mark at eye height to look out to sea.

Watching pauses an islander’s routine. Use `@home twin` to clear the turn and return the twin to their routine. A new walk or send clears the head pose too, so put the watch after the walk. The player’s pose clears on cutscene cleanup, including a skip.

- **The moods:** `smile`, `worried`, `angry`, `surprised`, `sad`, `neutral` (a held calm face) and `auto` (back to what the character is doing). The first number is how strongly, 0 to 1; the second is seconds to arrive. Leave both off for full strength at the face's own pace.
- **Gaze:** a person (`player`, a crewmate), a mark, or `ahead`. The eyes keep following a person who moves. `@face` still turns the body; the eyes only go so far, so use both for a big turn.
- **A face that lacks a mood** does the nearest thing, or nothing: a painted face has no `angry`, and `sad` is its `worried`. The game says so in its Output and the script goes on. The rehearsal room's report lists what each character can and can't do.
- **The lantern** has a body of his own: `@anim lantern Give` makes one of his moves (`Breathe_In`, `Give`, `Start`, `Hop`, `Sag`, `Nod`, `Settle`), and `@face lantern player` (or a mark) turns his eyes to somebody. Put the mark a little towards the camera and you keep both his eyes in the picture. `Breathe_In` and `Sag` hold until the next move.
- **They don't take a crewmate out of their routine**, as `@anim` does. The player's face is handed back when the cutscene ends.
- **The checker** catches a misspelt person, mark or mood. A character with no face at all (the lantern, a prop, a model without one) is a warning in the game.
- **In the Script panel:** **More…** > **Mood…**, **Look at…** and **Blink**. Click a mood chip to change the mood or choose how strongly.

### The rehearsal room

To judge a character's face before using it, run `tools/rehearsal/rehearse.sh <folder outside the repo> <character> [<character>...]` (Git Bash; the characters are the names in `data/characters/`, for example `kid_boy` or `boy_tucked`). It plays one fixed sequence on each character, under the same three lights: idle, walk, every mood, a half smile, a blink, looking left, right, up and down, the mouth shapes, and a change from smile to sad. It saves every picture, a `rehearsal_<name>.txt` saying what the face did or couldn't, and `strip_<name>.png`, all the frames in order. Add `-- --view=talk` (or `play`) for the conversation or gameplay distance, `--every=<n>` for the frames between pictures, `--steps=idle,mood_smile` for some steps only. It needs the art, and runs out of sight (`QUIET=0` in front of the command shows the window). The older `scenes/tools/character_compare.tscn` options (`--shots`, `--faces`, `--looks` and so on) work as before.

### Working on a film while it runs

A film can be worked on in one running game: play a shot again, jump to another, hold and step it, and move a shot's camera, without loading anything again. There are no buttons for this yet: Claude drives it, with `tools/live/live.py`, and you watch the window. F7 and F8 work as before.

Start a game and leave it running (a terminal of its own, or in the background):

```powershell
py tools/live/live.py run --show --sound --moment new_game_film
```

`--show` puts the game's window on your screen: without it the game runs out of sight. It opens the game on that moment (leave `--moment` off to start at the title) and waits to be asked. From anywhere else in the same folder:

```powershell
py tools/live/live.py ready
```

```powershell
py tools/live/live.py send 'jump_shot {\"section\": \"together\"}'
```

```powershell
py tools/live/live.py send quit
```

- **`send` takes one command or several** and prints each answer, waiting for it, so the next command can follow at once. It stops at the first the game refuses (exit code 1) or doesn't answer (2). PowerShell needs each `"` inside a command written `\"`, as above; Git Bash doesn't: `send 'jump_shot {"section": "together"}' 'transport {"paused": true}'`.
- **It closes itself** after 30 minutes with no command (`--idle`).
- **One game at a time** for a folder. Another worktree's needs its own `--port`.
- **Before judging how anything looks, check the art is here.** `py tools/art/art.py check` answers `VISUAL WORK: ready`, `PARTLY READY` or `NOT READY`. Without the real art, people and props quietly fall back to coloured blocks, and nothing on screen says so -- a look judged there is judged on the wrong thing. `py tools/art/art.py link` brings it in from the main checkout in a couple of seconds as hardlinks: it costs almost no disc, and deleting your worktree can never harm the original.
- **But changing a linked file DOES change the original.** A hardlink is not a copy: it is one piece of art under two names, and the other name is the main checkout's, which is backed up to the private art repo. Saving over a linked file from Godot, or from anything else, writes straight through to it. Before you change anything under `assets/third_party/`, run `py tools/art/art.py unshare <file or folder>`, which gives this worktree its own copy of just those files first. Making a *new* file there is always safe; it is changing an existing one that reaches through. `run` prints the same verdict as it starts.
- **A recording turns the pages itself.** A spoken line waits for a reader, and a recording has none, so `tools/live/cut.py` leaves each line up for a couple of seconds and turns it, then says how many it turned. The pace of the words in the film is yours to judge in the game, not from one of these recordings.
- **A question on the way needs an answer.** To find a shot, the tool plays the film through from its start, and it stops at a question with more than one reply, because it cannot answer for the player. Everything after that question is then out of reach. Add `"choices": [0]` to say which reply to take (`0` is the first), one number for each question on the way. The refusal names the section the question is in, so you can tell that from a shot the film never reaches at all.
- **A picture you cannot trust says so.** `picture` answers with a `warning` when the frame is nearly all one colour or nearly black -- a camera inside a wall, or a shot that has not drawn yet. No `warning` means the frame is worth looking at.
- **A stuck game.** `py tools/live/live.py status` lists what this folder started -- the runner, the driver and the game itself -- with the last lines of its log. `py tools/live/live.py release` stops those three and nothing else, so another session's game is never touched. Don't go hunting for Godot processes to end by hand: you will find somebody else's.

The commands:

```
start {"moment": "new_game_film"}            the film as a New Game plays it, if it isn't up
jump_shot {"section": "our_protagonist"}     straight there, music and ship with it
jump_shot {"section": "dinner_bell", "choices": [0]}
                                             ...past a question, giving that reply
jump_shot {"section": "together", "loop": true}
replay_shot                                  the shot playing, from its start
transport {"paused": true}                   hold it
transport {"step": 30}                       on half a second, and hold
camera {"shot": "twin_seat_wide", "fov": 40} move a camera; "position" and "rotation" too
camera {"shot": "twin_seat_wide", "reset": true}   as its file has it ({"reset": true}: every shot)
save {"shot": "twin_seat_wide"}              write that shot's camera changes into its scene file
talk {"script": "bell_ringer"}               show a conversation (see below)
picture {"path": "C:/tmp/shot.png"}
measure {"node": "SideJobs/CrabPots/Pot1"}     where it is, what is under it, its reach areas
measure {"node": "a", "to": "b"}             how far apart, and whether they overlap
measure {"from": [37.2, 6.0, 4.4]}           what is at a place: the nearest walls and meshes
measure {"from": [...], "ignore": "Rope"}    the same, leaving out one thing and its parts
sightline {"from": [37, 4.2, 18.5], "at": [26, 9.8, 27.6]}
                                             how much of someone standing there is seen from there:
                                             four heights up the body, and what blocks the lowest
sightline {"shot": "hill_call", "at": [...]}  the same, seen from a shot's camera
sightline {"around": [...], "span": 4}       sweep the ground around a spot, worst places first
sightline {"at": [...], "ignore": "Nell"}    leave whoever stands there out, so she isn't her own wall
storm {"night": 1, "rain": 0.9, "fog": 0.5, "seconds": 10}
                                             the home island's night, rain and fog (any of them),
                                             eased over so many seconds; {} only asks where they are
storm {"beacon": "out", "seconds": 20}       the beacon dies and all three come on; "lit" relights it
storm {"soaked": 1}                          drench everyone at once (0 dries them); anywhere, storm or not
look {"player": 1.3, "side": 0.5, "fov": 32} a camera of your own, in front of the player's face:
                                             metres away, how far to their side, and "height"
look {"from": [x, y, z], "at": [x, y, z]}    the same camera, anywhere; {"off": true} gives the view back
restart                                      load the scene afresh, from its saved files
reload_scripts ["res://scripts/x.gd"]        swap a changed script into the running game
relaunch                                     close the game and start it again
quit
```

- **The storm's fog front** is tuned on the `IslandStorm` node in home waters: **Front From** and **Front To** (how far from the beacon the wall stands at fog 0 and at fog 1), **Drown Depth** (how many metres behind the wall a lamp takes to go out) and, on `EveningLight`, **Halo Bloom** (how much a lamp's halo swells in the fog before it fades). Try them with `storm {"fog": 0.5}` and `restart`.
- **The fog closing over the island** is the same node's **Bank Density** and **Bank Floor** (the volumetric bank that rolls in behind the wall, `shaders/storm_fog.gdshader`), **Closed Volume Fog** and **Closed Fog Reach** (how thick the fog is round you once it has closed, and how far that thick fog reaches), **Closed Shell Reach** (how far off the murk ends: nothing beyond it shows, not even the horizon), **Night Fog Colour** and **Spirit Fog Glow** (how strongly the lantern spirit's light glows in it). The low mist in the lanes and over the shore water is its **FogCards** child (**Card Width**, **Card Height**, **Thicken**, **Night Glow**). As the rain comes on, the wind rises to **Storm Wind** (1 is the usual breeze, 3 a gale), and the rain slants at **Storm Rain Slant** metres a second: everything that blows (grass, trees, cloth, hair, the rain) whips the same way. Try them with `storm {"beacon": "out", "seconds": 90}` and play.
- **The puddles** on the home island's lanes are the `Puddles` node under `IslandStorm`. They are built as the island loads, near the lamps, on gentle stretches of the walked paths and never under a roof. **Count**, **Spacing**, **Reach** (how far from a lamp), **Size**, **Steepest** and **Seed Value** choose where they go; **Fill Seconds** and **Drain Seconds** set how fast they fill in the rain and dry after it. The lanes' earth darkens and shines with them, **Lane Margin** metres past each walkway, wet well before the puddles fill (`shaders/wet_ground.gdshader`). The look (how dark, how glossy, the lamps' streaks, the rings) is in `shaders/puddle.gdshader`. Try them with `storm {"night": 1, "rain": 1}`, then `transport {"step": 1800}` while they fill. You see them only when you play.
- **Work from "Home: the New Game film".** The older "opening cinematic (draft)" beat stands you ashore first, and shows different ships and a stray call from your twin.
- **What picks up a saved change**, cheapest first:

  | You changed | Send |
  |---|---|
  | the `.dlg` (lines, `@wait`, `@sync`) | `jump_shot` or `replay_shot` |
  | a prop's place | `prop`, then `save` (half a second a move, 1 to 4 to save) |
  | a scene, a clip in it, a `.tres` or shader the scene uses, or a shader include | `restart` (6 to 11 seconds in the home scene) |
  | in a script: a function (changed or new), a constant, a signal's arguments, a base script's function | `reload_scripts` with its path. It takes effect at once, on what's already there too |
  | in a script: a new variable or starting value, or `_ready`, `_init`, `_enter_tree` | `reload_scripts`, then `restart` for objects in the scene, `relaunch` for autoloads and what they made. Until then a new variable is empty and nothing has rerun: the tool says so |
  | a script that doesn't compile | nothing is sent, and the tool says so |
  | a file the game finds by its name (a music track, a moment) | `restart` |
  | art (a picture, model, sound or font) | import it (open the editor, or run Godot with `--headless --import`), then `restart` |
  | project settings | `relaunch` |

  **Read `restart`'s answer.** It comes when the film is up again, its first shot on screen, 6 to 11 seconds after you ask on the machine it was timed on, and `live.gd` sends nothing more until it has: you needn't guess a `wait`. `restarted: true` only says the scene changed. `refreshed: true` says more: the scene and what it uses, the conversations, and every other loaded file changed since launch (resources, scenes, shaders, art) were read again, and no script has changed. If it's false, `stale_files` names what couldn't be read (half-saved, missing, a broken shader, art not yet imported) and `stale_scripts` the scripts changed since launch. That includes any you have swapped in, as a swap may not reach every object: only a `relaunch` clears them.

  **What was tried:** a resource (`.tres`, with what's inside it), a texture, a model, an `.ogg` and a `.wav` take their new contents even where something already holds them. A scene (`.tscn`) read this way changes only what is made from it afterwards: `restart` remakes the film's, but what an autoload made stays until `relaunch`.

  **Not checked, so `refreshed: true` says nothing about them:** project settings (`restart` doesn't read them), text files the game's code reads for itself (the story registry), values code copied out of a file, a sound already playing, and a file added since launch to a folder something has already listed. Fonts, `.mp3`, clips in their own files and terrain data weren't tried. Shader errors only show in a game with a window. An import setting edited by hand in a `.import` file does nothing until you import: `restart` can't tell you've forgotten.

  **Ignore these:** Godot prints `Unknown character '#'` and `Attempted to free invalid ID` as it reads a changed shader include. They are false; go by `refreshed`.

  `restart` lists scripts saved since launch under `stale_scripts`, including any you have swapped in.

- **A camera change is only in the running game until you `save` it.** On a camera a clip moves, the whole move shifts with it, so it goes on moving. A clip that turns a camera with a 3D rotation track can't be shifted: the turn is refused, and said so. `position` is where the camera is when the line arrives: send it while held, or before the move starts, to know what you're setting. The window's title and the answers (`edited`) name every shot that differs from its file, until you save it, reset it or `restart`.
- **`save`** adds your changes to that shot's `transform` and `fov` lines and to the keys of the clips that move it, and touches no other line. It writes nothing, and says why, if those values are no longer the ones the game read: `restart`, then make the change again. Then `restart` to see the saved file, and check the lines with `git diff`. It won't save a clip that isn't a value track written inside a scene or resource. It reads the files back and compares them with what you were looking at, and undoes the write if they differ.
- **To take back a change you saved,** set the old values and `save` again. That touches the same lines only, where `git checkout` of the scene would also throw away anyone else's edits in it.
- **Close the scene in the editor before you `save`,** or answer **Reload from disk** when Godot asks. If the editor saves its old copy, your change is gone.
- **Saves are safe.** Starting a moment, replaying, jumping, holding or moving a camera moves the run onto a copy of your voyages, taken just then (the output says so): from there on your own `voyage_1.save` to `voyage_3.save` aren't written. A run you only play saves as usual.

**Moving a prop.** Say where it is in the picture, nudge it, look, save:

```
prop {"at": [0.62, 0.37]}                      what's there: [across, down], 0 to 1 from the top left
prop {"node": "Island/Lamps/Lamp2", "by": [-0.8, 0, 0], "turn": 25}
prop {"node": "Island/Lamps/Lamp2", "scale": 1.1}
prop {"node": "Island/Lamps/Lamp2", "reset": true}
save {"node": "Island/Lamps/Lamp2"}            writes its transform line, and nothing else
```

- `by` is in metres along the axes of whatever holds the prop, not the picture's: try a small one and look.
- `at` names the outermost thing there (`node`) and any parts of it that move on their own (`or`). Grass, spray and anything over 15 m aren't offered.
- **The game shows what a restart would.** A prop that's dropped to the ground (`"snapped": true`) drops again after each move. One that a clip moves, or that a script or a scene around it has placed (the rowboat), is refused and says why. A script that only moves it later can't be told: `restart` and look.
- **A prop inside a scene used many times** moves in every copy, as it will once saved: `places` says how many, `file` which scene.
- **Only the prop moves.** Seats, walk marks and cameras placed around it stay where they are: move a bench and whoever sits on it doesn't follow.
- **Walk marks move the same way**, by name (`prop {"node": "CinematicMarks/cine_stand", "by": [0, 0, 1]}`): `jump_shot` then shows the staging, and `save` keeps it. `at` can't find them, as they draw nothing.
- **Not for light or fog.** Change the file and `restart` (about 15 seconds to a picture). At dusk, as the film is, the fog is `fog_density` in `data/art/environments/home_dusk.tres` and the sun is the `Sun` node in `home_waters.tscn`.

**Working on a conversation.** `talk` plays any conversation in the scene you're in, without reloading it and **without it counting**, and answers each step with the line and who says it, or the replies on offer:

```
talk {"script": "bell_ringer"}                        from the start; you're stood beside them
talk {}                                               the next line
talk {"choose": 2}                                    take the second reply
talk {"script": "bell_ringer", "section": "ask"}      straight to a branch
talk {"script": "bell_ringer", "flags": {"find_carving": 1}}   as if that had happened
replay                                                again, after saving the .dlg
```

- **Nothing comes of it.** It runs on a copy of the story: no flag is set, no quest moves, nothing is given or paid, it isn't counted as heard, and nothing waiting for the talk to end is told. `sets` in the reply says which flags it would have set, and `skipped_cues` what it held back.
- **`replay` of a talk that's over** shows it from the flags it began with, so a first meeting is still a first meeting. Replayed part-way through a real talk (F8), it starts over and still counts, once.
- **A branch starts where you say**, so anything earlier lines would have set isn't set: add it under `flags`.
- **If the real story moves anyway** (standing you somewhere can set off whatever waits there), the reply lists it under `changed_for_real`.
- **The scene isn't put back.** People a preview walked somewhere stay there, and you stay where it stood you: `restart` when that matters.
- **Films aren't talks.** Use `jump_shot` or `replay_shot` for those.
- **A file with mistakes** in it is named under `errors` in the reply, with the version before playing.

**Watching a cut.** A picture can't show a cut or a camera move. This records the last seconds of a shot and the start of the next, with sound, to an `.avi` you can play on repeat (about a minute):

```powershell
py tools/live/cut.py island_wide --out C:/tmp/cut.avi
```

`--before` and `--after` set the seconds either side. `--player girl` films it with the sister as you (it is the brother if you leave it out). `--camera tries.txt` tries camera changes first, one set of `camera` values to a line. It reads your saved files each time.

What a jump doesn't put back exactly:

- While held, a jump runs the scene for a third of a second to take up its new poses, then holds again. So it lands that far into the shot.
- Waves, wind, clouds, grass, hanging lanterns, birds and blinks are wherever they happen to be, as they are each time you play the game. So boats ride a different part of the swell. Someone who has walked may be at a different point of their standing loop.
- After a jump backwards, something a later shot moved (the bell's striker, say) stays where it was left until that shot comes round again.
- Once the film has ended and you're walking, a jump is refused: `restart` first.
- The music, far ships and balloons are placed by adding up the script's `@wait`s and `@sync`s. That is right just after a `@sync`, and behind play after anything that holds the script without saying how long: a walk, a line waiting to be read. Past the last `@sync` (from `bench` on, in the opening film) it is behind by all of those; the jump's answer lists them under `untimed`.
- A jump goes to the start of a section, not to a time within one.

### Music and sound

Music has its own player that is always on, so it works in every scene and carries on from a cutscene into play until a cue changes it.

| To do this | Write this |
|---|---|
| Start a track (whatever was on goes in half a second) | `@music sunset_sit` or `@music sunset_sit 3.0` (seconds to fade in; 0 is at once) |
| Change from one track to another, overlapping | `@music crossfade sunset_sit 4.0` |
| Silence | `@music stop` or `@music stop 4.0` (seconds to fade out) |
| A one-off sound | `@sound bell` |

- **Without a number** a start takes 1 second, a crossfade 2 and a stop 2. The script doesn't wait for the music: add `@wait` if it should.
- **Naming the track that's already on does nothing.** It never starts again from the top.
- **Make a track:** right-click `data/audio/music` > **Create New** > **Resource...** > **MusicTrack**. The file name is what the script says (`my_tune.tres` is `@music my_tune`). In the Inspector set **Title**, **Recording** (pick the sound file), **Loop** and **Volume Db**.
- **Duck under dialogue:** tick **Duck Under Dialogue** on a track and it drops by **Duck Db** while words are on screen.
- **Make a sound:** the same, in `data/audio/sounds`, choosing **SoundClip**. A scene's own `SoundCues` sound of the same name still wins there.
- **Third-party recordings** must be written as their full `res://assets/third_party/...` path, which picking the file in the Inspector does.
- **F8 (replay)** puts back whatever was on when that part last began, then runs its cues again (an ordinary talk that's over is replayed without counting: see "Working on a conversation"). **F7 (restart a beat)** fades the music out, and the beat's own cues start it again. A new game does the same. **Carrying on a saved voyage** doesn't: what the title asked for goes on into the day.
- **If you hear nothing:** the checker lists a misspelt name. A third-party recording that isn't on this machine is silent without complaint.

**On a Timeline**

The quick way: in the **Audio** tab, pick the music or sound, choose the timeline under **Or on a timeline**, put the playhead where it should happen and press **Add to the timeline**, or **Stop the music there**. It adds the node and the key for you (the [Audio guide](workspace/guide/audio.md) says more).

By hand, or to see what it made:

1. In the scene, right-click the root node > **Add Child Node**, and add **TimelineAudio** (one is enough for a scene).
2. Select the **AnimationPlayer**. In the **Animation** panel press **+** (left of the time ruler) > **Call Method Track…**, pick **TimelineAudio** and press **OK**.
3. Right-click the new track where the music should change > **Insert Key…**, and choose the call: it's one of the first four in the list.
4. Click the key. In the **Inspector** open **Args**, then **0**, and type the name in **Value**. The usual fade is already filled in, under **1**.

| Call | Args, from **0** | Does |
|---|---|---|
| `play_music` | track name, seconds to fade in | as `@music sunset_sit 2.0` |
| `crossfade_music` | track name, seconds | as `@music crossfade` |
| `stop_music` | seconds | as `@music stop` |
| `play_sound` | sound name | plays a sound from `data/audio/sounds` once. A third-party recording goes on a Timeline this way, so the scene never holds the file |

- **Nothing sounds while you scrub:** these calls happen only in the game.
- **Skipping the cutscene** leaves the music as the Timeline would have ended it, at once (a `@music` line further on still wins), and plays no sounds.
- **Use a clip that plays once.** A looping clip does its music again every pass, over whatever a `@music` line has asked for since; skipping one that's already going round leaves the music as it is.
- **The checker** reports a track or sound name that's empty or isn't there.

## Quests

A quest is a file in `data/quests/`. `home_errand.tres` is the working example.

**What the boat waits for (#460, #465).** In the Quest panel, a quest has a **The boat waits for this** tick box. On the home island the boat takes you once every stage of every ticked quest is done (Supper, the chain and Before the Bells). Add, reorder or delete stages and the boat follows, with no code. The game prints an error at start, and the tests fail, if no quest is ticked (the boat is then open), or a ticked quest has a stage with no `done_when` or one that only boarding can meet (that stage is skipped, so it never locks the boat).

**When the bells ring** is the **Starts when** of `home_before_bells`.

**Priority** decides who gets the lantern when two quests want it: the higher number. A quest whose current stage has no **Hint Target** gets neither lean nor nudge, so the next one down takes over.

| Field | What it's for |
|---|---|
| **ID** | Must match the file name |
| **Stages** | The objectives, in order. The current one is the first not done |
| Stage **Title** | What you call the stage in the editor. The player never sees it |
| Stage **Objective** | What the slip at the side of the screen says while this is the current stage, on the home island's main quests. One short sentence: about 50 letters is three lines. The quest's **Title** is written above it |
| Stage **Done When** | A flag, or several joined by `and` (see the table below). Empty means never done by itself |
| Stage **Hint Target** | Where the lantern leans: a person's id (`fisherman`) or a mark's name |
| Stage **On Done** | What happens then: give an item, set a flag, play a section, have the lantern speak |
| Stage **Nudge** | What the lantern says if you dawdle: a moment in the quest's **Remarks** file. In a quest the boat waits for, he also says it (the first line under that moment) when you try the boat too soon |

A stage can wait for more than your own flags:

| To wait for | Write |
|---|---|
| A conversation finished | `talked.workshop` (the file's name) |
| One section of it heard | `talked.workshop.again` |
| Something on the toolbar | `holds.herbs` (a file's name in `data/items`) |
| Walking into a box | the **Done** flag of a trigger |
| Pressing E on something | the **Done** flag of an interaction point, or choose the point in the [Quest panel](workspace/guide/quests.md), which needs no flag |

- **Easier:** the [Quest panel](workspace/guide/quests.md) makes and edits all of this from lists, without typing names.
- **Start one** with `@quest start <id>` in a `.dlg`, or by filling in **Starts When**.
- **Move it on** by setting the flag a stage waits for: `set <flag>` in a `.dlg`, or a trigger's **Done**.
- **Add a flag** to `data/story/registry.txt` before you use it. Flags start with `home_`, `ship_` or `cove_`.
- **Jump while testing:** `quest set <quest> <stage>` in the console. It gives no rewards.
- **An optional side route that outranks the main quest**: give its first stage **no Hint Target**, so the lantern only leans along it once you have walked its start (a trigger sets that stage's flag); then give each later stage a target. To let the player drop out of it, add a trigger where the routes meet that sets `quest.<id>.done` (conditions have no `or`, so a skip is done like this); the lantern goes back to the other quest.
- **A quest's lines file** (**Remarks**) must be listed in `DialogueLibrary.REMARK_FILES` (a script constant) until the editor can list it: ask Claude.
- **A beat starts quests quietly.** Flags set by a beat run no actions, so nothing is given twice.
- **If the lantern doesn't lean:** the hint target must be a person or mark in this scene, and the scene needs a `QuestGuide` node switched on. On the home island that happens while you're on foot in the errand. The checker catches a misspelt target, not a target in the wrong scene.

## Triggers and people

Drag these from `scenes/story/` into a scene and fill in the Inspector. A yellow triangle beside a node tells you what's wrong with it.

| Prefab | What it does | Fields |
|---|---|---|
| `story_trigger.tscn` | Goes off when you walk into its box | **Cutscene** and **Section** to play; **Done**, a flag to set; **Requires**, a condition; **Repeat** |
| `interaction_point.tscn` | "Press E here": a crate to look in, a thing to ring | **Prompt**; **Cutscene** and **Section** to play; **Done**, a flag to set; **Actions** (give an item, set a flag, play a section, the lantern says); **Requires**; **Repeat**; **Reach Size** |
| `speech_spot.tscn` | Someone says a line when you come near | **Who**, **Line** (or **File** and **Section**), **Radius**, **Only If**, **Once**, **Cooldown Seconds** |
| `activity_spot.tscn` | A place where someone does something | **Activity** (a tag, such as `sit`), **Animation** |
| `npc.tscn` | A person who follows a schedule | Add `ScheduleRow` nodes under its `Schedule`: **When**, **Window**, **Activity**. The last row that matches wins |

- **An interaction point** goes where the thing is: drag it onto the thing in the scene tree, and it sits where the thing does. The orange box is where the player's reach must be; make **Reach Size** bigger than the thing it sits on. Its **Done** flag is set as it is used, and it also remembers being used (`once.<its id>`, which the [Quest panel](workspace/guide/quests.md) waits for when you choose the point), even when it repeats. So a stage waiting for either finishes as the conversation starts. To finish when the talk ends, have the stage wait for `talked.<file>.<section>` instead.
- **ID** fills itself in. If you copy a node with Ctrl+D, both show a triangle; clear the copy's **ID** and it gets a new one.
- **To resize a trigger's box:** right-click the trigger > **Editable Children**, select `Shape`, click its shape in the Inspector and choose **Make Unique**, then drag the handles. Without Make Unique every trigger changes size together.
- **If a speech spot stays silent:** the person in **Who** isn't in this scene, or is busy. Nothing warns you.
- **Islanders on the home island** walk a round, not a schedule (next section).
- **An islander can wear an approved character (#421).** Instance `scenes/prototype/people/islander_cast.tscn` instead of `islander.tscn`, select its `Model/Character` node and drop the character's cast file (`data/characters/cast/<name>.tres`) into **Parts Override**. It then blinks, looks about and takes `@mood`, `@gaze` and `@blink`. Its idle, talk and errand animations are the clips listed in the cast file (`Whole Clips`), named in the islander's Animator and Routine as before; without the art the greybox shows. The fisherman and the bell ringer are set up this way; the gardener still uses her Meshy model.

### An islander's round (#885)

Most islanders go round a list of places, doing something at each, then home, then round again. The places are markers you can drag. (Dot and Otis have their hoop, and Tom keeps his stall.)

1. Open `scenes/prototype/intro/home_neighbours.tscn` and expand **FernRound**. (**KitRound**, **MayRound**, **AdaRound**, **LenRound**, **MaraRound**, **AshRound**, **TessRound** and Sol's are beside it. **BeaRound** and **IvoRound** are in `home_islanders.tscn`.)
2. Click **WaterParsley** and drag it along the bed. That is where Fern stands; the marker's -Z is the way Fern faces.
3. In the Inspector: **Animation** is what they do there (a clip in their cast file), **Seconds** is how long they stay (between the two numbers), **When** is a story condition that opens the place.
4. To add a place, copy one with Ctrl+D and drag it. The order in the scene tree is the order they go in.
5. **Takes** and **Puts Down** are things they use, such as the watering can. A thing goes back to where it stands in the scene, so whatever a place takes, a later place (or the same one) must put down. **Needs** names what they must already be holding to go there, so nobody waters with empty hands. **Puts At** is a marker to put it down on instead, and it stays there: Tess's basket goes to the end of the beans and back. Stand them close: the handle must be within about 0.7 m of the marker, or the hand can't get to it and the thing floats the rest of the way (a test checks). They turn to it by themselves, then stoop to something low, bend to a table top or lean in to something at chest height.
6. **Steadying hand** closes a hand on something fixed while they stay: drag a marker onto it (green arrow along it towards the thumb, blue out of the palm) and set **Steadies** to that marker. Ivo's bell rope is the example. **Hurries** has them run there, as Ash does.
7. On a thing itself: **Shoulder** is a marker for the part that lies on the shoulder when it's carried (Len's post), and **Walks Upright** has it held upright in one hand on the way (the brooms).
8. **The evening:** a place with `not home_work_done` in **When** is for the working day, and one with `home_work_done` is for after supper (or the sundown bells, on the older route). Leave the place that puts a thing down open always, so whoever is mid-job can still put it back. Tick **Company** and they chat with anybody standing within 2.6 m who faces them: a gesture every few seconds, and now and then a line from `data/dialogue/home_company.dlg`. Try it: drag **SolRound/WithBea** a step closer to Bea, then press F3 in the game and start from *Home: after supper*.

- **Footpaths:** `TerracePaths`, `PorchPaths`, `RidgePaths` and `BeanPaths` in `home_islanders.tscn` hold the points they walk between. **Links** on a point names the points next to it. Keep the ground between two linked points clear.
- **Hellos** come from the `Greetings` node beside it: **Near** is how close, **Pair Cooldown** how long before the same two greet again. The lines are in `data/dialogue/home_greetings.dlg`.
- They won't walk off while you stand beside them, and a place somebody else is standing at, or within 0.8 m of, is passed over. So keep two people's places further apart than that if both should be there at once.

### Somebody's whole day (First Voyage)

In First Voyage everybody follows a timetable, and it is all in one scene.

1. Open `scenes/prototype/first_voyage/days/village_day.tscn` and expand **Bea**. Under her are the parts of her day, in order.
2. Click **QuayWalk**. **From** is when she sets off (`17:30`), and the marker is where she goes: its -Z is the way she faces. Change **From** to `17:00`.
3. **Work**, **Company** and **Indoors** say what kind of time it is, **Clip** is what she does standing there, and **Round Path** is the round she goes on (see "An islander's round").
4. To see it, open `scenes/prototype/first_voyage/island.tscn`, press **F6**, and press **Page Down** to go on an hour at a time.
5. **Rest** has the places to sleep and wait, and the hut's porch light. Move those with the hut.
6. **Doors** are where people come and go. **House** is the building the doorway is cut into while the door is open, **Opening** its size, **Steps** the way down from the sill (how far out, how far up; the last is on the ground), and **Proud** how far in front of the wall the room is drawn, to hide what sticks out of the painted door.
7. **Links** are ways that aren't painted paths. **Links** on each names the next.

**When a sound is heard** is a curve too: open `scenes/audio/warm_shore_sound.tscn`, click `Hours` under any sound and drag the points of **Through The Day** (`docs/soundscape.md`, "The warm shore").

A walk across the island takes one to two hours of the clock, so leave room. A yellow triangle on a person says their day is out of order. The scene has no island under it: to see where a marker is, add it to a copy of `home.tscn` for a moment, and don't save that.

**In a building you can walk into.** The harbour garrison (`watch_day.tscn`, inside the same scene) are placed by name and not by dragging: **Mark** on a part of the day, or on a stop under it, is a marker under `Marks` in the watch house. Move the marker in the house and they follow. **Lies On** is the mark on a mattress, for a part of the day spent in bed. Leave **Post** on for the three watches: nobody leaves a post until somebody has come to take over.

**What's in their hands.** A spoon, a quill, a crate or a net comes with the clip: **Clip** (or a stop's **Animation**) is all you set. Which thing, which hand and when are in `data/characters/props/`, one file for each person, made with the clips by `tools/anim/watch_things.tscn`. A bunk's blanket is the same: give a part of the day a **Lies On** and it turns back and is drawn up by itself.

**Something two people share.** Under `WatchDay/Meetings`, each `DayMeeting` is two names, a stretch of the day and what they talk about.

1. Duplicate one (Ctrl+D) and give it a name.
2. Set **One** and **Other** to two people's names in the timetable, and **From** and **Until** to a time when the day already has them in the same place. It doesn't walk anybody anywhere.
3. In `data/dialogue/watch_meetings.dlg` write at least three remarks for it, with a new word after `on`: `~ hats_1 [on hats] [cooldown 4320]`. The cooldown is in minutes by the clock, so that is three days. Both people have to speak in each.
4. Put that word in **Moments**. Two words are two parts, with **Seconds** of doing something together in between.
5. Run First Voyage and press Page Down until it is time.

## Shops

A shop is a file, like a quest: it lists what is for sale. A **counter** in a scene is where the player buys it. **Every shop shows its real goods in 3D (#843):** the view moves to the counter, and the player picks a thing up, reads about it, and buys it or puts it back. There is no list window. Nothing here needs code.

1. **Make the shop:** in the FileSystem dock, right-click `data/shops` > **New Resource** > **Shop**, save it as `bakery.tres`, and set its **Id** to `bakery` (the file's name).
2. **Fill it in:** set a **Title**, and add rows to **Stock**. Each row is a **Shop Stock**: the **Item** (the name of a file in `data/items`, `loaf`), its **Price** in coins, **Stock Count** (-1 sells without end, otherwise how many ever), **Requires** (a flag that must hold before the row shows, `home_spice_seen`) and **On Bought** (what buying one does: the same Set Flag, Give Item and Lantern Says actions a quest stage uses). **Greeting** is an optional conversation, played once on the first visit.
3. **Put the counter in a scene:** drag `scenes/story/shop_counter.tscn` in, move it to where the customer stands, and set its **Shop** to your file. Set **Shopfront** to the node your counter and shelves are under. `scenes/prototype/shops/home_shops.tscn` is a whole example.
4. **Put the goods out:** under the shopfront, add a node, choose **ShopGood**, and type its **Item** (`loaf`). The real model appears: put it where the shop keeps it. Add one for each the shop has to sell (three herrings, three goods); one is enough if the stock never runs out. **Held Turn** turns it in the player's hand, **Held Tilt** tips its top towards them, and **Held Size** makes it smaller there (a chunky tin fills the screen at 1). To show something other than the item's own model, give the good a child of its own, as Tom's fish have.
5. **Choose the customer's view:** right-click the counter > **Editable Children**, select `View`, and tick **Preview** in the viewport. Move it until all the goods and the shopkeeper's face fit.
6. **Let the shop buy things too:** add rows to the shop's **Wants**. Each is a **Shop Want**: the **Item**, what the shop **Pays** for one, and an optional **Requires**. Then add a ShopGood for it on a clear part of the counter with **From Player** on. It is there only while the player is carrying one, and picking it up offers to sell it. To stop them selling something they still need, set **Keep** (how many they hold on to) and **Keep While** (a condition, `not home_supper_cut`). For something they can come by for nothing, tick **Only Its Own** (never more than the shop sold them: Tom's herring) or set **Most** (how many it will ever buy: Tom's one mackerel), or it is coins for ever.
   **Something worn, not carried (#849):** tick **Worn** on its Stock row. Buying it then puts nothing on the toolbar, so **On Bought** must set the flag that shows it on the player. The lamp is the example: its row sets `home_lamp`, and `BeltLamp` in `player.tscn` appears. To move the lamp on the hip, open `scenes/prototype/player.tscn`, select `Model/BeltLamp` and change **At Hip**. Known limit: you see it in place only while the game runs, because the character is dressed then.
   **Carried in both arms:** tick **Both Hands** on an item in `data/items` and the player holds it out in front instead of on one palm. No item has it ticked at the moment.
   **Something the shopkeeper hands over (#862):** set **Errand** to a conversation and add a condition to **Errand When** (`home_family_supper and not home_supper_herring`; if there are several, any one is enough). Going to the counter then plays the conversation instead of opening the shop, and the next visit opens it as usual. Tick **Errand Opens** and the counter opens straight after it, as Jo's does. The conversation must set the flag that ends the condition, or it plays every time. Tom's counter stays shut until his pots are in, because his condition holds until then. Setting `shop.<shop>.<item>` also takes one off the counter. Jo's `nells_spice` in `home_shops.dlg` is the example of an errand.
   **Never stuck for want of coins (#1063):** set **Short While** on a Stock row to a condition (`home_lamp_errand and not home_lamp`). While it holds, somebody short buys it for whatever they have, even nothing.
   **Bought for somebody else (#908):** set **Put By While** on a Stock row (`not home_supper_herring`) and **Put By Words** ("Put by for Nell's stew."). While that holds, what's bought isn't handed over, so it can't be lost; **On Bought** ticks it off. Jo's spice is the example.
   **A tin with helpings in it (#908):** on the item, set **Helping** (what is thrown from it) and **Helpings** (how many). Strong bait is the example.
   **How it throws (#1142):** an item with **Throwable** ticked needs a **Throw Weight** (Light, Medium, Heavy) and a **Landing** (Limp, Round, Soft, Leafy, Hard); a test fails without both. To change what a weight or a landing does (wind-up, speed, bounce, roll, air drag) or how the camera's tilt shapes the arc, open `data/throwing.tres` in the Inspector and press F6 on the test beach. A tin throws its **Helping**, so it is the helping's two that count.
7. **Look for a yellow triangle on the counter.** It names anything the shop trades in that has no place, any good the shop doesn't trade in, and any item with no 3D model.
8. **Try it:** open `scenes/prototype/shops/shop_playground.tscn` and press F6, walk to the counter and press Interact (right-click); a spot to the right gives you 4 Tideglass to spend. In the real game it comes from the side jobs.
9. **Run the checker:** it reads every file in `data/shops` and lists a wrong id, an item with no file or no 3D model, a price under 1, a condition it can't read, or a flag that isn't in the registry. The tests check every counter in every scene.

What has been sold is kept in the flags `shop.<shop>.<item>`, which places stand empty in `shop.<shop>.gaps.<item>`, and what the shop has bought in `shop.<shop>.bought.<item>`, so both are saved with the voyage. A shop you can empty needs a **Stock Count** on every row: with -1 a player could spend coins they need for a quest.

### A post for the kite

Drag `scenes/props/home/kite_post.tscn` somewhere open and high, and give it a **Number** no other post has: that is how a saved voyage remembers which one the kite is tied to. The home island's three are under `KitePosts` in `home_waters.tscn`.

### Things to pick and Tideglass to find

Open `scenes/prototype/intro/home_forage.tscn`. **Bushes** and **Coins** hold what is lying about the home island.

- **Move one:** select it and drag. It sits itself on the ground when the game runs.
- **Add one:** duplicate it (Ctrl+D), move it, and give it a flag of its own: **Picked Flag** `home_berries_5`, or **Found Flag** `home_coins_5`. Two that share a flag vanish together.
- **How much:** set **Coins** on a find: that many pieces of Tideglass appear, worth one each. Walking into a piece picks it up (#1208). A bush gives one of its **Item**, and **Fruit** is the part that disappears when it's picked.
- **On a rock, a deck or a step:** turn off **On Ground** on a Tideglass find, or it drops to the terrain beneath. Known limit: a bush has no such switch. A new item is a file in `data/items` (copy `loaf.tres`: its colour and size draw the greybox).

### Animals (#1238)

Animals you drag in, in `scenes/wildlife/`. The home island's are in `scenes/prototype/intro/home_wildlife.tscn`.

- **Try it:** open `home_wildlife.tscn`, open **Owl**, then **Perches**. Move a marker onto another branch (the owl faces away from its blue arrow), save, and press F6 on `scenes/prototype/first_voyage/island.tscn`.
- **Add a bird:** drag in `owl.tscn` or `echo_wren.tscn`, right-click it, tick **Editable Children**, and move the markers under **Perches**. Duplicate one for another perch. Stand them on something, with clear air in front.
- **When it's up:** **Awake From** and **Awake To** are hours, and 19.5 to 6 is a night. **Nerve** is how near you can run at it, in metres.
- **Gulls that fish:** drag in `fishing_gulls.tscn`. Put the markers under **Waters** over deep water with nothing beside them, and those under **Landings** on sand or boards you can walk to.
- **A place that goes quiet when you're loud:** drag `hush.tscn` under an `AmbienceZone`, and tick **Living** on each sound there that something alive makes.
- **A seat for listening:** `listening_seat.tscn`. Drag it in and turn it so its blue arrow points away from what there is to hear. Walk up to it in First Voyage and **Sit and listen** appears. Leave 2 m clear behind it for the camera. For an owl to come close while you sit, put one of its perches 3 to 5 m in front of the seat (the home island uses **OwlSnag**, a broken trunk).

- **Hens:** drag in `hen.tscn` and give it a **Yard**: a node with a few markers under it. She potters within **Wanders** of each. Bea's are under **BeasHens** in `home_wildlife.tscn`: **Yard** is by day and **Quay** is outside the inn.
- **Goats:** drag in `goat.tscn` and give it a **Pasture** the same way. **Appetite** is what she'll leave everything for. `goat_kid.tscn` needs a **Mother**. The home island's are under **HeadlandGoats**: **AcrossThePath** is where the big one lies in your way (its blue arrow is where she faces) and **Beds** are where they sleep.
- **The milking place and the kale** are in **HeadlandGoats** too. Move **Milking** to move the stool, pail and goat together. Inside `milking_place.tscn`, **KidPath** is the way the kid comes round to look in the pail (drag its markers), and **View** is the camera. **SeaKale** is a find that comes back: **Mornings** is how many until the next.
- **The harbour cat** is under **HarbourCat** in `home_wildlife.tscn`. Open **Round**: each marker is a place in its day. Move one to move the place (the blue arrow is where it faces), change **From** for the hour and **Doing** for what it does there (`beg`, `groom`, `sit`, `sleep`). Duplicate one for another stop. Put markers under a stop and it uses a different one each day.
- **Where it waits and where it sleeps:** **UnderTheLamp** is the step it waits on of an evening, **ByTheHut** its bed by the twins' hut, and **WayToTheHut** the last of the way there. **Offering** is the kid's crouch: **CatSpot** and **StrokeSpot** are where the cat stands for it, and **Fish** and **Palm** where the hand goes.
- **Another animal with a day:** give it a **Round** like the cat's. Its script still has to ask the clock: see `docs/gdd/architecture.md`, "Animals".

### Things to smash (#1209)

Pots, barrels and crates that a cut of the knife breaks. They're in `scenes/props/breakables/`: three pots (`pot_blue_wave`, `pot_ochre_rope`, `pot_cream_fish`), `barrel` and `crate`.

- **Add one:** drag it into a scene, stand it on the ground and turn it a little, so two side by side don't match.
- **Put something in it:** under **Inside**, set **Item** to a file from `data/items` and **How Many**. Leave **Item** empty for nothing: most should be empty, or smashing stops being a surprise.
- **Put money in it:** set **Tideglass**, and a **Found Flag** of its own from `data/story/registry.txt`. It's found once ever. A yellow triangle means the flag is missing.
- **Keep them off slopes and out of doorways.** What's inside comes down a step to one side of the pot, or where it stood if there's no room.

See "Known limits" for what they don't do yet.

## Startles

People start when you swing the knife near them, throw things past or at them, or fly past on the chains. Anyone you add does it with nothing to set up.

- **Try it:** F6 on a scene with people, or F5 and walk up to somebody. Swing the knife (the knife's slot, then Use). Press it again and again: they get cross, then ignore you.
- **Give somebody their own line:** open `data/dialogue/reactions.dlg` and add a section, `~ nell_fly_two [on flypast]` with `nell: Mind the washing!` under it. The name before the colon is the file name in `data/people`; `anyone:` is for lines anybody may say. The moments are `knife`, `thrown`, `struck`, `flypast`, `grumble`, `cross_knife`, `cross_thrown` and `enough`. Somebody with `grumble` lines of their own always grumbles at a fly-past instead of cheering.
- **Tune it:** double-click `data/reactions.tres` and change the numbers in the Inspector: how near the knife counts, how often they'll speak, how much it takes before they've had enough.
- **Their noise:** in `data/people/<name>.tres`, **Reaction Voice**.
- **How they move:** their cast file (`data/characters/cast/<name>.tres`) names the four `React_` clips. Change `plain` in the path to `old`, `child` or `burly`.
- **Turn one person off:** select them in the scene and untick **Reacts** in the Inspector.
- **Watch a clip on its own:** open `tools/anim/react/react_moves.blend` in Blender; each is an action named for its clip and style.

## Prints and wet clothes

Everyone who walks on sand leaves prints, and everyone who gets in the water comes out wet up to where it reached. Anyone you add does both with nothing to set up.

- **Try it:** F6 on `scenes/prototype/first_voyage/island.tscn`, go down to the twins' beach, and walk and run on the sand. Then wade in and come out again.
- **Make a floor take prints:** select its collision body, or any parent of it, and in the Inspector choose **Add Metadata**: the name `step_surface`, type String, value `sand`. It sounds like sand too. Ground painted with a texture named Sand already does.

## Beats

A beat is a story moment you can start at. Beats are files in `data/beats/`.

- **Make one with pickers:** **New moment…** on the workspace's [Story](workspace/guide/story.md) tab.
- **Make one by hand:** right-click `data/beats` > **Create New** > **Resource...** > **BeatPreset**. Fill in **Title**, **Chapter**, **Scene**, **Flags**, **Spawn** (a mark) and **Run** (a cutscene).
- **Chapter** groups moments in the F3 picker, chapters in the order of their first moment. A moment with none is listed under **Other**.
- **Kind** says whether it's a cutscene, a conversation, play or a quest. Leave it on **Auto** and it is worked out.
- **Quest** and **Stage** (a quest in `data/quests` and one of its stages) jump that quest to the stage once the scene is up, before the cutscene starts, running none of its rewards.
- **Use it:** F3 in the game, `beat <name>` in the console, or drag it onto a scene's `StartAtBeat` node for F6. F7 starts it again from clean.
- A beat clears every flag, then sets its own, so it always starts the same way.
- The home island's are in the chapter **Home**.
- **Night** (home waters only) starts the night in Nell's house on one of its beats: `window` (asleep in bed), `knock`, `otis`, `cellar`, `mugs`, `dark`, `hide` or `vale`, or on `door`: on the path down from the shrine to the knocking at Nell's. It brings its own flags, and saves to a copy, so trying one never replaces your own storm night. Seven are ready in the picker, under **The night in Nell's house**.

## The checker

It reads every `.dlg` file, script and scene and lists each name that leads nowhere: flags, sections, marks, shots, clips, quests, animations, music tracks and sounds. It also lists what a quest or an interaction point is set to do when something is missing from it: an empty slot, or a flag, item, conversation or lantern line there isn't.

- **In the editor:** open `tools/story/check_for_problems.gd`, then **File > Run** (Ctrl+Shift+X).
- **In PowerShell:** the command in step 7 of the exercise.
- **Real problems** have their kind in square brackets. Ignore the noise lines named in step 7.
- **It can't tell** that a real mark is in a different scene from the cutscene that uses it, or that a command has no handler in a scene.

## The Salt & Ember workspace (being built)

Our own panel in Godot, organised by what you're doing: Home, Story, Direct, Audio, World, Play and Studio, with a Script panel for conversations. It is being built in steps (#349 to #356; the plan is `docs/workspace/plan.md`). Each part's guide is added to `docs/workspace/guide/` as it arrives, and linked here.

Open it with **Alt+Shift+E**, or the **Salt & Ember** tab beside Godot AI.

- [Home](workspace/guide/home.md): where you left off, the location chooser and the keys.
- [Story](workspace/guide/story.md): chapters and moments, playing from one, problems in plain words and the conversations.
- [The Script panel](workspace/guide/script.md): writing conversations as cards.
- [The workshop](workspace/guide/workshop.md): a small place, not part of the game, for trying things.
- [Direct](workspace/guide/direct.md): camera shots, where people stand, what they do and moves over time.
- [Audio](workspace/guide/audio.md): hear music and sounds, and put them into conversations and onto timelines.
- [Play](workspace/guide/play.md): start the game at any moment, see what is playing, and read what went wrong.
- [World](workspace/guide/world.md): build up a location, see it in other light and weather, get to the ground.
- [Quests](workspace/guide/quests.md): quests, stages and "press E here" points, chosen from lists.
- [Studio](workspace/guide/studio.md): checkpoints, the backup and updates, in your workspace.
- [Cast](workspace/guide/cast.md) (World, fourth page): look at your characters, compare candidates with the artwork, watch them move, leave notes and approve.

## Known limits (4 December 2026)

- **The Gullet** has a practice scene, `scenes/prototype/great_mooring/gullet_trial.tscn` (F6). On its root, **From Part** starts at part 2 or 3 and **Wakes Slowly** turns the long waking off. It is built in code when it runs, so the editor shows an empty room. In the whole dungeon, open `expedition.tscn` and set **Preview** to `swallow` (the well above it) or `gullet` (the cistern).
- **Animals:** the cat walks the village's own paths, so a stop put far from any path may be walked to in a straight line, through whatever is there. Every scene must be open to the sky, since a bird flies between perches without looking for a roof. The bay's frogs, crabs and kingfisher are still placed by code. The storm sends in only what is under `Wildlife`.
- **Things to smash** are only on the test beach and in the Great Mooring so far (open `scenes/prototype/great_mooring/stores.tscn` to move the ones down there; positions are the island's own), and only the knife and the clawshot break them: they can't be lifted or thrown yet. The barrel and crate look the same as the ordinary `barrel.tscn` and `crate.tscn`, which don't break, so don't mix the two in one place. Putting them back after a night's sleep is written (`Breakable.mend_all`), but no bed calls it yet.

- **Starback** requires the private art pack. Preview bypasses range and the wait,
  but works only while freely exploring and outside an existing sighting. It does
  not turn the camera. Moving a marker does not check the whole path for rocks.


- **Saving in a run from the editor:** a run you only play (F5, a panel's play button, F6 on a scene with no moment of its own) saves to your own voyage, as a build does: the one you picked on the title, or the first slot if you didn't come through the title. Once you put it somewhere you didn't play to (a panel's button for a moment, F3, F6 on a scene with its own moment, F7, F8, or a jump, hold or camera command) it saves to copies of your voyages made just then (`voyage_preview_1.save` and so on). Sleep or land, close the game and run it again, and you are back where your real save is. The F4 console's commands don't move it. Saving where you stand (F5, the Voyage page, and the game's own every five minutes) works only in a voyage begun or continued from the title: in a scene or moment opened to try something, it says "You can't save just now" and leaves your saves alone.
- **Local map** covers home on foot and pauses play. It reads the running scene on opening, so another worktree's edits appear once you run a version containing them. A new voyage resets all regions. The survey covers world X from −96 to 95 and Z from −48 to 143 metres. Boundaries use metre cells on the ground, so a cliff and a path directly below share a region. Moving a secret entrance to another cell requires a new visit. Clutter and actors are omitted. The map draws authored paths and walls, including sections where no stone is exposed. Crowded labels may need a closer zoom. The ship and balloon are decoration. Indoors, a **MapInterior** puts you at the house, but the map still shows the island, not the room; a room with none draws you under it in the sky. A floor over the sea shows only with a **MapGround**, and only a CSGPolygon3D extruded by **Depth** (flat on top) can be one. The compass points to the island's true north, 23 degrees east of the top of the page (`HomeChart.NORTH`), because the sun sets in the north-west. The fog round the island is painted on the map, not read from the world: its clearing is `FOG_CLEARING` and `FOG_RADII` in `ui/local_map.gd`, in map metres. It also parts round the ship and the balloon, and while `home_beacon_lit` is set the beacon (the scene's **Buoy**) holds it back along a channel from the island; move the Buoy and the channel follows.

- **Stairs:** a **StairFlight** is for straight flights with even steps, going up one way. Winding steps and rough stones still use the ordinary slope feet. Only the player steps on the treads: islanders and crew still walk the slope. **Fit To The Steps** reads what's drawn up the middle of the flight, so move anything lying on the steps there first. It doesn't set **Width**, and Ctrl+Z doesn't undo it.
- **The watch house's passage lets one through at a time.** Each marker under `Passage` is a room's mouth, and the marker under that is where somebody waits. Move the walls and you must move those, and **Parts** on `Passage` itself, which is the narrow bit from above.
- **A doorway you walk through can turn the view square to it.** In the watch house that is a `DoorwayView` node stood in the opening, its blue arrow pointing along the way through: **Aside** is half the opening's width and **Near** is how far off it begins. Move an opening and you must move its node. Without one, a narrow door squeezes the camera against the player's back.
- **The garrison's furniture is set to their clips.** A chair, table or bunk in the watch house moved without its marker leaves somebody sitting on air: move both by the same amount. Somebody given less time than the walk takes turns straight round to the next thing; `watch_day_test.gd` says who and by how much.
- **Islanders' rounds (#885):** nothing in the editor checks that a stop or a footpath is clear, or that a thing taken is put down again; watch one round in the game. Only somebody whose model has fingers can hold a thing: anyone else stands at that place without miming the work.
- **Solid trees and rocks:** the editor doesn't draw the trunk or rock column; try it by playing. Moving a piece onto a path can block the path, and the tests say which piece.
- The chain, the sea skirt, the grass, the sun shafts and the island backdrop draw their own mesh. You see it in the Inspector, but it is never saved: Ctrl+S keeps what you set (counts, seeds, the link mesh) and leaves the built mesh out of the scene, so it is rebuilt each time the scene opens. Editing the built mesh by hand is lost on save.
- After you open Godot, each tab of the **Salt & Ember** panel, and the Script panel, pauses briefly the first time it's used, while it loads.
- **Stopping a stuck live game** sends it a stop signal, so a game wedged before it can tidy up can leave its window behind; `status` lists all three process ids, so that is visible rather than silent. `release` only ever stops what this folder recorded, so a game started by hand, or by an older version of the tool, it will not touch.
- **The art check counts files**, comparing each pack with the main checkout. It can see a pack that is missing or short, not a file that is present but wrong.
- **A picture's `warning`** catches a frame that is blank, nearly one colour or nearly black. A frame that is merely badly composed, or half blocked by something, still looks fine to it: that judgement is yours.
- **Linked art is shared art.** `art.py check` compares how many files each
  pack has against the main checkout's. A file that is present but wrong, or
  half-written, counts the same as a good one, so a green verdict means "the
  files are all here", not "the art is right". And nothing warns you as you
  save over a linked file: run `unshare` first, because afterwards the original
  has already changed.
- **`measure` answers twice, and both answers have blind spots.** `around` and
  `loose` are cast as rays, which find only physics bodies -- the village posts,
  eaves, bunting and pegs carry no collider, so a rope end resting on a ring
  comes back `loose: true`. `visible` names the nearest meshes instead, but a
  box is not a shape and a merged mesh is not its parts: a cottage arrives as
  one piece, so it can tell you a rope's end is inside the cottage and not that
  it is on the bracket under the eave. A particle system's box is the
  visibility box set for culling, nowhere near where the particles are, and the
  answer labels it `culling_box` rather than pretending otherwise. When the
  numbers run out, take a close picture.
- World previews one look at a time: a time of day and a weather can't be tried together before applying.
- The home island's night looks (World, Look) preview the light only: the rain, the fog wall drowning the lamps, the puddles and the soaking show when you play.
- In the rain only the paths get wet (their stones, the lanes' earth and the puddles): the rest of the terrain stays as dry as ever.
- Once the storm's fog has closed in you see about 60 metres (**Closed Shell Reach**): lamps and people further off are gone, even ones you might expect to glimpse. The fog over the open sea is one even wall, not billows.
- World's painted-look key (Alt+Shift+L) changes the editor's 3D view only; a running game keeps its own key.
- A hanging thing dragged from World (the lantern) hangs from where you let go, so dropped on a floor it is under it. The Place buttons stand it on its bottom.
- **A narrow window:** the right-hand column, our panel included, needs Godot about 1260 px wide as your display settings count it (half your screen, 1280, fits with little to spare). Godot lets you go down to 1024, but there its own left-hand docks and 3D toolbar leave no room for the column, and nothing in our panel can change that. To use the panel with a window that narrow, float it **before** narrowing (afterwards its tab is off the edge): while the window is wide, right-click the **Salt & Ember** tab and choose **Make Floating**. Closing the floating window puts it back.
- The Script panel can't make a new conversation file or change a line's condition, and its monitor goes only by the camera cuts in the section you're on.
- **Story:** a problem in a quest's own list of actions opens the quest file in the Inspector, not the Quest panel: fix it in the panel (**Quests** in the Story tab). A problem in a game script has nothing you can fix yourself: show Claude.
- **Story:** the Quest panel shows a broken interaction point only if there is at least one quest, and its **Then** list doesn't mark the broken line: a misspelt name reads as though it were right ("Set the flag Home fsh"). The sentence in **Problems** says which it is.
- **Story:** **New moment…** only makes moments. Change one in the Inspector, and delete one in the FileSystem dock. It starts you at a mark, not at any other spot.
- **Home:** **Continue** brings back a timeline only if you left with its AnimationPlayer selected. A move you pick in the Animation panel's own list is noted when you save, or when you select something else and then the AnimationPlayer again; until then **Continue** shows the move noted before.
- **Home:** what you select while Godot is still reopening your scenes, and for a moment (about a third of a second) after, isn't remembered, so **Continue** takes you to what you had selected before.
- **Cast (World):** it needs Python (the character tool) and the characters' art on this PC; without the art it lists the names and says "art not here". Approving imports the model again, which takes a minute, and Godot should stay open meanwhile. **Watch them move** opens the rehearsal room as a game window (Godot's own Run); there is no 3D view inside the panel. Nothing here pushes the art to the private repo: say so to Claude. Candidates are made by Claude, not from Godot. The Move row also lists clips Claude has made for a character (`clips/` folder); new clip candidates are made, watched (`clip.py watch`) and approved from the command line, not on this page.
- **Bunting and flower clumps:** a flower clump settles onto the ground just after you move it (or its cottage). A heather clump can hide in the island's long grass: make it taller or put it beside a path. Painted pots do not follow the ground: put them on it by hand.
- **Quests:** a quest's **Remarks** file must be added to `DialogueLibrary.REMARK_FILES` in a script (not yet from the panel); a stage can't be skipped by a condition (no `or`), only by a trigger that sets the quest's done flag; a speech spot can't be conditioned on a quest stage, only on its flags.
- **Your workspace** hasn't had its first real run: `studio` is tested on throwaway copies.
- **Studio tab:** going back to a checkpoint is still a PowerShell command. A checkpoint that needs your signing passphrase, and the update window, haven't been tried on your PC.
- Your workspace gets only merged work. To try a pull request before you approve it, open the folder Claude gives you, not your workspace.
- A checkpoint from before an update can't be restored whole.
- `get-updates` checks that the project imports, the story checker passes and the opening scene starts. It does **not** open your other scenes, so a mistake in one shows only when you play there.
- It reads Godot's error lines, excusing the ones a healthy project prints today. A new art pack that prints a different one would stop an update (your workspace is put back): show Claude the line.
- `studio` reads Godot's command line to see what it has open. A window it can't place stops `go-back` and `get-updates` even if it's another project's. A headless run started with `--path .` is ignored, even in your workspace. How an editor opened from the Project Manager looks hasn't been checked on your PC.
- `checkpoint` refuses files over 50 MB.
- `updates-waiting` needs the internet. For art it only says that there is something new, not what.
- `get-updates --reopen` doesn't open Godot again if it can't tell whether a Godot already has your workspace open, or if the update didn't finish: its window stays open and says what to do. If you cancel Godot's closing (a "save changes?" box, say), the update still starts if Godot closes within five minutes: close the update window to cancel. It has run on a throwaway copy, not yet in your workspace.
- Your Git signs commits. A checkpoint made from the editor may ask for your passphrase in a box of its own; this hasn't been tried on your PC.

- A new quest's lantern lines (**Remarks** and **Nudge**) need Claude to list the file in a script first.
- Direct: most older shots are plain points, which always use the game's own lens. **Set to my view** moves them but can't give them your frame's width.
- Direct: **New mark here** needs something solid to stand on; where a place has none, the mark goes to height 0.
- Direct: the lantern and people inside another scene can't be put on a mark.
- `@lead` goes at the leader's own pace, or with `run` at their **Lead Run Speed**; a character runs (its run clip) from its **Run From** speed, 3 m/s, so a greybox stand-in just walks faster. The Script panel has no list of routes to pick from: type the route's name, and the checker says if it's wrong.
- Direct: **Put at a mark** moves you but doesn't turn you: your facing isn't saved with a place. In a scene, `@place` turns you.
- Direct: a move is named from its animation, so "Slow push-in" is listed as "Slow push in".
- Direct: during a preview Godot may still draw the hidden figure's skeleton lines.
- Direct: **Live** can't know about a move that ended before you first opened **Direct** in that run.
- Head direction requires a character model with a movable head. Check `@watch` in the running scene. Check For Problems flags unknown performers and targets. A mark takes precedence over a person with the same name. Use `ahead` only with `@gaze` unless you have a mark with that name. End an islander’s direction with `@home` even if the camera has moved away.
- Faces: `@mood`, `@gaze` and `@blink` have no preview in Direct yet: see them by playing the scene or in the rehearsal room. Only blend-shape (VRoid) characters get a face by themselves; a painted face has to be given one.
- Fourteen commands do nothing on the home island (listed under Cutscenes), and `@quest` does nothing on the ship or the cove.
- The sunset sit plays its own tune, outside the music player: sit while a `@music` track is carrying on and you hear both.
- Music isn't saved with the voyage: a carried-on game has only what the title's cues asked for, until another cue asks.
- `@shot` only works on foot.
- Two twins share one name on the home island.
- A trigger's box can't be sized from its own Inspector.
- Name fields are plain text boxes. The checker is what catches a misspelling.
- The checker hangs if run before Godot has re-read the scripts after an update. `get-updates` re-reads them for you; elsewhere, open the project in Godot first.
- With Godot's own keys, F8 closes the game, and F7 pauses it if the editor has the keyboard: move them (see "Free up F7 and F8").
- Replay starts the script's section again, but a clip that is still playing carries on from where it was, and a section that begins by checking a flag may now take the other branch. Press F7 to see a beat from the start.
- The F1 overlay's log covers its list of flags once more than a few are set.
- **The F1 performance page** (#688) shows Godot's own numbers four times a second, and the page itself costs a little, so they are close, not exact. A run from the editor is slower than a built game. The GPU time reads 0 for its first moment on the page, and video memory says n/a with no screen.
- **The sightline check** looks along lines, so it can't see leaves that have no collider unless something (the tree planter) reports them as a stand-in, and then only as a rough shape. The pictures from each viewpoint are the proof.
- **Pressed-grass path and cleared footprint** (#643): add a `GrassPath` (a polyline) or `GrassClearing` (a box or polygon) node under the island and the near grass reshapes itself; the grass is drawn only in the game, so you see the effect when you play, and blades do not lean along the path. Properties and an example are in `docs/atmosphere.md`.
- **Atmosphere tools** (haze, fireflies, tree planter): the editor draws what they make but never saves it (you keep their settings). The haze is a shader box, not volumetric fog; it hides behind trees and ground but is not lit by lights. The planter's trees are drawn in batches, so you pick the planter, not one tree; its sight-line crowns are estimates. Ground-following ones re-sample when you move them. The fireflies' blink and risers animate in the editor viewport too; **Thicken** gathers towards the swarm's own +X, so turn the node to face the clearing. The canopy shade is a decal over the whole wood's box, so it can tint the flat tops of things as well as the ground, and the near grass only reads it where the grass grows (the meadow, not the painted ground). The understory planter only sees paths, clearings and shade when it builds: call `rebuild()` (or change a property) after moving them. Its pieces take the shade's word as it was then, and a solid piece is a simple box, not the model's shape. Near Fade needs a running camera, so the editor viewport shows the fireflies unfaded.
- **Leaves fade near the follow camera** (#635): leaves between a `FollowCamera` and its target, and within 3 m of the camera, thin out smoothly; trunks, rock and low grass never do. Nothing to set up for island-kit or planter trees (`FollowCamera` has `fade_foliage`, `fade_tube`, `fade_near`). Other cameras don't fade foliage, and the fade also thins leaf shadows. See `docs/atmosphere.md`.
- **The follow camera keeps out of terrain and cliffs** (#636): a `FollowCamera` pulls in when something on physics layer 1 or 4 (terrain, cliffs, rocks, walls, trunks) is between it and its target, and eases back out. Leaves never block. `avoid_geometry` turns it off. It sees through the target's own body and people; a camera that is hard against a wall stays at least `min_distance` (1 m) from the target. See `docs/atmosphere.md`.
- There is no blank place to start a new island or room from.
- "Making anything new" is a plan. No real thing has been through its six steps.
- **Shops:** no panel yet: a shop is made in the FileSystem dock and Inspector. Picking things up can't be tried without playing. What you buy goes into your hands (or at your feet when they are full); the player can't sell back what they bought, and there is no way yet for a shop's price to change with a flag.
