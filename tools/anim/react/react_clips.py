"""How people start at the player (#949), made here in Blender: no bought clips, nothing posed by
the game.

    blender -b --factory-startup --python tools/anim/react/react_clips.py -- UAL1_GLB OUT_FOLDER

UAL1_GLB is assets/third_party/meshy/kid_anims/ual1.glb. Writes OUT_FOLDER/<style>/<clip>.glb for
each of four clips in four styles, which a cast file lists by path under the clip's name, and saves
react_moves.blend beside this script, with all sixteen as actions to open and watch. Then run the
Godot import and `python tools/meshy/retarget_import.py ual --moves-only` on the GLBs.

    React_Flinch   a blade too close: back and away, hands up, then a wary settle
    React_Duck     something thrown: down and aside, then a peek after it
    React_Hit      it landed: knocked back, a look at where, a shake of the head
    React_Wow      the player flying past: a dip, then up and back to watch them over

The styles are who is doing it: plain, old (slow, a hand to the chest, no hops), child (quick and
big, with hops) and burly (heavy, a "steady there").

The body faces -Y with its left at +X. Each key says only what changes. Body numbers are in metres
and degrees: `side` hips to their left, `back` hips backward, `up` hips up (down is negative),
`bend` lean forward, `hinge` the hips tipped forward with everything above them, `turn` to their left, `tilt` over to their left, `nod` chin down, `look` head
to their left, `cock` head over, `shrug` 0 to 1. A hand is said as for the right one (x negative is
out to the right) and mirrored for the left: where the wrist is, the way the fingers and thumb
point, and the way the elbow goes. `held` is how far the arm follows that. A foot's `dy` moves it
back and `dz` lifts it. The head is read a little early and the hands a little late, so the parts
don't arrive together.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from island_clips import FPS, IDLE, about, frame_of, reach, smooth, turned  # noqa: E402

BODY = ("side", "back", "up", "bend", "turn", "tilt", "nod", "look", "cock", "shrug", "hinge")
HAND = ("held", "wx", "wy", "wz", "fx", "fy", "fz", "tx", "ty", "tz", "ex", "ey", "ez", "open")
FEET = ("r_dy", "r_dz", "l_dy", "l_dz")
# Seconds each part runs ahead (negative) or behind.
LAGS = {"nod": -.05, "look": -.05, "cock": -.03, "shrug": .02, "side": .07, "bend": .02, "turn": .04,
        "tilt": .05, "R": .03, "L": .08}
# Seconds the shoulder, the elbow and the hand run behind their arm: the hand drags.
TRAIL = (0.0, .025, .05)
# The hips' share of a turn, and degrees they tip for each metre they go sideways: the hip of the leg
# with the weight on it rides up and the other drops, so the two knees never bend alike.
HIPS_TURN, HIPS_TIP = .35, 85.0
# How far an idle arm goes on hanging straight down while the chest leans under it. With none, it is
# bolted to the chest, and swings out in front of anybody who leans back (#1006).
HANGS = .8
# Going down takes longer than this, in seconds, when the knees unlock gently.
SINKS = .3
# The furthest a wrist bends, whatever a pose asks of it.
WRIST = math.radians(66)
# How open an open hand is: a little short of flat, which is a paddle and not a hand.
OPEN = .7
# Seconds each finger runs behind the hand, and how much of the way it opens.
FINGERS = {"thumb": (.0, 1.0), "index": (.02, 1.0), "middle": (.04, .9), "ring": (.06, .8), "pinky": (.05, .72)}
FINGERS_TAKE = (-.14, -.10, -.06, -.02, .02, .06)
# Degrees each joint folds in a hand at rest: the game's own (ArmReach.RESTING_CURL). The library's
# idle has them in a fist, so everybody clenched as a fright began and again as it ended (#1006).
LOOSE_BENDS = {"index": (6, 22, 12), "middle": (10, 28, 14), "ring": (14, 32, 16), "pinky": (16, 33, 16),
               "thumb": (6, 14, 18)}
# Degrees each joint of a finger folds from straight in a fist.
FIST_BENDS = {"index": (68, 95, 50), "middle": (72, 98, 50), "ring": (76, 98, 50), "pinky": (78, 95, 50)}

# How much further than the library's own fist the thumb folds: the game keeps half of a borrowed
# thumb's fold (CharacterModel.THUMB_SHARE), which left it sticking up out of the fist.
THUMB_SHUTS = (2.0, 1.8, 1.3)


def hand(x, ahead, height, fingers=(0, -.3, 1), thumb=(1, 0, 0), elbow=(-.7, .2, -1), held=1.0,
         spread=1.0):
    return dict(held=held, wx=x, wy=-ahead, wz=height, fx=fingers[0], fy=fingers[1], fz=fingers[2],
                tx=thumb[0], ty=thumb[1], tz=thumb[2], ex=elbow[0], ey=elbow[1], ez=elbow[2],
                open=spread)


DOWN = dict(held=0.0)
REST_HAND = hand(-.3, .1, .95, (0, 0, -1), (0, -1, 0), (0, 0, 0), held=0.0, spread=0.0)
REST_BODY = {name: 0.0 for name in BODY}
REST_FEET = {name: 0.0 for name in FEET}

# Palms out, fingers up: "not at me".
WARD = hand(-.27, .25, 1.27, (-.15, -.25, 1), (1, -.1, 0), (-.7, .25, -1))
# Flat on the chest.
CHEST = hand(-.05, .29, 1.30, (1, -.1, .45), (0, -.1, 1), (-1, .2, -.5))
# Over the head, palm to it. A right palm faces thumb x fingers: check that for every new pose.
COVER = hand(-.16, .20, 1.62, (.75, .2, .5), (-.35, .75, .22), (-1, -.5, .1))
# By the face.
FACE = hand(-.20, .30, 1.46, (.2, -.1, 1), (1, -.3, 0), (-1, .1, -.7))
# Hands out low, "steady".
STEADY = hand(-.30, .27, 1.14, (-.1, -1, .35), (1, 0, .25), (-.9, .6, -.6))
# Flung out.
FLUNG = hand(-.46, .08, 1.30, (-.8, -.2, .8), (.3, -.5, 1), (-.4, .8, -1))
# Rubbing where it landed.
SORE = hand(-.04, .30, 1.22, (1, -.1, .2), (0, -.1, 1), (-1, -.05, -.45))
# Up after them.
POINT = hand(-.44, .34, 1.66, (-.1, -.7, .7), (.3, .4, .9), (-.8, .4, -.7), spread=0.5)
# Shading the eyes: well clear of the brow, because a big-headed islander's comes to meet it.
BROW = hand(-.32, .32, 1.87, (.9, -.25, .1), (.2, .9, .3), (-1, .1, -.7))
# Both arms up and waving.
HIGH = hand(-.36, .16, 1.86, (-.25, -.15, 1), (1, -.2, 0), (-1, .1, -.3))
# Out wide at the shoulders: clear of the body, so it reads from across the yard.
WIDE = hand(-.44, .22, 1.40, (-.35, -.2, 1), (1, -.1, .3), (-1, .25, -.7))
FIST = hand(-.24, .24, 1.52, (.1, -.2, 1), (1, .3, 0), (-.6, -.2, -1), spread=-.65)
FIST_UP = hand(-.26, .22, 1.84, (0, -.2, 1), (1, .2, 0), (-1, 0, -.4), spread=-.65)


def at(time, body=None, right=None, left=None, feet=None):
    return (time, body or {}, right or {}, left or {}, feet or {})


def flinch(style):
    still = dict(back=0, up=0, bend=0, turn=0, nod=0, look=0, cock=0, shrug=0)
    if style == "old":
        return [at(0), at(.10, dict(up=-.012, bend=5, nod=4)),
                at(.32, dict(back=.11, up=-.05, bend=-20, turn=-9, nod=9, look=8, shrug=1), CHEST, WIDE,
                   dict(r_dy=.05, r_dz=.05)),
                at(.46, dict(side=.025, back=.13, bend=-23, turn=-11), None, None, dict(r_dy=.10, r_dz=0)),
                at(.74, dict(back=.09, bend=-13, nod=3, shrug=.5)),
                # A peek at the blade, and the far hand comes down first.
                at(1.10, dict(back=.05, bend=2, turn=-3, nod=-7, look=-6, cock=8), None, dict(STEADY, held=.5)),
                at(1.48, dict(nod=8, look=4, cock=-3), dict(held=.55), DOWN, dict(r_dy=.05, r_dz=.05)),
                at(1.85, dict(still, side=0), DOWN, DOWN, dict(r_dy=0, r_dz=0)),
                at(2.00)]
    if style == "child":
        return [at(0), at(.06, dict(up=-.08, bend=10, nod=5)),
                at(.17, dict(back=.15, up=.08, bend=-28, turn=-10, nod=-9, shrug=1), FACE, FACE,
                   dict(r_dy=.12, r_dz=.11, l_dy=.10, l_dz=.08)),
                at(.29, dict(back=.20, up=-.14, bend=-12, turn=-13, nod=6), None, None,
                   dict(r_dy=.20, r_dz=0, l_dy=.14, l_dz=0)),
                at(.47, dict(back=.16, up=-.05, bend=-15, nod=-4, look=8), None, dict(FACE, held=.85)),
                # Curiosity wins: forward again to look.
                at(.76, dict(back=.09, up=-.09, bend=9, turn=-4, nod=-12, look=-10, cock=-9, shrug=.4),
                   dict(FACE, held=.7), DOWN),
                # Back a foot at a time: with both up at once they skated home.
                at(.90, dict(), None, None, dict(l_dy=.07, l_dz=.06)),
                at(1.02, dict(up=-.06, bend=4), None, None, dict(l_dy=0, l_dz=0)),
                at(1.14, dict(up=-.03), None, None, dict(r_dy=.10, r_dz=.07)),
                at(1.28, still, DOWN, DOWN, dict(r_dy=0, r_dz=0)),
                at(1.45)]
    if style == "burly":
        return [at(0), at(.09, dict(up=-.03, bend=6)),
                at(.26, dict(back=.10, up=-.08, bend=-16, turn=-17, nod=4, look=14, shrug=.8),
                   dict(WIDE, wz=1.30), dict(WIDE, wz=1.22), dict(r_dy=.09, r_dz=.09)),
                at(.40, dict(back=.13, up=-.11, bend=-19, turn=-20, look=15), None, None,
                   dict(r_dy=.20, r_dz=0)),
                at(.66, dict(back=.10, up=-.07, bend=-9, turn=-15, nod=8, look=11, shrug=.4)),
                # One hand stays up, "steady there"; the other drops.
                at(1.02, dict(bend=-4, turn=-9, nod=-6, cock=7), dict(STEADY, wz=1.30), DOWN),
                at(1.24, dict(nod=8, cock=4)),
                at(1.42, dict(nod=-2), None, None, dict(r_dy=.11, r_dz=.08)),
                at(1.66, still, DOWN, DOWN, dict(r_dy=0, r_dz=0)),
                at(1.82)]
    return [at(0), at(.08, dict(up=-.03, bend=7, nod=4)),
            at(.21, dict(back=.12, up=-.09, bend=-23, turn=-13, nod=-7, look=8, shrug=1), WIDE, WIDE,
               dict(r_dy=.09, r_dz=.10)),
            at(.32, dict(back=.16, up=-.12, bend=-26, turn=-16, nod=-3, look=10), None, None,
               dict(r_dy=.22, r_dz=0)),
            at(.55, dict(back=.11, up=-.06, bend=-13, turn=-11, nod=3, shrug=.5), WARD, WARD),
            # A wary peek, one hand lowered before the other.
            at(.95, dict(back=.08, up=-.07, bend=3, turn=-5, nod=-9, look=-7, cock=10), None,
               dict(WARD, held=.3)),
            at(1.18, dict(nod=7, cock=4), dict(held=.65), DOWN, dict(r_dy=.13, r_dz=.09)),
            at(1.45, still, DOWN, DOWN, dict(r_dy=0, r_dz=0)),
            at(1.60)]


def duck(style):
    if style == "old":
        return [at(0),
                at(.19, dict(side=.045, back=.07, up=-.17, bend=17, turn=20, tilt=10, nod=14, look=8, shrug=1), FACE, STEADY,
                   dict(r_dy=.05, r_dz=.045)),
                at(.42, dict(side=.055, up=-.20, bend=20, turn=23, tilt=12, nod=18), None, None, dict(r_dy=.10, r_dz=0)),
                at(.85, dict(side=.02, up=-.12, bend=11, turn=10, tilt=4, nod=-2, look=-24, shrug=.5)),
                at(1.45, dict(side=-.02, up=-.03, bend=3, turn=4, tilt=0, look=-15), CHEST, DOWN, dict(r_dy=.05, r_dz=.045)),
                at(2.00, dict(side=0, back=0, up=0, bend=0, turn=0, nod=0, look=0, shrug=0), DOWN, DOWN, dict(r_dy=0, r_dz=0)),
                at(2.20)]
    if style == "child":
        return [at(0),
                at(.12, dict(side=.05, back=.05, up=-.40, bend=28, turn=16, tilt=12, nod=18, shrug=1), COVER, COVER,
                   dict(r_dy=.08, r_dz=.06)),
                at(.25, dict(side=.065, up=-.46, bend=33, nod=22), None, None, dict(r_dy=.17, r_dz=0)),
                at(.55, dict(up=-.43, bend=30, turn=12, nod=16)),
                at(.80, dict(side=-.03, up=-.28, bend=18, turn=-12, tilt=-6, nod=-14, look=-26, shrug=.3)),
                at(1.15, dict(side=-.015, up=-.01, bend=-3, turn=-8, tilt=0, nod=-6, look=-20), DOWN, DOWN, dict(r_dy=.08, r_dz=.06)),
                at(1.45, dict(side=0, back=0, up=0, bend=0, turn=0, nod=0, look=0, shrug=0), None, None, dict(r_dy=0, r_dz=0)),
                at(1.65)]
    if style == "burly":
        one = hand(-.16, .34, 1.40, (1, -.1, .5), (-.4, .4, .7), (-1, -.4, -.3))
        return [at(0),
                at(.14, dict(side=.06, back=.04, up=-.17, bend=18, turn=22, tilt=13, nod=13, shrug=1), one, STEADY,
                   dict(r_dy=.08, r_dz=.06)),
                at(.34, dict(side=.075, up=-.21, bend=21, turn=25, tilt=15), None, None, dict(r_dy=.17, r_dz=0)),
                at(.70, dict(side=.045, up=-.16, bend=14, turn=18, tilt=8, nod=4, look=-14)),
                at(1.10, dict(side=-.025, up=-.05, bend=4, turn=-4, tilt=0, nod=-4, look=-24, shrug=.2), DOWN, DOWN, dict(r_dy=.08, r_dz=.06)),
                at(1.60, dict(side=0, back=0, up=0, bend=0, turn=0, nod=0, look=0, shrug=0), None, None, dict(r_dy=0, r_dz=0)),
                at(1.80)]
    return [at(0),
            at(.13, dict(side=.055, back=.05, up=-.28, bend=26, turn=20, tilt=13, nod=15, look=6, shrug=1), COVER, COVER,
               dict(r_dy=.08, r_dz=.06)),
            at(.30, dict(side=.07, up=-.34, bend=31, turn=23, tilt=15, nod=19), None, None, dict(r_dy=.17, r_dz=0)),
            at(.62, dict(side=.04, up=-.28, bend=24, turn=15, tilt=8, nod=6, look=-12)),
            at(.92, dict(side=-.03, up=-.12, bend=8, turn=-8, tilt=-4, nod=-9, look=-26, shrug=.3),
               dict(FACE, held=.5), DOWN, dict(r_dy=.08, r_dz=.06)),
            at(1.40, dict(side=0, back=0, up=0, bend=0, turn=0, tilt=0, nod=0, look=0, shrug=0), DOWN, None, dict(r_dy=0, r_dz=0)),
            at(1.60)]


def hit(style, closer=0.0):
    big = {"old": .6, "child": 1.25, "burly": .7, "plain": 1.0}[style]
    slow = {"old": 1.25, "child": .85, "burly": 1.05, "plain": 1.0}[style]

    def body(**numbers):
        return {k: v if k in ("shrug", "nod", "look", "cock") else v * big for k, v in numbers.items()}
    flung = CHEST if style == "old" else FLUNG
    # One hand rubs where it landed, quickly; the other hangs. The left does it:
    # what people carry is in the right.
    near = closer - {"old": .30, "burly": .23}.get(style, .27)
    sore = dict(SORE, wy=near, open=.7)
    # On a slight body it also stays further to its own side, or the fingers stick out past the other.
    wide = -max(0.0, closer) * .8
    over, under = dict(sore, wx=-.07 + wide, wz=1.27), dict(sore, wx=.04 + wide, wz=1.17)
    step = 0.0 if style == "old" else .22 * big
    keys = [at(0),
            at(.13, body(back=.09, up=-.02, bend=-13, turn=14, nod=-10, shrug=1), flung, flung,
               dict(l_dy=step * .4, l_dz=.10 * big)),
            at(.27, body(back=.14, up=-.08, bend=-16, turn=18, tilt=-6, nod=-6), None, None,
               dict(l_dy=step, l_dz=0)),
            at(.53, body(back=.09, up=-.09, bend=18, turn=6, tilt=0, nod=30, shrug=.6), DOWN, over),
            at(.66, body(bend=20, nod=32, cock=8), None, under),
            at(.80, body(nod=30), None, over),
            at(.93, body(nod=33), None, under),
            at(1.08, body(back=.07, up=-.04, bend=2, turn=0, nod=-6, look=-14, cock=0, shrug=.2), None,
               over),
            at(1.26, body(look=14)),
            at(1.44, body(look=-10, bend=-2), None, dict(sore, wx=-.04 + wide, held=.6)),
            at(1.60, body(back=.06, look=0), None, None, dict(l_dy=step * .5, l_dz=.09 * big)),
            # The foot is down before the weight is back over it and the knee straightens.
            at(1.76, {}, None, None, dict(l_dy=0, l_dz=0)),
            at(1.92, dict(back=0, up=0, bend=0, turn=0, tilt=0, nod=0, look=0, cock=0, shrug=0),
               DOWN, DOWN),
            at(2.02)]
    return [(time * slow, b, r, l, f) for time, b, r, l, f in keys]


def wow(style):
    if style == "old":
        return [at(0), at(.20, dict(up=-.03, bend=5, nod=6)),
                at(.65, dict(side=-.03, back=.03, up=-.012, bend=-9, turn=-10, nod=-15, look=-18), BROW, DOWN),
                at(1.30, dict(side=.01, turn=4, look=6, nod=-17, cock=-5), BROW),
                at(1.90, dict(side=.035, turn=10, look=17, nod=-13)),
                at(2.35, dict(side=.015, bend=3, turn=2, nod=12, look=0, cock=6), CHEST),
                at(2.60, dict(nod=2)), at(2.82, dict(nod=10)),
                at(3.25, dict(side=0, back=0, up=0, bend=0, turn=0, nod=0, look=0, cock=0), DOWN),
                at(3.45)]
    if style == "child":
        # The right hand is flung up at the flyer and waves; the left comes up lower, half shut, and
        # is on its way down first. Both fold down in front: from up there, straight down is a T.
        up = hand(-.30, .22, 1.88, (-.15, -.35, 1), (1, -.2, 0), (-1, .1, -.4))
        wave_in = hand(-.17, .24, 1.86, (.35, -.35, 1), (1, -.2, -.2), (-1, .1, -.5), spread=.8)
        wave_out = hand(-.40, .20, 1.82, (-.55, -.35, 1), (1, -.2, .3), (-1, .1, -.4), spread=.9)
        glee = hand(-.42, .20, 1.52, (-.3, -.35, 1), (1, -.1, .2), (-.8, .2, -1), spread=.3)
        glee_in = hand(-.34, .27, 1.34, (-.1, -.45, 1), (1, .1, .1), (-.8, .1, -1), spread=-.45)
        fold = hand(-.25, .27, 1.16, (.1, -1, .25), (.8, .1, .5), (-.8, .5, -.8), held=.8, spread=.1)
        off, hop, land = dict(r_dz=0, l_dz=0), dict(r_dz=.11, l_dz=.075), dict(r_dz=0, l_dz=0)
        return [at(0), at(.14, dict(up=-.14, bend=10, nod=4)),
                # The feet leave when the legs are straight, not before.
                at(.25, dict(up=-.01, bend=-2, nod=-12), None, None, off),
                at(.37, dict(up=.10, bend=-10, turn=-10, nod=-22, look=-18, shrug=.6), up, glee, hop),
                at(.49, dict(up=-.01), None, None, land),
                at(.61, dict(up=-.10, bend=-3), wave_in, glee_in),
                at(.72, dict(up=-.01, bend=-7, nod=-25), None, None, off),
                at(.82, dict(up=.07, bend=-10, turn=0, nod=-26, look=0, cock=7), up, glee,
                   dict(r_dz=.055, l_dz=.08)),
                at(.92, dict(up=-.01), None, None, land),
                at(1.04, dict(up=-.08, bend=-4, cock=0), wave_out, glee_in),
                at(1.28, dict(side=.03, up=-.012, bend=-10, turn=10, nod=-22, look=18, cock=-7), wave_in),
                at(1.52, dict(side=.04, up=-.02, turn=13, look=21), wave_out, dict(glee_in, held=.6)),
                at(1.76, dict(side=.03, up=-.012, turn=10, look=16, cock=0), wave_in, DOWN),
                at(2.04, dict(side=.015, bend=-3, turn=5, nod=-8, look=7), fold),
                at(2.38, dict(side=0, up=0, bend=0, turn=0, nod=0, look=0, shrug=0), DOWN, DOWN),
                at(2.55)]
    if style == "burly":
        return [at(0), at(.16, dict(up=-.05, bend=6, nod=5)),
                at(.55, dict(side=-.045, back=.04, up=-.014, bend=-13, turn=-12, nod=-14, look=-16), BROW, DOWN),
                at(1.15, dict(side=.02, turn=6, look=8, nod=-16, cock=-6)),
                at(1.50, dict(side=.045, turn=10, look=14, nod=-8, bend=-4, cock=0), FIST, DOWN),
                at(1.66, dict(side=.03, up=-.06, bend=4, nod=6), dict(FIST, wz=1.36)),
                at(1.82, dict(side=.02, up=-.015, bend=-8, nod=-12, shrug=.7), FIST_UP),
                at(2.20, dict(up=-.012, bend=-6, shrug=.3), FIST_UP),
                at(2.70, dict(side=0, back=0, up=0, bend=0, turn=0, nod=0, look=0, shrug=0), DOWN, DOWN),
                at(2.90)]
    return [at(0), at(.14, dict(up=-.07, bend=8, nod=7)),
            at(.46, dict(side=-.04, back=.05, up=-.012, bend=-14, turn=-14, tilt=-3, nod=-25, look=-20, shrug=.5),
               POINT, dict(CHEST, held=.8)),
            at(.62, dict(up=-.02, bend=-12, turn=-12)),
            at(1.20, dict(side=0, up=-.012, turn=4, tilt=0, nod=-28, look=4, cock=-5), hand(-.50, .28, 1.76, (-.3, -.5, .8), spread=.5)),
            at(1.75, dict(side=.045, turn=16, nod=-19, look=19, cock=0), hand(-.36, .38, 1.56, (0, -.8, .6), spread=.5)),
            at(2.20, dict(side=.02, back=.02, bend=-5, turn=6, nod=5, look=4, cock=7, shrug=0), CHEST, CHEST),
            at(2.45, dict(nod=-5)),
            at(2.95, dict(side=0, back=0, up=0, bend=0, turn=0, nod=0, look=0, cock=0), DOWN, DOWN),
            at(3.15)]


CLIPS = {"React_Flinch": flinch, "React_Duck": duck, "React_Hit": hit, "React_Wow": wow}
STYLES = ("plain", "old", "child", "burly")
# How much nearer the spine than the style's own the hand rubs, in metres, for other bodies: one
# hand for everybody hung 20 cm off the slightest and went 6 into the stoutest (#1006). A cast file
# lists React_Hit<which>.glb under React_Hit.
CLOSER = {"plain": {"_near": .04, "_close": .08, "_closest": .13}, "old": {"_near": .04, "_closest": .18},
          "child": {"_near": .04, "_close": .08}, "burly": {"_near": .04, "_off": -.05}}


# Breathing and weight under a held pose: (number, size, times a second, where in it).
BREATH = (("bend", 2.4, 1.1, 0.0), ("nod", 3.0, 1.1, -1.0), ("up", .009, 1.1, .6),
          ("tilt", 1.6, .7, 1.3), ("turn", 2.0, .55, 0.0))


def alive(time, length):
    """How much of [BREATH] there is: none as the clip starts and ends, all of it in between."""
    edge = max(0.0, min(1.0, (time - .25) / .3, (length - time) / .3))
    return (edge * edge * (3 - 2 * edge)) ** 2


def tracks(keys):
    """Each part's own curve: {part: [(time, numbers)]} with every number said at every key."""
    body, right, left, feet = dict(REST_BODY), dict(REST_HAND), dict(REST_HAND), dict(REST_FEET)
    out = {"body": [], "R": [], "L": [], "feet": []}
    for time, b, r, l, f in keys:
        body, right, left, feet = dict(body, **b), dict(right, **r), dict(left, **l), dict(feet, **f)
        for part, numbers in (("body", body), ("R", right), ("L", left), ("feet", feet)):
            out[part].append((time, numbers))
    for part in ("R", "L"):
        # An arm still hanging is already on its way to the first pose it will hold.
        first = next((n for _, n in out[part] if n["held"] > 0), None)
        for k, (time, numbers) in enumerate(out[part]):
            if first is None or numbers["held"] > 0:
                break
            out[part][k] = (time, dict(first, held=0.0))
    return out


