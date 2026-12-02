# Working in the editor

How you build Salt and Ember yourself in the Godot editor: the ground, cutscenes, quests and triggers. Start with the first exercise below. It takes about 15 minutes and touches every tool once. The sections after it are for looking things up.

**Keeping this page true:** every PR that changes an editor tool updates its section here.

## Who does what

- **You** design, wire, play and tune.
- **Claude** builds the tools, the checks and new commands, does look passes, and moves existing story onto these tools when you ask.
- **A missing lever.** If you'd have to ask Claude to change a coordinate, an order, a number or a name, a lever is missing. Ask for the lever, not the change. One line is enough: what you tried, where, and what you expected.
- **A look pass.** Tell Claude which view, which reference picture, and what's wrong in your own words. Judge the result in the running game, not from a still.
- **Tool PRs** come with a "try this". Do it in the editor before you approve.
- **Saving your work.** For now, ask Claude to commit it. A save script is planned.

## The loop

Edit, play from a beat, look, replay, check, save.

| Key | What it does (debug builds only) |
|---|---|
| F6 | Run the open scene. With a beat on its `StartAtBeat` node, it starts there |
| F1 | Overlay: scene, where you are, what's playing, flags, quests and a log |
| F3 | Beat picker: press a number or click |
| F4 or ` | Console. Type `help` |
| F7 | Restart the last beat from clean |
| F8 | Replay the last cutscene in place, re-reading its `.dlg` file |
| E | Interact, and next line in a conversation |

F7 and F8 are also the editor's own Pause and Stop keys, and nobody has tried them in a live session yet. If F8 closes the game, use the console instead: `run cutscene_demo` replays a cutscene and `beat demo_sit` restarts a beat. Tell Claude which happened.

## First exercise (about 15 minutes)

You will paint the ground, move a path, change a line, make a tiny quest with a trigger, play it from a beat and run the checker. Everything is thrown away at the end.

### Before you start

1. In PowerShell, in the project folder you open in Godot, get the latest `main` and make a throwaway branch:

```powershell
git switch main
```
```powershell
git pull
```
```powershell
git switch -c try/first-exercise
```

2. Open the project in Godot and wait for the import bar to finish. Do this after every pull. The checker in step 7 hangs if Godot hasn't re-read the scripts since the pull.

### 1. Paint and sculpt the ground

1. In the FileSystem dock open `scenes/props/home/home_island.tscn`.
2. In the Scene dock click `Terrain`. It has a padlock, so clicks in the 3D view pass through it; pick it in the dock.
3. In the Scene dock click `JettyCottage`, press F to fly there, then click `Terrain` again.
4. On the left edge of the 3D view, click **Paint Texture** (hover to see the names).
5. In the **Terrain3D** panel at the bottom, click **Worn earth**.
6. Drag on the grass behind the cottage (the side away from its door).
7. Click **Raise** on the left edge and drag there to lift a small mound. Hold Ctrl to lower, Shift to smooth. Keep the mound behind the cottage: the demo in step 5 sits you by the door.
8. Press Ctrl+S.

- **You should see:** a brown patch and a mound. Brush size and strength are in the bar along the bottom of the 3D view.
- **If nothing happens:** `Terrain` isn't selected. The tools only show while it is.

### 2. Drag a path point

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
4. Double-click the file. In the Inspector set **Id** to `first_steps` (it must match the file name).
5. Open **Stages**, press **Add Element**, click the empty slot and choose **New QuestStage**, then click the new stage to open it.
6. Set the stage's **Id** to `walk` and **Done When** to `home_first_steps`.
7. Press Ctrl+S.

Leave **Remarks**, **Nudge** and **Hint Target** empty for now (see "Known limits").

**The trigger.**

8. Open `scenes/prototype/intro/home_waters.tscn`.
9. Drag `scenes/story/story_trigger.tscn` from the FileSystem dock onto the `CutsceneDemo` node in the Scene dock.
10. With the new `StoryTrigger` selected, open **Transform** in the Inspector and set **Position** to `31.7`, `3.5`, `22.5`. That is a point on the path, about ten steps up from the seats. Press F to fly there.
11. Set **Done** to `home_first_steps`.
12. Press Ctrl+S.

- **You should see:** a wire box 4 metres wide across the path. **Id** has filled itself in. A yellow triangle beside the node goes away once **Done** is set.
- **Later, to place one by eye:** drag the prefab into the 3D view, or move it with W. Keep a trigger's box clear of where a beat puts you, or it goes off at once.

### 5. Start at the beat with F6

1. Still in `home_waters.tscn`, click `StartAtBeat` (the first node under the root).
2. Drag `data/beats/demo_sit.tres` from the FileSystem dock into its **Preset** slot in the Inspector.
3. Press F6.

- **You should see:** no title screen. You and your twin sit by the cottage and the demo conversation starts.
- **If you start at the title or at the oars:** press F3 and pick "Demo: sit and talk".

### 6. Check it in the game

1. Press F1 for the overlay.
2. Press E to move through the lines. Your changed line and the new one appear.
3. When the talk ends, look at the overlay.
4. Walk up the path into the trigger.
5. Walk round the cottage to the patch and mound, and look at the path you moved.
6. Change a line in the `.dlg` again, save, and press F8 in the game.

- **After the talk you should see** `quest first_steps: walk (0/1)` in the overlay, and `first_steps started` in the log. (`home_errand` is listed too. The beat starts it.)
- **In the trigger you should see** `flag home_first_steps = 1` and `first_steps finished` in the log, and the overlay line becomes `quest first_steps: done (1/1)`.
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
& "C:\Godot\godot_console.exe" --headless --path . --script res://tools/story/check_problems.gd
```

