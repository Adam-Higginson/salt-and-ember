"""Decode with node tools/foes/decode.mjs guttergob first.
Blender 4.4: blender -b -t 2 -P tools/foes/guttergob/build.py

A territorial toad wants you off his stone but would rather not move.
He braces low, fills the near cheek first, lifts his chin, contracts and recoils.
All four webs planted except Hop and Hauled frames 4..14, when the scene owns
the flight arc. Front feet spread as he hangs, the heavier hind legs trail.
"""
from math import cos, pi, radians, sin
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
FOLDER = ROOT / "assets/third_party/tripo/guttergob"
FPS = 30
HEIGHT = .72
CHEEK = (.296, .33, .434)
CLIPS = dict(Watch=72, Inflate=30, Spit=27, Hop=18, Hauled=18, Flinch=16, Defeat=27)


def ease(t):
    t = min(1, max(0, t))
    return t*t*(3-2*t)


def bump(t, a, peak, b):
    return ease((t-a)/(peak-a)) * ease((b-t)/(b-peak))


def load_body():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "reports/decoder/guttergob.glb"))
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    for obj in meshes:
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = Matrix.Identity(4)
        obj.data.transform(world)
    corners = [v.co for obj in meshes for v in obj.data.vertices]
    x, y, z = zip(*corners)
    offset = Vector(((max(x)+min(x))/2, (max(y)+min(y))/2, min(z)))
    scale = HEIGHT/(max(z)-min(z))
    transform = Matrix.Rotation(pi / 2, 4, "Z") @ Matrix.Scale(scale, 4) @ Matrix.Translation(-offset)
    for obj in meshes:
        obj.data.transform(transform)
    return meshes


