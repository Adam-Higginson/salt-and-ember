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
`bend` lean forward, `turn` to their left, `tilt` over to their left, `nod` chin down, `look` head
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

BODY = ("side", "back", "up", "bend", "turn", "tilt", "nod", "look", "cock", "shrug")
HAND = ("held", "wx", "wy", "wz", "fx", "fy", "fz", "tx", "ty", "tz", "ex", "ey", "ez", "open")
FEET = ("r_dy", "r_dz", "l_dy", "l_dz")
# Seconds each part runs ahead (negative) or behind.
LAGS = {"nod": -.05, "look": -.05, "cock": -.03, "shrug": .02, "R": .03, "L": .08}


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
# Over the head.
COVER = hand(-.17, .30, 1.38, (.8, -.1, .5), (0, -1, -.2), (-1, -.3, -.1))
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
# Shading the eyes.
BROW = hand(-.12, .24, 1.66, (1, -.1, .15), (0, -.2, -1), (-1, -.1, -.3))
# Both arms up and waving.
HIGH = hand(-.36, .16, 1.86, (-.25, -.15, 1), (1, -.2, 0), (-1, .1, -.3))
# Out wide at the shoulders: clear of the body, so it reads from across the yard.
WIDE = hand(-.44, .22, 1.40, (-.35, -.2, 1), (1, -.1, .3), (-1, .25, -.7))
FIST = hand(-.24, .24, 1.52, (.1, -.2, 1), (1, .3, 0), (-.6, -.2, -1), spread=0.0)
FIST_UP = hand(-.26, .22, 1.84, (0, -.2, 1), (1, .2, 0), (-1, 0, -.4), spread=0.0)


def at(time, body=None, right=None, left=None, feet=None):
    return (time, body or {}, right or {}, left or {}, feet or {})


def flinch(style):
    still = dict(back=0, up=0, bend=0, turn=0, nod=0, look=0, cock=0, shrug=0)
    if style == "old":
        return [at(0), at(.10, dict(bend=5, nod=4)),
                at(.32, dict(back=.11, up=-.05, bend=-20, turn=-9, nod=9, look=8, shrug=1), CHEST, WIDE),
                at(.46, dict(back=.13, bend=-23, turn=-11)),
                at(.74, dict(back=.09, bend=-13, nod=3, shrug=.5)),
                # A peek at the blade, and the far hand comes down first.
                at(1.10, dict(back=.05, bend=2, turn=-3, nod=-7, look=-6, cock=8), None, dict(STEADY, held=.5)),
                at(1.48, dict(nod=8, look=4, cock=-3), dict(held=.55), DOWN),
                at(1.85, still, DOWN, DOWN),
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
                at(.98, dict(), None, None, dict(r_dz=.07, l_dz=.05)),
                at(1.20, still, DOWN, DOWN, dict(r_dy=0, r_dz=0, l_dy=0, l_dz=0)),
                at(1.35)]
    if style == "burly":
        return [at(0), at(.09, dict(up=-.03, bend=6)),
                at(.26, dict(back=.10, up=-.08, bend=-16, turn=-17, nod=4, look=14, shrug=.8),
                   dict(WIDE, wz=1.30), dict(WIDE, wz=1.22), dict(r_dy=.11, r_dz=.07)),
                at(.40, dict(back=.13, up=-.11, bend=-19, turn=-20, look=15), None, None,
                   dict(r_dy=.20, r_dz=0)),
                at(.66, dict(back=.10, up=-.07, bend=-9, turn=-15, nod=8, look=11, shrug=.4)),
                # One hand stays up, "steady there"; the other drops.
                at(1.02, dict(bend=-4, turn=-9, nod=-6, cock=7), dict(STEADY, wz=1.30), DOWN),
                at(1.24, dict(nod=8, cock=4)),
                at(1.42, dict(nod=-2), None, None, dict(r_dz=.05)),
                at(1.66, still, DOWN, DOWN, dict(r_dy=0, r_dz=0)),
                at(1.82)]
    return [at(0), at(.08, dict(up=-.03, bend=7, nod=4)),
            at(.21, dict(back=.12, up=-.09, bend=-23, turn=-13, nod=-7, look=8, shrug=1), WIDE, WIDE,
               dict(r_dy=.11, r_dz=.08)),
            at(.32, dict(back=.16, up=-.12, bend=-26, turn=-16, nod=-3, look=10), None, None,
               dict(r_dy=.22, r_dz=0)),
            at(.55, dict(back=.11, up=-.06, bend=-13, turn=-11, nod=3, shrug=.5), WARD, WARD),
            # A wary peek, one hand lowered before the other.
            at(.95, dict(back=.08, up=-.07, bend=3, turn=-5, nod=-9, look=-7, cock=10), None,
               dict(WARD, held=.3)),
            at(1.18, dict(nod=7, cock=4), dict(held=.65), DOWN, dict(r_dz=.06)),
            at(1.45, still, DOWN, DOWN, dict(r_dy=0, r_dz=0)),
            at(1.60)]


