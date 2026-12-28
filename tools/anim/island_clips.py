"""What the home islanders do with their hands, made here in Blender (#885, no bought clips).

    blender -b --factory-startup --python tools/anim/island_clips.py -- UAL1_GLB OUT_FOLDER [CLIP ...]

UAL1_GLB is assets/third_party/meshy/kid_anims/ual1.glb. Each clip stands square to the front
with the back, the head and the right hand moved. The legs and the left arm are not meant to be
seen: the game puts the character's own standing ones under it (CharacterModel.OVER_STANDING), so
nobody shuffles into another stance to wave. Writes one GLB per clip, which a cast file lists
by path like any other.

    Wave         a hand up beside the head, two swings, and down again (once)
    Take_Up      a lean over something at knee height and up again (once). The game's own
                 reach takes the hand to the handle (HeldProp), so only the back is moved here
    Water_Beds   leaning over with a can by its top handle, tipping it along the bed (loops)
    Sweep        a broom drawn across from right to left and lifted back (loops). This is the hand
                 lower on the shaft: the other closes on the top of it in the game (HeldProp)
    Mend_Net     the left hand hooked in a hanging net, and a netting needle worked through beside
                 it and drawn up tight (loops). The game keeps both arms of this one
    Pick_Beans   beans off a climbing row: the left hand steadies the stem while the right plucks one
                 and tucks it in the apron, then a higher one (loops). Both arms are kept here too
    Hammer       a mallet on a rail, three blows and a look at it, the left hand holding the rail down
                 (loops). Both arms are kept here too
    Hammer_Low   the same down on one knee, on a post lying across two stools: the left hand holds it
                 still (loops). Hammer_Low_Down and Hammer_Low_Up get there and back
    Tend_Bed     down on one knee at a garden bed: a weed pinched out and tossed aside, the soil firmed,
                 the leaves looked through (loops). Tend_Bed_Down and Tend_Bed_Up get there and back
                 (once): the game plays them round any job that has them (Islander)
    Paint        a brush at a bench: a few strokes, then over to the pot (loops)

The body faces -Y with its left at +X. A hand is said by where the wrist is (metres), the way the
fingers point and the way the thumb points; `held` is how far it follows that (0: the idle's own
hand). The thumb's way is also the way a handle in it points, so it tips a can. `bend` leans the
back forward, `turn` turns it to their left, `nod` looks down, `look` turns the head, in degrees.

The weight is said too, or the arms work on a statue (#1006): `over` shifts the hips to their left,
`back` behind them and `down` towards the floor, in metres, `hips` turns them to their left and
`tip` drops the left side, in degrees. The game lays that over the character's own stance and bends
their own legs to it, feet where they were (CharacterModel._sway_over). It measures from the first
frame, so start near nothing. The hips go before the hand: their keys are a little earlier.

A clip that needs the other hand says it as `left` in a hand, in the same words, with `curl` for how
far each finger joint is closed, in degrees. `grip` closes the right hand's the same way, and the
game's own grip on a prop goes over it. Such a clip goes in CharacterModel.OVER_STANDING_LEGS.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 30
IDLE = "Idle_Loop"
BACK = ("spine_01", "spine_02", "spine_03")
WEIGHT = ("over", "back", "down", "hips", "tip")
BODY = dict(bend=0.0, turn=0.0, nod=0.0, look=0.0, **{k: 0.0 for k in WEIGHT})
# How far ahead of the hands the hips are, in seconds.
LEAD = .10
NO_HAND = dict(held=0.0, wrist=(-.3, -.1, .95), fingers=(0, 0, -1), thumb=(0, -1, 0), elbow=(0, 0, 0))


def wave():
    up = dict(held=1.0, elbow=(-.8, .2, -1))
    keys = [(0, {}, {}), (.12, {}, dict(NO_HAND))]
    for at, swing in ((.62, 4), (.86, -24), (1.12, 20), (1.38, -22), (1.62, 6)):
        a = math.radians(swing)
        keys.append((at, dict(look=0, nod=-4, turn=-3, over=.030 - .008 * math.sin(a), down=.010, hips=2, tip=3), dict(up, fingers=(-math.sin(a), -.12, math.cos(a)),
                thumb=(math.cos(a), 0, math.sin(a)), wrist=(-.50 - .06 * math.sin(a), -.20, 1.50))))
    keys.append((2.2, dict(nod=0, turn=0, over=0, down=0, hips=0, tip=0), dict(NO_HAND)))
    keys.append((2.35, {}, dict(NO_HAND)))
    return False, keys


def water():
    def hand(across, tip, height=.92):
        t = math.radians(tip)
        return dict(held=1.0, wrist=(-.24 + across, -.47, height), elbow=(-1, .3, .1),
                fingers=(0, math.sin(t), -math.cos(t)), thumb=(across * .8, -math.cos(t), -math.sin(t)))
    return True, [
        (0, dict(bend=17, nod=26, turn=-6, look=0, over=-.022, down=.004, hips=-3), hand(-.05, 20)),
        (1.3, dict(bend=20, nod=30, turn=0, over=.004, down=.018, back=.012, hips=0), hand(.02, 31, .93)),
        (2.6, dict(bend=18, nod=28, turn=7, over=.036, down=.006, back=0, hips=4, tip=2), hand(.09, 28, .92)),
        (4.1, dict(bend=20, nod=30, turn=0, over=.010, down=.018, back=.012, hips=0, tip=0), hand(.02, 31, .93)),
        (None, dict(bend=17, nod=26, turn=-6, over=-.022, down=.004, back=0, hips=-3), hand(-.05, 20))]


def take_up():
    return False, [(0, {}, {}), (.45, dict(bend=34, nod=30, turn=-9, over=-.022, back=.075, down=.085, hips=-5), {}),
            (.72, dict(bend=35, nod=30, turn=-9, over=-.026, back=.080, down=.095), {}),
            # The legs bring it up, then the back.
            (1.0, dict(bend=17, nod=18, turn=-4, over=-.010, back=.025, down=.020, hips=-2), {}),
            (1.3, dict(bend=0, nod=0, turn=0, over=0, back=0, down=0, hips=0), {})]


def sweep():
    # Said by where the bristles are: the hand is where the shaft puts it.
    top = Vector((.13, -.34, 1.20))

    def hand(across, ahead, lift=0.0):
        up = (top - Vector((across, -ahead, .02 + lift))).normalized()
        fingers = Vector((.45, -1, 0))
        fingers = (fingers - up * fingers.dot(up)).normalized()
        wrist = top - up * .42 - fingers * .08 - up.cross(fingers) * .03
        return dict(held=1.0, wrist=tuple(wrist), fingers=tuple(fingers), thumb=tuple(up), elbow=(-1, .5, -.4))
    return True, [
        (0, dict(bend=12, nod=22, turn=-9, look=-4, over=-.030, down=.012, hips=-6, tip=-2), hand(-.46, .74)),
        (.75, dict(bend=16, nod=26, turn=5, look=2, over=.020, down=.026, back=-.010, hips=3, tip=1), hand(.12, .84)),
        (1.0, dict(bend=14, turn=8, look=4, over=.038, down=.014, hips=7, tip=3), hand(.22, .82, .05)),
        (1.55, dict(bend=11, nod=22, turn=-6, look=-3, over=-.016, down=.004, back=.012, hips=-4, tip=-1), hand(-.38, .72, .09)),
        (None, dict(bend=12, turn=-9, look=-4, over=-.030, down=.012, back=0, hips=-6, tip=-2), hand(-.46, .74))]


def mend():
    # The net hangs .41 m in front of Kit's feet. The left hand has hold of it and stays where it is.
    # The needle points where the thumb does: into the net, round behind a strand and out again.
    net = dict(wrist=(.25, -.50, 1.05), fingers=(-.35, -1, .15), thumb=(-1, .3, .45), elbow=(1, -.15, .2), curl=34)

    def hand(across, ahead, height, thumb):
        return dict(held=1.0, wrist=(across - .09, -ahead - .03, height), elbow=(-1, -.15, .2),
                fingers=(.9, -.55, -.15), thumb=thumb, left=net)
    return True, [
        (0, dict(bend=13, nod=25, turn=-2, look=4, over=-.005, hips=-2), hand(-.20, .33, 1.02, (-.1, -1, -.30))),
        (.7, dict(nod=28, turn=2, over=.002, back=-.012, down=.006, hips=1), hand(-.10, .43, 1.00, (.15, -1, -.55))),
        (1.2, dict(), hand(-.07, .44, 1.03, (.35, -1, -.30))),
        (1.9, dict(bend=10, nod=22, turn=-5, over=.006, back=.008, down=.002, hips=-1, tip=1),
            hand(-.24, .32, 1.20, (.1, -.9, .25))),
        # Drawn up tight, and a second small tug to set the knot.
        (2.3, dict(nod=23), hand(-.28, .29, 1.24, (.1, -.85, .40))),
        (2.55, dict(), hand(-.26, .31, 1.21, (.1, -.9, .30))),
        (2.8, dict(), hand(-.29, .28, 1.25, (.1, -.85, .40))),
        (3.5, dict(bend=13, nod=27, turn=0, over=.005, back=-.006, down=.007, hips=1, tip=0),
            hand(-.13, .40, 1.00, (0, -1, -.50))),
        (4.1, dict(bend=12, nod=25, turn=-3, over=-.002, back=0, down=.003, hips=-1),
            hand(-.23, .32, 1.05, (-.1, -1, -.10))),
        (None, dict(bend=13, nod=25, turn=-2, over=-.005, down=0, hips=-2), hand(-.20, .33, 1.02, (-.1, -1, -.30)))]


def picking():
    # The leaves are .45 m in front of Tess, from the knee to over her head.
    def stem(height=1.31, ahead=.52):
        return dict(wrist=(.27, -ahead, height), fingers=(-.45, -1, .30), thumb=(-.7, .1, .8),
                elbow=(1, -.1, -.1), curl=30)

    def hand(across, ahead, height, grip, fingers=(.30, -1, .25), thumb=(.6, .1, .8), left=None, elbow=(-1, -.1, -.1)):
        return dict(held=1.0, wrist=(across, -ahead, height), elbow=elbow, fingers=fingers,
                thumb=thumb, grip=grip, left=left or stem())

    def pocket(grip):
        return hand(-.23, .43, 1.03, grip, (.75, -.35, -.75), (.5, -1, .1), elbow=(-1, -.35, .15))
    return True, [
        (0, dict(bend=15, nod=24, turn=-1, look=3, over=0, hips=0), hand(-.12, .52, 1.23, 22)),
        # Found, pinched, and off with a small twist down: the stem gives a little.
        (.35, dict(bend=16, nod=25), hand(-.10, .55, 1.24, 44)),
        (.62, dict(back=.006), hand(-.12, .50, 1.17, 48, (.35, -1, .05), left=stem(1.295, .51))),
        (1.35, dict(bend=13, nod=32, turn=-5, over=.006, back=.008, down=.004, hips=-1, tip=1), pocket(46)),
        (1.7, dict(nod=31), pocket(20)),
        # The next is higher up, and the eyes are there first.
        (2.1, dict(nod=12, look=-4), hand(-.20, .44, 1.20, 22)),
        (2.6, dict(bend=14, nod=10, turn=3, look=-6, over=-.004, back=-.010, down=-.002, hips=1, tip=0),
            hand(-.16, .52, 1.47, 22, (.25, -1, .55))),
        (2.95, dict(), hand(-.14, .55, 1.48, 44, (.25, -1, .55))),
        (3.25, dict(back=0), hand(-.16, .50, 1.40, 48, (.30, -1, .30), left=stem(1.30, .515))),
        (4.05, dict(bend=13, nod=32, turn=-5, look=2, over=.006, back=.008, down=.004, hips=-1, tip=1), pocket(46)),
        (4.4, dict(nod=31), pocket(20)),
        (4.85, dict(nod=25, turn=-3, look=3), hand(-.19, .46, 1.13, 22)),
        (None, dict(bend=15, nod=24, turn=-1, over=0, back=0, down=0, hips=0, tip=0), hand(-.12, .52, 1.23, 22))]


def hammer():
    # Said by where the mallet's head is and which way its shaft lies: the hand is where that puts it.
    # The rail's top is .88 m up and .36 to .50 m ahead of Sol, and
    # his arms are short: he leans to rest a hand on it.
    def hand(across, ahead, height, shaft, face, grip=58):
        shaft, face = Vector(shaft).normalized(), Vector(face)
        face = (face - shaft * face.dot(shaft)).normalized()
        wrist = Vector((across, -ahead, height)) - shaft * .27 - face * .08 - shaft.cross(face) * .03
        return dict(held=1.0, wrist=tuple(wrist), fingers=tuple(face), thumb=tuple(shaft), elbow=(-1, .1, .1),
                grip=grip, left=dict(wrist=(.27, -.44, .94), fingers=(-.12, -1, -.30), thumb=(-1, .15, .1),
                                     elbow=(1, .3, .1), curl=30))
    down = hand(-.32, .47, .985, (.22, -1, .30), (.25, -.25, -1))
    keys = [(0, dict(bend=27, nod=36, turn=3, look=-3, over=.004, down=.010, back=.010, hips=1), down)]
    for at, high in ((.15, 0), (.95, .04), (1.75, .02)):
        lifted = hand(-.40, .33, 1.44 + high, (.08, -.30, 1), (.15, -1, -.2))
        keys += [(at + .34, dict(bend=23, nod=33, turn=-5, over=-.006, down=.002, back=.018, hips=-2), lifted),
                 (at + .42, dict(), lifted),
                 (at + .61, dict(bend=28, nod=36, turn=4, over=.006, down=.014, back=.008, hips=2), down),
                 # It bounces a little, and settles.
                 (at + .68, dict(), hand(-.32, .46, 1.01, (.22, -1, .36), (.25, -.3, -1))),
                 (at + .78, dict(bend=27, turn=3), down)]
    # Head down beside the rail, to see whether it is home.
    aside = hand(-.40, .41, 1.08, (.15, -1, .45), (.25, -.45, -1))
    return True, keys + [
        (3.2, dict(bend=30, nod=38, turn=6, look=8, over=.012, down=.020, back=.012, hips=3, tip=1), aside),
        (3.9, dict(look=-8, nod=39), aside),
        (None, dict(bend=27, nod=36, turn=3, look=-3, over=.004, down=.010, back=.010, hips=1, tip=0), down)]


# The bed's edge is .47 m ahead of the knee's middle and .31 up, the soil .18, the leaves to .6.
def tending(across=-.10, ahead=.66, height=.44, grip=22, fingers=(.15, -1, -.75), thumb=(.8, -.25, .3),
            left=(.13, .62, .50), curl=24):
    return dict(held=1.0, wrist=(across, -ahead + .10, height + .08), fingers=fingers, thumb=thumb,
                elbow=(-1, .35, .1), grip=grip,
                left=dict(wrist=(left[0], -left[1] + .10, left[2] + .06), fingers=(-.25, -1, -.45),
                          thumb=(-.85, -.15, .45), elbow=(1, .3, .1), curl=curl))


HANGS = dict(held=1.0, wrist=(-.33, -.05, .88), fingers=(0, -.15, -1), thumb=(.1, -1, .1), elbow=(-.4, 1, 0),
             grip=22, left=dict(wrist=(.33, -.05, .88), fingers=(0, -.15, -1), thumb=(-.1, -1, .1),
                                elbow=(.4, 1, 0), curl=22))
TENDS = dict(bend=30, nod=30, turn=4, look=0)


def tend():
    aside = dict(fingers=(-.5, -.8, -.6), thumb=(.7, -.5, .3))
    return True, [
        (0, dict(TENDS), tending()),
        # In at the root, pinched, and it gives all at once.
        (.45, dict(bend=34, nod=33), tending(height=.32, ahead=.68)),
        (.72, dict(), tending(height=.31, ahead=.68, grip=46)),
        (1.05, dict(bend=35), tending(height=.33, ahead=.67, grip=50)),
        (1.30, dict(bend=29, turn=1), tending(height=.47, ahead=.62, grip=50)),
        # Tossed down beside the bed.
        (1.85, dict(bend=27, turn=-9, look=-8, nod=28), tending(-.36, .50, .42, 48, **aside)),
        (2.10, dict(), tending(-.38, .50, .38, 14, **aside)),
        # The soil firmed where it was: two presses with the fingers.
        (2.75, dict(bend=33, turn=4, look=0, nod=33), tending(-.08, .67, .36, 12, (.1, -1, -.45))),
        (2.98, dict(bend=35), tending(-.08, .67, .30, 12, (.1, -1, -.40))),
        (3.22, dict(bend=34), tending(-.07, .69, .35, 12, (.1, -1, -.45))),
        (3.44, dict(bend=35), tending(-.07, .69, .30, 12, (.1, -1, -.40))),
        # Along to the next, the other hand holding the leaves back for a look.
        (4.20, dict(bend=29, turn=9, look=9, nod=27), tending(-.02, .62, .48, 20, left=(.22, .64, .54), curl=16)),
        (4.90, dict(look=7, nod=30), tending(-.02, .63, .47, 24, left=(.23, .64, .55), curl=16)),
        (None, dict(TENDS), tending())]


def kneel_down():
    return False, [(0, dict(bend=0, nod=0), HANGS), (.15, dict(nod=12, bend=5), HANGS),
                   (.75, dict(bend=22, nod=22, turn=2), tending(-.26, .52, .60, left=(.30, .50, .64))),
                   (1.2, dict(TENDS), tending()), (1.35, dict(TENDS), tending())]


def kneel_up():
    return False, [(0, dict(TENDS), tending()), (.10, dict(TENDS), tending()),
                   (.50, dict(bend=30, nod=14, turn=0), tending(-.28, .52, .68, left=(.32, .50, .72))),
                   (1.1, dict(bend=8, nod=6), HANGS), (1.4, dict(bend=0, nod=0), HANGS), (1.5, {}, HANGS)]


# The legs and hips of a kneeling clip are Fixing_Kneeling's: which of its frames (at 30 a second),
# and when (seconds).
KNEELS = {"Tend_Bed": ((0, 30),), "Tend_Bed_Down": ((0, 0), (.10, 2), (1.10, 30)),
          "Tend_Bed_Up": ((0, 122), (.12, 122), (1.2, 150))}
KNEELS.update({name.replace("Tend_Bed", "Hammer_Low"): marks for name, marks in KNEELS.items()})
# The game puts the hips of a clip's first frame where the person stands, and these go forward as
# they kneel. Going down starts that much forward, and has it back before the feet are looked at.
SETTLES = .30
# Len's shin hangs higher than the one that clip was made on, and the boot behind him was off the grass.
# How far his shin and then the foot on it are laid down, in degrees.
LAID = {name: (5, 7) for name in KNEELS if name.startswith("Hammer_Low")}
LEGS = ("pelvis", "thigh", "calf", "foot", "ball")


def kneels_at(name, time):
    marks = KNEELS[name]
    for (a, was), (b, then) in zip(marks, marks[1:]):
        if time < b:
            return was + (then - was) * (time - a) / (b - a)
    return marks[-1][1]


# Len's post lies across two stools: its top is .44 up and .66 ahead of him, and it runs from .42
# to his left to well past him on the right.
def striking(across=-.12, ahead=.68, height=.505, shaft=(.62, -.80, .18), face=(.10, -.10, -1), grip=58,
             left=(.33, .54, .42), curl=34):
    """The mallet said by its head, as in `hammer`, and the other hand over the post."""
    shaft, face = Vector(shaft).normalized(), Vector(face)
    face = (face - shaft * face.dot(shaft)).normalized()
    wrist = Vector((across, -ahead, height)) - shaft * .27 - face * .08 - shaft.cross(face) * .03
    return dict(held=1.0, wrist=tuple(wrist), fingers=tuple(face), thumb=tuple(shaft), elbow=(-1, .4, .1), grip=grip,
                left=dict(wrist=(left[0], -left[1], left[2]), fingers=(-.10, -1, -.32), thumb=(-1, .10, .05),
                          elbow=(1, .3, .1), curl=curl))


STRIKES = dict(bend=36, nod=34, turn=4, look=-4)


def hammer_low():
    keys = [(0, dict(STRIKES), striking())]
    # The three are not the same: a tap to find the place, a full one, and one to finish.
    for at, high, along in ((.15, -.10, 0), (.90, .05, .01), (1.72, 0, -.01)):
        lifted = striking(-.50, .46, .95 + high, (-.32, -.28, 1), (.05, -1, -.2))
        struck = striking(-.12 + along)
        keys += [(at + .34, dict(bend=31, nod=32, turn=-5), lifted),
                 (at + .42, dict(), lifted),
                 (at + .60, dict(bend=38, nod=35, turn=5), struck),
                 # It bounces a little, and settles.
                 (at + .67, dict(), striking(-.12 + along, height=.53, shaft=(.62, -.80, .26))),
                 (at + .77, dict(bend=36, turn=4), struck)]
    # The mallet waits beside it while he looks along the post.
    aside = striking(-.24, .56, .56, (.55, -.80, .30))
    return True, keys + [
        (3.2, dict(bend=39, nod=35, turn=1, look=-16), aside),
        (3.9, dict(look=-20, nod=30), aside),
        (None, dict(STRIKES), striking())]


def strike_down():
    return False, [(0, dict(bend=0, nod=0), HANGS), (.15, dict(nod=12, bend=5), HANGS),
                   (.75, dict(bend=22, nod=22, turn=2), striking(-.26, .50, .62, (.3, -1, .1), left=(.30, .44, .56))),
                   (1.2, dict(STRIKES), striking()), (1.35, dict(STRIKES), striking())]


def strike_up():
    return False, [(0, dict(STRIKES), striking()), (.10, dict(STRIKES), striking()),
                   (.50, dict(bend=30, nod=14, turn=0, look=0), striking(-.28, .48, .66, (.3, -1, .1), left=(.32, .44, .64))),
                   (1.1, dict(bend=8, nod=6), HANGS), (1.4, dict(bend=0, nod=0), HANGS), (1.5, {}, HANGS)]


def painting():
    # The arm goes round the body, not across it: Ada is short and broad. The thumb is on top and
    # the bristles come out below: pointing it at the tile would turn the whole forearm over.
    def hand(across, ahead, height=.98):
        return dict(held=1.0, wrist=(across, -ahead - .09, height + .165), elbow=(-1, .5, -.3),
                fingers=(.5, -.85, .05), thumb=(.1, .2, .95))
    return True, [
        (0, dict(bend=11, nod=30, turn=4, look=-6, over=.014, down=.006, hips=2), hand(-.34, .50)),
        (.6, dict(), hand(-.27, .52)),
        (1.1, dict(over=.020, back=-.008), hand(-.35, .53)),
        (1.7, dict(nod=32), hand(-.27, .55)),
        (2.3, dict(nod=28), hand(-.34, .51, 1.02)),
        (2.9, dict(turn=-3, look=-10, nod=27, over=-.036, back=0, down=.012, hips=-5, tip=-2), hand(-.58, .51, 1.11)),
        (3.3, dict(), hand(-.61, .52, 1.02)),
        (3.7, dict(), hand(-.57, .51, 1.12)),
        (4.5, dict(turn=4, look=-6, nod=30, over=.012, down=.006, hips=2, tip=0), hand(-.35, .51, 1.0)),
        (None, dict(over=.014), hand(-.34, .50))]


CLIPS = {"Wave": wave, "Take_Up": take_up, "Water_Beds": water, "Sweep": sweep, "Mend_Net": mend,
         "Pick_Beans": picking, "Hammer": hammer, "Tend_Bed": tend, "Tend_Bed_Down": kneel_down,
         "Tend_Bed_Up": kneel_up, "Hammer_Low": hammer_low, "Hammer_Low_Down": strike_down,
         "Hammer_Low_Up": strike_up, "Paint": painting}


def filled(keys, whole):
    """Every key said in full, as (time, numbers by name)."""
    out, body, hand = [], dict(BODY), dict(NO_HAND)
    for at, b, h in keys:
        body, hand = dict(body, **b), dict(hand, **h)
        numbers = dict(body, held=hand["held"])
        for part in ("wrist", "fingers", "thumb", "elbow"):
            for i, v in enumerate(hand[part]):
                numbers[part + str(i)] = v
            for i, v in enumerate(hand["left"][part] if "left" in hand else ()):
                numbers["left" + part + str(i)] = v
        if "left" in hand:
            numbers["curl"] = hand["left"]["curl"]
        if "grip" in hand:
            numbers["grip"] = hand["grip"]
        out.append((whole if at is None else at, numbers))
    return out


def smooth(a, b, c, d, u):
    m0, m1 = (c - a) / 2, (d - b) / 2
    if (b - a) * (c - b) <= 0:
        m0 = 0
    if (c - b) * (d - c) <= 0:
        m1 = 0
    u2, u3 = u * u, u * u * u
    return (2 * u3 - 3 * u2 + 1) * b + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * c + (u3 - u2) * m1


def pose_at(keys, time, loops):
    if time >= keys[-1][0]:
        return keys[-1][1]
    i = max(k for k, (at, _) in enumerate(keys) if at <= time)
    u = (time - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
    n = len(keys)
    a = keys[i - 1 if i else (n - 2 if loops else 0)][1]
    d = keys[i + 2 if i + 2 < n else (1 if loops else n - 1)][1]
    return {k: smooth(a[k], keys[i][1][k], keys[i + 1][1][k], d[k], u) for k in a}


def turned(axis, degrees):
    return Quaternion(Vector(axis), math.radians(degrees))


def about(point, turn):
    return Matrix.Translation(point) @ turn.to_matrix().to_4x4() @ Matrix.Translation(-point)


def frame_of(fingers, thumb):
    """The turn whose Y runs along the fingers and X towards the thumb."""
    y = fingers.normalized()
    x = (thumb - y * thumb.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed().to_quaternion()


def reach(now, names, wrist, out, facing):
    """Bends the arm to put the wrist there, its elbow the way `out` points."""
    upper, lower, hand = names
    shoulder, elbow, old = (now[b].translation.copy() for b in names)
    a, b = (elbow - shoulder).length, (old - elbow).length
    line = wrist - shoulder
    far = min(line.length, (a + b) * .995)
    way = line.normalized()
    side = (out - way * out.dot(way)).normalized()
    along = (a * a - b * b + far * far) / (2 * far)
    joint = shoulder + way * along + side * math.sqrt(max(a * a - along * along, 0))
    wrist = shoulder + way * far
    first = about(shoulder, (elbow - shoulder).rotation_difference(joint - shoulder))
    now[upper] = first @ now[upper]
    moved, swung = first @ now[lower], first @ old
    now[lower] = about(joint, (swung - joint).rotation_difference(wrist - joint)) @ moved
    # The forearm takes half the hand's roll, or the wrist would wring.
    length = (wrist - joint).normalized()
    ahead = now[lower].to_quaternion() @ now[lower + "_offset"]
    roll = facing @ ahead.inverted()
    twist = Quaternion((roll.w, *(length * Vector((roll.x, roll.y, roll.z)).dot(length)))).normalized()
    if twist.w < 0:
        twist.negate()
    now[lower] = about(joint, Quaternion().slerp(twist, .5)) @ now[lower]
    now[hand] = Matrix.LocRotScale(wrist, facing, now[hand].to_scale())


# Seconds each finger closes behind the first, and how much further it folds: all as one is a paddle.
FINGERS = {"index": (0, 1.0), "middle": (.035, 1.08), "ring": (.07, 1.2), "pinky": (.1, 1.32)}


def close(now, rest, bones, order, hand, facing, degrees):
    """Folds every joint of a hand's fingers from flat, by what `degrees` says for that finger. The
    thumb stays as it rests."""
    for n in order:
        if n != hand and bones[hand] in bones[n].parent_recursive:
            parent = bones[n].parent.name
            now[n] = now[parent] @ rest[parent].inverted() @ rest[n]
            finger = n.split("_")[0]
            if finger in FINGERS:
                shut = Quaternion(facing @ Vector((1, 0, 0)), math.radians(degrees(finger)))
                now[n] = about(now[n].translation, shut) @ now[n]


def make(name, source, out):
    loops, keys = CLIPS[name]()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=source)
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    idle = next(a for a in bpy.data.actions if a.name.startswith(IDLE))
    rig.animation_data_create()
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
    rig.animation_data.action = idle
    first, last = (int(round(f)) for f in idle.frame_range)
    round_ = last - first
    # A loop lasts a whole number of breaths, so the two come round together.
    length = int(round((keys[-1][0] or keys[-2][0] + 1.2) * FPS))
    if loops:
        length = max(1, round(length / round_)) * round_
        keys = [(at if at is None else at * length / ((keys[-2][0] + 1.2) * FPS), b, h) for at, b, h in keys]
    keys = filled(keys, length / FPS)
    bones = rig.data.bones
    order = sorted((b.name for b in bones), key=lambda n: len(bones[n].parent_recursive))
    rest = {n: bones[n].matrix_local.copy() for n in order}
    arm = ("upperarm_r", "lowerarm_r", "hand_r")
    other = ("upperarm_l", "lowerarm_l", "hand_l") if "curl" in keys[0][1] else ()
    own, offset = {}, {}
    for _, lower, end in (names for names in (arm, other) if names):
        at = {n: rest[n + "_01" + end[-2:]].translation for n in ("index", "middle", "pinky")}
        flat = frame_of(at["middle"] - rest[end].translation, at["index"] - at["pinky"])
        own[end] = flat.inverted() @ rest[end].to_quaternion()
        offset[end] = rest[lower].to_quaternion().inverted() @ rest[end].to_quaternion()
    knelt = []
    if name in KNEELS:
        rig.animation_data.action = next(a for a in bpy.data.actions if a.name.startswith("Fixing_Kneeling"))
        for frame in range(length + 1):
            at = kneels_at(name, frame / FPS)
            scene.frame_set(int(at), subframe=at % 1)
            knelt.append({n: rig.pose.bones[n].matrix.copy() for n in order})
        for pose in knelt if name in LAID else ():
            # The hips are at .88 standing and at .41 on the knee.
            down = min(1, max(0, (.88 - pose["pelvis"].translation.z) / .47))
            for joint, moves, much in (("calf_r", ("calf_r", "foot_r", "ball_r"), LAID[name][0]),
                                       ("foot_r", ("foot_r", "ball_r"), LAID[name][1])):
                lay = about(pose[joint].translation.copy(), turned((1, 0, 0), -much * down ** 3))
                for n in order:
                    if n.startswith(moves):
                        pose[n] = lay @ pose[n]
        if name.endswith("_Down"):
            gone = knelt[-1]["pelvis"].translation - knelt[0]["pelvis"].translation
            for frame, pose in enumerate(knelt):
                left = max(0, 1 - frame / FPS / SETTLES)
                shift = Matrix.Translation((gone.x * left, gone.y * left, 0))
                for n in order:
                    pose[n] = shift @ pose[n]
        rig.animation_data.action = idle
    frames = []
    for frame in range(length + 1):
        scene.frame_set(first + frame % round_)
        idles = {n: rig.pose.bones[n].matrix.copy() for n in order}
        base = {}
        for n in order:
            parent = bones[n].parent
            hangs = n in arm + other or (parent and any(bones[h] in bones[n].parent_recursive for h in own))
            own_way = idles if hangs else rest
            if knelt and n.startswith(LEGS):
                own_way = knelt[frame]
            base[n] = own_way[n].copy() if parent is None \
                else base[parent.name] @ own_way[parent.name].inverted() @ own_way[n]
        pose = pose_at(keys, frame / FPS, loops)

        def folded(what, finger, at=frame / FPS):
            late, share = FINGERS[finger]
            when = (at - late) % (length / FPS) if loops else max(0, at - late)
            return pose_at(keys, when, loops)[what] * share
        # The hips are where they will be in a moment.
        soon = frame / FPS + LEAD * (1 if loops else min(1, frame / 4))
        ahead = pose_at(keys, soon % (length / FPS) if loops else soon, loops)
        pose = dict(pose, **{k: ahead[k] for k in WEIGHT})
        now = {}
        for n in order:
            parent = bones[n].parent
            now[n] = base[n].copy() if parent is None \
                else now[parent.name] @ base[parent.name].inverted() @ base[n]
            if n == "pelvis":
                turn = turned((0, 0, 1), pose["hips"]) @ turned((0, 1, 0), pose["tip"])
                now[n] = Matrix.Translation((pose["over"], pose["back"], -pose["down"])) \
                    @ about(now[n].translation, turn) @ now[n]
            elif n in BACK:
                turn = turned((0, 0, 1), pose["turn"] / 3) @ turned((1, 0, 0), pose["bend"] / 3)
                now[n] = about(now[n].translation, turn) @ now[n]
            elif n in ("neck_01", "Head"):
                turn = turned((0, 0, 1), pose["look"] / 2) @ turned((1, 0, 0), (pose["nod"] - pose["bend"] * .5) / 2)
                now[n] = about(now[n].translation, turn) @ now[n]
        if pose["held"] > .001:
            goal = [Vector([pose[k + str(i)] for i in range(3)]) for k in ("wrist", "fingers", "thumb", "elbow")]
            held = max(0, min(1, pose["held"]))
            was = now["hand_r"].copy()
            hangs = (now["lowerarm_r"].translation - (now["upperarm_r"].translation + was.translation) / 2)
            hangs = hangs.normalized() if hangs.length > .01 else Vector((0, 1, 0))
            facing = was.to_quaternion().slerp(frame_of(goal[1], goal[2]) @ own["hand_r"], held)
            now["lowerarm_r_offset"] = offset["hand_r"]
            reach(now, arm, was.translation.lerp(goal[0], held), hangs.lerp(goal[3], held), facing)
            del now["lowerarm_r_offset"]
            if "grip" in pose:
                close(now, rest, bones, order, "hand_r", frame_of(goal[1], goal[2]),
                      lambda finger: folded("grip", finger))
            for n in order if "grip" not in pose else ():
                if n != "hand_r" and bones["hand_r"] in bones[n].parent_recursive:
                    parent = bones[n].parent.name
                    now[n] = now[parent] @ base[parent].inverted() @ base[n]
                    if name == "Wave":  # an open hand, not the idle's curl
                        open_ = now[parent] @ rest[parent].inverted() @ rest[n]
                        place, was_turn, size = now[n].decompose()
                        now[n] = Matrix.LocRotScale(open_.translation, was_turn.slerp(open_.to_quaternion(), held * .85), size)
        if other:
            wrist, fingers, thumb, elbow = [Vector([pose["left" + k + str(i)] for i in range(3)])
                                            for k in ("wrist", "fingers", "thumb", "elbow")]
            facing = frame_of(fingers, thumb)
            now["lowerarm_l_offset"] = offset["hand_l"]
            reach(now, other, wrist, elbow, facing @ own["hand_l"])
            del now["lowerarm_l_offset"]
            close(now, rest, bones, order, "hand_l", facing, lambda finger: -folded("curl", finger))
        frames.append(now)
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    before = {}
    for frame, now in enumerate(frames):
        for n in order:
            bone, parent = rig.pose.bones[n], bones[n].parent
            stands = rest[n] if parent is None else now[parent.name] @ rest[parent.name].inverted() @ rest[n]
            place, facing, _ = (stands.inverted() @ now[n]).decompose()
            if n in before and before[n].dot(facing) < 0:
                facing.negate()
            before[n] = facing
            bone.rotation_mode = "QUATERNION"
            bone.location, bone.rotation_quaternion = place, facing
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            bone.keyframe_insert("location", frame=frame)
    for spare in list(bpy.data.actions):
        if spare is not action:
            bpy.data.actions.remove(spare)
    scene.frame_start, scene.frame_end = 0, length
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
    print("CLIP", name, length, "frames", path)


# react_clips.py borrows the arm and the curve from here.
if __name__ == "__main__":
    words = sys.argv[sys.argv.index("--") + 1:]
    source, out = os.path.abspath(words[0]), os.path.abspath(words[1])
    os.makedirs(out, exist_ok=True)
    for name in words[2:] or CLIPS:
        make(name, source, out)
