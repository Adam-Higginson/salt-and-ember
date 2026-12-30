"""The long drop from the Great Mooring's bridge into its pool (#1180): over a second of nothing underfoot.

    blender -b --factory-startup --python tools/anim/plunge_clips.py -- OUT

Bridge_Fall  "No no no no!" The boards go and the free arm flies up after them, the legs run on nothing, each at its
             own pace, and the head goes from the boards above to the water below. Then the knees come up
             and the free arm comes across to meet it.

The right hand may be holding the knife, so that arm stays low and wide with the blade forward and down.

Drop_Down is for stepping off a ledge; this is only for the bridge, and scripts/great_mooring/spaces/crossing.gd plays it.
The same words as fall_clips.py: +x their left, -y in front of them, +z up, in metres and degrees.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fall_clips as F  # noqa: E402

# When the free arm is at its highest, when the water is close, and when the feet meet it.
FLUNG, NEAR, WET = 0.24, 0.86, 1.18


def smooth(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def treading(t):
    """The legs run and the free arm windmills. The head looks up at what has gone, then down at the water."""
    left, right = 2 * math.pi * t / 0.52, 2 * math.pi * t / 0.58 + 2.7
    beat, other = 2 * math.pi * t / 0.62, 2 * math.pi * t / 0.52 + 1.9
    s, c, s2, c2 = math.sin(left), math.cos(left), math.sin(right), math.cos(right)
    a, b, a2, b2 = math.sin(beat), math.cos(beat), math.sin(other), math.cos(other)
    seen = smooth((t - 0.56) / 0.24)
    back = 1.0 - smooth((t - 0.66) / 0.24)
    return dict(
        hips=(0.01 * s, 0.0, 0.02), bend=8 - 14 * back + 3 * a, tip=1 - 13 * back + 2 * c, nod=-20 + 46 * seen,
        twist=11 * s, lean=8 * c, turn=-10 * s * (1 - seen),
        la=(0.42 + 0.07 * b, -0.04 - 0.13 * b, 1.42 + 0.10 * a), lf=(0.55, -0.15, 0.85), lb=(0.3, -0.75, -0.3),
        le=(0.7, 0.7, -0.3),
        ra=(-0.45 - 0.02 * b2, -0.03 - 0.06 * b2, 0.95 + 0.07 * a2), rf=(-0.9, -0.1, -0.3), rb=(0.2, 0.55, -0.8),
        re=(-0.4, 0.8, -0.7),
        lt=(0.15, -0.09 - 0.25 * c, 0.33 + 0.15 * s), lo=(0.1, -0.5, -0.85 - 0.1 * c),
        rt=(-0.15, -0.05 - 0.25 * c2, 0.31 + 0.15 * s2), ro=(-0.1, -0.5, -0.85 - 0.1 * c2))


def fall():
    keys = [(0.0, dict(F.START, **{"hips": (0, 0, 0.02), "bend": 12, "nod": 20,
                                   "lt": (0.11, -0.06, 0.18), "rt": (-0.11, 0.05, 0.17)}))]
    # The floor goes first: the middle sinks and folds, and the hands are left where they were.
    keys.append((0.08, dict(hips=(0, 0.02, 0.01), bend=16, tip=3, nod=10,
                            la=(0.36, -0.14, 0.98), lf=(0.8, -0.5, 0.2), lb=(0.3, -0.5, -0.8), le=(0.6, 0.8, -0.5),
                            ra=(-0.34, -0.08, 0.86), rf=(-0.8, -0.3, -0.4), rb=(0.2, 0.4, -0.85), re=(-0.5, 0.9, -0.5),
                            lt=(0.12, -0.12, 0.24), rt=(-0.12, 0.05, 0.21))))
    step = 0.05
    for i in range(int((NEAR - FLUNG) / step) + 1):
        keys.append((FLUNG + i * step, treading(FLUNG + i * step)))
    # Here it comes: everything gathers, one knee before the other, and the free arm comes across to guard them.
    keys.append((1.04, dict(hips=(0, 0.02, 0.01), bend=26, tip=4, nod=24, twist=4, lean=1, turn=0,
                            la=(0.30, -0.30, 1.16), lf=(0.2, -0.6, 0.7), lb=(-0.2, -0.8, -0.3),
                            ra=(-0.45, -0.08, 0.96), rf=(-0.9, -0.15, -0.25),
                            lt=(0.12, -0.30, 0.50), lo=(0.1, -0.7, -0.7), rt=(-0.13, -0.20, 0.42), ro=(-0.1, -0.7, -0.7))))
    keys.append((WET, dict(bend=34, tip=6, nod=16, twist=0, lean=0,
                           la=(0.17, -0.33, 1.08), lf=(-0.35, -0.55, 0.7), lb=(-0.2, -0.8, -0.3),
                           ra=(-0.44, -0.08, 0.94), rf=(-0.9, -0.15, -0.3),
                           lt=(0.12, -0.30, 0.50), rt=(-0.13, -0.26, 0.47))))
    keys.append((1.45, dict(bend=34, nod=16)))
    return keys


F.CLIPS["Bridge_Fall"] = fall()

def hail():
    """Clem, up at a rail: leans out, a hand to the mouth, waves, then points down at what you want."""
    mouth = dict(la=(0.135, -0.185, 1.0), lf=(-0.2, -0.25, 1.0), lb=(-0.75, -0.55, 0.0), le=(0.8, 0.1, -0.7))
    keys = [(0.0, dict(F.START)),
            (0.26, dict(mouth, hips=(0, 0.03, -0.015), bend=14, tip=7, nod=2, twist=6,
                        ra=(-0.36, -0.10, 1.26), rf=(-0.35, -0.2, 0.9), rb=(0.1, -1, -0.1), re=(-0.8, 0.6, -0.3)))]
    for i in range(5):
        side = 1 if i % 2 else -1
        keys.append((0.44 + 0.17 * i, dict(mouth, hips=(0, 0.035, -0.018), bend=16, tip=8, nod=3 + 2 * (i % 2),
                                          twist=6 - 2 * side, lean=1.5 * side,
                                          ra=(-0.36 + 0.10 * side, -0.10, 1.50 - 0.02 * abs(side)),
                                          rf=(0.45 * side - 0.1, -0.1, 1.0), rb=(0.1, -1, 0.0), re=(-0.8, 0.6, -0.3))))
    keys += [(1.42, dict(hips=(0, 0.04, -0.03), bend=20, tip=10, nod=14, twist=14, lean=0,
                         la=(0.25, -0.12, 0.80), lf=(0.2, -0.5, -0.85), lb=(-0.9, 0.1, -0.2), le=(0.6, 1, -0.4),
                         ra=(-0.19, -0.47, 1.00), rf=(-0.02, -0.88, -0.47), rb=(0.75, 0.2, -0.6), re=(-0.8, 0.4, -0.5))),
             (1.56, dict(bend=21, nod=16, ra=(-0.18, -0.50, 0.97))),
             (1.98, dict(bend=20, nod=14, ra=(-0.185, -0.49, 0.98))),
             (2.45, dict(F.START))]
    return keys


F.CLIPS["Hail_Below"] = hail()

if __name__ == "__main__":
    folder = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
    os.makedirs(folder, exist_ok=True)
    for name in ("Bridge_Fall", "Hail_Below"):
        F.make(name, folder)