def duck(style):
    if style == "old":
        return [at(0),
                at(.19, dict(back=.07, up=-.17, bend=17, turn=20, tilt=10, nod=14, look=8, shrug=1), FACE, STEADY),
                at(.42, dict(up=-.20, bend=20, turn=23, tilt=12, nod=18)),
                at(.85, dict(up=-.12, bend=11, turn=10, tilt=4, nod=-2, look=-24, shrug=.5)),
                at(1.45, dict(up=-.03, bend=3, turn=4, tilt=0, look=-15), CHEST, DOWN),
                at(2.00, dict(back=0, up=0, bend=0, turn=0, nod=0, look=0, shrug=0), DOWN, DOWN),
                at(2.20)]
    if style == "child":
        return [at(0),
                at(.12, dict(back=.05, up=-.40, bend=28, turn=16, tilt=12, nod=18, shrug=1), COVER, COVER),
                at(.25, dict(up=-.46, bend=33, nod=22)),
                at(.55, dict(up=-.43, bend=30, turn=12, nod=16)),
                at(.80, dict(up=-.28, bend=18, turn=-12, tilt=-6, nod=-14, look=-26, shrug=.3)),
                at(1.15, dict(up=.03, bend=-3, turn=-8, tilt=0, nod=-6, look=-20), DOWN, DOWN),
                at(1.45, dict(back=0, up=0, bend=0, turn=0, nod=0, look=0, shrug=0)),
                at(1.65)]
    if style == "burly":
        one = hand(-.16, .34, 1.40, (1, -.1, .5), (0, -1, 0), (-1, -.4, -.3))
        return [at(0),
                at(.14, dict(back=.04, up=-.17, bend=18, turn=22, tilt=13, nod=13, shrug=1), one, STEADY),
                at(.34, dict(up=-.21, bend=21, turn=25, tilt=15)),
                at(.70, dict(up=-.16, bend=14, turn=18, tilt=8, nod=4, look=-14)),
                at(1.10, dict(up=-.05, bend=4, turn=-4, tilt=0, nod=-4, look=-24, shrug=.2), DOWN, DOWN),
                at(1.60, dict(back=0, up=0, bend=0, turn=0, nod=0, look=0, shrug=0)),
                at(1.80)]
    return [at(0),
            at(.13, dict(back=.05, up=-.28, bend=26, turn=20, tilt=13, nod=15, look=6, shrug=1), COVER, COVER),
            at(.30, dict(up=-.34, bend=31, turn=23, tilt=15, nod=19)),
            at(.62, dict(up=-.28, bend=24, turn=15, tilt=8, nod=6, look=-12)),
            at(.92, dict(up=-.12, bend=8, turn=-8, tilt=-4, nod=-9, look=-26, shrug=.3),
               dict(FACE, held=.5), DOWN),
            at(1.40, dict(back=0, up=0, bend=0, turn=0, tilt=0, nod=0, look=0, shrug=0), DOWN),
            at(1.60)]


def hit(style):
    big = {"old": .6, "child": 1.25, "burly": .7, "plain": 1.0}[style]
    slow = {"old": 1.25, "child": .85, "burly": 1.05, "plain": 1.0}[style]

    def body(**numbers):
        return {k: v if k in ("shrug", "nod", "look", "cock") else v * big for k, v in numbers.items()}
    flung = CHEST if style == "old" else FLUNG
    # One hand rubs where it landed, quickly; the other hangs. The left does it:
    # what people carry is in the right.
    near = -{"old": .30, "burly": .23}.get(style, .27)
    sore = dict(SORE, wy=near, open=.7)
    over, under = dict(sore, wx=-.07, wz=1.27), dict(sore, wx=.04, wz=1.17)
    step = 0.0 if style == "old" else .22 * big
    keys = [at(0),
            at(.09, body(back=.09, up=-.02, bend=-13, turn=14, nod=-10, shrug=1), flung, flung,
               dict(l_dy=step * .5, l_dz=.08 * big)),
            at(.22, body(back=.14, up=-.08, bend=-16, turn=18, tilt=-6, nod=-6), None, None,
               dict(l_dy=step, l_dz=0)),
            at(.48, body(back=.09, up=-.09, bend=18, turn=6, tilt=0, nod=30, shrug=.6), DOWN, over),
            at(.62, body(bend=20, nod=32, cock=8), None, under),
            at(.76, body(nod=30), None, over),
            at(.90, body(nod=33), None, under),
            at(1.08, body(back=.07, up=-.04, bend=2, turn=0, nod=-6, look=-14, cock=0, shrug=.2), None,
               over),
            at(1.26, body(look=14)),
            at(1.44, body(look=-10, bend=-2), None, dict(sore, held=.6)),
            at(1.62, body(back=.06, look=0), None, None, dict(l_dz=.07 * big)),
            at(1.86, dict(back=0, up=0, bend=0, turn=0, tilt=0, nod=0, look=0, cock=0, shrug=0),
               DOWN, DOWN, dict(l_dy=0, l_dz=0)),
            at(2.00)]
    return [(time * slow, b, r, l, f) for time, b, r, l, f in keys]