def read(track, time, name):
    """The number called `name` at `time`, on a curve through the keys that doesn't overshoot
    them: the overshoots are keyed."""
    time = max(track[0][0], min(time, track[-1][0]))
    if time >= track[-1][0]:
        return track[-1][1][name]
    i = max(k for k, (t, _) in enumerate(track) if t <= time)
    u = (time - track[i][0]) / (track[i + 1][0] - track[i][0])
    if name == "up" and track[i][1][name] < 0 and track[i + 1][1][name] == 0:
        # Standing up straight. A knee opens with the root of what is left to rise, so an ordinary
        # ease stops it dead: this one leaves the last of it until late.
        return track[i][1][name] * (1 - u * u * (3 - 2 * u)) ** 2
    if name == "up" and track[i][1][name] == 0 and track[i + 1][1][name] < 0 \
            and track[i + 1][0] - track[i][0] > SINKS:
        # The same going down, when nobody is hurrying: a fright does drop all at once.
        return track[i + 1][1][name] * (u * u * (3 - 2 * u)) ** 2
    a = track[max(i - 1, 0)][1][name]
    d = track[min(i + 2, len(track) - 1)][1][name]
    return smooth(a, track[i][1][name], track[i + 1][1][name], d, u)


def between(track, time):
    """Which two keys `time` is between, and how far, easing out of one and into the other."""
    time = max(track[0][0], min(time, track[-1][0]))
    i = min(max(k for k, (t, _) in enumerate(track) if t <= time), len(track) - 2)
    u = (time - track[i][0]) / (track[i + 1][0] - track[i][0])
    return i, u * u * (3 - 2 * u)


