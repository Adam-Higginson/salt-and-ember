"""Commander Sarr's walk, her cap, and the peg it hangs on (watch_clips.py).

Her walk and her standing are the ones everybody has, as the game really plays them on her
(watch_dump.gd), with only the arms done again: her hands carried clear of her coat's skirts, and her cap
under her right arm, its open side to her ribs, its peak ahead, and her fingers round the front of it.
"""

import json
import math

import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

import watch_rig as rig
from watch_act import Act, mark
from watch_hands import ART, L, R, clip, grip, side, with_the
from watch_rig import FINGERS, FPS, Grip, P

CAP = ART + "tripo/watch_cap/model.glb"
# The peg in the house, from where she stands to it, and how the cap lies on it.
PEG, LEANS = (0, .45, 1.382), .611
# How much further out she carries each hand when she walks.
WIDER = .058
KEPT = {}


class Over(Act):
    """A clip the game already has, with other arms."""

    def __init__(self, body, name, was, arms):
        with open(body.moves, encoding="utf-8") as handle:
            said = json.load(handle)[was]
        self.had = [body.heard(f) for f in said]
        super().__init__(body, name, (len(said) - 1) / FPS, True)
        self.arms = arms

    def pose(self, t, warn=None):
        now = self.had[min(len(self.had) - 1, round(t * FPS))]
        holds = {}
        for s, arm in self.arms.items():
            hold = arm(now, t)
            if hold.goes != "world":
                m = now[rig.GOES[hold.goes]]
                hold = hold.but(at=m @ hold.at, pole=m.to_3x3() @ hold.pole, goes="world")
            holds[s] = hold
        out = self.b.rearm(now, holds, warn)
        for s in (L, R):
            if s not in holds and warn is not None:
                warn.append((s, 0, 0, 0))
        return out


def cap_points():
    """The cap's own skin, in its own space with Y up."""
    if "cap" not in KEPT:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=CAP)
        new = [o for o in bpy.data.objects if o not in before]
        spots = [o.matrix_world @ v.co for o in new if o.type == "MESH" for v in o.data.vertices]
        tree = KDTree(len(spots))
        for i, p in enumerate(spots):
            tree.insert((p.x, p.z, -p.y), i)
        tree.balance()
        for o in new:
            bpy.data.objects.remove(o)
        KEPT["cap"] = tree
    return KEPT["cap"]


def under_arm(a):
    """Her right hand, and the cap in it, as she stands: (hold, cap's mark)."""
    b = a.b
    if "arm" not in KEPT:
        # Its crown is turned a little up, so it sits on her hip and not out like a wing.
        out = math.radians(24)
        cap = mark((-.150, .085, 1.085), (-math.cos(out), 0, math.sin(out)), (0, 1, -.10))
        g = Grip(b, R)
        hold = a.wrist(R, (-.335, .125, 1.060), (.34, .92, .02), (.93, -.34, -.10), (-.55, -1, -.15))
        into = cap.inverted() @ hold.at
        tree = cap_points()

        def cloth(x, y, p):
            return tree.find(into @ Vector((x, y, p)))[2]
        g.wrap(cloth, start=(8, 10, 6), most=(64, 74, 46), gap=.000)
        at = (cap.inverted() @ hold.at).inverted() @ Vector((-.02, .100, .118))
        g.thumb((at.x, at.y, at.z), cloth)
        g.holds = hold.at.inverted() @ cap
        hold.fingers = g.fingers()
        KEPT["arm"] = (with_the(b, hold, "chest"), cap, g)
        print("SAY cap fingers", g.said, g.told, flush=True)
    return KEPT["arm"]


def wider(b, s, more=0.0):
    """That hand as the walk has it, carried further out."""
    def arm(now, t):
        hold = b.hand_of(s, now)
        k = 1 if s == L else -1
        return hold.but(at=Matrix.Translation(P(k * (WIDER + more), 0, .004)) @ hold.at)
    return arm


def capped(a):
    hold, _, g = under_arm(a)
    a.arms[R] = lambda now, t: hold
    a.holds(CAP, R, g)
    return a


@clip("sarr")
def Walk(b):
    return Over(b, "Walk", "Walk", {s: wider(b, s) for s in (L, R)})


@clip("sarr")
def Walk_Cap(b):
    return capped(Over(b, "Walk_Cap", "Walk", {L: wider(b, L, .018)}))


@clip("sarr")
def Idle_Cap(b):
    return capped(Over(b, "Idle_Cap", "Idle", {}))


