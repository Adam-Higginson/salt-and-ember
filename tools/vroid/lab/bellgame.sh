# bellgame.sh TAG [options]: build, import, photograph in game -> sc/game_TAG.png
S="$SCRATCH"; T=$1; shift
bash $S/bell.sh $T "$@" | grep -o 'Trace.*\|.*Error.*\|line [0-9]*.*'
G=C:/Godot/godot_console.exe
$G --headless --path . --import >/dev/null 2>&1; python tools/meshy/retarget_import.py meshy_graft assets/third_party/vroid/bell_ringer_tucked/model.glb >/dev/null; $G --headless --path . --import >/dev/null 2>&1
rm -rf $S/g_$T; bash tools/vroid/compare.sh $S/g_$T bell_ringer_ref bell_ringer_tucked 2>&1 | grep -i error | head -5
cd $S && python -c "
from PIL import Image
d='g_$T/'
f=['neutral','joy','sorrow','angry','surprised','blink']
s=Image.new('RGB',(700*6,1000))
s.paste(Image.open(d+'bell_ringer_ref_close_front_neutral.png').crop((370,250,1070,750)),(0,0))
s.paste(Image.open(d+'bell_ringer_ref_close_angle_neutral.png').crop((550,250,1250,750)),(700,0))
s.paste(Image.open(d+'bell_ringer_tucked_close_angle_neutral.png').crop((550,250,1250,750)),(1400,0))
s.paste(Image.open(d+'bell_ringer_ref_talk_angle_neutral.png').crop((370,100,1070,600)),(2100,0))
s.paste(Image.open(d+'bell_ringer_tucked_talk_angle_neutral.png').crop((370,100,1070,600)),(2800,0))
s.paste(Image.open(d+'bell_ringer_tucked_look_down.png').crop((370,250,1070,750)),(3500,0))
for i,x in enumerate(f):
    s.paste(Image.open(d+f'bell_ringer_tucked_close_front_{x}.png').crop((370,250,1070,750)),(700*i,500))
s.resize((2100,500)).save('sc/game_$T.png')"
