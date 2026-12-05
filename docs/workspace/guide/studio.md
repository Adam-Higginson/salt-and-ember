# Studio

The Studio tab of the **Salt & Ember** panel (**Alt+Shift+7**) makes checkpoints and brings in updates without PowerShell. It runs the same `studio` command you know, so everything in [Your workspace](../../working-in-the-editor.md#your-workspace) still holds.

It only works in **your Studio workspace**. In any other copy of the game it says so, with a button that opens that guide.

## What's on it

| Part | What it says or does |
|---|---|
| **Checkpoint** | What isn't saved, the last checkpoint and how many files changed since, whether the backup has everything, and any art not backed up |
| **What this checkpoint is** | The checkpoint's name. A suggestion is filled in from what changed; type over it |
| **Save checkpoint** | Lists anything unsaved and asks to save it all, makes the checkpoint and backs it up. You can carry on working |
| **Updates** | Whether the game has moved on. **Look again** asks now |
| **Get updates…** | Asks first. **Update and reopen** saves, closes Godot, updates in a window of its own and opens Godot again |

The bottom line of the panel shows when the last checkpoint was and whether it's backed up, with a **Checkpoint…** button from any tab. **Home** says the same in one line, under **Your studio**.

**Keep the update window open** until Godot comes back. Closing it while it's still waiting for Godot cancels the update.

A checkpoint can list more files than you changed: saving in Godot tidies other files too. It's harmless.

## Try it (about five minutes)

The Studio tab only reaches your workspace through an update, so do this once from PowerShell, with Godot closed, in `C:\Godot\Projects\salt-and-ember-studio`:

```powershell
.\studio get-updates
```

1. Open Godot on your workspace and press **Alt+Shift+7**. Under **Checkpoint** you see your last checkpoint and whether the backup has it.
2. Change **What this checkpoint is** to `Trying the Studio tab` and press **Save checkpoint**. If something isn't saved, it's listed: press **Save all and continue**.
3. In a moment it says **Checkpoint saved**, and the bottom line says **checkpoint just now**.
4. Under **Updates**, press **Look again**. It says whether anything is waiting.
5. Press **Get updates…**, read the question, then press **Not now**: nothing happens.
6. Open the **Home** tab: under **Your studio** one line says the same. Click it to come back.

Going back to a checkpoint is still done in PowerShell (`.\studio go-back`), with Godot closed.

## If something is wrong

- **"This isn't your Studio workspace."** You have another copy of the game open. Open Salt & Ember Studio.
- **"No checkpoint was made."** The line underneath says why, in the command's own words.
- **A password box appears.** Git signs your checkpoints; this hasn't been tried on your PC. Tell Claude if it does.
- **An update says it was interrupted.** Press **Get updates…** again: it puts things back first.
- **Anything says "Ask Claude".** Do. Nothing is lost: checkpoints stay.
