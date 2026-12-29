"""Blender 4.4, run from project root in background. The ship slips left;
the sea catches the heavy base, then the lip of stone arrests it twice.
Contact at 2.88 s (sea), 7.32 s (shelf), 8.28 s (settled). No self motion.
"""
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(Path("assets/placeholder/guardian.glb").resolve()))
scene = bpy.context.scene
scene.render.fps = 30
scene.frame_start, scene.frame_end = 0, 270
rig = bpy.data.objects.new("Drift", None)
scene.collection.objects.link(rig)
for obj in list(scene.objects):
    if obj != rig and not obj.parent:
        obj.parent = rig
rig.scale = (1.85,) * 3
# Relative to the first ledge. Godot's up is Blender Z.
for sec, x, height, z, roll, pitch, yaw in [
    (0,-2.59,1.65,-.70,0,0,0), (2.2,-6,1.65,-.7,0,0,0),
    (2.5,-6.39,1.34,-.48,-.39,.08,-.04),
    (2.88,-6.58,.09,-.28,-1.15,.23,-.23),
    (2.99,-6.6,-.035,-.25,-1.48,.31,-.25),
    (3.27,-6.47,.19,-.22,-1.81,.20,-.34),
    (3.66,-6.11,.08,-.11,-1.39,-.06,-.42),
    (4.18,-5.52,.2,.14,-1.62,-.18,-.43),
    (4.89,-4.41,.055,.38,-1.37,.05,-.32),
    (5.65,-3.29,.21,.65,-1.66,.18,-.19),
    (6.29,-2.24,.21,.66,-1.44,-.09,-.13),
    (6.65,-1.68,.49,.53,-1.34,.15,-.12),
    (6.91,-1.06,.81,.5,-1.21,.11,-.09),
    (7.32,-.18,.79,.14,-1.29,.21,-.02),
    (7.49,.065,.79,.05,-1.68,.12,.08),
    (7.77,-.033,.766,.015,-1.43,.04,.06),
    (8.04,.011,.76,0,-1.57,.07,.04),
    (8.28,0,.754,0,-1.535,.06,.04),(9,0,.754,0,-1.535,.06,.04)
]:
    rig.location = x,-z,height
    rig.rotation_euler = pitch,-roll,yaw
    for channel in ("location","rotation_euler"):
        rig.keyframe_insert(channel, frame=sec*30)
for curve in rig.animation_data.action.fcurves:
    for key in curve.keyframe_points:
        key.handle_left_type = key.handle_right_type = 'AUTO_CLAMPED'
    if curve.data_path != "location":
        continue
    keys = curve.keyframe_points
    if curve.array_index == 0:
        # Same speed as the cutter right through release.
        keys[0].interpolation = 'LINEAR'
        keys[1].handle_right_type = 'FREE'
        keys[1].handle_right = (69, -6.155)
    elif curve.array_index == 2:
        # Ballistic until the water catches the cage, then absorb over three frames.
        for index, velocity in [(1, 0), (2, -2.07), (3, -4.52)]:
            key = keys[index]
            key.handle_left_type = key.handle_right_type = 'FREE'
            for side, other in [('left', index - 1), ('right', index + 1)]:
                dx = (keys[other].co.x - key.co.x) / 3
                setattr(key, 'handle_' + side, (key.co.x + dx, key.co.y + dx*velocity/30))
    curve.update()

out = ['[gd_resource type="Animation" format=3]', '', '[resource]', 'length = 9.0']
for i, prop in enumerate(("position","rotation")):
    values = []
    for f in range(271):
        scene.frame_set(f)
        x,y,z = rig.rotation_euler if i else rig.location
        values.append(f'Vector3({x:.5f}, {z:.5f}, {-y:.5f})')
    prefix = f'tracks/{i}/'
    out.extend(prefix + line for line in ['type = "value"',f'path = NodePath(".:{prop}")',
        'keys = {\n"times": PackedFloat32Array('+', '.join(f'{f/30:.6f}' for f in range(271))+
        '),\n"transitions": PackedFloat32Array('+', '.join(['1']*271)+
        '),\n"update": 0,\n"values": ['+', '.join(values)+']\n}'])
Path("scenes/prototype/first_voyage/drift.tres").write_text('\n'.join(out)+'\n',encoding="utf-8")
