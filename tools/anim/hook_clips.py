"""The twins' moves for the line and hook (#873), keyed here in Blender (no bought clips).

    blender -b --python tools/anim/hook_clips.py -- OUT_FOLDER [CLIP ...]

Poses are written as in grave_clips.py, whose rig and keying this uses: which way each limb
points in the body's own space (+x its left, -y its front, +z towards the head).
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402

import grave_clips as G  # noqa: E402
import overlap  # noqa: E402

TURNED = 24  # how far the chest is turned to put the hook arm forward, in degrees


def ahead(up, across=0.0):
    """A way pointing ahead of the turned chest, `up` degrees above level."""
    turn = math.radians(-TURNED + across)
    level = math.cos(math.radians(up))
    return (level * math.sin(turn), -level * math.cos(turn), math.sin(math.radians(up)))


def aim(up):
    """Sighting along the hook arm, `up` degrees above level. The back does some of it."""
    lean = up * 0.25
    arm = up - lean
    return dict(
        ra=ahead(arm - 4), rf=ahead(arm + 2), rh=ahead(arm),
        # The other launcher waits by the shoulder, muzzle up.
        la=(0.62, -0.20, -0.76), lf=(0.16, -0.72, 0.68), lh=(0.10, -0.66, 0.74),
        lt=(0.10, -0.34, -0.94), ls=(0.04, 0.10, -1), lo=(0.12, -0.9, -0.42),
        rt=(-0.20, 0.24, -0.95), rs=(-0.10, 0.34, -0.94), ro=(-0.45, -0.75, -0.42),
        bend=4 - lean, twist=TURNED, nod=-up * 0.35, turn=-TURNED, loll=-5, lean=0, tip=0,
        hips=(0, 0.01, -0.045))


FLY = dict(ra=(-0.10, -0.06, 1), rf=(0.04, -0.03, 1), rh=(0.02, 0.0, 1),
           la=(0.42, 0.22, -0.88), lf=(0.34, 0.05, -0.94), lh=(0.3, 0.2, -0.93),
           lt=(0.07, 0.10, -0.99), ls=(0.03, 0.34, -0.94), lo=(0.03, 0.25, -0.97),
           rt=(-0.08, -0.22, -0.97), rs=(-0.04, 0.62, -0.78), ro=(-0.03, 0.5, -0.87),
           bend=-12, twist=-10, lean=0, nod=-46, turn=6, loll=0, tip=72, hips=(0, 0, 0.06))

FLIGHT = 24  # how long the streaming legs take to come round, in frames


def streaming(frame):
    """Drawn out along the line. Each leg kicks at its own moment, its shin trailing the thigh,
    and the free arm and the head are buffeted after them. The hook arm holds still."""
    beat = 2 * math.pi * frame / FLIGHT

    def wave(late, size, times=1):
        return size * math.sin(times * beat - late)

    return dict(FLY, lt=(0.07, -0.05 + wave(0, 0.17), -0.99), ls=(0.03, 0.46 + wave(0.9, 0.17), -0.88),
                lo=(0.03, 0.30 + wave(1.7, 0.16), -0.95),
                rt=(-0.08, -0.08 + wave(2.4, 0.13), -0.98), rs=(-0.04, 0.44 + wave(3.4, 0.16), -0.9),
                ro=(-0.03, 0.36 + wave(4.2, 0.16), -0.93),
                la=(0.43 + wave(1.2, 0.06), 0.22 + wave(1.6, 0.08), -0.88),
                lf=(0.34 + wave(2.0, 0.08), 0.08 + wave(2.4, 0.10), -0.94),
                lh=(0.3 + wave(2.8, 0.1), 0.2 + wave(3.2, 0.12), -0.93),
                bend=-13 + wave(0.6, 2.2), tip=72 + wave(0, 1.8), twist=-9.5 + wave(0.8, 3),
                nod=-45 + wave(1.5, 3), turn=6 + wave(2.2, 2.5), loll=wave(2.6, 3),
                hips=(0, wave(0.3, 0.008), 0.06 + wave(0, 0.012)))


# The arm drawn out towards the hook, so arm, launcher and chain are one line.
HANG = dict(ra=(-0.10, -0.50, 0.80), rf=(0.14, -0.60, 0.76), rh=(0.12, -0.60, 0.78),
            # By one hand, the other launcher out to the side.
            la=(0.72, -0.30, -0.62), lf=(0.38, -0.80, -0.46), lh=(0.30, -0.86, -0.40),
            lt=(0.08, -0.20, -0.98), ls=(0.04, 0.26, -0.96), lo=(0.05, -0.25, -0.97),
            rt=(-0.08, 0.02, -1), rs=(-0.04, 0.34, -0.94), ro=(-0.05, -0.1, -0.99),
            bend=2, twist=6, lean=5, nod=-14, turn=0, loll=0, tip=0, hips=(0, 0, 0))


# Hung by one hand with something heavy on the other hook. He reaches for it, then takes it up:
# the ring shoulder rides to the ear, the chest opens to the side that pulls, the hips swing out
# at the stone and the elbow comes in.
REACHES = dict(HANG, la=(0.34, -0.86, -0.38), lf=(0.10, -0.92, -0.38), lh=(0.06, -0.92, -0.38),
               lt=(0.14, -0.62, -0.77), ls=(0.05, 0.42, -0.91), rt=(-0.10, -0.36, -0.93),
               rs=(-0.04, 0.50, -0.86), bend=12, twist=-8, lean=5, nod=2, hips=(0, 0.02, 0.05))
HAULS = dict(HANG, ra=(-0.08, -0.30, 0.95), rf=(0.10, -0.44, 0.89), rh=(0.10, -0.46, 0.88),
             la=(0.66, 0.10, -0.74), lf=(0.16, -0.88, -0.45), lh=(0.10, -0.90, -0.42),
             lt=(0.20, -0.70, -0.68), ls=(0.08, 0.16, -0.98), lo=(0.05, -0.5, -0.86),
             rt=(-0.16, -0.34, -0.93), rs=(-0.06, 0.52, -0.85), ro=(-0.05, 0.1, -0.99),
             bend=20, twist=24, lean=11, nod=6, turn=-10, loll=5, tip=-9, hips=(0.03, -0.12, 0.03))
# It moves in jerks, and never two alike.
EASES = dict(HAULS, la=(0.57, -0.28, -0.77), lf=(0.13, -0.94, -0.31), bend=9, twist=8, lean=4,
             nod=-5, tip=-2, lt=(0.14, -0.44, -0.89), rt=(-0.10, -0.08, -0.99), hips=(0.0, -0.045, -0.01))


def jerks():
    """The chain taking in: give a little, heave, for as long as the longest drag."""
    keys = [(0, HANG), (6, REACHES), (14, HAULS)]
    at = 14
    for slack, heave, more in ((13, 9, 1.0), (15, 9, 1.2), (12, 9, 0.8), (15, 9, 1.15), (13, 9, 0.95)):
        # The arm gives first, then the back, and the legs swing after them. It is the hips
        # that heave, and the arm comes in last.
        now = keys[-1][1]
        arm = {part: EASES[part] for part in ("la", "lf")}
        back = {part: EASES[part] for part in ("bend", "twist", "lean", "nod", "tip")}
        keys.append((at + slack // 2, dict(now, **arm)))
        keys.append((at + slack - 3, dict(now, **arm, **back)))
        keys.append((at + slack, EASES))
        keys.append((at + slack + 3, dict(EASES, hips=HAULS["hips"], bend=15, tip=-6)))
        at += slack + heave
        keys.append((at, dict(HAULS, twist=24 * more, bend=17 + 4 * more, nod=6 * more,
                              hips=(0.03 * more, -0.12 * more, 0.03))))
    return keys


def planted(pose):
    """Stood on the floor: the left foot out in front, its heel dug in, the right one behind."""
    pose = dict(G.REST, **pose)
    pose = overlap.stand(pose, "l", Vector((0.21, -0.29, 0.062)), Vector((0.42, -0.86, -0.56)).normalized())
    return overlap.stand(pose, "r", Vector((-0.23, 0.17, 0.085)), Vector((-0.62, -0.62, -0.42)).normalized())


# A hook in something heavy on either side, and "it will come if I don't let go": sat back
# against the two chains, an arm out along each. The feet stay down throughout.
BRACE = dict(la=(0.60, -0.78, 0.02), lf=(0.50, -0.85, 0.14), lh=(0.52, -0.84, 0.12),
             ra=(-0.70, -0.68, -0.10), rf=(-0.56, -0.81, 0.18), rh=(-0.60, -0.78, 0.14),
             bend=6, twist=5, lean=-2, nod=4, turn=-4, loll=2, roll=0, tip=-15,
             hips=(-0.02, 0.10, -0.18))
# The elbows come in and the back opens as it gives, the left a little before the right.
GIVES = dict(BRACE, la=(0.72, -0.62, -0.30), lf=(0.40, -0.86, 0.32), lh=(0.46, -0.86, 0.20),
             ra=(-0.76, -0.56, -0.28), rf=(-0.50, -0.80, 0.34), rh=(-0.56, -0.79, 0.24),
             bend=-3, twist=-4, lean=3, nod=12, turn=3, loll=-3, tip=-21, hips=(0.02, 0.15, -0.215))
# And it takes some back.
DRAWN = dict(BRACE, la=(0.57, -0.81, 0.06), ra=(-0.66, -0.74, -0.02), bend=13, twist=8, nod=-3,
             tip=-11, hips=(-0.03, 0.07, -0.17))

# Up the chain by hand, one pull with each arm. An arm is long as it takes hold and short at the
# end of its pull, and the knee on the other side comes up with it.
LONG = dict(ra=(-0.10, -0.38, 0.92), rf=(0.10, -0.34, 0.93), rh=(0.08, -0.30, 0.95))
PULL = dict(ra=(-0.32, -0.80, 0.34), rf=(0.16, -0.36, 0.92), rh=(0.08, -0.26, 0.96))
SHORT_ARM = dict(ra=(-0.46, -0.56, -0.60), rf=(0.26, -0.34, 0.90), rh=(0.10, -0.24, 0.96))
# Let go and on its way back up, elbow first and out from the chain.
REACH = dict(ra=(-0.50, -0.74, 0.24), rf=(0.02, -0.56, 0.83), rh=(0.02, -0.40, 0.92))
KNEE = dict(rt=(-0.12, -0.80, -0.58), rs=(-0.04, 0.42, -0.91), ro=(-0.05, -0.30, -0.95))
RISING = dict(rt=(-0.09, -0.46, -0.88), rs=(-0.04, 0.52, -0.85), ro=(-0.05, -0.10, -0.99))
DOWN = dict(rt=(-0.07, -0.08, -1), rs=(-0.04, 0.26, -0.96), ro=(-0.05, -0.20, -0.98))
HAUL = 24  # frames for a pull with each arm


def hauling():
    """The right arm pulls, then the left does the same, half the loop later."""
    level = dict(bend=6, lean=0, twist=0, nod=-24, turn=0, loll=0, tip=0, hips=(0, 0, 0))
    first = [
        (0, dict(level, twist=-9, lean=4, bend=2, **LONG, **mirrored(SHORT_ARM), **DOWN, **mirrored(KNEE))),
        (4, dict(level, twist=-6, lean=3, bend=9, nod=-20, hips=(0, -0.01, 0.02),
                 **PULL, **mirrored(REACH), **RISING, **mirrored(RISING))),
        (8, dict(level, twist=4, lean=-2, bend=10, nod=-21, hips=(0, -0.01, 0.02),
                 **dict(SHORT_ARM, ra=(-0.42, -0.78, -0.24)),
                 **mirrored(dict(REACH, ra=(-0.30, -0.66, 0.62), rf=(0.04, -0.44, 0.90))),
                 **dict(KNEE, rt=(-0.12, -0.70, -0.70)), **mirrored(DOWN)))]
    half = HAUL // 2
    second = [(frame + half, mirrored(pose)) for frame, pose in first]
    return first + second + [(HAUL, first[0][1])]


G.CLIPS.clear()
G.CLIPS.update({
    # Both hands at work, so it has no other side.
    "Hook_Brace": (True, [(frame, planted(pose)) for frame, pose in (
        (0, BRACE), (13, GIVES), (20, dict(GIVES, bend=-1, nod=10)), (32, DRAWN), (44, BRACE))]),
    # Not a movement: from aiming steeply down to steeply up, for the game to hold it at the
    # angle you're looking (60 degrees below level at the start, 60 above at the end).
    "Hook_Aim": (False, [(int((up + 60) / 3), aim(up)) for up in (-60, -30, 0, 30, 60)]),
    # The kick of firing, which the game adds to wherever the arm is aiming: the elbow gives,
    # the shoulder goes back with it, then the weight of the launcher drops it past level.
    "Hook_Kick": (False, [
        (0, aim(0)),
        (2, dict(ra=(-0.42, -0.72, -0.34), rf=ahead(32, 6), rh=ahead(40, 6), bend=-5,
                 twist=TURNED - 12, nod=6, turn=-TURNED + 9, hips=(0, 0.03, -0.045))),
        (5, dict(ra=(-0.36, -0.82, -0.26), rf=ahead(20, 4), rh=ahead(22, 4), bend=-1,
                 twist=TURNED - 8, nod=3, turn=-TURNED + 6)),
        (9, dict(ra=ahead(-10), rf=ahead(-6), rh=ahead(-7), bend=6, twist=TURNED + 2,
                 nod=-1, turn=-TURNED - 1)),
        (14, aim(0))]),
    # The line snaps tight: the arm goes first, the head is left behind, then the legs.
    "Hook_Yank": (False, [
        (0, aim(0)),
        (3, dict(ra=(-0.16, -1, 0.16), rf=(-0.06, -1, 0.10), rh=(0, -1, 0.05),
                 la=(0.62, -0.42, -0.62), lf=(0.40, -0.72, -0.50), lh=(0.3, -0.7, -0.6),
                 lt=(0.10, 0.02, -1), ls=(0.05, 0.34, -0.94), rt=(-0.14, 0.34, -0.93),
                 rs=(-0.06, 0.62, -0.78), ro=(-0.2, -0.5, -0.84), bend=20, twist=14, nod=22, turn=-8, tip=18,
                 hips=(0, -0.05, 0.02))),
        (7, dict(FLY, tip=56, nod=-20, bend=-4, la=(0.66, -0.05, -0.75),
                 lt=(0.08, -0.30, -0.95), ls=(0.03, 0.70, -0.71), ro=(-0.05, 0.05, -1))),
        (11, streaming(0))]),
    "Hook_Fly": (True, [(frame, streaming(frame)) for frame in range(0, FLIGHT + 1, 2)]),
    # The end of the line: he stops and his legs don't. They swing up in front, the knees
    # take it, and he drops to the length of his arms.
    "Hook_Stop": (False, [
        (0, dict(FLY, tip=50, lo=(0.03, -0.45, -0.89), ro=(-0.03, -0.45, -0.89),
                 lf=(0.46, -0.30, -0.84), la=(0.55, -0.05, -0.83))),
        (4, dict(ra=(-0.12, -0.50, 0.86), rf=(0.06, -0.30, 0.95), la=(0.80, -0.50, 0.10),
                 lf=(0.62, -0.75, 0.20), lh=(0.5, -0.8, 0.3), lt=(0.16, -0.84, -0.52),
                 ls=(0.05, -0.42, -0.90), lo=(0.05, -0.72, 0.69), rt=(-0.16, -0.70, -0.70),
                 rs=(-0.05, -0.30, -0.95), ro=(-0.05, -0.76, 0.65), bend=24, twist=0, nod=8,
                 turn=0, tip=-12, hips=(0, 0.04, 0.10))),
        (8, dict(lt=(0.18, -0.96, -0.20), ls=(0.06, 0.10, -0.99), rt=(-0.18, -0.90, -0.40),
                 rs=(-0.06, 0.16, -0.98), bend=30, nod=4, tip=-6, ra=(-0.14, -0.62, 0.77),
                 rf=(0.20, 0.10, 0.97), la=(0.84, -0.42, -0.34), hips=(0, -0.05, 0.05))),
        (15, dict(HANG, lt=(0.10, -0.50, -0.86), ls=(0.04, 0.10, -0.99), bend=10,
                  hips=(0, 0.02, -0.03))),
        (24, HANG)]),
    "Hook_Hang": (True, [
        (0, HANG),
        (18, dict(lean=8, twist=10, tip=3, lt=(0.12, -0.12, -0.99), rt=(-0.04, -0.12, -0.99),
                  rs=(-0.02, 0.24, -0.97), nod=-10)),
        (38, dict(lean=2, twist=2, tip=-3, lt=(0.04, -0.24, -0.97), rt=(-0.12, 0.04, -0.99),
                  rs=(-0.05, 0.36, -0.93), nod=-16)),
        (56, HANG)]),
    "Hook_Haul": (False, jerks()),
    # It stops. The hips carry back past rest, the legs after them, and the arm lets go last.
    "Hook_Slack": (False, [
        (0, HAULS),
        (6, dict(HANG, la=(0.62, -0.10, -0.78), lf=(0.18, -0.90, -0.40), lh=(0.12, -0.90, -0.42),
                 lt=(0.08, 0.02, -1), ls=(0.03, 0.46, -0.89), rt=(-0.08, 0.20, -0.98),
                 rs=(-0.04, 0.56, -0.83), bend=-3, twist=12, lean=6, nod=-6, tip=5, hips=(0, 0.08, 0))),
        (15, dict(HANG, la=(0.70, -0.22, -0.68), lt=(0.10, -0.30, -0.95), rt=(-0.10, -0.08, -0.99),
                  bend=5, twist=4, tip=-2, hips=(0, -0.025, 0))),
        (24, HANG)]),
    "Hook_Shimmy": (True, None),
    # Up over an edge: haul, a knee over the top, and stand.
    "Hook_Climb": (False, [
        (0, HANG),
        (5, dict(ra=(-0.55, -0.60, 0.20), rf=(0.12, -0.45, 0.88), la=(0.55, -0.60, 0.20),
                 lf=(-0.12, -0.45, 0.88), lt=(0.14, -0.62, -0.77), ls=(0.05, 0.40, -0.91),
                 bend=14, nod=-26, tip=6)),
        (10, dict(ra=(-0.45, -0.30, -0.84), rf=(-0.05, -0.55, -0.83), rh=(0, -0.95, -0.3),
                  la=(0.45, -0.30, -0.84), lf=(0.05, -0.55, -0.83), lh=(0, -0.95, -0.3),
                  lt=(0.24, -0.94, -0.10), ls=(0.05, 0.02, -1), rt=(-0.10, 0.18, -0.98),
                  rs=(-0.05, 0.50, -0.86), bend=36, nod=-30, tip=26, hips=(0, 0, 0.02))),
        (15, dict(ra=(-0.40, -0.50, -0.76), rf=(-0.15, -0.70, -0.70), rh=(-0.1, -0.5, -0.8),
                  la=(0.40, -0.50, -0.76), lf=(0.15, -0.70, -0.70), lh=(0.1, -0.5, -0.8),
                  lt=(0.16, -0.86, -0.48), ls=(0.05, 0.40, -0.91), lo=(0.1, -0.95, -0.3),
                  rt=(-0.16, -0.70, -0.70), rs=(-0.06, 0.62, -0.78), ro=(-0.1, -0.9, -0.4),
                  bend=30, nod=-18, tip=12, hips=(0, 0.02, -0.20))),
        (22, dict(G.REST, hips=(0, 0, 0)))]),
})


def mirrored(change):
    """The same pose for the other hand."""
    swap = {"l": "r", "r": "l"}
    made = {}
    for name, value in change.items():
        if name in G.SHORT:
            made[swap[name[0]] + name[1]] = (-value[0], value[1], value[2])
        elif name == "hips":
            made[name] = (-value[0], value[1], value[2])
        else:
            made[name] = -value if name in ("lean", "twist", "turn", "loll", "roll", "yaw") else value
    return made


G.CLIPS["Hook_Shimmy"] = (True, hauling())

# Up over the edge he gets one foot on the top, then the other, and stands on them.
FEET = {"Hook_Brace": {"l": [(0, 0)], "r": [(0, 0)]},
        "Hook_Climb": {"l": [(0, None), (9, None), (14, 22)], "r": [(0, None), (14, None), (20, 22)]}}

# Aiming and the kick are laid over whatever the body is doing, so they keep their keys.
for clip in ("Hook_Yank", "Hook_Stop", "Hook_Hang", "Hook_Shimmy", "Hook_Climb", "Hook_Brace",
             "Hook_Haul", "Hook_Slack"):
    loops, keys = G.CLIPS[clip]
    G.CLIPS[clip] = (loops, overlap.settle(keys, loops, FEET.get(clip), overlap.PULLED))
    G.SETTLED |= {clip, clip + "_L"}
G.SETTLED |= {"Hook_Fly", "Hook_Fly_L"}

# As above with the left launcher. Climbing takes both hands, so it needs no other side.
for clip in ("Hook_Aim", "Hook_Kick", "Hook_Yank", "Hook_Fly", "Hook_Stop", "Hook_Hang",
             "Hook_Shimmy", "Hook_Haul", "Hook_Slack"):
    loops, keys = G.CLIPS[clip]
    G.CLIPS[clip + "_L"] = (loops, [(frame, mirrored(pose)) for frame, pose in keys])

if __name__ == "__main__":
    G.main()