def part_way(turn, share, last, name):
    """Part of a turn, always going round the same way as it did a frame ago."""
    turn = turn.normalized()
    before = last.get(name)
    if (before.dot(turn) if before else turn.w) < 0:
        turn = -turn
    last[name] = turn.copy()
    angle = 2 * math.acos(max(-1.0, min(1.0, turn.w)))
    axis = Vector((turn.x, turn.y, turn.z))
    return Quaternion(axis.normalized(), angle * share) if axis.length > 1e-6 else Quaternion()


def limb(now, names, target, pole):
    """Bends a leg to put the ankle there, its knee the way `pole` points."""
    upper, lower, end = names
    hip, knee, old = (now[b].translation.copy() for b in names)
    a, b = (knee - hip).length, (old - knee).length
    line = target - hip
    far = min(line.length, (a + b) * .9995)
    way = line.normalized()
    side = (pole - way * pole.dot(way)).normalized()
    along = (a * a - b * b + far * far) / (2 * far)
    joint = hip + way * along + side * math.sqrt(max(a * a - along * along, 0))
    ankle = hip + way * far
    first = about(hip, (knee - hip).rotation_difference(joint - hip))
    now[upper] = first @ now[upper]
    moved, swung = first @ now[lower], first @ old
    now[lower] = about(joint, (swung - joint).rotation_difference(ankle - joint)) @ moved
    return ankle


