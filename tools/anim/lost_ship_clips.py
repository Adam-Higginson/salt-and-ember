"""The twins' own moves for the lost ship, made here in Blender (no bought clips).

    blender -b --factory-startup --python tools/anim/lost_ship_clips.py -- OUT_FOLDER [CLIP ...]

    Stand_Him_Up   both hands to something fallen on a table, and up on to its hook (once)
    Dip_Pot        a pot over the rim of a waist-high tub, and up again heavy (once)
    Dip_Rim        the pan over the rim of a chest-high barrel, a hand braced on it (once)
    Pour_Out       the pan held out and turned over, to pour what's in it away (once)
    Dip_Tub, Pour_Tub  the same two over a tub no higher than their hips (once)
    Heave_Lid      down to a chest's lid, both hands under its lip, and up and over with it (once)
    Flare_Flinch   a great flame catches in front of you: back a step, arm up, then awe (once)
    Lurch_To_Him   a step and a hand out to someone who is falling (once)
    Reach_Use      one hand out to a door, a latch or a log (once)

Uses the skeleton of grave_clips.py and the reaching of climb_clips.py: a pose says where each
wrist and ankle is, in metres in the body's own space (+x its left, -y its front, +z up, feet
at 0), and how the back, hips and head are. Whatever a pose leaves out stays as it was.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import climb_clips as C  # noqa: E402
import grave_clips as G  # noqa: E402

STAND = dict(la=(0.205, -0.045, 0.76), ra=(-0.205, -0.045, 0.76), lt=(0.10, 0.0, 0.121), rt=(-0.10, 0.0, 0.121),
             lh=(0.10, -0.25, -1), rh=(-0.10, -0.25, -1), lp=(0.6, 1, -0.4), rp=(-0.6, 1, -0.4),
             bend=2, lean=0, twist=0, tip=0, nod=2, turn=0, loll=0, hips=(0, 0, -0.012))
# How far each part is behind the keys, in seconds: they never all set off and arrive together. The head
# and the hips go first, the back after them, and a hand is dragged by its wrist. A key's time is the
# leading hand's, which is what the game times things by, and two hands on one thing stay together.
LATE = dict(nod=-.06, turn=-.05, hips=-.05, twist=-.02, bend=.0, tip=.0, lean=.03, loll=.07, lt=-.02, rt=.02,
            lh=.05, rh=.05, lp=.03, rp=.03, pan=.02, fist=.02)
FREE_ARM = {"Flare_Flinch": dict(la=.05, lh=.0, lp=.05), "Lurch_To_Him": dict(la=.08, lh=.13, lp=.10),
            "Reach_Use": dict(la=.08, lh=.13, lp=.10)}
HOLDING = dict(la=(0.11, -0.25, 0.90), ra=(-0.11, -0.25, 0.90), lh=(-0.1, -1, 0), rh=(0.1, -1, 0),
               lp=(1, 0.3, -0.8), rp=(-1, 0.3, -0.8))

# How a twin's left hand lies when a pan hangs from it, turned from a hand held straight out to the side with its
# palm down: measured in the game, where the fingers are shut to fit the handle. The pan points forward then.
CARRIES = Quaternion((0.7802, 0.0683, 0.6147, -0.0936))
HANGS = tuple(CARRIES @ Vector((1, 0, 0)))


def holding(right, down, fist):
    """How the left hand lies with the pan in it pointing that way, and the knuckles as near that way as they go."""
    r, d = math.radians(right), math.radians(down)
    points = Vector((-math.sin(r) * math.cos(d), -math.cos(r) * math.cos(d), -math.sin(d)))

    def square(ahead, knuckles):
        side = ahead.cross(Vector(knuckles)).normalized()
        return Matrix((ahead, side.cross(ahead), side)).transposed()

    return (square(points, fist) @ square(Vector((0, -1, 0)), HANGS).transposed()).to_quaternion() @ CARRIES


CLIPS = {
    "Stand_Him_Up": [
        (0.0, dict(STAND, nod=20, bend=6)),
        (0.25, dict(nod=24, bend=5, hips=(0, 0.012, -0.02), la=(0.20, -0.10, 0.82), ra=(-0.20, -0.10, 0.82))),
        (0.62, dict(la=(0.24, -0.40, 1.02), ra=(-0.24, -0.40, 1.02), lh=(-0.15, -1, -0.1), rh=(0.15, -1, -0.1),
                    lp=(0.5, 0.3, -1), rp=(-0.5, 0.3, -1), bend=22, tip=6, nod=14, hips=(0, -0.05, -0.03))),
        (0.92, dict(la=(0.165, -0.47, 0.95), ra=(-0.165, -0.47, 0.95), bend=27, tip=8, nod=12, hips=(0, -0.07, -0.045))),
        (1.12, dict(bend=29, tip=9, hips=(0, -0.07, -0.06))),
        (1.42, dict(la=(0.09, -0.40, 1.12), ra=(-0.24, -0.40, 1.12), bend=12, tip=4, nod=6, lean=-3, twist=-7, turn=-5,
                    hips=(-0.02, -0.05, -0.01))),
        (1.75, dict(la=(-0.075, -0.33, 1.02), ra=(-0.405, -0.29, 1.02), bend=14, twist=-15, turn=-7, nod=10,
                    hips=(-0.035, -0.05, -0.015))),
        (2.05, dict(bend=15, nod=13)),
        (2.6, dict(la=(0.16, -0.20, 0.90), ra=(-0.24, -0.20, 0.90), bend=6, tip=1, twist=-6, nod=14, loll=5,
                   hips=(-0.01, -0.02, -0.012)))],
    "Dip_Pot": [
        (0.0, dict(STAND, **HOLDING)),
        (0.3, dict(la=(0.12, -0.36, 1.00), ra=(-0.12, -0.36, 1.00), bend=8, nod=16, hips=(0.012, -0.03, 0.01),
                   lt=(0.10, 0.0, 0.125), rt=(-0.10, 0.0, 0.15))),
        (0.55, dict(la=(0.12, -0.47, 0.90), ra=(-0.12, -0.47, 0.90), bend=24, tip=8, twist=4, hips=(0.024, -0.05, 0.015), rt=(-0.10, 0.0, 0.165))),
        (0.72, dict(la=(0.12, -0.48, 0.70), ra=(-0.12, -0.48, 0.70), bend=40, tip=16, nod=8, lean=2, twist=6, hips=(0.03, -0.05, -0.006), rt=(-0.10, 0.0, 0.172))),
        (0.95, dict(la=(0.12, -0.47, 0.66), ra=(-0.12, -0.47, 0.68), bend=43, tip=17, lean=4, loll=3)),
        (1.15, dict(la=(0.12, -0.45, 0.72), ra=(-0.12, -0.45, 0.72), bend=36, tip=12, lean=-2, twist=0, nod=4, loll=0, hips=(0.0, 0.02, -0.05),
                    lt=(0.10, 0.0, 0.121), rt=(-0.10, 0.0, 0.121))),
        (1.45, dict(la=(0.12, -0.34, 0.96), ra=(-0.12, -0.34, 0.96), bend=4, tip=-2, nod=12, lean=-4, twist=-3, hips=(-0.022, 0.03, -0.03))),
        (1.8, dict(HOLDING, bend=0, tip=-1, nod=8, lean=0, twist=0, hips=(0, 0.005, -0.015)))],
    # `pan` is where the pan points, in degrees: how far to their right, and how far down. `fist` is the way
    # from the wrist to the knuckles that hold it: down when it hangs at their side, forward with the hand over
    # the handle, and never along the handle, which no fist can hold. The bowl's middle is 0.17 m from the
    # knuckles and its base 0.1 m under the wrist. So it goes up at their side, where the barrel curves away,
    # and only then in over the rim (0.98 m high).
    "Dip_Rim": [
        (0.0, dict(STAND, pan=(0, 0), fist=HANGS)),
        (0.20, dict(la=(0.29, -0.04, 0.90), pan=(8, 0), fist=(0.25, -0.50, -0.80), ra=(-0.25, -0.05, 0.84),
                    rh=(-0.10, -0.6, -0.7), bend=1, nod=11, lean=2, hips=(0.010, 0.0, -0.008))),
        (0.40, dict(la=(0.28, -0.14, 1.11), pan=(32, 0), fist=(0.25, -1, -0.15), lp=(1, 0.3, -0.5),
                    ra=(-0.22, -0.28, 0.93), rh=(-0.02, -0.9, -0.2),
                    bend=4, nod=13, lean=0, hips=(0.012, -0.02, -0.004), rt=(-0.10, -0.03, 0.165))),
        (0.62, dict(la=(0.18, -0.43, 1.12), pan=(40, 0), fist=(0.35, -1, -0.05), ra=(-0.20, -0.48, 1.0), rh=(0.15, -1, -0.45),
                    bend=17, tip=5, nod=13, twist=-3, hips=(0.005, -0.06, -0.008), rt=(-0.10, -0.06, 0.121))),
        (0.86, dict(la=(0.15, -0.52, 1.045), pan=(38, 42), fist=(0.35, -1, -0.45), ra=(-0.20, -0.49, 0.995),
                    bend=27, tip=9, nod=7, lean=3, twist=-7, hips=(0.012, -0.065, -0.02))),
        (1.04, dict(la=(0.15, -0.53, 1.04), pan=(38, 36), bend=28, tip=9, loll=3)),
        (1.30, dict(la=(0.18, -0.43, 1.12), pan=(40, 0), fist=(0.35, -1, -0.05), bend=17, tip=5, lean=-3, twist=-2, nod=12,
                    loll=0, hips=(-0.008, -0.04, -0.022))),
        (1.55, dict(la=(0.28, -0.15, 1.10), pan=(32, 0), fist=(0.25, -1, -0.15), ra=(-0.235, -0.18, 0.93),
                    rh=(-0.05, -0.8, -0.4), bend=3, tip=0, lean=-4, nod=13, hips=(0.012, -0.015, -0.016),
                    rt=(-0.10, -0.035, 0.16))),
        (1.78, dict(la=(0.28, -0.05, 0.90), pan=(8, 0), fist=(0.25, -0.45, -0.85), lp=(0.6, 1, -0.4), ra=(-0.235, -0.03, 0.80),
                    rh=(-0.10, -0.3, -1), bend=1, tip=-1, lean=-3, nod=10, hips=(-0.010, 0, -0.018), rt=(-0.10, 0.0, 0.121))),
        (2.10, dict(STAND, pan=(0, 0), fist=HANGS, lean=-1, nod=6))],
    # It's poured away from them, by the elbow going up and the knuckles going down.
    "Pour_Out": [
        (0.0, dict(STAND, pan=(0, 0), fist=HANGS)),
        (0.20, dict(la=(0.29, -0.04, 0.90), pan=(8, 0), fist=(0.25, -0.50, -0.80), ra=(-0.225, -0.01, 0.765),
                    rh=(-0.12, -0.2, -1), bend=1, nod=11, lean=-2, hips=(-0.006, 0.0, -0.012))),
        (0.40, dict(la=(0.28, -0.14, 1.11), pan=(32, 0), fist=(0.25, -1, -0.1), lp=(1, 0.3, -0.5),
                    ra=(-0.25, 0.02, 0.78), rh=(-0.15, -0.2, -1),
                    bend=3, nod=13, lean=-2, hips=(0.0, -0.02, -0.004), rt=(-0.10, -0.03, 0.165))),
        (0.64, dict(la=(0.18, -0.44, 1.14), pan=(42, 0), fist=(0.35, -1, 0.12), lp=(1, 0.3, 0.1),
                    bend=13, tip=4, nod=13, lean=0, hips=(0.005, -0.05, -0.01), rt=(-0.10, -0.06, 0.121))),
        (0.92, dict(ra=(-0.262, 0.045, 0.788), la=(0.18, -0.46, 1.20), pan=(42, 5), fist=(0.19, -0.84, -1), lp=(1, 0.2, 0.9), bend=16, nod=16, lean=4,
                    loll=4, twist=-5)),
        (1.18, dict(la=(0.18, -0.465, 1.20), pan=(42, 8), fist=(0.17, -0.74, -1), bend=17, lean=5)),
        (1.54, dict(la=(0.20, -0.37, 1.13), pan=(38, 0), fist=(0.32, -1, -0.05), lp=(1, 0.3, 0.0), bend=9, tip=2, lean=1,
                    loll=0, twist=-2, nod=12, hips=(0.012, -0.03, -0.01), rt=(-0.10, -0.06, 0.121))),
        (1.76, dict(la=(0.28, -0.12, 1.07), pan=(28, 0), fist=(0.25, -1, -0.25), lp=(1, 0.3, -0.5), bend=3, tip=0,
                    ra=(-0.235, 0.0, 0.77), hips=(0.010, -0.01, -0.008), rt=(-0.10, -0.03, 0.155))),
        (1.95, dict(la=(0.27, -0.04, 0.89), pan=(8, 0), fist=(0.25, -0.45, -0.85), lp=(0.6, 1, -0.4), nod=9,
                    hips=(0, 0, -0.012), rt=(-0.10, 0.0, 0.121))),
        (2.25, dict(STAND, pan=(0, 0), fist=HANGS, nod=6))],
    "Flare_Flinch": [
        (0.0, dict(STAND, nod=12, bend=4)),
        (0.13, dict(la=(0.25, -0.15, 0.90), ra=(-0.25, -0.17, 0.95), lh=(0.2, -0.6, 0.6), rh=(-0.2, -0.6, 0.6),
                    bend=-8, tip=-3, nod=-14, hips=(0, 0.02, 0.006), rt=(-0.10, 0.02, 0.125))),
        (0.24, dict(rt=(-0.11, 0.14, 0.185), ra=(-0.16, -0.25, 1.18), hips=(0, 0.06, -0.01), nod=2, bend=0)),
        (0.36, dict(rt=(-0.12, 0.24, 0.125), ra=(0.045, -0.225, 1.335), rh=(0.9, -0.2, 0.25), rp=(-1, -0.35, -0.25),
                    la=(0.33, -0.17, 0.86), lh=(0.4, -0.7, 0.5), lp=(1, 0.6, -0.3), bend=10, twist=12, turn=10, nod=16, lean=-4,
                    hips=(0, 0.13, -0.055))),
        (0.6, dict(ra=(0.045, -0.235, 1.33), bend=12, nod=17, hips=(0, 0.135, -0.062))),
        (0.95, dict(ra=(0.03, -0.24, 1.32), bend=10, nod=14, hips=(0, 0.125, -0.05))),
        (1.2, dict(ra=(-0.04, -0.28, 1.21), rh=(0.4, -0.7, 0.4), bend=4, twist=8, turn=3, nod=4, lean=-2, la=(0.30, -0.14, 0.82))),
        (1.55, dict(ra=(-0.17, -0.24, 0.98), rh=(0.0, -0.9, 0.2), rp=(-0.8, 0.6, -0.6), bend=-3, twist=3, turn=0, nod=-10, lean=0,
                    la=(0.25, -0.11, 0.80), lh=(0.2, -0.6, -0.5), hips=(0, 0.11, -0.03))),
        (2.1, dict(ra=(-0.22, -0.14, 0.84), rh=(-0.1, -0.7, -0.5), bend=-6, nod=-16, hips=(0, 0.10, -0.02))),
        (3.0, dict(bend=-5, nod=-15, hips=(0, 0.098, -0.022)))],
    "Lurch_To_Him": [
        (0.0, dict(STAND)),
        (0.14, dict(la=(0.24, -0.10, 0.84), ra=(-0.24, -0.12, 0.88), nod=-6, bend=-3, hips=(0, 0.015, 0.0))),
        (0.4, dict(lt=(0.10, -0.26, 0.125), rt=(-0.10, 0.03, 0.15), ra=(-0.10, -0.52, 1.03), rh=(0, -1, 0.35),
                   la=(0.24, -0.26, 0.96), lh=(0.1, -0.9, 0.4), rp=(-0.8, 0.2, -0.9), lp=(1, 0.4, -0.6),
                   bend=17, tip=8, twist=9, nod=-8, hips=(0, -0.17, -0.055))),
        (0.62, dict(ra=(-0.10, -0.54, 1.02), hips=(0, -0.175, -0.06), nod=-5)),
        (1.3, dict(ra=(-0.10, -0.47, 0.98), la=(0.22, -0.24, 0.92), bend=13, tip=6, nod=2, hips=(0, -0.16, -0.05)))],
    "Reach_Use": [
        (0.0, dict(STAND)),
        (0.12, dict(ra=(-0.21, -0.06, 0.82), nod=5, hips=(0, 0.008, -0.014))),
        (0.36, dict(ra=(-0.07, -0.42, 1.02), rh=(0.1, -1, 0.1), rp=(-0.9, 0.2, -0.9), bend=10, tip=4, twist=10, nod=2,
                    la=(0.24, 0.05, 0.79), hips=(-0.022, -0.045, -0.018), lt=(0.10, 0.0, 0.15))),
        (0.55, dict(ra=(-0.06, -0.46, 1.00), bend=13, tip=5, lean=-3, hips=(-0.03, -0.055, -0.022), lt=(0.10, 0.0, 0.158))),
        (1.0, dict(STAND))],
}


def lowered(keys, by, stoop):
    """A clip made over a rim, for one that much lower: both hands down there, and a deeper bend to reach."""
    lower, bend = [], 0.0
    for at, change in keys:
        change = dict(change)
        if change.get("la", (0, 0, 0))[2] > 1.0:
            x, y, z = change["la"]
            change["la"] = (x, y, z - by)
            bend = change.get("bend", bend)
            change["bend"] = bend + stoop * min(1.0, max(0.0, (-y - 0.12) / 0.3))
        x, y, z = change.get("ra", (0, 0, 0))
        if z > 0.9:
            # All the way down to where it leans on the rim, and part of the way on its way there.
            change["ra"] = (x, y, z - by * (1.0 if y < -0.4 else 0.6))
        lower.append((at, change))
    return lower


# The same over the newer ship's tub, whose rim comes no higher than their hips.
CLIPS["Dip_Tub"] = lowered(CLIPS["Dip_Rim"], 0.27, 13)
CLIPS["Pour_Tub"] = lowered(CLIPS["Pour_Out"], 0.24, 12)


def lying(side, fingers, palm):
    """How a hand lies with its fingers and its palm facing those ways. Side 1 is the left hand."""
    def frame(ahead, faces):
        ahead = Vector(ahead).normalized()
        across = ahead.cross(Vector(faces)).normalized()
        return Matrix((ahead, across.cross(ahead), across)).transposed()

    return (frame(fingers, palm) @ frame((side, 0, 0), (0, 0, -1)).transposed()).to_quaternion()


# A treasure chest as whoever opens it meets it, and how its lid goes (TreasureChest.swing_open, ChestCues):
# the hinge, how far the lip is from it, when the lid starts, how long it takes and how far it swings.
HINGE, LIP, STARTS, SWINGS, OPENS = (-1.194, 0.397), 0.684, 0.72, 1.05, math.radians(105)


def lid_at(t):
    """How far open the lid is at a moment, in radians: the catch gives, then it swings."""
    gone = min(1.0, max(0.0, (t - STARTS) / SWINGS))
    if gone < 0.22:
        return OPENS * 0.065 * gone / 0.22
    return OPENS * (0.065 + 0.935 * (1 - math.cos(math.pi * (gone - 0.22) / 0.78)) / 2)


def on_the_lip(t):
    """Both hands under the lip: the fingertips at the seam until it gives, then the whole hand."""
    angle = lid_at(t)
    lip = Vector((0, HINGE[0] + LIP * math.cos(angle), HINGE[1] + LIP * math.sin(angle)))
    # Tipped down a little further than the lid lies: a relaxed hand's fingers curl up, on to it.
    ahead, up = Vector((0, -math.cos(angle), -math.sin(angle))), Vector((0, -math.sin(angle), math.cos(angle)))
    tipped = angle + math.radians(12)
    palm = Vector((0, -math.sin(tipped), math.cos(tipped)))
    under = Vector((0, -math.cos(tipped), -math.sin(tipped)))
    share = min(1.0, angle / math.radians(50))
    out = math.radians(12 + 48 * share)
    slid = min(1.0, max(0.0, (angle - 0.05) / 0.12))
    pose = {}
    for side, s in (("l", 1), ("r", -1)):
        fingers = under * math.cos(out) + Vector((s * math.sin(out), 0, 0))
        # The wrist is short of the lip and below it, so the fingers curl up under it.
        at = lip + Vector((s * 0.20, 0, 0)) - ahead * (0.085 - 0.06 * slid) - up * 0.028
        pose[side + "a"], pose[side + "f"], pose[side + "b"] = tuple(at), tuple(fingers), tuple(palm)
    return pose


def open_hands(place, fingers, palm):
    """Both hands the same, one the other's mirror."""
    x, y, z = place
    pose = dict(la=place, ra=(-x, y, z), lf=fingers, lb=palm)
    return dict(pose, rf=(-fingers[0],) + fingers[1:], rb=(-palm[0],) + palm[1:])