### Put it all back

Close Godot first, so it doesn't save over what you restore. Then:

```powershell
git restore .
```
```powershell
Remove-Item data/quests/first_steps.tres
```
```powershell
git status
```

`git status` should list nothing. If it lists a file, tell Claude before going on. Then:

```powershell
git switch main
```
```powershell
git branch -D try/first-exercise
```

Then tell Claude what was wrong or unclear in these steps.

---

## Landscape

Scene: `scenes/props/home/home_island.tscn`.

| To do this | Do this |
|---|---|
| Sculpt or paint | Click `Terrain` in the Scene dock. Tools are on the left edge of the 3D view, brush settings along the bottom, textures in the **Terrain3D** bottom panel |
| Make plants grow | Paint **Meadow**. It looks like grass in the editor; the plants appear when you run |
| Clear grass | Paint **Worn earth** or any other non-grass texture |
| Move a tree, rock or cliff | Click it in the 3D view. W moves, E turns, R scales. It keeps its height over the ground |
| Add a tree, rock or cliff | Drag a scene from `scenes/props/home/nature/` onto `Objects/Trees`, `Rocks` or `Cliffs`. Ctrl+D copies one |
| Move a cottage or lamp | They are under the scene's root and under `Lamps` |
| Reshape a path, wall or stream | `Lines` > `Paths`, `Walls` or `Stream`. Drag the points |
| Sit a path into a hillside | Select it and press **Fit ground** in the Inspector. It carves the ground to the path, and Ctrl+Z undoes it. **Snap points to ground** moves the points instead of the ground |
| Change a path's width or stone layout | **Width**, **Bank Width**, **Edge Density** and **Seed Value** in the Inspector |
| Tune the grass | `Grass` and `FarGrass`: the **Look** group in the Inspector |

- **Saved:** the ground, in `data/terrain/home_island/`, and the curves and pieces in the scene.
- **Not saved:** stones, steps, grass and plants. They are rebuilt from the curves and paint each time.
- **If a piece shows as a plain box:** the art folder isn't in this copy of the project. The game still runs.

## Cutscenes

A cutscene is a `.dlg` text file in `data/dialogue/`. The file says what happens in order: lines, where people stand, which animation, which camera shot. `data/dialogue/cutscene_demo.dlg` is a working example; the beat "Demo: sit and talk" plays it.

```
~ start                          a section
twin: Evening.                   someone speaks
@place twin demo_seat_right      put someone on a mark
@anim twin Sitting_Idle loop     play an animation (add hold or loop)
@shot demo_wide cut              move the camera to a shot (cut, or glide without it)
@wait 1.5                        wait
@walk fisherman some_mark        walk to a mark; the script waits
@home twin                       hand someone back to their routine
set home_fish                    set a flag
? home_fish                      the next line only runs if this holds
- (Ask about the tide) -> tide   a reply the player can pick
-> END                           finish
```

| To do this | Do this |
|---|---|
| Add a mark (a place to stand) | In the scene add a **Marker3D**. In the Node dock > **Groups** add it to `marks`. Its node name in lower case with underscores is the mark's name. People face along the marker's -Z; the two demo seats face each other, so select one to see which way that is |
| Add a shot | The same, in the group `shots`. Use the 3D view's **Preview** to frame it |
| See every command | `scripts/cutscene/cue_list.gd` has one line of usage for each, near the top |
| Replay after an edit | F8 in the game, or `run <file>` in the console |

