"""Blender 4.4 -b --factory-startup -P tools/anim/foes/moves.py -- bristleback|wickwing|guttergob rigged.glb OUT.glb

Newer versions of nine of the small creatures' clips, kept apart from the models they were
made for (#1180). ClipUpdate plays them in the game.

Bristleback. Flinch: the cut drives him down into his legs, then tips him back off his front
claws; the weed arrives late and he drops back on his feet. Idle: he breathes, darts his nose
from side to side, and now and then picks up a claw and puts it down better.
Wickwing. brace: "There you are." Everything goes up and back, like a bow being drawn, then
trembles. struggle: caught by the chest, she hangs crooked and each wing fights alone.
rest: barely awake, feelers drooping, half a beat at half the speed, with one shiver.
Guttergob. Hop: a heavy body thrown by its hind legs, which are the last to leave and the first
to reach for the floor. Hauled: dragged by the mouth, front first, with his legs behind him.
Flinch: his head snaps back, the air goes out of him and he sits there dazed.
Watch: a quick throat, a slow weight, one look to the side.

Everything is said in the axes the models were built in: X is across, Z is up. The Bristleback
and the Guttergob face +Y and the Wickwing -Y. Lengths are the ones the fights are timed by.
"""
import sys
from math import cos, pi, radians, sin, tau
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector as V

WHO, SOURCE, OUT = sys.argv[sys.argv.index("--") + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 60
bpy.ops.import_scene.gltf(filepath=SOURCE)
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
REST = {b.name: b.matrix_local.copy() for b in rig.data.bones}
PARENT = {b.name: b.parent.name if b.parent else None for b in rig.data.bones}
ORDER = [b.name for b in rig.data.bones]


def ease(t):
    t = min(1, max(0, t))
    return t * t * (3 - 2 * t)


def curve(t, *keys):
    """A smooth line through (time, value) that never runs past a key."""
    if t <= keys[0][0]:
        return keys[0][1]
    if t >= keys[-1][0]:
        return keys[-1][1]
    x, y = [k[0] for k in keys], [k[1] for k in keys]
    d = [(y[i + 1] - y[i]) / (x[i + 1] - x[i]) for i in range(len(x) - 1)]
    m = [0.0] + [0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
                 for i in range(1, len(d))] + [0.0]
    i = max(j for j in range(len(d)) if x[j] <= t)
    h = x[i + 1] - x[i]
    u = (t - x[i]) / h
    return ((2*u**3 - 3*u*u + 1) * y[i] + (u**3 - 2*u*u + u) * h * m[i]
            + (3*u*u - 2*u**3) * y[i + 1] + (u**3 - u*u) * h * m[i + 1])


def moved(name, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), about=None):
    """A change in the model's own axes, turning about the joint (or the point `about`)."""
    at = V(about) if about else REST[name].translation
    return (Matrix.Translation(at + V(loc)) @ Euler([radians(a) for a in rot]).to_matrix().to_4x4()
            @ Matrix.Diagonal((*scale, 1)) @ Matrix.Translation(-at))


def bake(clip, frames, pose):
    """`pose(t, frame)` gives {bone: (change, "with" its parent, "fixed" in the world, or "half" way)}."""
    old = bpy.data.actions.get(clip)
    if old:
        old.name = clip + "_old"
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    rig.animation_data.action = action
    before = {}
    for f in range(frames + 1):
        said = pose(f / frames, f)
        world = {}
        for name in ORDER:
            change, how = said.get(name, (Matrix.Identity(4), "with"))
            above = world[PARENT[name]] if PARENT[name] else Matrix.Identity(4)
            held = {"with": above, "fixed": Matrix.Identity(4),
                    "half": Matrix.Identity(4).lerp(above, .6)}[how]
            world[name] = held @ change
            basis = REST[name].inverted() @ above.inverted() @ world[name] @ REST[name]
            loc, q, size = basis.decompose()
            if name in before and before[name].dot(q) < 0:
                q = -q
            before[name] = q.copy()
            bone = rig.pose.bones[name]
            bone.rotation_mode = "QUATERNION"
            bone.location, bone.rotation_quaternion, bone.scale = loc, q, size
            for channel in ("location", "rotation_quaternion", "scale"):
                bone.keyframe_insert(channel, frame=f, group=name)
    return action