CLIPS["Heave_Lid"] = [
    (0.0, dict(STAND, heel=0, **open_hands((0.205, -0.045, 0.76), (0.10, -0.25, -1), (-1, 0, -0.1)))),
    (0.16, dict(heel=0, bend=7, nod=12, hips=(-0.015, 0.0, -0.03), lt=(0.10, -0.02, 0.165))),
    (0.30, dict(open_hands((0.22, -0.22, 0.70), (0.08, -1, -0.6), (-0.7, -0.3, 0.5)), lt=(0.115, -0.17, 0.205),
                bend=18, tip=8, hips=(-0.01, -0.07, -0.10))),
    (0.44, dict(heel=18, lt=(0.125, -0.26, 0.121), bend=29, tip=15, nod=2, hips=(0, -0.16, -0.21))),
    (0.62, dict(on_the_lip(0.62), heel=44, bend=42, tip=26, nod=-22, hips=(0, -0.225, -0.30))),
    (0.72, dict(on_the_lip(0.72), bend=43, tip=27, hips=(0, -0.21, -0.315))),
    (0.84, dict(on_the_lip(0.84), bend=42, hips=(0, -0.215, -0.30))),
    (0.95, dict(on_the_lip(0.95), bend=40, tip=26, nod=-18, hips=(0, -0.24, -0.265))),
    (1.05, dict(on_the_lip(1.05), hips=(0, -0.26, -0.22))),
    (1.14, dict(on_the_lip(1.14), bend=34, tip=22, hips=(0, -0.27, -0.155))),
    (1.23, dict(on_the_lip(1.23), heel=44, bend=29, tip=18, nod=-8, hips=(0, -0.285, -0.085))),
    (1.31, dict(on_the_lip(1.31), bend=24, tip=15, hips=(0, -0.31, -0.045), lp=STAND["lp"], rp=STAND["rp"])),
    (1.42, dict(open_hands((0.25, -0.60, 0.99), (0.55, -0.3, 0.8), (0.1, -1, 0.2)), heel=30, bend=13, tip=8, nod=3,
                hips=(0, -0.25, -0.025), lp=(1, 0.5, -0.7), rp=(-1, 0.5, -0.7))),
    (1.62, dict(open_hands((0.27, -0.33, 0.93), (0.35, -0.8, 0.5), (-0.35, -0.5, 0.3)), heel=0, ra=(-0.25, -0.37, 0.88),
                bend=2, tip=0, nod=10, hips=(0, -0.10, -0.03))),
    (1.80, dict(lt=(0.115, -0.12, 0.20), hips=(-0.012, -0.045, -0.015), nod=16, ra=(-0.26, -0.29, 0.85),
                lp=(1, 0.5, -0.7), rp=(-1, 0.5, -0.7))),
    (1.96, dict(open_hands((0.235, -0.16, 0.80), (0.12, -0.7, -0.7), (-0.9, -0.1, 0.0)), ra=(-0.225, -0.19, 0.79),
                lt=(0.10, 0.0, 0.121), bend=4, nod=18)),
    (2.2, dict(open_hands((0.205, -0.045, 0.76), (0.10, -0.25, -1), (-1, 0, -0.1)), heel=0,
               bend=2, nod=14, hips=(0, 0, -0.012), lp=STAND["lp"], rp=STAND["rp"]))]