def wow(style):
    if style == "old":
        return [at(0), at(.20, dict(up=-.03, bend=5, nod=6)),
                at(.65, dict(back=.03, up=0, bend=-9, turn=-10, nod=-22, look=-18), BROW, DOWN),
                at(1.30, dict(turn=4, look=6, nod=-24, cock=-5), BROW),
                at(1.90, dict(turn=10, look=17, nod=-18)),
                at(2.35, dict(bend=3, turn=2, nod=12, look=0, cock=6), CHEST),
                at(2.60, dict(nod=2)), at(2.82, dict(nod=10)),
                at(3.25, dict(back=0, up=0, bend=0, turn=0, nod=0, look=0, cock=0), DOWN),
                at(3.45)]
    if style == "child":
        wave_in = hand(-.22, .16, 1.88, (.15, -.15, 1), (1, -.2, 0), (-1, .1, -.3))
        hop = dict(r_dz=.11, l_dz=.11)
        land = dict(r_dz=0, l_dz=0)
        return [at(0), at(.12, dict(up=-.14, bend=10, nod=4)),
                at(.30, dict(up=.13, bend=-10, turn=-10, nod=-22, look=-18, shrug=.6), HIGH, HIGH, hop),
                at(.48, dict(up=-.11, bend=-4), wave_in, wave_in, land),
                at(.68, dict(up=.11, bend=-11, turn=0, nod=-26, look=0, cock=7), HIGH, HIGH, hop),
                at(.86, dict(up=-.10, bend=-4, cock=0), wave_in, wave_in, land),
                at(1.10, dict(up=.01, bend=-12, turn=10, nod=-22, look=18, cock=-7), HIGH, HIGH),
                at(1.40, dict(turn=13, look=21), wave_in, wave_in),
                at(1.65, dict(turn=10, look=16, cock=0), HIGH, HIGH),
                at(2.10, dict(up=0, bend=0, turn=0, nod=0, look=0, shrug=0), DOWN, DOWN),
                at(2.30)]
    if style == "burly":
        return [at(0), at(.16, dict(up=-.05, bend=6, nod=5)),
                at(.55, dict(back=.04, up=0, bend=-13, turn=-12, nod=-20, look=-16), BROW, DOWN),
                at(1.15, dict(turn=6, look=8, nod=-23, cock=-6)),
                at(1.50, dict(turn=10, look=14, nod=-8, bend=-4, cock=0), FIST, DOWN),
                at(1.66, dict(up=-.06, bend=4, nod=6), dict(FIST, wz=1.36)),
                at(1.82, dict(up=.02, bend=-8, nod=-12, shrug=.7), FIST_UP),
                at(2.20, dict(up=0, bend=-6, shrug=.3), FIST_UP),
                at(2.70, dict(back=0, up=0, bend=0, turn=0, nod=0, look=0, shrug=0), DOWN, DOWN),
                at(2.90)]
    return [at(0), at(.14, dict(up=-.07, bend=8, nod=7)),
            at(.46, dict(back=.05, up=.02, bend=-14, turn=-14, tilt=-3, nod=-25, look=-20, shrug=.5),
               POINT, dict(CHEST, held=.8)),
            at(.62, dict(up=0, bend=-12, turn=-12)),
            at(1.20, dict(turn=4, tilt=0, nod=-28, look=4, cock=-5), hand(-.50, .28, 1.76, (-.3, -.5, .8), spread=.5)),
            at(1.75, dict(turn=16, nod=-19, look=19, cock=0), hand(-.36, .38, 1.56, (0, -.8, .6), spread=.5)),
            at(2.20, dict(back=.02, bend=-5, turn=6, nod=5, look=4, cock=7, shrug=0), CHEST, CHEST),
            at(2.45, dict(nod=-5)),
            at(2.95, dict(back=0, up=0, bend=0, turn=0, nod=0, look=0, cock=0), DOWN, DOWN),
            at(3.15)]