def bristleback():
    feet = {n: (1 if n[0] == "R" else -1, int(n[1:]), REST[n].translation.y)
            for n in ORDER if n[0] in "RL" and n[1:].isdigit()}
    shell = REST["Shell"].translation

    def idle(t, _f):
        a = tau * t
        breath = sin(2 * a)
        # Quick darts with a hold between them, never a swing.
        look = curve(t, (0, 0), (.06, 0), (.11, 21), (.24, 19), (.29, 5), (.36, 6), (.42, -23),
                     (.60, -20), (.65, -3), (.80, -4), (.86, 0), (1, 0))
        sniff = curve(t, (0, 0), (.10, -3), (.17, 7), (.22, 1), (.28, 0), (.44, -4), (.50, 8),
                      (.54, 2), (.58, 7), (.65, 0), (1, 0))
        lean = .007 * sin(a - .5)
        pose = {
            "Shell": (moved("Shell", (lean, 0, .006 * breath),
                            (1.2 * sin(a + .6), 1.6 * sin(a - .5), look * .26),
                            (1 + .012 * breath, 1, 1 + .03 * breath), (0, 0, .06)), "with"),
            "Head": (moved("Head", (0, .005 * abs(look) / 15, 0), (sniff, 0, look)), "with"),
            "Tail": (moved("Tail", rot=(2.5 * sin(2 * a - .9), 0, -.35 * look)), "with"),
            "Kelp": (moved("Kelp", rot=(6 * sin(2 * a - 1.1), 5 * sin(a - 1.3), -.3 * look)), "with"),
        }
        for name, (side, i, _y) in feet.items():
            # Three claws shift, one after another. The rest hold the floor.
            step = {"R4": .30, "L1": .56, "R1": .74}.get(name)
            up = out = 0
            if step:
                up = curve(t, (step, 0), (step + .035, 1), (step + .05, .8), (step + .08, 0))
                # It is lifted again to go home, so no claw ever slides.
                up += .6 * curve(t, (.90, 0), (.93, 1), (.97, 0))
                out = curve(t, (step, 0), (step + .07, 1), (.91, 1), (.96, 0))
            pose[name] = (moved(name, (side * .012 * out, .016 * out, .036 * up),
                                (9 * up, -side * 13 * up, 0)), "fixed")
        return pose

    def flinch(_t, f):
        squash = curve(f, (0, 0), (3, .20), (7, -.07), (11, .02), (14, .09), (19, 0))
        nose = curve(f, (0, 0), (2, -4), (7, 19), (9, 17), (14, -5), (19, 0))
        bank = curve(f, (0, 0), (3, 3), (8, 9), (13, -3), (19, 0))
        # He tips over his back claws, not about his middle.
        tip = moved("Shell", (0, curve(f, (0, 0), (4, -.03), (9, -.02), (19, 0)), 0),
                    (nose, bank, 0), (1 + squash * .45, 1 + squash * .3, 1 - squash),
                    (0, -.17 if nose > 0 else .12, .03))
        drop = curve(f - 2, (0, 0), (2, 9), (7, -15), (13, 7), (17, 0))
        weed = curve(f - 3, (0, 0), (3, 23), (8, -27), (13, 9), (16, 0))
        pose = {
            "Shell": (tip, "with"),
            "Head": (moved("Head", (0, -.02 * max(0, squash) / .2, 0), (drop, 0, 0)), "with"),
            "Tail": (moved("Tail", rot=(-.8 * drop, 0, 0)), "with"),
            "Kelp": (moved("Kelp", rot=(weed, weed * .35, 0),
                           scale=(1, 1, 1 - .5 * max(0, squash))), "with"),
        }
        for name, (side, i, y) in feet.items():
            front = ease((y + .02) / .24)
            n = f - (i % 3) * .7
            splay = curve(n, (0, 0), (3, 1), (8, .75), (14, .35), (17.5, 0))
            air = front * curve(n, (2.5, 0), (7, 1), (9.5, .85), (13.5, 0))
            flail = air * sin(n * .8 + i * 1.7)
            pose[name] = (moved(name, (side * (.038 * splay + .012 * air), .02 * air + .016 * flail,
                                       .082 * air + .010 * flail),
                                (12 * air + 8 * flail, -side * (10 * splay + 17 * air), 0)), "fixed")
        return pose

    return [bake("Idle", 200, idle), bake("Flinch", 19, flinch)]


