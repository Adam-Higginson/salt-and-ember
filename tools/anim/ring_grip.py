"""Closes the twins' hands round the lantern's ring (#961), by the method of hook_grip.py.

    blender -b --python tools/anim/ring_grip.py -- TWIN.glb OUT_FOLDER [PICTURE]

Each finger is bent joint by joint until its skin meets a bar as thick as the ring,
and the thumb is led round the other side of it. Writes Ring_Grip.glb, which holds
both hands and isn't a movement but two shapes a third of a second apart, for the
game to go between:

    0    holding   closed round it
    10   tighter   pressing into it, for when you hold on tighter

and prints how far out from each palm the bar lies, for FilmLimbs.HELD_OUT (left,
then right); ALONG is its HELD_ALONG. Copy each twin's file over
assets/placeholder/anims/ring/Ring_Grip_boy.glb or Ring_Grip_girl.glb.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hook_grip as H  # noqa: E402

FINGERS = ("Index", "Middle", "Ring", "Little")
# Where the wire lies past the middle knuckle, at the crease of the fingers.
ALONG = 0.002
# The ring's wire, in metres.
ROUND = 0.0065
# What the clip and its file are called.
NAME = "Ring_Grip"
# How far the outer joints stay short of the bar in the easy shape, in degrees.
EASY = (2, 14, 18)


class Hand(H.Hand):
    """One hand, with the ring's wire laid across it."""

    def seat(self):
        """The bar across the palm, at the foot of the fingers: brought in until the flat hand only just presses it."""
        # The heel of the thumb stands proud of the palm: leave that side out, as hook_grip.py does.
        flat = [p for p in self.skin["Hand"] if (p - self.wrist).dot(self.along) > 0.03
                and (p - self.middle).dot(self.across) < 0.012]
        for finger in FINGERS:
            flat += self.skin[finger + "Proximal"]
        # From well off the palm inwards: the wire is thin, and started inside the hand
        # it can lie between the skin's points and seem to touch nothing.
        for step in range(90):
            out = 0.050 - step * 0.0005
            at = self.middle + self.along * ALONG + self.palm * out
            # x along the bar, towards the first finger; y along the hand; z out of the palm.
            place = Matrix((self.across, self.along, self.palm)).transposed().to_4x4()
            place.translation = at
            self.place, self.inside = place, place.inverted()
            if self.deepest(flat) > H.SKIN:
                break
        print(self.side, "palm to bar", round(out, 4), "deepest", round(self.deepest(flat), 4))

    def deepest(self, points):
        worst = -1.0
        for point in points:
            at = self.inside @ point
            if abs(at.x) < 0.09:
                worst = max(worst, ROUND - math.hypot(at.y, at.z))
        return worst

    def shapes(self):
        easy, firm, angles_of = {}, {}, {}
        for finger in FINGERS:
            _, angles = self.curl(finger)
            _, pressed = self.curl(finger, 0.002)
            way = self.way(finger, H.JOINTS)
            gather = math.degrees(math.atan2(way.dot(self.across), way.dot(self.along))) * 0.8
            gather *= 1 if self.side == "Right" else -1
            easy[finger] = self.bends(finger, H.JOINTS, [a - e for a, e in zip(angles, EASY)], gather)
            firm[finger] = self.bends(finger, H.JOINTS, [max(a, p) + 4 for a, p in zip(angles, pressed)], gather)
            angles_of[finger] = [round(a) for a in pressed]
        print(self.side, "bends", angles_of)
        low, high = [-40, 0, 0, -50, -70], [60, 60, 65, 50, 70]
        thumbs = [self.reach("Thumb", H.THUMB, goal, low, high, self.thumb_start())
                  for goal in self.thumb_goals(easy)]
        return [dict(easy, Thumb=thumbs[0]), dict(firm, Thumb=thumbs[1])]

    def thumb_start(self):
        """The bends the search for the thumb's begins from."""
        return [10, 25, 25, 0, 0]

    def thumb_goals(self, easy):
        """Where the thumb's tip goes in each shape: over the outside of the closed first finger."""
        skin, _ = self.pose("Index", H.JOINTS, easy["Index"])
        over = sum(skin[1], Vector()) / len(skin[1])
        out = (over - self.place.translation).normalized()
        return [over + out * gap for gap in (0.013, 0.008)]


