# Home

Home is the first tab of the **Salt & Ember** panel. It takes you back to where you were, shows the story at a glance, offers things to do and lists the panel's keys. The other tabs (Story, Direct, Audio, World, Play, Studio) appear as they are built; Home only offers what is there.

## Finding the panel

- It is a tab named **Salt & Ember** beside **Godot AI**. The first time Godot opens it comes to the front by itself.
- Afterwards click its tab, or press **Alt+Shift+E**.
- To put it somewhere else, drag its tab. Godot remembers where.

## What's on it

| Part | What it does |
|---|---|
| The location at the top ("Cove ▾") | Which place is open. Click it to open another, by name |
| The orange dot beside it | Something isn't saved yet |
| **Where you left off** | The moment or conversation you were on, the place and what you had selected. **Continue** takes you back |
| **The story** | Each chapter with how many moments it has, and one line saying whether anything leads nowhere. Click either to open [Story](story.md) |
| **Your studio** | In your Studio workspace only: the last checkpoint, the backup and updates waiting. Click it to open [Studio](studio.md) |
| **What would you like to do?** | Shortcuts to the other tabs' jobs |
| **Keys** | Every key the panel has. Double-click one to do the same thing |
| The line at the bottom | "All saved", or what isn't. Messages appear above it for a few seconds |

## Try it (about five minutes)

Nothing here changes the game, as long as you don't save.

1. At the top of the panel, click the location.
2. Type `cove` and press **Enter**. The cove opens in the 3D view, and the top of the panel says **Cove**.
3. In the **Scene** panel (top left), click **BeachChest**.
4. Close Godot. If it asks to save, choose **Don't Save**.
5. Open Godot again and open the **Salt & Ember** tab. Under **Where you left off** it says **Cove**, and **Selected Beach chest**.
6. Click another scene's tab above the 3D view, or open another location from the top of the panel. The card now shows that place instead: it follows you.
7. Go back to the cove the same way, click **BeachChest**, then press **Continue** from any other part of Godot (the **Script** screen, say). You land in the 3D view with the chest selected.
8. Move the chest a little with the gizmo. The orange dot appears and the bottom line says **1 unsaved: the scene**. Press **Ctrl+Z**: both go away.

## Keys

| Key | What it does |
|---|---|
| Alt+Shift+E | Show the panel |
| Alt+Shift+1 | Show Home |

Each area you get later has its own number: Story 2, Direct 3, Audio 4, World 5, Play 6, Studio 7.

## If something is wrong

- **No Salt & Ember tab.** *Project > Project Settings > Plugins*: "Salt & Ember workspace" must be ticked.
- **Red lines in Output when the cove opens.** Ones that mention `scripts/islands` are an old island problem, not the panel's; the exercise still works.
- **The panel is empty, or a red line mentions `salt_ember`.** Show Claude the lines.