def wickwing():
    def moth(body, lamp, limbs):
        """Wings are (fold back, lift, twist, bend at the tip), in degrees, for each side."""
        pose = {"Thorax": (moved("Thorax", *body), "with"), "Lantern": (moved("Lantern", rot=lamp), "with")}
        for side, s in (("L", 1), ("R", -1)):
            got = limbs(side, s)
            for wing in ("Fore", "Hind"):
                back, lift, twist, bend = got[wing]
                pose[wing + side] = (moved(wing + side, rot=(twist, -s * lift, s * back)), "with")
                pose[wing + "Tip" + side] = (moved(wing + "Tip" + side, rot=(0, 0, s * bend)), "with")
            pose["Feet" + side] = (moved("Feet" + side, rot=got["Feet"]), "with")
            pose["Feeler" + side] = (moved("Feeler" + side, rot=got["Feeler"]), "with")
        return pose

    def brace(_t, f):
        # 0.36 s to draw back, held trembling to 0.72 s, when the dive takes over.
        s60 = f / 60
        drawn = curve(s60, (0, 0), (.05, -.12), (.30, 1.07), (.38, 1), (1.2, 1.02))
        late = curve(s60 - .035, (0, 0), (.06, -.10), (.31, 1.08), (.40, 1), (1.2, 1.02))
        shake = ease((s60 - .30) / .12)
        buzz = sin(tau * s60 * 13)
        # The beat she was hovering on dies away as the wings are pulled up.
        beat = 1 - ease(s60 / .2)
        flap = sin(tau * 4 * s60)

        def limbs(side, s):
            own = sin(tau * s60 * 13 + .9 * s)
            # Not so far back that they turn edge-on: she faces whoever has to see this.
            fold = 12 + 16 * drawn
            return {
                "Fore": (fold + 24 * beat * flap + 4.5 * shake * own, 5 + 45 * drawn, 0,
                         -9 * (1 - drawn) * flap - 9 * curve(s60, (0, 0), (.2, 1), (.4, .25))
                         + 2 * shake * buzz),
                "Hind": (12 + 14 * late + 24 * beat * sin(tau * 4 * s60 - .4) + 4.8 * shake * buzz,
                         2 + 8 * late, 0, -9 * curve(s60, (.03, 0), (.24, 1), (.45, .2))),
                "Feet": (-4 + 30 * late + 3 * shake * own, 0, 0),
                "Feeler": (-4 - 27 * late + 3 * shake * buzz, -s * (3 + 11 * late), 0),
            }
        return moth(((0, .09 * drawn, .025 * drawn + .0015 * shake * buzz),
                     (13 - 43 * drawn + 1.1 * shake * buzz, 0, 1.2 * shake * own_sway(s60))),
                    (-4 + 24 * late + 2 * shake * own_sway(s60), 0, 0), limbs)

    def own_sway(s60):
        return sin(tau * s60 * 2.1)

    def struggle(t, _f):
        a = tau * t
        # Two hard tugs against the line, one longer than the other.
        tug = curve(t, (0, 0), (.14, 1), (.27, .15), (.38, .1), (.55, .8), (.74, -.1), (1, 0))
        late = curve((t - .07) % 1, (0, 0), (.14, 1), (.27, .15), (.38, .1), (.55, .8), (.74, -.1), (1, 0))

        def limbs(side, s):
            # The high wing beats fast and wide, the low one drags half a beat behind.
            high = side == "L"
            beat = a * (3 if high else 2) + (0 if high else 2.2)
            wide = 30 if high else 20
            return {
                "Fore": ((4 if high else 25) + wide * sin(beat), (20 if high else -10) + 10 * tug,
                         5 * cos(beat), -.36 * wide * cos(beat)),
                "Hind": ((8 if high else 28) + .9 * wide * sin(beat - .3), (15 if high else -14) + 8 * late,
                         0, -.3 * wide * cos(beat - .3)),
                "Feet": (8 + 24 * sin(2 * a + (0 if high else 2.4)), 0, s * 9 * cos(a)),
                "Feeler": (-27 - 11 * late + 4 * sin(3 * a + s), -s * 8, 0),
            }
        return moth(((.018 * sin(2 * a), .055 * tug, .02 * sin(a + .8)),
                     (-16 - 17 * tug, -33 - 8 * sin(2 * a - .5), 10 * sin(a) + 7 * tug)),
                    (20 * late, 24 - 8 * sin(2 * a - 1.4), 0), limbs)

    def rest(t, _f):
        a = tau * t
        beat = 5 * a
        shiver = curve(t, (.60, 0), (.64, 1), (.69, .7), (.74, 0))
        buzz = sin(a * 48)

        def limbs(side, s):
            return {
                "Fore": (38 + 12 * sin(beat) + 4.5 * shiver * buzz, -9 + 2 * sin(beat - .9), 0,
                         -6.5 * cos(beat)),
                "Hind": (42 + 11 * sin(beat - .35) + 4 * shiver * buzz, -12, 0, -6 * cos(beat - .35)),
                "Feet": (9 + 5 * sin(a - .8 + .5 * s), 0, 0),
                "Feeler": (42 + 5 * sin(2 * a - .6 + .7 * s) - 25 * shiver, -s * (11 + 3 * sin(a)), 0),
            }
        return moth(((.01 * sin(a + .9), 0, .034 * sin(2 * a) - .006 * cos(beat - .6)),
                     (7 + 3 * sin(2 * a - .7) - 5 * shiver, 4 * sin(a), 4 * cos(a))),
                    (-5 + 7 * sin(2 * a - 1.5), 5 * sin(a - .7), 0), limbs)

    return [bake("brace", 72, brace), bake("struggle", 36, struggle), bake("rest", 240, rest)]


