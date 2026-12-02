# Re-taking the editor guide's pictures

These are the pictures in `docs/working-in-the-editor.md`. Re-take one when the tool it shows changes: a field is renamed, a panel moves, the overlay is laid out differently. This page is for Claude; it is the recipe used on 2 December 2026.

It is a written recipe, not a tool. If the pictures need re-taking often, turn it into a script under `tools/` in its own code PR.

## What you need

- The art cloned and imported in your worktree (see the `art-assets` skill). Without it the pieces show as plain boxes.
- Your own editor, opened with `tools/godot_ai/open_editor.sh`, and its `session_id` (see the `seeing-the-game` skill). Close it with `tools/godot_ai/close_editor.sh`.
- Python with Pillow, for the boxes and numbers.

## The pictures

All editor pictures are of the whole editor window at 2500 x 1400. Box positions are in that picture's pixels, before any crop.

| File | Scene | Selected node | Crop | Boxes (number: left, top, right, bottom) |
|---|---|---|---|---|
| `editor-map.jpg` | `home_island.tscn` | `/HomeIsland/Terrain` | none | 1: 16,114,432,742. 2: 16,752,432,1386. 3: 446,226,2056,1040. 4: 2068,114,2486,742. 5: 446,1098,2056,1386. 6: 2176,56,2484,102 |
| `terrain-tools.jpg` | the same capture | the same | 0,104,2064,1400 | 1: 58,234,324,270. 2: 444,228,480,824. 3: 610,1112,1334,1206. 4: 486,1044,2054,1092 |
| `path-points.jpg` | `home_island.tscn` | `/HomeIsland/Lines/Paths/JettyToJettyCottage` | 0,104,2500,1100 | 1: 92,690,350,724. 2: 1310,610,1420,720. 3: 2070,376,2462,730 |
| `trigger.jpg` | `home_waters.tscn`, first exercise done | `/HomeWaters/CutsceneDemo/StoryTrigger` | 0,104,2500,1100 | 1: 78,696,324,728. 2: 1070,440,1400,800. 3: 2070,612,2462,660 |
| `beat-preset.jpg` | `home_waters.tscn`, untouched | `/HomeWaters/StartAtBeat` | 2060,105,2490,750 | 1 (in the cropped picture): 14,276,396,318 |
| `gate-editor.jpg` | `home_waters.tscn`, second exercise done | `/HomeWaters/CutsceneDemo/GateStandIn` | 0,104,2500,980 | 1: 78,696,260,728. 2: 1170,500,1330,660. 3: 2256,392,2462,478 |
| `game-beat.jpg` | the game, first exercise | | none | none |
| `overlay.jpg` | the game, first exercise, F1 pressed | | none | 1: 36,36,966,318. 2: 36,462,1206,618 (in the game's 1440 x 810 picture) |
| `game-gate.jpg` | the game, second exercise | | none | none |

The box positions will shift if the Scene dock is scrolled differently or the layout changes. Look at each marked picture before you commit it.

## The steps

**1. Put the exercise's files in place.** Make the end state of the first exercise (or the second) as files in your worktree, following the guide's own steps. Don't commit them. For the game pictures, also set the beat on `StartAtBeat` in the trial `home_waters.tscn`: an `ext_resource` for `res://data/beats/demo_sit.tres` and `preset = ExtResource(...)` on the node.

**2. Aim the editor's camera, with the editor closed.** The editor reads a camera state file when it opens a scene. Write one per scene at `.godot/editor/<scene file name>-editstate-<md5 of the scene's res:// path>.cfg`:

```
[editor_states]

3D={
"show_grid": false,
"show_origin": false,
"viewports": [{
"distance": 30.0,
"grid": false,
"orthogonal": false,
"position": Vector3(39.0, 2.0, 21.0),
"x_rotation": 0.55,
"y_rotation": -1.0
}]
}
```

Those values are the ones used for `home_island.tscn`. For `home_waters.tscn`: position `(32.5, 3.5, 22.5)`, distance `14`, x `0.45`, y `-1.0` for the trigger, and position `(31.7, 4.2, 22.5)`, distance `9`, x `0.3`, y `-1.0` for the slab. The editor only writes this file itself when a scene is saved, so yours is not overwritten.

**3. Open your editor and select the node.** Use godot-ai `scene_open`, then `editor_manage` with `selection_set`. The Inspector then shows that node.

**4. Save a picture of the editor window.** godot-ai's own screenshot covers only the 3D view, so save the whole window. This PowerShell saves one process's main window and nothing else on the screen (the editor's process id is in godot-ai's session list):

```powershell
param([int]$ProcessId, [string]$Out, [int]$Width = 2500, [int]$Height = 1400)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class WinCap {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int ht, bool repaint);
}
"@
[void][WinCap]::SetProcessDPIAware()
$h = (Get-Process -Id $ProcessId).MainWindowHandle
[void][WinCap]::ShowWindow($h, 9)
[void][WinCap]::MoveWindow($h, 40, 40, $Width, $Height, $true)
Start-Sleep -Milliseconds 1200
$r = New-Object WinCap+RECT
[void][WinCap]::GetWindowRect($h, [ref]$r)
$bmp = New-Object System.Drawing.Bitmap ($r.Right - $r.Left), ($r.Bottom - $r.Top)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$dc = $g.GetHdc()
[void][WinCap]::PrintWindow($h, $dc, 2)
$g.ReleaseHdc($dc)
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
```

Wait three or four seconds after selecting a node before you save. Save into your scratchpad, not the repo.

**5. Take the game pictures.** Run the trial scene with godot-ai `project_run` (`mode` custom, `autosave` false). The game runs inside the editor's Game tab, and the window picture shows it as plain grey, so have the game save its own picture with `game_eval`:

```gdscript
var tree: SceneTree = Engine.get_main_loop() as SceneTree
var img: Image = tree.root.get_texture().get_image()
return img.save_png("<a path in your scratchpad>")
```

- **Typed code only.** The project treats untyped code as an error.
- **Eight seconds at most** for each `game_eval` call. Split longer waits across calls.
- **F1:** godot-ai `game_manage` with `input_key`.
- **Moving the talk on:** godot-ai's `input_action` does not do it. Send a pressed and then a released `InputEventAction` for `interact` through `Input.parse_input_event`, about half a second apart, while the `Conversation` node's `is_active()` is true.
- **Reaching a trigger:** set the `Player3D` node's `global_position` to a point inside the trigger's box.

**6. Mark the pictures.** Draw each box as a 5-pixel outline in orange `(255, 170, 30)` with a numbered orange disc at its top left corner (top right for `beat-preset.jpg`). Crop, then shrink editor pictures to 1600 wide and game pictures to 1280 wide, and save as JPEG at quality 88.

**7. Put everything back.** Stop the game, close your editor, restore the trial files, delete the two camera state files, and check `git status` lists only the pictures you meant to change.

## Things that caught me out

- The first editor window was too small to show the Inspector. Size it to 2500 x 1400.
- The Inspector says **ID** where the code says `id`. Check the guide's field names against the picture.
- At the trigger's spot the editor shows grass, and the running game shows an earth path.
- The F1 overlay's log covers its flags list once several flags are set, so take `overlay.jpg` early in the talk.