class Body:
    def __init__(self, source):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.scene = bpy.context.scene
        self.scene.render.fps = FPS
        bpy.ops.import_scene.gltf(filepath=source)
        self.rig = next(o for o in self.scene.objects if o.type == "ARMATURE")
        idle = next(a for a in bpy.data.actions if a.name.startswith(IDLE))
        self.rig.animation_data_create()
        for track in list(self.rig.animation_data.nla_tracks):
            self.rig.animation_data.nla_tracks.remove(track)
        self.rig.animation_data.action = idle
        first, last = (int(round(f)) for f in idle.frame_range)
        bones = self.rig.data.bones
        self.order = sorted((b.name for b in bones), key=lambda n: len(bones[n].parent_recursive))
        self.rest = {n: bones[n].matrix_local.copy() for n in self.order}
        self.idles = []
        for frame in range(first, last):
            self.scene.frame_set(frame)
            self.idles.append({n: self.rig.pose.bones[n].matrix.copy() for n in self.order})
        for action in list(bpy.data.actions):
            bpy.data.actions.remove(action)

    def hangs(self, name, side):
        parent = self.rig.data.bones[name].parent
        return name in ("upperarm" + side, "lowerarm" + side, "hand" + side) \
            or bool(parent and self.rig.data.bones["hand" + side] in self.rig.data.bones[name].parent_recursive)

    def pose(self, parts, time, frame, length):
        bones, rest = self.rig.data.bones, self.rest
        idles = self.idles[frame % len(self.idles)]
        base = {}
        for n in self.order:
            parent = bones[n].parent
            own = idles if self.hangs(n, "_l") or self.hangs(n, "_r") else rest
            base[n] = own[n].copy() if parent is None \
                else base[parent.name] @ own[parent.name].inverted() @ own[n]
        body = {k: read(parts["body"], time - LAGS.get(k, 0), k) for k in BODY}
        life = alive(time, length)
        for name, size, rate, phase in BREATH:
            body[name] += size * life * math.sin(math.tau * rate * time + phase)
        # The weight goes over the foot they turn towards, so the two legs never do the same thing.
        shift = Vector((body["side"] + .0025 * body["turn"], body["back"], body["up"]))
        now = {}
        for n in self.order:
            parent = bones[n].parent
            now[n] = base[n].copy() if parent is None \
                else now[parent.name] @ base[parent.name].inverted() @ base[n]
            if n == "pelvis":
                now[n] = Matrix.Translation(shift) @ now[n]
                now[n] = about(now[n].translation, turned((0, 0, 1), body["turn"] * HIPS_TURN)
                               @ turned((0, 1, 0), -body["side"] * HIPS_TIP)
                               @ turned((1, 0, 0), body["hinge"])) @ now[n]
            elif n in ("spine_01", "spine_02", "spine_03"):
                turn = turned((0, 0, 1), body["turn"] * (1 - HIPS_TURN) / 3) \
                    @ turned((0, 1, 0), (body["tilt"] + body["side"] * HIPS_TIP) / 3) \
                    @ turned((1, 0, 0), body["bend"] / 3)
                now[n] = about(now[n].translation, turn) @ now[n]
            elif n in ("neck_01", "Head"):
                turn = turned((0, 0, 1), body["look"] / 2) @ turned((0, 1, 0), body["cock"] / 2) \
                    @ turned((1, 0, 0), (body["nod"] - body["bend"] * .4) / 2)
                now[n] = about(now[n].translation, turn) @ now[n]
            elif n in ("clavicle_l", "clavicle_r"):
                lift = body["shrug"] * (-16 if n.endswith("_l") else 16)
                now[n] = about(now[n].translation, turned((0, 1, 0), lift)) @ now[n]
        for side, key in (("_r", "R"), ("_l", "L")):
            self.arm(now, base, side, parts[key], time - LAGS[key], life)
        for side, key in (("_r", "r"), ("_l", "l")):
            self.leg(now, base, idles, side,
                     Vector((0, read(parts["feet"], time, key + "_dy"), read(parts["feet"], time, key + "_dz"))))
        return now

    def follow(self, now, base, root):
        bones = self.rig.data.bones
        for n in self.order:
            if n != root and bones[root] in bones[n].parent_recursive:
                parent = bones[n].parent.name
                now[n] = now[parent] @ base[parent].inverted() @ base[n]

    def arm(self, now, base, side, track, time, life):
        """Carries an arm from hang to pose and from pose to pose.

        It is the JOINTS that are carried across, never the way the hand faces: between two poses
        facing nearly opposite ways there is no one shortest turn, and the hand span round in a
        single frame (#1006). The shoulder leads, then the elbow, then the hand trails."""
        names = ("upperarm" + side, "lowerarm" + side, "hand" + side)
        self.hang(now, base, names)
        if max(read(track, time - lag, "held") for lag in TRAIL + (.12, .2)) <= .001:
            self.unclench(now, base, names[2], track, time)
            return
        bones, rest = self.rig.data.bones, self.rest
        solved = {}
        turns = []
        for n, lag in zip(names, TRAIL):
            i, u = between(track, time - lag)
            for k in (i, i + 1):
                if k not in solved:
                    solved[k] = self.joints(now, base, side, track[k][1], time, life)
            hangs = (now[bones[n].parent.name].inverted() @ now[n]).to_quaternion()
            first, then = solved[i][n], solved[i + 1][n]
            pose = first @ part_way(first.inverted() @ then, u, self.last, (n, "pose", i))
            held = max(0.0, min(1.0, read(track, time - lag, "held")))
            turns.append(hangs @ part_way(hangs.inverted() @ pose, held, self.last, (n, "held")))
        for n, turn in zip(names, turns):
            parent = bones[n].parent.name
            place, _, size = (base[parent].inverted() @ base[n]).decompose()
            now[n] = now[parent] @ Matrix.LocRotScale(place, turn, size)
        self.follow(now, base, names[2])
        self.unclench(now, base, names[2], track, time)

    def hang(self, now, base, names):
        """Lets the arm hang from a leaning chest: it goes round with the chest, not over with it."""
        upper = names[0]
        chest = (now["spine_03"] @ base["spine_03"].inverted()).to_quaternion()
        round_only = Quaternion((chest.w, 0, 0, chest.z)).normalized()
        turn = now[upper].to_quaternion()
        down = round_only @ base[upper].to_quaternion()
        if turn.dot(down) < 0:
            down.negate()
        place, _, size = now[upper].decompose()
        now[upper] = Matrix.LocRotScale(place, turn.slerp(down, HANGS), size)
        self.follow(now, base, upper)

    def joints(self, now, base, side, goal, time, life):
        """How each joint of the arm is turned, on its parent, when the pose is fully held."""
        now = dict(now)
        self.hold(now, base, side, dict(goal), time, life)
        bones = self.rig.data.bones
        return {n: (now[bones[n].parent.name].inverted() @ now[n]).to_quaternion()
                for n in ("upperarm" + side, "lowerarm" + side, "hand" + side)}

    def hold(self, now, base, side, goal, time, life):
        rest = self.rest
        names = ("upperarm" + side, "lowerarm" + side, "hand" + side)
        # A held hand is never quite still, and the two never move together.
        phase = 0.0 if side == "_r" else 2.1
        goal["wz"] += .022 * life * math.sin(math.tau * 1.1 * time + phase - .7)
        goal["wx"] += .014 * life * math.sin(math.tau * .8 * time + phase)
        mirror = Vector((-1 if side == "_l" else 1, 1, 1))

        wrist, fingers, thumb, elbow = (Vector([goal[part + axis] for axis in "xyz"]) * mirror
                                        for part in "wfte")
        # The wrist is said for a body standing: it goes down and over with the hips and back.
        chest = now["spine_03"] @ base["spine_03"].inverted()
        moved = chest.translation
        carried = chest @ wrist
        wrist = wrist.lerp(carried, .75) if moved.length > .0001 or chest.to_quaternion().angle > .001 else wrist
        points = {n: rest[n + "_01" + side].translation for n in ("index", "middle", "pinky")}
        flat = frame_of(points["middle"] - rest["hand" + side].translation, points["index"] - points["pinky"])
        own = flat.inverted() @ rest["hand" + side].to_quaternion()
        facing = frame_of(fingers, thumb) @ own
        now[names[1] + "_offset"] = rest[names[1]].to_quaternion().inverted() @ rest[names[2]].to_quaternion()
        reach(now, names, wrist, elbow, facing)
        del now[names[1] + "_offset"]
        # Asked to face where a wrist won't take it, the hand gives way.
        hand = now[names[2]]
        along = hand.translation - now[names[1]].translation
        out = hand @ (rest[names[2]].inverted() @ points["middle"]) - hand.translation
        bent = along.angle(out)
        if bent > WRIST:
            back = Quaternion(out.cross(along).normalized(), bent - WRIST)
            now[names[2]] = Matrix.LocRotScale(hand.translation, back @ hand.to_quaternion(), hand.to_scale())

    def unclench(self, now, base, hand_bone, track, time):
        """Opens the fingers from a loose curl (LOOSE_BENDS) towards the straight ones at rest, or shuts
        them past it when `open` is below nothing. Each finger has its own time and its own reach:
        a hand whose fingers all move as one is a mitten."""
        bones, rest = self.rig.data.bones, self.rest
        for n in self.order:
            if bones[hand_bone] not in bones[n].parent_recursive:
                continue
            parent = bones[n].parent.name
            curled = base[parent].inverted() @ base[n]
            straight = rest[parent].inverted() @ rest[n]
            finger = n.split("_")[0]
            lag, share = FINGERS.get(finger, (0, 1))
            # Fingers take longer than the arm that flings them, so theirs is the average of a moment.
            far = sum(read(track, time - lag + off, "open") * max(0.0, read(track, time - lag + off, "held"))
                      for off in FINGERS_TAKE) / len(FINGERS_TAKE)
            bend = straight.to_quaternion().inverted() @ curled.to_quaternion()
            axis, joint = bend.to_axis_angle()[0], min(int(n.split("_")[1]) - 1, 2)
            loose = straight.to_quaternion()
            if finger in LOOSE_BENDS:
                loose = loose @ Quaternion(axis, math.radians(LOOSE_BENDS[finger][joint]))
            if far >= 0:
                turn = loose.slerp(straight.to_quaternion(), min(1.0, far * share) * OPEN)
            else:
                shut = Quaternion(axis, math.radians(FIST_BENDS[finger][joint])) if finger in FIST_BENDS else \
                    Quaternion(axis, bend.to_axis_angle()[1] * THUMB_SHUTS[joint])
                turn = loose.slerp(straight.to_quaternion() @ shut, min(1.0, -far))
            now[n] = now[parent] @ Matrix.LocRotScale(curled.translation, turn, curled.to_scale())

    def leg(self, now, base, idles, side, lift):
        names = ("thigh" + side, "calf" + side, "foot" + side)
        hip, knee, ankle = (idles[n].translation for n in names)
        pole = knee - (hip + ankle) / 2
        pole = pole.normalized() if pole.length > .005 else Vector((0, -1, 0))
        # Where the idle has the foot, so the feet stay where they are while the hips move.
        target = base[names[2]].translation + lift
        got = limb(now, names, target, pole)
        foot = now[names[2]]
        now[names[2]] = Matrix.LocRotScale(got, base[names[2]].to_quaternion(), foot.to_scale())
        self.follow(now, base, names[2])

    def make(self, clip, style, *how):
        self.last = {}
        parts = tracks(CLIPS[clip](style, *how))
        length = int(round(parts["body"][-1][0] * FPS))
        frames = [self.pose(parts, frame / FPS, frame, length / FPS) for frame in range(length + 1)]
        action = bpy.data.actions.new("%s_%s" % (clip, style))
        action.use_fake_user = True
        self.rig.animation_data.action = action
        bones, rest = self.rig.data.bones, self.rest
        before = {}
        for frame, now in enumerate(frames):
            for n in self.order:
                bone, parent = self.rig.pose.bones[n], bones[n].parent
                stands = rest[n] if parent is None else now[parent.name] @ rest[parent.name].inverted() @ rest[n]
                place, facing, _ = (stands.inverted() @ now[n]).decompose()
                if n in before and before[n].dot(facing) < 0:
                    facing.negate()
                before[n] = facing
                bone.rotation_mode = "QUATERNION"
                bone.location, bone.rotation_quaternion = place, facing
                bone.keyframe_insert("rotation_quaternion", frame=frame)
                if n == "pelvis":  # nothing else leaves its socket
                    bone.keyframe_insert("location", frame=frame)
        return action, length

    def export(self, action, length, clip, path):
        # The GLB's animation is named for the action, and the game asks for the clip's name.
        kept = action.name
        action.name = clip
        self.rig.animation_data.action = action
        self.scene.frame_start, self.scene.frame_end = 0, length
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True,
                                  export_frame_range=True, export_force_sampling=True,
                                  export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
        action.name = kept


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    source, out = os.path.abspath(words[0]), os.path.abspath(words[1])
    body = Body(source)
    for style in STYLES:
        os.makedirs(os.path.join(out, style), exist_ok=True)
        for clip in CLIPS:
            action, length = body.make(clip, style)
            path = os.path.join(out, style, clip + ".glb")
            body.export(action, length, clip, path)
            print("CLIP", style, clip, length, "frames", path)
        for which, closer in CLOSER[style].items():
            action, length = body.make("React_Hit", style, closer)
            body.export(action, length, "React_Hit", os.path.join(out, style, "React_Hit%s.glb" % which))
            action.name = "React_Hit%s_%s" % (which, style)
    # The blend keeps the skeleton and our actions only: the library's body isn't ours to commit.
    for thing in list(bpy.data.objects):
        if thing.type != "ARMATURE":
            bpy.data.objects.remove(thing)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    body.rig.data.display_type = "STICK"
    body.scene.frame_start, body.scene.frame_end = 0, 100
    bpy.context.preferences.filepaths.save_version = 0  # no .blend1 beside it
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "react_moves.blend"), compress=True)


if __name__ == "__main__":
    main()