def guttergob():
    def toad(t, root=((0, 0, 0), (0, 0, 0)), chest=((0, 0, 0), (0, 0, 0)), squat=0.0, gape=0.0,
             puff=0.0, throat=0.0, legs=None, feet="with"):
        pose = {
            # The whole of him goes about his middle, so no skin is pulled between two bones.
            "Root": (moved("Root", *root, about=(0, 0, .28)), "with"),
            "Chest": (moved("Chest", (chest[0][0], chest[0][1], chest[0][2] - squat), chest[1],
                            (1 + .83 * squat, 1 + .39 * squat, 1 - 1.49 * squat)), "with"),
            "Jaw": (moved("Jaw", (0, .04 * gape + .012 * throat, -.084 * gape - .030 * throat),
                          scale=(1 - .28 * gape + .05 * throat, 1, 1 + .05 * throat)), "with"),
        }
        for side, s in (("L", 1), ("R", -1)):
            p = puff + .24 * s * puff * (1 - puff) if puff > 0 else puff
            pose["Sac." + side] = (moved("Sac." + side, (s * .131 * p, .062 * p, .012 * p),
                                         scale=(1 + .86 * p, 1 + .68 * p, 1 + .84 * p)), "with")
            for end in ("Fore.", "Hind."):
                pose[end + side] = (legs(end, s) if legs else moved(end + side), feet)
        return pose

    def hop(t, _f):
        # The fight carries him from .2 to .8. He loads, his hind legs open, tuck, and reach.
        load = curve(t, (0, 0), (.13, .085), (.19, .05), (.25, -.02), (.5, 0), (.78, -.01),
                     (.86, .078), (.93, .02), (1, 0))
        pitch = curve(t, (0, 0), (.13, -5), (.27, 13), (.42, 8), (.62, -5), (.78, -9), (.87, -2), (1, 0))

        def legs(end, s):
            n = t - .012 * s
            if end == "Hind.":
                open_ = curve(n, (.10, 0), (.30, 1), (.42, .55), (.58, 0), (1, 0))
                tuck = curve(n, (.36, 0), (.56, 1), (.70, .45), (.80, 0))
                return moved("Hind.L" if s > 0 else "Hind.R",
                             (s * .035 * tuck, -.080 * open_ + .045 * tuck, -.022 * open_ + .035 * tuck),
                             (-15 * open_ + 12 * tuck, 0, s * 5 * tuck))
            lift = curve(n, (.10, 0), (.22, .8), (.42, 1), (.62, .5), (.80, 0))
            reach = curve(n, (.40, 0), (.66, 1), (.80, .25), (.90, 0))
            return moved("Fore.L" if s > 0 else "Fore.R",
                         (s * .05 * lift, -.035 * lift + .085 * reach, .055 * lift - .035 * reach),
                         (-15 * lift + 19 * reach, 0, 0))
        return toad(t, ((0, 0, 0), (pitch, 0, 0)), ((0, 0, .02 * curve(t, (.15, 0), (.3, 1), (.75, 0))),
                                                    (.35 * pitch, 0, 0)), load,
                    gape=.16 * curve(t, (.8, 0), (.87, 1), (1, 0)), legs=legs)

    def hauled(t, _f):
        # Pulled by the front of him: the chest goes first, everything else is late.
        lean = curve(t, (0, 0), (.08, 6), (.24, -23), (.5, -19), (.72, -6), (.82, 5), (.91, -2), (1, 0))
        yaw = 7 * sin(tau * 1.5 * t) * curve(t, (.1, 0), (.3, 1), (.8, 0))
        load = curve(t, (0, 0), (.09, .035), (.22, -.03), (.6, -.015), (.78, 0), (.86, .09), (.94, .02), (1, 0))

        def legs(end, s):
            kick = sin(tau * 2 * t + (1.9 if s > 0 else 0))
            if end == "Hind.":
                drag = curve(t - .015 * s, (.10, 0), (.34, 1), (.58, .85), (.82, 0))
                return moved("Hind.L" if s > 0 else "Hind.R",
                             (s * .02 * drag, (-.085 - .018 * kick) * drag, (-.030 + .022 * kick) * drag),
                             ((-15 - 6 * kick) * drag, 0, 0), (1, 1 + .15 * drag, 1 + .07 * drag))
            dig = curve(t, (0, 0), (.13, 1), (.24, .2), (.6, 0))
            loose = curve(t, (.18, 0), (.38, 1), (.60, .7), (.80, 0))
            return moved("Fore.L" if s > 0 else "Fore.R",
                         (s * (.02 * dig + .06 * loose), .035 * dig - .03 * loose,
                          (.05 + .025 * kick) * loose), ((-8 - 10 * kick) * loose, 0, 0))
        return toad(t, ((0, .03 * curve(t, (.1, 0), (.28, 1), (.8, 0)), 0), (lean, 0, yaw)),
                    ((0, 0, 0), (.35 * lean, 0, .5 * yaw)), load,
                    gape=.8 * curve(t, (.05, 0), (.2, 1), (.6, .75), (.84, .2), (1, 0)), legs=legs)

    def flinch(_t, f):
        # Over in 32 frames. Some stuns are longer, so he goes on breathing after it.
        t = f / 32
        breath = .010 * sin(pi * max(0, t - 1) / .5) ** 2
        head = curve(t, (0, 0), (.18, 19), (.28, 15), (.47, -9), (.60, -6), (.80, -7), (1, 0))
        twist = curve(t, (0, 0), (.16, 11), (.36, 2), (.52, -6), (.68, 4), (.82, -2), (1, 0))
        roll = curve(t, (.3, 0), (.50, 5), (.66, -4), (.82, 2), (1, 0))
        slump = curve(t, (0, 0), (.14, -.012), (.42, .066), (.55, .045), (.72, .060), (1, 0))
        air = curve(t, (0, .0), (.08, .34), (.24, -.07), (.5, -.05), (1, 0))

        def legs(end, s):
            give = curve(t - .02 * s, (.10, 0), (.24, 1), (.42, .35), (.85, .3), (1, 0))
            if end == "Fore.":
                up = curve(t, (.06, 0), (.18, 1), (.34, 0))
                return moved("Fore.L" if s > 0 else "Fore.R", (s * .030 * give, .012 * give, .045 * up),
                             (13 * up, 0, 0))
            return moved("Hind.L" if s > 0 else "Hind.R", (s * .018 * give, -.014 * give,
                                                                 .017 * max(0, head) / 19))
        return toad(t, ((0, -.03 * curve(t, (0, 0), (.16, 1), (1, 0)), 0), (.45 * head, .4 * roll, .4 * twist)),
                    ((0, -.020 * curve(t, (0, 0), (.18, 1), (.42, .1), (1, 0)), 0),
                     (.6 * head, .6 * roll, .6 * twist)),
                    slump + breath, gape=curve(t, (0, 0), (.14, .9), (.30, .25), (.5, .42), (.8, .2), (1, 0)),
                    puff=air, legs=legs, feet="half")

    def watch(t, _f):
        a = tau * t
        breath = sin(3 * a)
        # The throat goes in runs, with a held breath between them.
        run = curve(t, (0, .7), (.18, 1), (.30, 0), (.38, 0), (.46, 1), (.72, 1), (.80, 0), (.86, 0),
                    (.95, .7), (1, .7))
        throat = run * (.5 - .5 * cos(18 * a))
        side = curve(t, (0, 0), (.08, 0), (.24, 1), (.48, .9), (.62, -1), (.86, -.8), (1, 0))
        look = curve(t, (0, 0), (.30, 0), (.34, 9), (.44, 8), (.49, 0), (.76, 0), (.80, -6), (.90, 0), (1, 0))

        def legs(end, s):
            if end == "Fore." and s < 0:
                up = curve(t, (.52, 0), (.545, 1), (.57, .6), (.59, 0))
                out = curve(t, (.52, 0), (.58, 1), (.66, .8), (.97, 0))
                return moved("Fore.R", (-.014 * out, .012 * out, .030 * up), (9 * up, 0, 0))
            return moved(end + ("L" if s > 0 else "R"))
        return toad(t, chest=((.020 * side, 0, .006 + .009 * breath), (1.5 * breath, 2.6 * side, look)),
                    squat=.008 * (1 - breath), puff=.13 * throat + .03 * max(0, breath), throat=throat,
                    legs=legs)

    return [bake("Hop", 36, hop), bake("Hauled", 36, hauled), bake("Flinch", 48, flinch),
            bake("Watch", 288, watch)]


for bone in rig.pose.bones:
    print("AXES", bone.name, [tuple(round(c, 2) for c in col) for col in REST[bone.name].to_3x3().col])
    break
for track in list(rig.animation_data.nla_tracks):
    rig.animation_data.nla_tracks.remove(track)
made = {"bristleback": bristleback, "wickwing": wickwing, "guttergob": guttergob}[WHO]()
for action in list(bpy.data.actions):
    if action not in made:
        bpy.data.actions.remove(action)
for thing in list(bpy.data.objects):
    if thing != rig:
        bpy.data.objects.remove(thing, do_unlink=True)
Path(OUT).parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animation_mode="ACTIONS",
                          export_force_sampling=True, export_optimize_animation_size=False,
                          export_yup=True, export_rest_position_armature=True,
                          export_frame_range=False)