def _hanging(b, name):
    """Across to her left hand by its peak, up to the peg, on it, and let go."""
    a = Act(b, name, 3.2)
    arm, cap, g = under_arm(a)
    up, ahead = math.cos(LEANS), math.sin(LEANS)
    hung = mark(PEG, (0, -ahead, up), (0, -up, -ahead))
    # Her left hand has the peak from below and across, the thumb on its top.
    h = Grip(b, L)
    thin = .020
    x, y, p = .030, h.long + .030, h.thick + .020
    h.loosely(Index=(22, 30, 14), Middle=(26, 32, 16), Ring=(32, 36, 18), Little=(38, 38, 18))
    h.thumb((x, y - .010, p + thin))
    # The peak's middle, its top's way and the way across it, in the cap's own space.
    peak, top, across = Vector((.035, .036, .128)), Vector((0, .68, .73)).normalized(), Vector((1, 0, 0))
    spot = Vector((x, y, -(p + thin * .4)))
    # The right arm brings it round in front of her, where the left can have it.
    held = b.idle["Spine"] @ arm.at
    # Tipped on the way, so the left takes hold of it as it will hang it, with no wrist wrung.
    round_ = Matrix.Rotation(math.radians(20), 3, "Z") @ Matrix.Rotation(math.radians(-25), 3, "Y") @ Matrix.Rotation(math.radians(50), 3, "X") @ held.to_3x3()
    offer = rig.Hold(Matrix.Translation(P(-.10, .40, 1.22)) @ round_.to_4x4(), P(-.9, -.6, -.5), arm.fingers)
    cap = offer.at @ g.holds
    half = cap.to_quaternion().slerp(hung.to_quaternion(), .5).to_matrix().to_4x4()
    most = cap.to_quaternion().slerp(hung.to_quaternion(), .88).to_matrix().to_4x4()
    ready, lifted = Matrix.Translation(P(-.02, .42, 1.27)) @ half, Matrix.Translation(P(.0, .42, 1.43)) @ most

    # Across the peak a little askew, the thumb on its top: of all the ways there are, the one that suits
    # her wrist both as she takes it and as she hangs it.
    fingers = Matrix.Rotation(math.radians(40), 3, top) @ across
    x_ = fingers.cross(-top).normalized()
    turned = Matrix((x_, fingers, x_.cross(fingers))).transposed()
    hand_on_cap = Matrix.Translation(peak - turned @ spot) @ turned.to_4x4()
    h.holds = hand_on_cap.inverted()

    def left(where, pole):
        return rig.Hold(where @ hand_on_cap, P(*pole), h.fingers())
    a.took, a.hangs = .84, 1.82
    a.hand(R, 0, arm).hand(R, .08, arm).hand(R, a.took - .1, offer)
    a.hand(L, 0, a.start(L)).hand(L, .04, a.start(L))
    a.hand(L, .58, left(Matrix.Translation(P(.10, -.01, -.06)) @ cap, (.8, -.5, -.8))).hand(L, a.took, left(cap, (.7, -.4, -1)))
    a.hand(L, 1.20, left(ready, (.8, -.3, -1))).hand(L, 1.58, left(lifted, (.9, -.2, -.9))).hand(L, a.hangs, left(hung, (.9, -.1, -.9)))
    off = left(Matrix.Translation(P(.07, -.05, -.06)) @ hung, (.9, -.2, -.9))
    off.fingers = grip(b, L, "draped").fingers()
    a.hand(L, a.hangs + .1, left(hung, (.9, -.1, -.9))).hand(L, a.hangs + .38, off).hand(L, 2.85, a.start(L))
    a.hand(R, a.took + .05, offer).hand(R, a.took + .50, a.wrist(R, (-.30, .10, .95), (.15, .45, -.85), (.9, -.2, .1), (-.7, -1, 0), grip(b, R, "draped"))).hand(R, 1.75, a.start(R))
    a.head(.1).head(.55, nod=17, yaw=-6).head(.95, nod=8, yaw=-8).head(1.35, nod=0, yaw=0).head(1.75, nod=-3, yaw=0).head(2.2, nod=-3).head(2.9, nod=0)
    a.back(.1).back(.65, turn=-2, bend=5).back(1.2, turn=-2, bend=2).back(1.75, turn=-4, bend=2).back(2.2, turn=-3, bend=1).back(3.0, turn=0, bend=0)
    a.body(.6).body(1.75, ahead=.03, pitch=2).body(2.2, ahead=.025, pitch=2).body(3.0, ahead=0, pitch=0)
    a.hung = hung
    a.holds(CAP, R, g, until=a.took).holds(CAP, L, h, since=a.took + .001, until=a.hangs)
    a.stage.append((CAP, hung)) if name == "peg" else None
    a.stage.append(("box", (.6, .04, .1), (0, PEG[1] + .13, 1.45), (.6, .5, .4, 1)))
    return a


@clip("sarr")
def Cap_Hang(b):
    return _hanging(b, "Cap_Hang")


@clip("sarr")
def Cap_Take(b):
    """The other way about, a little quicker off the peg."""
    was = _hanging(b, "Cap_Take")
    a = Act(b, "Cap_Take", 2.9)
    share = was.length / a.length
    a.pose = lambda t, warn=None: was.pose(max(0, was.length - t * share), warn)
    for h in was.held:
        a.held.append(dict(h, since=(was.length - h["until"]) / share if h["until"] < 99 else -1, until=(was.length - h["since"]) / share if h["since"] > 0 else 1e9))
    a.stage = was.stage
    return a
