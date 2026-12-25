"""The briarthorn's moves in a fight, animated in Blender (#902).

briarthorn_moves.blend is the source: open it, pick an action on the Briarthorn armature,
move its ten bones and save. Then

    blender -b tools/anim/briarthorn/briarthorn_moves.blend \
        --python tools/anim/briarthorn/briarthorn_moves.py -- export assets/placeholder/briar/moves.glb

writes what the game plays (scripts/combat/stumpback_rig.gd). The bark itself is Tripo's and
isn't in the file; with the art here, the pictures below are drawn wearing it.

    blender -b --python tools/anim/briarthorn/briarthorn_moves.py -- make [--again]

made the file in the first place, from the key poses below. It won't write over the .blend
without --again, which throws away anything changed in it by hand.

    blender -b tools/anim/briarthorn/briarthorn_moves.blend \
        --python tools/anim/briarthorn/briarthorn_moves.py -- sheet OUT_FOLDER [CLIP ...]

draws each clip as a row of pictures. Poses are in degrees and in the game's space: x its
left, y up, z the way it faces.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
BLEND = os.path.join(HERE, "briarthorn_moves.blend")
BODY = os.path.normpath(os.path.join(HERE, "../../../assets/third_party/tripo/stumpback/Stumpback.glb"))
FPS = 30
# Where each bone turns, as the body was built (its source_files/build.py), and its parent.
BONES = {
    "Trunk": ((0, -.15, 0), None), "Bud": ((.129, .34, 0), "Trunk"),
    "ArmL": ((.222, .072, 0), "Trunk"), "FistL": ((.335, -.075, .015), "ArmL"),
    "LegL": ((.11, -.179, 0), "Trunk"), "FootL": ((.16, -.34, 0), "LegL"),
    "ArmR": ((-.222, .072, 0), "Trunk"), "FistR": ((-.335, -.075, .015), "ArmR"),
    "LegR": ((-.11, -.179, 0), "Trunk"), "FootR": ((-.16, -.34, 0), "LegR"),
}
PIVOT = {n: Vector((v[0] * 1.7, (v[1] + .47441) * 1.7, v[2] * 1.7)) for n, (v, _) in BONES.items()}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def turn(x=0.0, y=0.0, z=0.0):
    """Degrees, turned in the order the game turns them."""
    return (Quaternion(Y, math.radians(y)) @ Quaternion(X, math.radians(x))
            @ Quaternion(Z, math.radians(z)))


def pose(trunk=(8, 0, 0), arm=(25, 18, 8), bend=25, armr=None, bendr=None, legs=(0, 0),
         feet=(0, 0), wide=0, bud=(0, 0, 0), air=0.0, on=0.0, down=0.0):
    """One pose. An arm is (swung forward, turned in, spread out); legs and feet are (left,
    right), swung forward, measured against the ground and not the body. air is how far its
    feet are off the ground, on how far forward its body is thrown, down how far it sinks."""
    armr = arm if armr is None else armr
    bendr = bend if bendr is None else bendr
    t = turn(*trunk)
    out = {"Trunk": t, "Bud": turn(*bud),
           "ArmL": turn(-arm[0], -arm[1], arm[2]), "FistL": turn(-bend),
           "ArmR": turn(-armr[0], armr[1], -armr[2]), "FistR": turn(-bendr)}
    low = 9.0
    for i, side in enumerate("LR"):
        s = 1 if side == "L" else -1
        leg = turn(-legs[i], 0, s * wide)
        foot = turn(-feet[i])
        out["Leg" + side] = t.inverted() @ leg
        out["Foot" + side] = leg.inverted() @ foot
        # The sole, wherever this leaves it, is what stands on the ground.
        hip = t @ (PIVOT["Leg" + side] - PIVOT["Trunk"])
        ankle = hip + leg @ (PIVOT["Foot" + side] - PIVOT["Leg" + side])
        for toe in (-.11, .15):
            low = min(low, (ankle + foot @ Vector((0, -PIVOT["Foot" + side].y, toe))).y)
    height = air - low - down
    out["at"] = Vector((0, height, on)) - Vector((0, PIVOT["Trunk"].y, 0))
    return out


GUARD = dict(trunk=(10, 0, 0), arm=(30, 22, 8), bend=35)
STUCK = dict(trunk=(48, -30, 4), armr=(58, 34, -4), bendr=14, arm=(-22, 6, 38), bend=30,
             legs=(28, -22), wide=6, on=.12)
SLUMP = dict(trunk=(30, 0, 4), arm=(24, 4, 10), bend=4, legs=(6, -6), wide=8, down=.05)
DAZED = dict(trunk=(-34, 0, 0), arm=(-18, 0, 46), bend=10, legs=(62, 54), feet=(30, 24), wide=15,
             bud=(0, 0, 20), on=-.12)
ROOTED = dict(trunk=(52, 0, 0), arm=(60, 26, 6), bend=12, legs=(-12, -12), wide=12, on=.1)


def w(base, **more):
    return pose(**{**base, **more})


# clip: (whether it goes round, [(frame, pose), ...])
CLIPS = {
    # Heavy, slow breaths, its fists never quite still.
    "stand": (True, [
        (0, w(GUARD)), (14, w(GUARD, trunk=(5, 4, 1.5), arm=(24, 20, 14), down=-.012)),
        (28, w(GUARD, trunk=(11, -2, 0))), (42, w(GUARD, trunk=(6, -5, -1.5), arm=(26, 20, 13))),
        (56, w(GUARD))]),
    # Sizing you up: a low sideways prowl that never shows its back.
    "circle": (True, [
        (0, w(GUARD, trunk=(18, -9, -7), arm=(42, 26, 6), armr=(16, 14, 20), legs=(10, -8), wide=9)),
        (5, w(GUARD, trunk=(14, -4, 5), arm=(34, 24, 10), armr=(30, 18, 14), legs=(-2, 14), wide=2, air=.02)),
        (10, w(GUARD, trunk=(19, 7, 8), arm=(18, 16, 19), armr=(44, 26, 6), legs=(-8, 10), wide=9)),
        (15, w(GUARD, trunk=(14, 3, -4), arm=(32, 20, 13), armr=(32, 22, 9), legs=(14, -2), wide=2, air=.02)),
        (20, w(GUARD, trunk=(18, -9, -7), arm=(42, 26, 6), armr=(16, 14, 20), legs=(10, -8), wide=9))]),
    # The walk of something that was a tree: its whole weight thrown from foot to foot.
    "walk": (True, [
        (0, w(GUARD, trunk=(17, 13, 7), arm=(-8, 14, 16), armr=(48, 24, 8), legs=(30, -26), feet=(14, -22))),
        (5, w(GUARD, trunk=(12, 3, 9), arm=(16, 18, 14), armr=(28, 20, 12), legs=(2, 12), feet=(0, -6), air=.0)),
        (10, w(GUARD, trunk=(17, -13, -7), arm=(48, 24, 8), armr=(-8, 14, 16), legs=(-26, 30), feet=(-22, 14))),
        (15, w(GUARD, trunk=(12, -3, -9), arm=(28, 20, 12), armr=(16, 18, 14), legs=(12, 2), feet=(-6, 0), air=.0)),
        (20, w(GUARD, trunk=(17, 13, 7), arm=(-8, 14, 16), armr=(48, 24, 8), legs=(30, -26), feet=(14, -22)))]),
    # The other arm is thrown out behind as it lands, a little late, and settles.
    # The fist goes up slowly, hangs, and comes down all at once (frame 34 is the blow).
    "punch": (False, [
        (0, w(GUARD)),
        (7, w(GUARD, trunk=(20, -14, 0), armr=(-24, 8, 16), bendr=20, arm=(46, 30, 2), legs=(12, -6), down=.05)),
        (19, w(GUARD, trunk=(-18, 30, -8), armr=(158, 6, 26), bendr=42, arm=(38, 38, 4), bend=60, legs=(24, -20), wide=4)),
        (27, w(GUARD, trunk=(-24, 36, -10), armr=(172, 2, 30), bendr=52, arm=(44, 40, 4), bend=66, legs=(26, -22), wide=4)),
        (30, w(GUARD, trunk=(-26, 38, -11), armr=(176, 2, 32), bendr=56, arm=(46, 40, 4), bend=66, legs=(26, -22), wide=4)),
        (32, w(STUCK, trunk=(16, 6, 0), armr=(112, 20, 8), bendr=10, arm=(30, 32, 12), bend=56)),
        (34, w(STUCK, trunk=(58, -36, 6), armr=(62, 36, -6), down=.05, arm=(-6, 16, 30), bend=40)),
        (37, w(STUCK, trunk=(42, -26, 3), down=-.01, arm=(-34, 3, 46), bend=24)), (41, w(STUCK))]),
    # The same promise, broken: it checks halfway down, and only then means it.
    "feint": (False, [
        (0, w(GUARD)),
        (6, w(GUARD, trunk=(18, -12, 0), armr=(-18, 8, 16), bendr=20, arm=(46, 30, 2), down=.04)),
        (15, w(GUARD, trunk=(-22, 32, -9), armr=(168, 4, 28), bendr=46, arm=(42, 38, 4), bend=62, legs=(24, -20), wide=4)),
        (19, w(GUARD, trunk=(-22, 33, -9), armr=(170, 4, 28), bendr=48, arm=(42, 38, 4), bend=62, legs=(24, -20), wide=4)),
        (22, w(GUARD, trunk=(16, 6, 6), armr=(104, 14, 12), bendr=24, arm=(10, 20, 26), bend=30, legs=(22, -18), bud=(0, 0, -30))),
        (25, w(GUARD, trunk=(8, 12, 10), armr=(118, 12, 16), bendr=40, arm=(14, 20, 30), bend=30, legs=(22, -18), bud=(0, 0, 24))),
        (30, w(GUARD, trunk=(-24, 36, -10), armr=(174, 2, 30), bendr=54, arm=(44, 40, 4), bend=66, legs=(26, -22), wide=4)),
        (36, w(GUARD, trunk=(-26, 38, -11), armr=(176, 2, 32), bendr=56, arm=(46, 40, 4), bend=66, legs=(26, -22), wide=4)),
        (38, w(STUCK, trunk=(16, 6, 0), armr=(112, 20, 8), bendr=10, arm=(30, 32, 12), bend=56)),
        (40, w(STUCK, trunk=(58, -36, 6), armr=(62, 36, -6), down=.05, arm=(-6, 16, 30), bend=40)),
        (43, w(STUCK, trunk=(42, -26, 3), down=-.01, arm=(-34, 3, 46), bend=24)), (47, w(STUCK))]),
    # Heaving at a fist that won't come out.
    "stuck": (True, [
        (0, w(STUCK)), (6, w(STUCK, trunk=(34, -20, 8), arm=(-30, 4, 50), legs=(34, -14), on=.04, bud=(0, 0, 18))),
        (9, w(STUCK, trunk=(33, -19, 9), arm=(-34, 4, 54), legs=(34, -14), on=.03, bud=(0, 0, -14))),
        (15, w(STUCK, trunk=(52, -31, 3), down=.02)), (22, w(STUCK))]),
    "stuck_hit": (False, [
        (0, w(STUCK, trunk=(16, 4, 20), arm=(-46, 0, 78), bend=4, on=-.06, bud=(-20, 0, 50))),
        (2, w(STUCK, trunk=(20, -2, 17), arm=(-42, 0, 70), bend=8, on=-.03, bud=(10, 0, -40))),
        (7, w(STUCK, trunk=(52, -32, 1), arm=(-14, 6, 30), bud=(0, 0, 22))), (11, w(STUCK))]),
    # Out it comes, and nearly over it goes.
    "pull_free": (False, [
        (0, w(STUCK)), (6, w(STUCK, trunk=(28, -14, 8), arm=(-34, 4, 52), legs=(36, -12), on=0)),
        (10, w(GUARD, trunk=(-22, 24, -6), armr=(96, 4, 40), bendr=30, arm=(-20, 4, 60), legs=(-20, 22), on=-.05)),
        (15, w(GUARD, trunk=(-10, 8, 5), armr=(40, 10, 30), arm=(10, 12, 34), legs=(12, -14))),
        (21, w(GUARD, trunk=(16, 0, 0), down=.03)), (26, w(GUARD))]),
    # A bound backwards, for room to run.
    "spring_back": (False, [
        (0, w(GUARD)), (4, w(GUARD, trunk=(28, 0, 0), arm=(-28, 10, 18), legs=(10, 10), down=.1)),
        (7, w(GUARD, trunk=(20, 0, 0), arm=(70, 16, 24), bend=20, legs=(36, 30), feet=(-14, -14), air=.2)),
        (11, w(GUARD, trunk=(8, 0, 0), arm=(56, 12, 40), bend=20, legs=(26, 20), feet=(8, 8), air=.24)),
        (15, w(GUARD, trunk=(34, 0, 0), arm=(28, 20, 24), legs=(16, 10), wide=8, down=.08)),
        (20, w(GUARD, trunk=(14, 0, 0)))]),
    # Down on its knuckles like a bull, tearing up the turf with one foot.
    "paw": (False, [
        (0, w(GUARD)),
        (7, w(GUARD, trunk=(44, 0, 0), arm=(52, 14, 18), bend=8, legs=(-6, -10), wide=6, down=.03)),
        (10, w(GUARD, trunk=(46, 7, 6), arm=(56, 14, 18), bend=8, legs=(-4, 34), feet=(0, 6), wide=6)),
        (14, w(GUARD, trunk=(48, -8, -4), arm=(54, 14, 18), bend=8, legs=(-4, -40), feet=(0, -46), wide=6)),
        (18, w(GUARD, trunk=(46, 7, 6), arm=(56, 14, 18), bend=8, legs=(-4, 36), feet=(0, 6), wide=6)),
        (22, w(GUARD, trunk=(50, -8, -4), arm=(54, 14, 18), bend=8, legs=(-4, -42), feet=(0, -48), wide=6)),
        (27, w(GUARD, trunk=(36, 0, 0), arm=(20, 14, 22), bend=20, legs=(8, 4), wide=6, on=-.16, down=.06)),
        (32, w(GUARD, trunk=(32, 0, 0), arm=(2, 14, 24), bend=26, legs=(14, 10), wide=6, on=-.24, down=.1)),
        (36, w(GUARD, trunk=(56, 0, 0), arm=(80, 12, 10), bend=6, legs=(-34, -20), feet=(-30, -14), on=.1))]),
    # A gallop on all fours.
    "charge": (True, [
        (0, w(GUARD, trunk=(66, 0, 0), arm=(104, 10, 8), armr=(88, 10, 8), bend=6, legs=(-46, -36), feet=(-40, -30), on=.12, air=.07)),
        (3, w(GUARD, trunk=(74, 0, 4), arm=(66, 10, 12), armr=(54, 10, 12), bend=4, legs=(-4, 8), feet=(0, 0), on=.1)),
        (6, w(GUARD, trunk=(58, 0, 0), arm=(12, 10, 16), armr=(4, 10, 16), bend=24, legs=(42, 50), feet=(14, 20), on=.12, air=.02)),
        (9, w(GUARD, trunk=(52, 0, -4), arm=(62, 12, 12), armr=(48, 12, 12), bend=34, legs=(4, 12), feet=(0, 0), on=.14, air=.05)),
        (12, w(GUARD, trunk=(66, 0, 0), arm=(104, 10, 8), armr=(88, 10, 8), bend=6, legs=(-46, -36), feet=(-40, -30), on=.12, air=.07))]),
    # Nothing there. Heels in, arms out, and it has to stop somehow.
    "skid": (False, [
        (0, w(GUARD, trunk=(60, 0, 0), arm=(80, 10, 12), legs=(-20, -10), on=.12)),
        (4, w(GUARD, trunk=(-26, 10, -8), arm=(60, -10, 62), bend=6, armr=(80, -10, 56), legs=(52, 40), feet=(26, 20), wide=10, on=-.1)),
        (12, w(GUARD, trunk=(-20, -8, 9), arm=(76, -10, 56), bend=6, armr=(48, -10, 66), legs=(48, 38), feet=(20, 14), wide=10, on=-.08)),
        (17, w(SLUMP, trunk=(46, 0, 6), on=.06)), (22, w(SLUMP))]),
    # Blown: hanging over its own fists, heaving for breath.
    "tired": (True, [
        (0, w(SLUMP)), (7, w(SLUMP, trunk=(18, 2, 2), arm=(14, 4, 18), down=.02, bud=(0, 0, 8))),
        (15, w(SLUMP, trunk=(34, -1, 5), down=.06)), (22, w(SLUMP, trunk=(20, -3, -2), arm=(16, 4, 17), down=.02, bud=(0, 0, -8))),
        (30, w(SLUMP))]),
    "tired_hit": (False, [
        (0, w(SLUMP, trunk=(-20, 18, 18), arm=(-16, 0, 74), armr=(70, 0, 40), legs=(18, -20), on=-.1, bud=(-20, 0, 50))),
        (2, w(SLUMP, trunk=(-14, 14, 14), arm=(-12, 0, 66), armr=(60, 0, 36), legs=(18, -20), on=-.08, bud=(10, 0, -40))),
        (7, w(SLUMP, trunk=(36, -4, 0), bud=(0, 0, 20))), (11, w(SLUMP))]),
    # Head first into something that didn't move, and down on its backside.
    "ram": (False, [
        (0, w(GUARD, trunk=(78, 0, 0), arm=(110, 0, 50), bend=0, legs=(-40, -30), feet=(-50, -40), on=.2, air=.04)),
        (2, w(GUARD, trunk=(70, 0, 6), arm=(120, -6, 74), bend=-8, legs=(-54, -46), feet=(-66, -58), on=.12, air=.12)),
        (6, w(GUARD, trunk=(-14, 10, -10), arm=(96, -10, 84), bend=0, legs=(26, 16), feet=(-10, -10), on=-.06, air=.22)),
        (11, w(DAZED, trunk=(-46, 0, 8), arm=(60, -8, 78), down=.04)),
        (14, w(DAZED, trunk=(-24, 0, -6), arm=(6, 0, 52), air=.05)), (19, w(DAZED))]),
    # Sat in the wreckage, seeing stars.
    "dazed": (True, [
        (0, w(DAZED)), (9, w(DAZED, trunk=(-26, 9, 13), arm=(-8, 0, 40), armr=(-20, 0, 56), bud=(0, 0, -16))),
        (18, w(DAZED, trunk=(-18, 0, 2), arm=(-4, 0, 42), bud=(14, 0, 8))),
        (27, w(DAZED, trunk=(-26, -9, -13), arm=(-20, 0, 56), armr=(-8, 0, 40), bud=(0, 0, 26))), (36, w(DAZED))]),
    "dazed_hit": (False, [
        (0, w(DAZED, trunk=(-58, 16, 16), arm=(30, 0, 92), armr=(44, 0, 84), legs=(84, 70), bud=(-24, 0, 54))),
        (2, w(DAZED, trunk=(-52, 13, 13), arm=(24, 0, 86), armr=(36, 0, 78), legs=(80, 66), bud=(12, 0, -44))),
        (7, w(DAZED, trunk=(-14, -4, -4), arm=(-10, 0, 36), bud=(0, 0, 24))), (11, w(DAZED))]),
    "get_up": (False, [
        (0, w(DAZED)), (6, w(DAZED, trunk=(-44, 0, 0), arm=(-34, 0, 30))),
        (12, w(GUARD, trunk=(42, 0, 0), arm=(50, 6, 28), bend=6, legs=(30, 24), wide=10, on=.06, down=.02)),
        (18, w(GUARD, trunk=(-8, 0, 0), arm=(-10, 8, 34), legs=(6, -4))), (24, w(GUARD))]),
    # Both fists, and the roots under them (frame 24 is when they go in).
    "plunge": (False, [
        (0, w(GUARD)), (6, w(GUARD, trunk=(26, 0, 0), arm=(-26, 8, 16), down=.07)),
        (15, w(GUARD, trunk=(-26, 0, 0), arm=(168, 6, 22), bend=30, legs=(16, 10), wide=10, air=.0)),
        (20, w(GUARD, trunk=(-32, 0, 0), arm=(176, 4, 26), bend=40, legs=(16, 10), wide=10, air=.04)),
        (22, w(ROOTED, trunk=(20, 0, 0), arm=(110, 14, 10), air=.05)),
        (24, w(ROOTED, trunk=(62, 0, 0), down=.05)), (27, w(ROOTED, trunk=(47, 0, 0), down=-.01)), (31, w(ROOTED))]),
    # Working them through the ground towards you.
    "rooted": (True, [
        (0, w(ROOTED)), (4, w(ROOTED, trunk=(44, 6, 5), bud=(0, 0, 18))), (8, w(ROOTED, trunk=(56, 0, 0), down=.03)),
        (12, w(ROOTED, trunk=(44, -6, -5), bud=(0, 0, -18))), (16, w(ROOTED))]),
    "rooted_hit": (False, [
        (0, w(ROOTED, trunk=(20, 16, 18), arm=(74, 10, 24), on=-.04, bud=(-20, 0, 50))),
        (2, w(ROOTED, trunk=(26, 12, 14), arm=(70, 12, 20), on=-.02, bud=(10, 0, -40))),
        (7, w(ROOTED, trunk=(58, -4, -2), bud=(0, 0, 20))), (11, w(ROOTED))]),
    "uproot": (False, [
        (0, w(ROOTED)), (6, w(ROOTED, trunk=(30, 0, 0), legs=(14, 10), on=-.02)),
        (10, w(GUARD, trunk=(-24, 0, 0), arm=(96, 0, 48), bend=20, legs=(-18, 20), on=-.06)),
        (16, w(GUARD, trunk=(-4, 0, 4), arm=(20, 10, 34), legs=(8, -10))), (24, w(GUARD))]),
    # The bark gives, it stands a moment longer than it should, and goes over like a tree.
    "fall": (False, [
        (0, w(GUARD, trunk=(-34, 24, 20), arm=(50, -10, 92), armr=(80, -10, 70), legs=(24, -24), on=-.1, bud=(-20, 0, 54))),
        (3, w(GUARD, trunk=(-28, 20, 16), arm=(40, -10, 84), armr=(70, -10, 62), legs=(24, -24), on=-.08, bud=(0, 0, -30))),
        (11, w(GUARD, trunk=(30, -8, -6), arm=(20, 6, 20), bend=6, legs=(10, -12), on=.04)),
        (20, w(GUARD, trunk=(4, 4, 6), arm=(0, 4, 20), bend=4, legs=(-6, 8), bud=(0, 0, 14))),
        (27, w(GUARD, trunk=(-14, 2, 4), arm=(30, 0, 40), bend=4, legs=(6, 2), on=-.06)),
        (35, w(GUARD, trunk=(-84, 0, 0), arm=(96, -6, 66), bend=0, legs=(82, 74), feet=(78, 70), wide=8, on=-.6, down=-.06)),
        (37, w(GUARD, trunk=(-76, 0, 4), arm=(70, -6, 78), bend=4, legs=(70, 62), feet=(66, 58), wide=8, on=-.6, down=-.1)),
        (41, w(GUARD, trunk=(-88, 0, 0), arm=(84, -6, 84), bend=0, legs=(78, 72), feet=(74, 66), wide=10, on=-.62, down=-.06)),
        (50, w(GUARD, trunk=(-88, 0, 0), arm=(84, -6, 88), bend=0, legs=(78, 72), feet=(74, 66), wide=10, on=-.62, down=-.06))]),
}


def to_blender(v):
    return Vector((v.x, -v.z, v.y))


def make():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    arm = bpy.data.objects.new("Briarthorn", bpy.data.armatures.new("Briarthorn"))
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (_, parent) in BONES.items():
        bone = arm.data.edit_bones.new(name)
        # Every bone lies along the game's axes, so its turns are the turns the body is given.
        bone.head = to_blender(PIVOT[name])
        bone.tail = bone.head + Vector((0, 0, .18))
        bone.align_roll(Vector((0, -1, 0)))
        if parent:
            bone.parent = arm.data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    # Bones only reach the game on a skin: a speck will do.
    speck = bpy.data.objects.new("Speck", bpy.data.meshes.new("Speck"))
    speck.data.from_pydata([(0, 0, 0), (.001, 0, 0), (0, .001, 0)], [], [(0, 1, 2)])
    bpy.context.collection.objects.link(speck)
    for name in BONES:
        speck.vertex_groups.new(name=name).add([0, 1, 2], 1.0 if name == "Trunk" else .01, "REPLACE")
    speck.parent = arm
    speck.modifiers.new("Armature", "ARMATURE").object = arm
    arm.animation_data_create()
    for clip, (round_, keys) in CLIPS.items():
        action = bpy.data.actions.new(clip)
        action.use_fake_user = True
        arm.animation_data.action = action
        was = {}
        for frame, at in keys:
            for name in BONES:
                bone = arm.pose.bones[name]
                bone.rotation_mode = "QUATERNION"
                q = at[name].copy()
                if name in was and was[name].dot(q) < 0:
                    q.negate()
                was[name] = q
                bone.rotation_quaternion = q
                bone.keyframe_insert("rotation_quaternion", frame=frame)
            arm.pose.bones["Trunk"].location = at["at"]
            arm.pose.bones["Trunk"].keyframe_insert("location", frame=frame)
        for curve in action.fcurves:
            for key in curve.keyframe_points:
                key.interpolation = "BEZIER"
                key.handle_left_type = key.handle_right_type = "AUTO_CLAMPED"
            if round_:
                curve.modifiers.new("CYCLES")
        action["round"] = round_
        track = arm.animation_data.nla_tracks.new()
        track.name = clip
        track.strips.new(clip, 0, action)
        track.mute = True
    arm.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    print("MADE", len(CLIPS), "clips")


def export(path):
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(path), export_format="GLB",
                              export_animation_mode="ACTIONS", export_force_sampling=True,
                              export_yup=True, export_materials="NONE", export_def_bones=False,
                              export_optimize_animation_size=False)
    print("EXPORTED", path)


def sheet(folder, clips):
    """Six pictures of each clip, from where you would stand to fight it."""
    scene = bpy.context.scene
    arm = bpy.data.objects["Briarthorn"]
    if os.path.exists(BODY):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=BODY)
        for thing in set(bpy.data.objects) - before:
            if thing.type == "MESH" and "Trunk" in thing.vertex_groups:
                where = thing.matrix_world.copy()
                thing.parent = None
                thing.matrix_world = where
                for m in list(thing.modifiers):
                    thing.modifiers.remove(m)
                thing.modifiers.new("Armature", "ARMATURE").object = arm
            else:
                thing.hide_render = True
    ground = bpy.data.objects.new("Ground", bpy.data.meshes.new("Ground"))
    ground.data.from_pydata([(-3, -3, 0), (3, -3, 0), (3, 3, 0), (-3, 3, 0)], [], [(0, 1, 2, 3)])
    scene.collection.objects.link(ground)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (.7, .3, .4)
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.9
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.location = Vector((3.4, -3.4, 1.9))
    cam.rotation_euler = (Vector((0, 0, .72)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = 4
    scene.render.resolution_x = scene.render.resolution_y = 230
    scene.world = bpy.data.worlds.new("W")
    scene.world.color = (.35, .4, .45)
    for clip in clips or [a.name for a in bpy.data.actions]:
        action = bpy.data.actions[clip]
        arm.animation_data.action = action
        if hasattr(action, "slots") and action.slots:
            arm.animation_data.action_slot = action.slots[0]
        end = action.frame_range[1]
        for i in range(8):
            scene.frame_set(round(end * i / 7))
            scene.render.filepath = os.path.join(folder, f"{clip}_{i}.png")
            bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    if args[0] == "make":
        if os.path.exists(BLEND) and "--again" not in args:
            sys.exit("briarthorn_moves.blend is there already. --again starts it over.")
        make()
    elif args[0] == "export":
        export(args[1])
    elif args[0] == "sheet":
        sheet(args[1], args[2:])