CLIPS = {"React_Flinch": flinch, "React_Duck": duck, "React_Hit": hit, "React_Wow": wow}
STYLES = ("plain", "old", "child", "burly")


# Breathing and weight under a held pose: (number, size, times a second, where in it).
BREATH = (("bend", 2.4, 1.1, 0.0), ("nod", 3.0, 1.1, -1.0), ("up", .009, 1.1, .6),
          ("tilt", 1.6, .7, 1.3), ("turn", 2.0, .55, 0.0))


def alive(time, length):
    """How much of [BREATH] there is: none as the clip starts and ends, all of it in between."""
    edge = max(0.0, min(1.0, (time - .25) / .3, (length - time) / .3))
    return edge * edge * (3 - 2 * edge)


def tracks(keys):
    """Each part's own curve: {part: [(time, numbers)]} with every number said at every key."""
    body, right, left, feet = dict(REST_BODY), dict(REST_HAND), dict(REST_HAND), dict(REST_FEET)
    out = {"body": [], "R": [], "L": [], "feet": []}
    for time, b, r, l, f in keys:
        body, right, left, feet = dict(body, **b), dict(right, **r), dict(left, **l), dict(feet, **f)
        for part, numbers in (("body", body), ("R", right), ("L", left), ("feet", feet)):
            out[part].append((time, numbers))
    return out


def read(track, time, name):
    """The number called `name` at `time`, on a curve through the keys that doesn't overshoot
    them: the overshoots are keyed."""
    time = max(track[0][0], min(time, track[-1][0]))
    if time >= track[-1][0]:
        return track[-1][1][name]
    i = max(k for k, (t, _) in enumerate(track) if t <= time)
    u = (time - track[i][0]) / (track[i + 1][0] - track[i][0])
    a = track[max(i - 1, 0)][1][name]
    d = track[min(i + 2, len(track) - 1)][1][name]
    return smooth(a, track[i][1][name], track[i + 1][1][name], d, u)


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
        shift = Vector((body["side"], body["back"], body["up"]))
        now = {}
        for n in self.order:
            parent = bones[n].parent
            now[n] = base[n].copy() if parent is None \
                else now[parent.name] @ base[parent.name].inverted() @ base[n]
            if n == "pelvis":
                now[n] = Matrix.Translation(shift) @ now[n]
            elif n in ("spine_01", "spine_02", "spine_03"):
                turn = turned((0, 0, 1), body["turn"] / 3) @ turned((0, 1, 0), body["tilt"] / 3) \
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
        held = max(0.0, min(1.0, read(track, time, "held")))
        if held <= .001:
            return
        rest = self.rest
        names = ("upperarm" + side, "lowerarm" + side, "hand" + side)
        goal = {k: read(track, time, k) for k in HAND}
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
        was = now[names[2]].copy()
        hangs = now[names[1]].translation - (now[names[0]].translation + was.translation) / 2
        hangs = hangs.normalized() if hangs.length > .01 else Vector((0, 1, 0))
        facing = was.to_quaternion().slerp(frame_of(fingers, thumb) @ own, held)
        now[names[1] + "_offset"] = rest[names[1]].to_quaternion().inverted() @ rest[names[2]].to_quaternion()
        reach(now, names, was.translation.lerp(wrist, held), hangs.lerp(elbow, held), facing)
        del now[names[1] + "_offset"]
        self.follow(now, base, names[2])
        self.unclench(now, base, names[2], goal["open"] * held)

    def unclench(self, now, base, hand_bone, far):
        """Opens the fingers from the idle's loose curl towards the straight ones at rest."""
        bones, rest = self.rig.data.bones, self.rest
        for n in self.order:
            if bones[hand_bone] not in bones[n].parent_recursive:
                continue
            parent = bones[n].parent.name
            curled = base[parent].inverted() @ base[n]
            straight = rest[parent].inverted() @ rest[n]
            turn = curled.to_quaternion().slerp(straight.to_quaternion(), max(0.0, min(1.0, far)))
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

    def make(self, clip, style):
        parts = tracks(CLIPS[clip](style))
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
    # The blend keeps the skeleton and our actions only: the library's body isn't ours to commit.
    for thing in list(bpy.data.objects):
        if thing.type != "ARMATURE":
            bpy.data.objects.remove(thing)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    body.rig.data.display_type = "STICK"
    body.scene.frame_start, body.scene.frame_end = 0, 100
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "react_moves.blend"), compress=True)


if __name__ == "__main__":
    main()
