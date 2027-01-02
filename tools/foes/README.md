# Great Mooring creature rigs

The private Tripo folders hold the Studio originals as `source.glb.bin`, the playable
`rigged.glb`, its material and the Godot imports. The original uses mesh compression.
Unpack it for Blender outside the game's import scan. Normal play needs only the
private library. No generation service is called during a rebuild.

From a task worktree with linked art, substitute the creature's name throughout.
Unshare before writing so the main library stays intact.

```powershell
py tools/art/art.py unshare assets/third_party/tripo/bristleback
npm install --prefix reports/decoder --ignore-scripts meshoptimizer@1.3.0
node tools/foes/decode.mjs bristleback
& 'C:/Program Files/Blender Foundation/Blender 4.4/blender.exe' -b -t 2 -P tools/foes/bristleback/build.py
C:/Godot/godot_console.exe --headless --path . --import
$model = 'res://assets/third_party/tripo/bristleback/rigged.glb'
py tools/anim/motion.py creature $model $model --out=C:/workspace/bristleback
```

Inspect each contact sheet and play the [fight preview](../../scenes/prototype/great_mooring/PLAYTEST.md).
For the Wickwing, judge colour in the game. Vertex colours in the model are masks
for the abdomen glow and the light coming through the wings.