- **If a command does nothing on the home island:** fifteen of the forty commands have no handler there and are skipped without a word. The ones you might reach for are `@sound`, `@look`, `@read`, `@travel`, `@clear`, `@rain`, `@lightning`, `@muffle`, `@hush` and `@stage`. The other five belong to the sea and the title (`@grave`, `@leaping_fish`, `@title_drop`, `@who_are_you`, `@continue_voyage`).
- **`@quest` works only on the home island today.** The ship and the cove have no handler for it.
- **If `@shot` does nothing:** it only works while you're on foot, not in the boat.
- **If `@place twin` or `@anim twin` moves the wrong twin:** the island has two twins, one on the porch and one in the kitchen. The command takes whichever comes first.
- **If a mark or shot isn't found:** the Marker3D isn't in the group, or its name changed. The checker lists it.
- **Someone stays where the cutscene left them** until you write `@home <who>`.

## Quests

A quest is a file in `data/quests/`. `home_errand.tres` is the working example.

| Field | What it's for |
|---|---|
| **Id** | Must match the file name |
| **Stages** | The objectives, in order. The current one is the first not done |
| Stage **Done When** | A flag, or several joined by `and`. Empty means never done by itself |
| Stage **Hint Target** | Where the lantern leans: a person's id (`fisherman`) or a mark's name |
| Stage **On Done** | What happens then: give an item, set a flag, play a section, have the lantern speak |
| Stage **Nudge** | What the lantern says if you dawdle: a moment in the quest's **Remarks** file |

- **Start one** with `@quest start <id>` in a `.dlg`, or by filling in **Starts When**.
- **Move it on** by setting the flag a stage waits for: `set <flag>` in a `.dlg`, or a trigger's **Done**.
- **Add a flag** to `data/story/registry.txt` before you use it. Flags start with `home_`, `ship_` or `cove_`.
- **Jump while testing:** `quest set <quest> <stage>` in the console. It gives no rewards.
- **A beat starts quests quietly.** Flags set by a beat run no actions, so nothing is given twice.
- **If the lantern doesn't lean:** the hint target must be a person or mark in this scene, and the scene needs a `QuestGuide` node switched on. On the home island that happens while you're on foot in the errand. The checker catches a misspelt target, not a target in the wrong scene.

## Triggers and people

Drag these from `scenes/story/` into a scene and fill in the Inspector. A yellow triangle beside a node tells you what's wrong with it.

| Prefab | What it does | Fields |
|---|---|---|
| `story_trigger.tscn` | Goes off when you walk into its box | **Cutscene** and **Section** to play; **Done**, a flag to set; **Requires**, a condition; **Repeat** |
| `speech_spot.tscn` | Someone says a line when you come near | **Who**, **Line** (or **File** and **Section**), **Radius**, **Only If**, **Once**, **Cooldown Seconds** |
| `activity_spot.tscn` | A place where someone does something | **Activity** (a tag, such as `sit`), **Animation** |
| `npc.tscn` | A person who follows a schedule | Add `ScheduleRow` nodes under its `Schedule`: **When**, **Window**, **Activity**. The last row that matches wins |

- **Id** fills itself in. If you copy a node with Ctrl+D, both show a triangle; clear the copy's **Id** and it gets a new one.
- **To resize a trigger's box:** right-click the trigger > **Editable Children**, select `Shape`, click its shape in the Inspector and choose **Make Unique**, then drag the handles. Without Make Unique every trigger changes size together.
- **If a speech spot stays silent:** the person in **Who** isn't in this scene, or is busy. Nothing warns you.
- **Islanders on the home island** still use their older routine, not schedules.

## Beats

A beat is a story moment you can start at. Beats are files in `data/beats/`.

- **Make one:** right-click `data/beats` > **Create New** > **Resource...** > **BeatPreset**. Fill in **Title**, **Scene**, **Flags**, **Spawn** (a mark) and **Run** (a cutscene).
- **Use it:** F3 in the game, `beat <name>` in the console, or drag it onto a scene's `StartAtBeat` node for F6.
- A beat clears every flag, then sets its own, so it always starts the same way.
- There are four today, all on the home island.

## The checker

It reads every `.dlg` file, script and scene and lists each name that leads nowhere: flags, sections, marks, shots, clips, quests and animations.

- **In the editor:** open `tools/story/check_for_problems.gd`, then **File > Run** (Ctrl+Shift+X).
- **In PowerShell:** the command in step 7 of the exercise.
- **Real problems** have their kind in square brackets. Ignore the noise lines named in step 7.
- **It can't tell** that a real mark is in a different scene from the cutscene that uses it, or that a command has no handler in a scene.

## Known limits (2 December 2026)

- A new quest's lantern lines (**Remarks** and **Nudge**) need Claude to list the file in a script first.
- Fifteen commands do nothing on the home island (listed under Cutscenes), and `@quest` does nothing on the ship or the cove.
- `@shot` only works on foot.
- Two twins share one name on the home island.
- A trigger's box can't be sized from its own Inspector.
- Name fields are plain text boxes. The checker is what catches a misspelling.
- The checker hangs if run before Godot has re-read the scripts after a pull. Open the project in Godot first.
- F7 and F8 haven't been tried in a live session.
