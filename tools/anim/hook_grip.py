"""Closes the twins' hands round the chain launcher's own handle (#873), here in Blender.

    blender -b --python tools/anim/hook_grip.py -- TWIN.glb LAUNCHER.glb OUT_FOLDER [PICTURE]

Each finger is bent joint by joint until its skin meets the handle, and the trigger finger
and the thumb are led to where they belong without going through anything. Writes
Hook_Grip.glb, which holds both hands and isn't a movement but four shapes a third of a
second apart, for the game to go between:

    0   ready    the trigger finger laid along the guard
    10  aiming   the trigger finger on the trigger
    20  firing   the trigger squeezed
    30  holding  everything clenched, for when it has your weight

and prints where the launcher sits in each hand, for HookPose.HELD.
"""

import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

SHAPES = ("ready", "aiming", "firing", "holding")
APART = 10
CURLED = ("Middle", "Ring", "Little")
JOINTS = ("Proximal", "Intermediate", "Distal")
THUMB = ("Metacarpal", "Proximal", "Distal")
MOST = (82, 100, 62)  # how far each joint of a finger can bend, in degrees
RAKE = 13.0  # how far the wrist drops below the barrel, as the handle leans
# Where the grip's middle sits from the middle knuckle: back to the wrist, and up to the thumb.
SET_BACK, SET_UP = -0.006, 0.013
SKIN = 0.0015  # how far the skin gives where it's pressed, in metres
# The handle as fit_launcher.py leaves it: how thick, how it leans, where it starts and
# ends, and the box of the body above it. The model's own surface has holes and folds.
THICK, LEAN, FOOT, TOP = 0.0185, 0.30, -0.085, 0.022
BODY = 0.030
# Where the finger and thumb tips go, on the launcher: right, forward, up. The first is
# from the side the palm is on.
GUARD, TRIGGER, PULLED = (0.024, 0.080, 0.020), (0.004, 0.056, 0.004), (0.004, 0.046, 0.003)
THUMB_RESTS, THUMB_CLAMPS = (-0.026, 0.020, 0.010), (-0.026, 0.024, 0.000)


def turn(axis, degrees):
    return Quaternion(axis, math.radians(degrees))