def rig_body(meshes):
    data = bpy.data.armatures.new("Guttergob")
    rig = bpy.data.objects.new("Guttergob", data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    controls = {"Root": (0, 0, 0), "Chest": (0, 0, .32), "Jaw": (0, .33, .33)}
    for side, s in (("L", 1), ("R", -1)):
        controls["Sac."+side] = (s*CHEEK[0], *CHEEK[1:])
        controls["Fore."+side] = (s*.28, .21, .19)
        controls["Hind."+side] = (s*.36, -.19, .19)
    for name, point in controls.items():
        bone = data.edit_bones.new(name)
        bone.head = point
        bone.tail = Vector(point) + Vector((0, .075, 0))
        if name != "Root":
            bone.parent = data.edit_bones["Root" if name in ("Chest", "Fore.L", "Fore.R",
                                                              "Hind.L", "Hind.R") else "Chest"]
    bpy.ops.object.mode_set(mode="OBJECT")
    for obj in meshes:
        groups = {key: obj.vertex_groups.new(name=key) for key in controls}
        obj.parent = rig
        obj.modifiers.new("Skin", "ARMATURE").object = rig
        for vertex in obj.data.vertices:
            x, y, z = vertex.co
            side = "L" if x > 0 else "R"
            x = abs(x)
            leg = ease((.26-z)/.17) * ease((x-.025)/.095)
            fore = ease((y+.07)/.15)
            sac = ease((.216-(Vector((x, y, z))-Vector(CHEEK)).length)/.11)
            jaw = ease((y-.24)/.16)*ease((.534-z)/.032)*ease((.2-x)/.14)
            # Support the belly between the legs when the chest compresses or pitches.
            # The root follows the flight arc during Hop and Hauled.
            support = 1-ease((z-.055)/.135)
            weights = {"Root": (1-leg)*support, "Fore."+side: leg*fore, "Hind."+side: leg*(1-fore),
                       "Sac."+side: (1-leg)*sac, "Jaw": (1-leg)*(1-sac)*jaw,
                       "Chest": (1-leg)*(1-sac)*(1-jaw)*(1-support)}
            biggest = sorted(weights, key=weights.get, reverse=True)[:4]
            total = sum(weights[key] for key in biggest)
            for key in biggest:
                if weights[key] > 0:
                    groups[key].add([vertex.index], weights[key]/total, "REPLACE")
    return rig


def pose(rig, clip, t):
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
    bones = rig.pose.bones
    chest = bones["Chest"]
    fill = recoil = squat = rise = gape = twist = pitch = 0
    if clip == "Watch":
        rise = .009*(1-cos(2*pi*t))
        twist = 2*sin(2*pi*t)**3
        fill = .06*bump(t, .46, .55, .72)
    elif clip == "Inflate":
        squat = .05*bump(t, 0, .19, .55)
        fill = ease((t-.11)/.78)
        pitch = 6*fill
        rise = .025*fill
    elif clip == "Spit":
        # One breath for the volley. The jaw leads each kick, the last empties him.
        seconds = t*CLIPS[clip]/FPS
        fill = 1
        for i, beat in enumerate((.10, .32, .54)):
            fill -= ease((seconds-beat+.055)/.135)/3
            gape += bump(seconds, beat-.08, beat, beat+.11)
            recoil += (.63+.14*i)*bump(seconds, beat-.04, beat+.055, beat+.18)
        rise = .025*fill + .045*recoil
        pitch = 6*fill + 10*recoil
        squat = .035*bump(seconds, .62, .74, .90)
    elif clip in ("Hop", "Hauled"):
        hauled = clip == "Hauled"
        squat = .067*(bump(t, 0, .145, .31)+bump(t, .69, .86, 1))
        air = bump(t, .19, .48, .81)
        pitch = (15 if hauled else -11)*air
        rise = .04*air
        gape = air if hauled else 0
        for side, s in (("L", 1), ("R", -1)):
            front = bones["Fore."+side]
            hind = bones["Hind."+side]
            wave = sin(t*4*pi+s*.8) if hauled else 0
            front.location = (s*.055*air, (.06+.04*wave)*air, (.04+.04*wave)*air)
            trail = bump(t, .22, .58, .8)
            hind.location = (s*.03*trail, -.09*trail, (.02-.06*wave)*trail)
            hind.rotation_euler.x = radians(-22*trail)
    elif clip == "Flinch":
        recoil = bump(t, 0, .23, .76)
        twist = 12*recoil
        pitch = 7*recoil
        squat = .046*bump(t, .31, .62, 1)
    elif clip == "Defeat":
        # Tries to hold in one last breath. Two leaking hiccups, then a heavy slump.
        fill = ease(t/.25) - .68*ease((t-.29)/.16) - .32*ease((t-.51)/.14)
        gasp = bump(t, .25, .35, .48)
        hiccup = bump(t, .49, .56, .68)
        recoil = bump(t, 0, .21, .49) + .42*hiccup
        rise = .047*fill
        pitch = 12*recoil + 5*gasp - 8*ease((t-.56)/.24)
        twist = 8*gasp - 6*hiccup + 5*ease((t-.6)/.24)
        squat = .035*bump(t, .35, .48, .58) + .11*ease((t-.56)/.22)
        gape = gasp + .7*hiccup
    chest.location = (0, -.061*recoil, rise-squat)
    chest.rotation_euler = (radians(pitch), 0, radians(twist))
    chest.scale = (1+.83*squat, 1+.39*squat, 1-1.49*squat)
    bones["Jaw"].location = (0, .04*gape, -.084*gape)
    bones["Jaw"].scale = (1-.28*gape, 1, 1)
    for side, s in (("L", 1), ("R", -1)):
        sac = bones["Sac."+side]
        puff = fill + .24*s*fill*(1-fill)
        sac.location = (s*.131*puff, .062*puff, .012*puff)
        sac.scale = (1+.86*puff, 1+.68*puff, 1+.84*puff)


def main():
    rig = rig_body(load_body())
    rig.animation_data_create()
    for bone in rig.pose.bones:
        bone.rotation_mode = "XYZ"
    for name, count in CLIPS.items():
        action = bpy.data.actions.new(name)
        rig.animation_data.action = action
        for frame in range(count+1):
            pose(rig, name, frame/count)
            for bone in rig.pose.bones:
                for key in ("location", "rotation_euler", "scale"):
                    bone.keyframe_insert(data_path=key, frame=frame)
        rig.animation_data.action = None
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        track.mute = True
    for track in rig.animation_data.nla_tracks:
        track.mute = False
    out = FOLDER / "rigged.glb"
    temp = FOLDER / "rigged.build.glb"
    bpy.ops.export_scene.gltf(filepath=str(temp), export_format="GLB", export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_force_sampling=True,
                              export_optimize_animation_size=False)
    temp.replace(out)


if __name__ == "__main__":
    main()
