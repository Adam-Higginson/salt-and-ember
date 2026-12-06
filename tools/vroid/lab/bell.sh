# bell.sh TAG [options]: build the bell ringer, flat renders beside the original -> sc/bell_TAG.png
S="$SCRATCH"; W="$PWD"; O=assets/third_party/vroid/bell_ringer_tucked; T=$1; shift
rm -rf $O; "/c/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b -P tools/vroid/head_on_body.py -- assets/third_party/meshy/bell_ringer/rig/rigged_character.glb C:/Godot/vroidmcp/lab-217/saves/bell_03.vrm $O "$@" 2>&1 | grep -E "^wrote|Error|Traceback|line |no eye" | cut -c1-900
cd $S && "/c/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b "$W/assets/third_party/vroid/bell_ringer_tucked/work/source.blend" -P diag/whole.py -- "$PWD/sc/$T" 2>&1 | grep -E "Traceback"
python -c "
from PIL import Image
n=['front','three','side']
s=Image.new('RGB',(600*3,1200))
for i,x in enumerate(n):
    s.paste(Image.open(f'sc/bo_{x}.png').convert('RGB'),(600*i,0)); s.paste(Image.open(f'sc/${T}_{x}.png').convert('RGB'),(600*i,600))
s.save('sc/bell_$T.png')"