class Hand:
    """One hand's bones and skin, and the launcher put in it."""

    def __init__(self, rig, side):
        self.rig, self.side = rig, side
        self.space = rig.matrix_world.to_quaternion()
        self.wrist = self.head(side + "Hand")
        middle, index = self.head(side + "MiddleProximal"), self.head(side + "IndexProximal")
        little = self.head(side + "LittleProximal")
        along = (middle - self.wrist).normalized()
        across = index - little
        across = (across - along * across.dot(along)).normalized()
        palm = across.cross(along) if side == "Right" else along.cross(across)
        self.along, self.across, self.palm, self.middle = along, across, palm, middle
        self.frame = Matrix((along, across, palm)).transposed().to_4x4()
        self.frame.translation = middle
        self.skin = self.gather()
        self.seat()

    def head(self, name):
        return self.rig.matrix_world @ self.rig.pose.bones[name].head

    def gather(self):
        """The skin each bone moves, where it is now."""
        skin = {}
        look = bpy.context.evaluated_depsgraph_get()
        for thing in bpy.data.objects:
            if thing.type != "MESH" or thing.name.startswith(("Icosphere", "Gun")):
                continue
            names = {group.index: group.name for group in thing.vertex_groups}
            shown = thing.evaluated_get(look).data
            for before, after in zip(thing.data.vertices, shown.vertices):
                if not before.groups:
                    continue
                most = max(before.groups, key=lambda group: group.weight)
                name = names[most.group]
                if name.startswith(self.side):
                    skin.setdefault(name[len(self.side):], []).append(
                        thing.matrix_world @ after.co)
        return skin

    def seat(self):
        """The launcher in the palm: pushed out until the flat hand only just presses it."""
        lean = turn(self.palm, RAKE if self.side == "Left" else -RAKE)
        ahead, up = lean @ self.along, lean @ self.across
        right = ahead.cross(up)
        self.right = right
        flat = [p for p in self.skin["Hand"] if (p - self.wrist).dot(self.along) > 0.03
                and (p - self.middle).dot(self.across) < 0.02]
        for finger in CURLED:
            flat += self.skin[finger + "Proximal"]
        for step in range(90):
            out = 0.018 + step * 0.0005
            at = self.middle + self.along * SET_BACK + self.across * SET_UP + self.palm * out
            place = Matrix((right, ahead, up)).transposed().to_4x4()
            place.translation = at
            self.place, self.inside = place, place.inverted()
            if self.deepest(flat) < SKIN * 1.6:
                break
        print(self.side, "palm to handle", round(out, 4), "deepest", round(self.deepest(flat), 4))

    def deepest(self, points):
        worst = -1.0
        for point in points:
            at = self.inside @ point
            if at.z > TOP:
                into = min(at.z - TOP, BODY - abs(at.x))
            elif at.z < FOOT:
                into = at.z - FOOT
            else:
                into = THICK - math.hypot(at.x, (at.y - 0.003 - at.z * LEAN) * 0.96)
            worst = max(worst, into)
        return worst

    def on_gun(self, place):
        """A place on the launcher; its first number is from the palm's side."""
        side = 1 if self.side == "Right" else -1
        return self.place @ Vector((place[0] * side, place[1], place[2]))

    def pose(self, finger, joints, turns):
        """A finger's skin and joints with each joint turned (each in the hand's space)."""
        heads = [self.head(self.side + finger + joint) for joint in joints]
        so_far, at, skin, whole = Quaternion(), heads[0], [], []
        for i, joint in enumerate(joints):
            if i:
                at = at + so_far @ (heads[i] - heads[i - 1])
            so_far = so_far @ turns[i]
            whole.append(so_far.copy())
            skin.append([at + so_far @ (p - heads[i]) for p in self.skin.get(finger + joint, [])])
        return skin, whole

    def way(self, finger, joints):
        heads = [self.head(self.side + finger + joint) for joint in joints]
        return (heads[-1] - heads[0]).normalized()

    def bends(self, finger, joints, angles, splay=0.0):
        """How each joint turns to close by `angles`, the first also turned sideways."""
        way = self.way(finger, joints)
        axis = way.cross(self.palm).normalized()
        turns = [turn(axis, angle) for angle in angles]
        turns[0] = turn(self.palm, splay) @ turns[0]
        return turns

    def curl(self, finger, extra=0.0):
        """Closes a finger until each part of it presses the handle."""
        angles, stopped = [0.0, 0.0, 0.0], [False] * 3
        press = SKIN + extra
        # Fingers come together as they close.
        way = self.way(finger, JOINTS)
        gather = math.degrees(math.atan2(way.dot(self.across), way.dot(self.along))) * 0.8
        gather *= 1 if self.side == "Right" else -1
        while not all(stopped):
            for i in range(3):
                if stopped[i]:
                    continue
                angles[i] += (1.6, 2.0, 1.2)[i]
                skin, _ = self.pose(finger, JOINTS, self.bends(finger, JOINTS, angles, gather))
                touching = [self.deepest(part) > press if part else False for part in skin]
                if angles[i] >= MOST[i] or any(touching[i:]):
                    # What it touched with stops, and everything before it.
                    last = max([j for j in range(i, 3) if touching[j]], default=i)
                    if angles[i] < MOST[i]:
                        angles[i] -= (1.6, 2.0, 1.2)[i]
                    for j in range(last + 1):
                        stopped[j] = True
        return self.bends(finger, JOINTS, angles, gather), angles

    def tip(self, skin, way):
        """The pad of the last joint: the palm's side of its far end."""
        end = sorted(skin, key=lambda p: -p.dot(way))[:max(4, len(skin) // 3)]
        return sum(end, Vector()) / len(end)

    def reach(self, finger, joints, goal, low, high, start):
        """Finds the bends that bring the tip to `goal` without going into anything."""
        random.seed(873)
        middle_way = self.way(finger, joints)

        def made(values):
            turns = self.bends(finger, joints, values[:3], values[3])
            if len(values) > 4:
                # The root of the thumb rolls round the hand as well.
                turns[0] = turn(self.along, values[4]) @ turns[0]
            return turns

        def cost(values):
            skin, whole = self.pose(finger, joints, made(values))
            tip = self.tip(skin[2], whole[2] @ middle_way)
            into = sum(max(0.0, self.deepest(part) - SKIN) for part in skin if part)
            # Joints that share the work look like a finger.
            strain = sum((a - b) ** 2 for a, b in zip(values, start)) * 2e-7
            return (tip - goal).length + into * 5 + strain

        best, least, wide = list(start), cost(start), 24.0
        for _ in range(1100):
            tried = [min(h, max(l, v + random.gauss(0, wide)))
                     for v, l, h in zip(best, low, high)]
            worth = cost(tried)
            if worth < least:
                best, least = tried, worth
            wide = max(1.0, wide * 0.993)
        print(self.side, finger, [round(v) for v in best], "off by", round(least, 4))
        return made(best)

    def shapes(self):
        """Every finger's turns for each shape."""
        firm = {}
        easy = {}
        for finger in CURLED:
            easy[finger], angles = self.curl(finger)
            firm[finger], _ = self.curl(finger, 0.0015)
            print(self.side, finger, [round(a) for a in angles])
        low, high = [0, 5, 3, -30], [80, 95, 45, 30]
        index = [self.reach("Index", JOINTS, self.on_gun(spot), low, high, start)
                 for spot, start in ((GUARD, [12, 14, 8, 0]), (TRIGGER, [25, 45, 25, 0]),
                                     (PULLED, [32, 55, 30, 0]))]
        index.append(self.curl("Index", 0.001)[0])
        low, high = [-40, 0, 0, -50, -70], [60, 60, 65, 50, 70]
        thumb = [self.reach("Thumb", THUMB, self.on_gun(spot), low, high, [10, 25, 25, 0, 0])
                 for spot in (THUMB_RESTS, THUMB_CLAMPS)]
        thumbs = [thumb[0], thumb[0], thumb[0], thumb[1]]
        return [dict(firm if shape == "holding" else easy, Index=index[i], Thumb=thumbs[i])
                for i, shape in enumerate(SHAPES)]


def key(hand, shapes, at_rest):
    """The shapes as keys on the finger bones, over the pose the twin came in."""
    rig, inner = hand.rig, hand.space
    for number, shape in enumerate(shapes):
        for finger, turns in shape.items():
            joints = THUMB if finger == "Thumb" else JOINTS
            carried = Quaternion()
            for joint, bend in zip(joints, turns):
                bone = rig.pose.bones[hand.side + finger + joint]
                whole = carried @ bend
                basis, posed = at_rest[bone.name]
                own = inner.inverted() @ whole @ inner
                above = inner.inverted() @ carried @ inner
                bone.rotation_mode = "QUATERNION"
                bone.rotation_quaternion = basis @ posed.inverted() @ above.inverted() @ own @ posed
                bone.keyframe_insert("rotation_quaternion", frame=number * APART)
                carried = whole


def picture(hands, guns, path):
    """Both hands from each side in every shape, to judge by eye."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "OBJECT"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x = scene.render.resolution_y = 420
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    bpy.context.collection.objects.link(camera)
    camera.data.lens, camera.data.clip_start = 70, 0.30
    scene.camera = camera
    for thing in bpy.data.objects:
        if thing.type == "MESH":
            thing.color = (0.95, 0.68, 0.5, 1)
    for gun in guns:
        gun.color = (0.35, 0.45, 0.6, 1)
    for hand in hands:
        for shape in (0, 1, 3):
            scene.frame_set(shape * APART)
            basis = hand.place.to_3x3()
            for view, way in enumerate(((1, 0.1, 0), (-1, 0.1, 0), (0.5, 1, 0), (-0.6, 0.8, -0.5))):
                way = basis @ Vector(way).normalized()
                at = hand.place @ Vector((0, 0.01, -0.01))
                camera.location = at + way * 0.42
                back, up = way, basis @ Vector((0, 0, 1))
                side = up.cross(back).normalized()
                frame = Matrix((side, back.cross(side), back)).transposed().to_4x4()
                frame.translation = camera.location
                camera.matrix_world = frame
                scene.render.filepath = "%s_%s_%d_%d.png" % (path, hand.side, shape, view)
                bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera)


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=words[1])
    gun = next(thing for thing in bpy.data.objects if thing.type == "MESH")
    gun.data.transform(gun.matrix_world)
    gun.matrix_world = Matrix.Identity(4)
    gun.name = "Gun"
    bpy.ops.import_scene.gltf(filepath=words[0])
    rig = next(thing for thing in bpy.data.objects if thing.type == "ARMATURE")
    rig.animation_data_clear()
    bpy.context.view_layer.update()
    at_rest = {bone.name: (bone.matrix_basis.to_quaternion(), bone.matrix.to_quaternion())
               for bone in rig.pose.bones}
    hands = [Hand(rig, side) for side in ("Right", "Left")]
    made = [hand.shapes() for hand in hands]
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new("Hook_Grip")
    guns = []
    for hand, shapes in zip(hands, made):
        key(hand, shapes, at_rest)
        held = hand.frame.inverted() @ hand.place
        # Godot's axes for the launcher: -z ahead, +y up.
        held = held @ Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
        print("HELD", hand.side, "Transform3D(" + ", ".join(
            "%.4f" % held[row][column] for row in range(3) for column in range(3))
            + ", %.4f, %.4f, %.4f)" % tuple(held.translation))
        copy = gun.copy()
        copy.matrix_world = hand.place
        bpy.context.collection.objects.link(copy)
        guns.append(copy)
    gun.hide_render = True
    if len(words) > 3:
        picture(hands, guns, words[3])
    for thing in list(bpy.data.objects):
        if thing.type == "MESH":
            bpy.data.objects.remove(thing)
    # A speck of skin: without a mesh the bones would not come through as a skeleton.
    mesh = bpy.data.meshes.new("char1")
    mesh.from_pydata([(0, 0, 80), (1, 0, 80), (0, 1, 80)], [], [(0, 1, 2)])
    skin = bpy.data.objects.new("char1", mesh)
    bpy.context.collection.objects.link(skin)
    skin.parent = rig
    for bone in rig.data.bones:
        skin.vertex_groups.new(name=bone.name)
    skin.vertex_groups["Hips"].add([0, 1, 2], 1.0, "REPLACE")
    skin.modifiers.new("Armature", "ARMATURE").object = rig
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, APART * (len(SHAPES) - 1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(words[2], "Hook_Grip.glb"),
                              export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIONS", export_yup=True)


if __name__ == "__main__":
    main()