# The frying pan punched up between them and a blow (Duellist.raise_pan). In a duel it stands up out of the left fist
# past the thumb, its base facing the way the fingers go: so the fist goes forward, thumb up, and tips it in to cover
# the face. It has to be there in a tenth of a second, and is seen for four.
CLIPS["Raise_Pan"] = [
    (0.0, dict(STAND, la=(0.17, -0.22, 0.79), lf=(0.05, -1, 0.1), lb=(-1, 0, -0.3), lp=(1, 0.5, -0.8),
               ra=(-0.305, 0.06, 0.82), rf=(-0.1, -0.9, -0.5), rb=(1, 0, -0.1), rp=(-0.8, 1, -0.2),
               lt=(0.115, -0.15, 0.121), rt=(-0.12, 0.09, 0.135),
               bend=9, tip=3, twist=-6, turn=5, nod=2, hips=(0, -0.01, -0.05))),
    (0.09, dict(la=(0.07, -0.385, 0.80), lb=(-1, 0, -0.38), ra=(-0.31, 0.07, 0.83), bend=13, tip=7, twist=-20, turn=17,
                nod=-5, hips=(0.01, -0.06, -0.05))),
    (0.20, dict(la=(0.075, -0.35, 0.785), bend=14, twist=-17, turn=14, hips=(0.005, -0.045, -0.055))),
    (0.7, dict(la=(0.08, -0.345, 0.775), hips=(0.005, -0.043, -0.06)))]


