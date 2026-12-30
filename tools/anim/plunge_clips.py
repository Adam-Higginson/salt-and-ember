"""The long drop from the Great Mooring's bridge into its pool (#1180): a second and a half of nothing underfoot.

    blender -b --factory-startup --python tools/anim/plunge_clips.py -- OUT

Bridge_Fall  "No no no no!" The boards go and the free arm flies up after them, the legs run on nothing, each at its
             own pace, and once the water is close the knees come up and the arms come in to meet it.

The right hand may be holding the knife, so that arm stays low and wide with the blade forward and down.

Drop_Down is for stepping off a ledge; this is only for the bridge, and scripts/great_mooring/spaces/crossing.gd plays it.
The same words as fall_clips.py: +x their left, -y in front of them, +z up, in metres and degrees.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fall_clips as F  # noqa: E402

# When the arms are at their highest, when the water is close, and when the feet meet it.
FLUNG, NEAR, WET = 0.27, 1.02, 1.36


def treading(t):
    """The legs run and the arms beat the air, tiring as it goes on. The two sides never agree."""
    left, right = 2 * math.pi * t / 0.56, 2 * math.pi * t / 0.62 + 2.7
    beat, other = 2 * math.pi * t / 0.60, 2 * math.pi * t / 0.52 + 1.9
    s, c, s2, c2 = math.sin(left), math.cos(left), math.sin(right), math.cos(right)
    a, b, a2, b2 = math.sin(beat), math.cos(beat), math.sin(other), math.cos(other)
    return dict(
        hips=(0.008 * s, 0.0, 0.02), bend=5 + 4 * a, tip=-7 + 3 * c, nod=28, twist=8 * s, lean=5 * c, turn=-5 * s,
        la=(0.33 + 0.03 * b, -0.10 - 0.07 * b, 1.24 + 0.06 * a), lf=(0.8, -0.35, 0.75), lb=(0.45, -0.5, -0.8),
        le=(0.4, 0.8, -0.7),
        ra=(-0.45 - 0.02 * b2, -0.03 - 0.06 * b2, 0.95 + 0.07 * a2), rf=(-0.9, -0.1, -0.3), rb=(0.2, 0.55, -0.8),
        re=(-0.4, 0.8, -0.7),
        lt=(0.14, -0.14 - 0.15 * c, 0.29 + 0.09 * s), lo=(0.2, -0.76, -0.55 - 0.2 * c),
        rt=(-0.14, -0.08 - 0.15 * c2, 0.27 + 0.09 * s2), ro=(-0.2, -0.72, -0.60 - 0.2 * c2))


def fall():
    keys = [(0.0, dict(F.START, **{"hips": (0, 0, 0.02), "bend": 12, "nod": 20,
                                   "lt": (0.11, -0.06, 0.18), "rt": (-0.11, 0.05, 0.17)}))]
    # The floor goes first: the middle sinks and folds, and the hands are left where they were.
    keys.append((0.09, dict(hips=(0, 0.02, 0.01), bend=22, tip=5, nod=26,
                            la=(0.30, -0.16, 0.92), lf=(0.7, -0.6, 0.0), lb=(0.3, -0.4, -0.9), le=(0.5, 0.9, -0.5),
                            ra=(-0.34, -0.08, 0.86), rf=(-0.8, -0.3, -0.4), rb=(0.2, 0.4, -0.85), re=(-0.5, 0.9, -0.5),
                            lt=(0.12, -0.12, 0.22), rt=(-0.12, 0.03, 0.20))))
    step = 0.055
    for i in range(int((NEAR - FLUNG) / step) + 1):
        keys.append((FLUNG + i * step, treading(FLUNG + i * step)))
    # Here it comes: everything gathers, one knee before the other.
    keys.append((1.19, dict(hips=(0, 0.02, 0.01), bend=20, tip=2, nod=32, twist=3, lean=1, turn=0,
                            la=(0.34, -0.22, 1.16), lf=(0.85, -0.4, 0.45), ra=(-0.45, -0.08, 0.98), rf=(-0.9, -0.15, -0.25),
                            lt=(0.11, -0.22, 0.36), lo=(0.12, -0.8, -0.55), rt=(-0.12, -0.15, 0.30), ro=(-0.12, -0.8, -0.55))))
    keys.append((WET, dict(bend=28, tip=5, nod=22, twist=0, lean=0,
                           la=(0.36, -0.20, 1.04), lf=(0.85, -0.45, 0.2), ra=(-0.44, -0.08, 0.94), rf=(-0.9, -0.15, -0.3),
                           lt=(0.11, -0.19, 0.33), rt=(-0.12, -0.15, 0.31))))
    keys.append((1.6, dict(bend=29, nod=20)))
    return keys


F.CLIPS["Bridge_Fall"] = fall()

if __name__ == "__main__":
    folder = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
    os.makedirs(folder, exist_ok=True)
    F.make("Bridge_Fall", folder)