def key(hand, shapes, at_rest):
    rig, inner = hand.rig, hand.space
    for number, shape in enumerate(shapes):
        for finger, turns in shape.items():
            joints = H.THUMB if finger == "Thumb" else H.JOINTS
            carried = H.Quaternion()
            for joint, bend in zip(joints, turns):
                bone = rig.pose.bones[hand.side + finger + joint]
                whole = carried @ bend
                basis, posed = at_rest[bone.name]
                own = inner.inverted() @ whole @ inner
                above = inner.inverted() @ carried @ inner
                bone.rotation_mode = "QUATERNION"
                bone.rotation_quaternion = basis @ posed.inverted() @ above.inverted() @ own @ posed
                bone.keyframe_insert("rotation_quaternion", frame=number * H.APART)
                carried = whole


def picture(hands, path):
    """Both hands from each side in both shapes, the wire in them, to judge by eye."""
    bars = []
    for hand in hands:
        bpy.ops.mesh.primitive_cylinder_add(radius=ROUND, depth=0.14)
        bar = bpy.context.object
        bar.name = "Bar"
        bar.matrix_world = hand.place @ Matrix.Rotation(math.pi / 2, 4, "Y")
        bars.append(bar)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "OBJECT"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x = scene.render.resolution_y = 420
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    bpy.context.collection.objects.link(camera)
    camera.data.lens, camera.data.clip_start = 70, 0.01
    scene.camera = camera
    for thing in bpy.data.objects:
        if thing.type == "MESH":
            thing.color = (0.35, 0.45, 0.6, 1) if thing.name.startswith("Bar") else (0.95, 0.68, 0.5, 1)
    for hand in hands:
        for shape in (0, 1):
            scene.frame_set(shape * H.APART)
            for view, way in enumerate(((1, 0.05, 0.05), (-1, 0.05, 0.05), (0.2, 0.2, 1), (0.2, -0.3, -1))):
                basis = hand.place.to_3x3()
                way = (basis @ Vector(way)).normalized()
                camera.location = hand.place.translation + way * 0.45
                up = basis @ Vector((0, 1, 0))
                side = up.cross(way).normalized()
                frame = Matrix((side, way.cross(side), way)).transposed().to_4x4()
                frame.translation = camera.location
                camera.matrix_world = frame
                scene.render.filepath = "%s_%s_%d_%d.png" % (path, hand.side, shape, view)
                bpy.ops.render.render(write_still=True)
    for thing in bars + [camera]:
        bpy.data.objects.remove(thing)


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=words[0])
    rig = next(thing for thing in bpy.data.objects if thing.type == "ARMATURE")
    rig.animation_data_clear()
    bpy.context.view_layer.update()
    at_rest = {bone.name: (bone.matrix_basis.to_quaternion(), bone.matrix.to_quaternion())
               for bone in rig.pose.bones}
    hands = [Hand(rig, side) for side in ("Right", "Left")]
    made = [hand.shapes() for hand in hands]
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(NAME)
    for hand, shapes in zip(hands, made):
        key(hand, shapes, at_rest)
        held = hand.frame.inverted() @ hand.place
        print("HELD_OUT", hand.side, round(held.translation.z, 4))
    if len(words) > 2:
        picture(hands, words[2])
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
    scene.frame_start, scene.frame_end = 0, H.APART
    bpy.ops.export_scene.gltf(filepath=os.path.join(words[1], NAME + ".glb"),
                              export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIONS", export_yup=True)


if __name__ == "__main__":
    main()