# The twins' knees and wrists don't rest quite straight, as the skeleton's do. It shows in a deep crouch, where a
# boot made for straight ones hangs 5 cm off the floor, so a clip that goes that low is made on their own.
TRUE_JOINTS = {"Heave_Lid"}


def true_joints():
    for side in ("Left", "Right"):
        for upper, lower, by in (("UpLeg", "Leg", (0, -0.037, 0)), ("ForeArm", "Hand", (0, -0.007, 0.022))):
            parent, head, tail = G.BONES[side + upper]
            joint = tuple(Vector(tail) + Vector(by))
            G.BONES[side + upper] = (parent, head, joint)
            parent, _, end = G.BONES[side + lower]
            end = end if upper == "UpLeg" else tuple(Vector(end) + Vector(by))
            G.BONES[side + lower] = (parent, joint, end)


def pose_at(keys, t, late=LATE, turned=None):
    """Every number of a pose at a moment, passing smoothly through each key that has it."""
    full, whole = [], {}
    for at, change in keys:
        whole = dict(whole, **change)
        full.append((at, whole))
    said = {}
    for name, first in full[0][1].items():
        many = isinstance(first, tuple)
        line = [(at,) + (tuple(p[name]) if many else (p[name],)) for at, p in full]
        # All together at the ends, where another clip takes over.
        behind = late.get(name, 0.0) * min(1.0, t / .15, (full[-1][0] - t) / .15)
        got = C.along(line, max(0.0, t - behind))
        said[name] = got if many else got[0]
    goals = {limb: Vector(said[limb]) for limb in ("la", "ra", "lt", "rt")}
    foot = Vector((-0.13, -0.8, -0.55)).normalized()
    if "heel" in said:
        # The back foot goes up on its toes about the ball, which stays where it is on the floor.
        long = (Vector(G.BONES["RightFoot"][2]) - Vector(G.BONES["RightFoot"][1])).length
        raised = Quaternion((1, 0, 0), math.radians(said["heel"])) @ foot
        goals["rt"] += (foot - raised) * long
        foot = raised
    poles = {"la": Vector(said["lp"]), "ra": Vector(said["rp"]), "lt": Vector((0.25, -1, 0.1)), "rt": Vector((-0.25, -1, 0.1))}
    # A breath, or a held pose is a photograph.
    body = {k: said[k] for k in ("bend", "lean", "twist", "tip", "nod", "turn", "loll")}
    body["bend"] += 0.7 * math.sin(t * 3.4)
    pose = C.reach(dict(body, hips=said["hips"]), goals, poles)
    way, _ = G.solve(pose)
    if "pan" in said:
        pose["held"] = holding(*said["pan"], said["fist"])
    if "lb" in said:
        pose["held"] = lying(1, said["lf"], said["lb"])
        pose["held_right"] = lying(-1, said["rf"], said["rb"])
        # How far round each arm was, a frame ago.
        pose["turned"] = turned if turned is not None else {}
    chest, hips = way["Spine"].inverted(), way["Hips"].inverted()
    for side in "lr":
        pose[side + "h"] = tuple(chest @ Vector(said[side + "h"]).normalized())
        # On your toes when the ankle is off the floor.
        up = min(max((said[side + "t"][2] - 0.121) * 8.0, 0.0), 0.9)
        pose[side + "o"] = tuple(hips @ Vector((0.13 if side == "l" else -0.13, -0.8, -0.55 - up)).normalized())
    if "heel" in said:
        pose["ro"] = tuple(hips @ foot)
    return pose


def make(name, out):
    keys = CLIPS[name]
    length = round(keys[-1][0] * G.FPS)
    straight = dict(G.BONES)
    if name in TRUE_JOINTS:
        true_joints()
    rig = G.build_rig()
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(name)
    turned = {}
    for frame in range(length + 1):
        pose = pose_at(keys, min(frame / G.FPS, keys[-1][0]), dict(LATE, **FREE_ARM.get(name, {})), turned)
        G.key(rig, frame, pose, settled="heel" in keys[0][1])
    for bone in rig.pose.bones:
        if "last" in bone:
            del bone["last"]
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, length
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIONS", export_yup=True)
    G.BONES.update(straight)
    print("CLIP", name, length, "frames", path)


if __name__ == "__main__":
    words = sys.argv[sys.argv.index("--") + 1:]
    folder = os.path.abspath(words[0])
    os.makedirs(folder, exist_ok=True)
    for each in words[1:] or CLIPS:
        make(each, folder)
