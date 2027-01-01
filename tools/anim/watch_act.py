"""One performance by one of the garrison: the tracks a clip is written in, what they hold and stand at, and
the pictures it is judged by before it goes near the game. watch_clips.py writes the clips; watch_rig.py
bends the body."""

import json
import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Vector

import watch_rig as rig
from watch_rig import BACK, BODY, FOOT, FPS, HEAD, Grip, Hold, P, Track

# A thing made with Y up, put where a mark's Y and Z say.
UPRIGHT = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
OTHER = {"Left": "Right", "Right": "Left"}


def facing(side, fingers, palm):
    """How a hand is turned for its fingers to point one way and its palm another, both (left, ahead, up)."""
    y = P(*fingers).normalized()
    z = P(*palm) * (1 if side == "Right" else -1)
    z = (z - y * z.dot(y)).normalized()
    return Matrix((y.cross(z), y, z)).transposed()


def mark(at, along, out):
    """Where a held thing is: its Y [along], its Z as near [out] as it goes."""
    y = P(*along).normalized()
    z = P(*out)
    z = (z - y * z.dot(y)).normalized()
    return Matrix.Translation(P(*at)) @ Matrix((y.cross(z), y, z)).transposed().to_4x4()


class Act:
    def __init__(self, body, name, length, loops=False, breaths=0, sways=0, deep=1.0):
        self.b, self.name, self.length, self.loops = body, name, length, loops
        self.breaths, self.sways, self.deep = breaths, sways, deep
        self.keys = {"body": [], "back": [], "head": [], "Left": [], "Right": [], "fLeft": [], "fRight": []}
        self.first = ("Left", "Right")
        self.extra, self.held, self.stage, self.carried = {}, [], [], None
        self.made = None

    # ------------------------------------------------------------ writing it
    def _key(self, track, t, said):
        self.keys[track].append((t, said))
        self.made = None
        return self

    def body(self, t, **said):
        return self._key("body", t, said)

    def back(self, t, **said):
        return self._key("back", t, said)

    def head(self, t, **said):
        return self._key("head", t, said)

    def feet(self, t, left=None, right=None):
        if left is not None:
            self._key("fLeft", t, left)
        if right is not None:
            self._key("fRight", t, right)
        return self

    def hand(self, side, t, hold):
        return self._key(side, t, {"hold": hold})

    def start(self, side):
        """The hand as it hangs when they stand."""
        return self.b.hangs[side]

    # ------------------------------------------------------------ hands
    def wrist(self, side, at, fingers, palm, pole, grip=None, goes=None, t=0.0):
        """A wrist at a place."""
        hold = Hold(Matrix.Translation(P(*at)) @ facing(side, fingers, palm).to_4x4(), P(*pole), self.fingers(side, grip))
        return self.stick(hold, goes, t) if goes else hold

    def palm(self, side, at, fingers, palm, pole, grip=None, goes=None, t=0.0, along=.8, off=0.0, free=0):
        """A palm laid on a place. [free] is how far round it may lie, if that is easier on the arm."""
        h = self.b.hand[side]
        turned = facing(side, fingers, palm)
        out = turned.col[2] * (1 if side == "Right" else -1)
        place = P(*at) - turned.col[1] * h["long"] * along - out * (h["thick"] + off)
        hold = Hold(Matrix.Translation(place) @ turned.to_4x4(), P(*pole), self.fingers(side, grip))
        if free:
            hold.free = (Matrix.Translation((0, h["long"] * along, 0)), "Z", free)
        return self.stick(hold, goes, t) if goes else hold

    def grasp(self, side, where, pole, grip, goes=None, t=0.0):
        """A hand closed on a thing whose mark is at [where]."""
        hold = Hold(where @ grip.holds.inverted(), P(*pole), grip.fingers())
        if goes:
            return self.stick(hold, goes, t)
        hold.mark = where
        return hold

    def suit(self, side, grip, among=None):
        """Turns a thin round thing about its own length in the fingers, to where the wrist is easiest over the
        whole clip: a spoon or a pen is picked up the way it is going to be used."""
        keys = [(t, k["hold"]) for t, k in self.keys[side] if hasattr(k["hold"], "mark")]
        was, best = grip.holds.copy(), None
        for degrees in among or range(-180, 180, 12):
            grip.holds = was @ Matrix.Rotation(math.radians(degrees), 4, "Y")
            worst = 0
            for t, hold in keys:
                hold.at = hold.mark @ grip.holds.inverted()
            self.made = None
            for t, hold in keys:
                warn = []
                self.pose(t, warn)
                worst = max([worst] + [w[1] + .35 * max(0, w[2] - 50) + w[3] * 300 for w in warn if w[0] == side])
            if best is None or worst < best[0]:
                best = (worst, degrees)
        grip.holds = was @ Matrix.Rotation(math.radians(best[1]), 4, "Y")
        for t, hold in keys:
            hold.at = hold.mark @ grip.holds.inverted()
        self.made = None
        # And the elbow up or down a little, where that spares the wrist.
        for t, hold in keys:
            now = self.pose(t)
            reach = (hold.at.translation - now[side + "Arm"] @ self.b.head[side + "Arm"]).normalized()
            pole, easiest = hold.pole.copy(), None
            for degrees in range(-50, 51, 10):
                hold.pole = Matrix.Rotation(math.radians(degrees), 3, reach) @ pole
                self.made = None
                warn = []
                self.pose(t, warn)
                strain = next(w[1] + .35 * max(0, w[2] - 50) for w in warn if w[0] == side) + abs(degrees) * .35
                if easiest is None or strain < easiest[0]:
                    easiest = (strain, hold.pole.copy())
            hold.pole = easiest[1]
        self.made = None
        print("SAY", self.b.who, self.name, "turned in the fingers", best[1], "strain", round(best[0]), flush=True)

    def ease(self, most=70):
        """Makes every key one an arm can do. Where a forearm would have to turn over too far, which tears the
        skin of a sleeve, or a wrist to fold, the elbow is swung about the line from shoulder to wrist, and a hold
        that can be had another way round ([Hold.free]) is turned. Neighbouring keys are kept near one another,
        or the elbow would flap."""
        for side in ("Left", "Right"):
            when, order = {}, []
            for t, k in sorted(self.keys[side], key=lambda q: q[0]):
                when.setdefault(id(k["hold"]), (k["hold"], []))[1].append(t)
                order.append(id(k["hold"]))
            cost, ways = {}, {}
            for name, (hold, times) in when.items():
                t, pole, at, free = times[0], hold.pole.copy(), hold.at.copy(), hold.free
                now, mine = self._strain(side, t)
                cost[name], ways[name] = {(0, 0): 0.0}, {(0, 0): (pole, at)}
                if hold.eased or hold is self.start(side) or (mine[2] < most and mine[1] < 62):
                    continue
                # Said in the space of what the hand goes with, as the pole is.
                away = now[side + "Hand"] @ self.b.head[side + "Hand"] - now[side + "Arm"] @ self.b.head[side + "Arm"]
                if hold.goes == "other":
                    away = self.frame_of("o" + OTHER[side], now).to_3x3().inverted() @ away
                elif hold.goes != "world":
                    away = now[rig.GOES[hold.goes]].to_3x3().inverted() @ away
                turns = [0] if free is None else range(-free[2], free[2] + 1, 15)
                for y in turns:
                    hold.at = at if free is None else at @ free[0] @ Matrix.Rotation(math.radians(y), 4, free[1]) @ free[0].inverted()
                    for d in range(-90, 91, 15):
                        hold.pole = Matrix.Rotation(math.radians(d), 3, away.normalized()) @ pole
                        there, w = self._strain(side, t)
                        elbow = there["Spine"].inverted() @ there[side + "ForeArm"] @ self.b.head[side + "ForeArm"]
                        inside = max(0, .185 - abs(elbow.x)) * 900 if elbow.y > -.16 else 0
                        ways[name][d, y] = (hold.pole.copy(), hold.at.copy())
                        cost[name][d, y] = ((max(0, w[2] - 60) / 5) ** 2 + (max(0, w[1] - 42) / 3.5) ** 2 + w[3] * 1500
                                            + abs(d) * .15 + abs(y) * .15 + inside)
                hold.pole, hold.at = pole, at
            best = {name: min(c, key=c.get) for name, c in cost.items()}
            pairs = [(a, b) for a, b in zip(order, order[1:]) if a != b]
            for _ in range(12):
                was = dict(best)
                for name, c in cost.items():
                    near = [best[b if a == name else a] for a, b in pairs if name in (a, b) and len(cost[b if a == name else a]) > 1]
                    best[name] = min(c, key=lambda v: c[v] + sum(abs(v[0] - n[0]) + abs(v[1] - n[1]) for n in near) * .35)
                if was == best:
                    break
            for name, (hold, times) in when.items():
                hold.pole, hold.at = ways[name][best[name]]
                hold.eased = True
                if len(cost[name]) > 1:
                    print("SAY", self.b.who, self.name, side, "at", " ".join(f"{t:.2f}" for t in times[:3]), "elbow and hand", best[name],
                          "strain", round(cost[name].get((0, 0), 0)), "to", round(cost[name][best[name]]), flush=True)
        self.made = None
        return self

    def _strain(self, side, t):
        self.made, warn = None, []
        now = self.pose(t, warn)
        return now, next(w for w in warn if w[0] == side)

    def fingers(self, side, grip):
        if isinstance(grip, Grip):
            return grip.fingers()
        return dict(self.b.still[side]) if grip is None else grip

    def stick(self, hold, goes, t=0.0):
        """The same hold, going with a part of them from where it is at a moment."""
        m = self.frame_of(goes, self.pose(t)).inverted()
        return hold.but(at=m @ hold.at, pole=m.to_3x3() @ hold.pole, goes=goes)

    def frame_of(self, goes, now):
        if goes in ("oLeft", "oRight"):
            h = self.b.hand[goes[1:]]
            return now[goes[1:] + "Hand"] @ Matrix.Translation(h["wrist"]) @ h["frame"].to_4x4()
        return now[rig.GOES[goes]]

    def by_the_other(self, side, hold, t=0.0):
        """A hold that goes with the other hand."""
        m = self.frame_of("o" + OTHER[side], self.pose(t)).inverted()
        return hold.but(at=m @ hold.at, pole=m.to_3x3() @ hold.pole, goes="other")

    # ------------------------------------------------------------ playing it
    def tracks(self):
        if self.made is None:
            usual = {"body": BODY, "back": BACK, "head": HEAD, "fLeft": FOOT, "fRight": FOOT,
                     "Left": {"hold": self.start("Left")}, "Right": {"hold": self.start("Right")}}
            self.made = {k: Track(sorted(v, key=lambda q: q[0]) or [(0, {})], usual[k], self.length, self.loops) for k, v in self.keys.items()}
        return self.made

    def said(self, t):
        tr = self.tracks()
        c = {k: dict(tr[k].at(t)) for k in ("body", "back", "head")}
        if self.breaths:
            deep = math.sin(2 * math.pi * self.breaths * t / self.length) * self.deep
            c["back"]["bend"] -= 1.1 * deep
            c["back"]["shrug"] += 1.3 * deep
            c["head"]["nod"] -= .5 * deep
        if self.sways:
            over = math.sin(2 * math.pi * self.sways * t / self.length)
            c["body"]["left"] += .005 * over
            c["body"]["roll"] += .5 * over
            c["back"]["side"] -= .7 * over
        c["feet"] = {"Left": tr["fLeft"].at(t), "Right": tr["fRight"].at(t)}
        c["hands"] = {s: (tr[s], t) for s in ("Left", "Right")}
        c["extra"] = {s: f(t) for s, f in self.extra.items()}
        c["first"] = self.first
        return c

    def pose(self, t, warn=None):
        return self.b.solve(self.said(t), warn)

    def frames(self, placed=False):
        """Every frame. With [placed], where the game will have put them, for the pictures."""
        if "pose" not in self.__dict__ and not hasattr(self, "arms"):
            self.ease()
        out, self.warned = [], []
        # The pictures and the clip are worked out in order, so each turn keeps the way it set off.
        self.b.ways = {}
        for i in range(round(self.length * FPS) + 1):
            warn = []
            now = self.pose(i / FPS, warn)
            if self.carried is not None and not placed:
                undo = self.carried(i / FPS / self.length).inverted()
                now = {n: undo @ m for n, m in now.items()}
            out.append(now)
            self.warned += [(i, *w) for w in warn]
        self.b.ways = None
        return out

    def strains(self):
        """The worst each wrist is asked for, and any reach that falls short."""
        out = []
        for side in ("Left", "Right"):
            mine = [w for w in self.warned if w[1] == side]
            bend, roll, short = (max(mine, key=lambda w, k=k: w[k]) for k in (2, 3, 4))
            text = f"{side[0]}: wrist {bend[2]:.0f}@{bend[0]} roll {roll[3]:.0f}@{roll[0]}"
            out.append(text + (f" SHORT {short[4] * 1000:.0f}mm@{short[0]}" if short[4] > .002 else ""))
        return "  ".join(out)

    def highest(self, now, left, ahead, near=.03, above=0.0, only=("Hips", "UpLeg", "Leg", "Spine02")):
        """How high their lap is at a place."""
        pick = np.isin(self.b.main, [i for n, i in self.b.col.items() if any(n.endswith(o) for o in only)])
        p = self.b.skin_at(now, pick)
        d = np.hypot(p[:, 0] - left, -p[:, 1] - ahead)
        q = p[(d < near) & (p[:, 2] > above)]
        return float(q[:, 2].max()) if len(q) else None

    def holds(self, thing, side, grip, since=-1.0, until=1e9, size=1.0, turned=None):
        """A thing in a hand, for the pictures and for the game's own seat."""
        self.held.append(dict(thing=thing, side=side, at=grip.holds.copy(), since=since, until=until, size=size, turned=turned or Matrix()))
        return self


def box_model(name, size, at, colour=(.5, .36, .24, 1)):
    me = bpy.data.meshes.new(name)
    x, y, z = (s / 2 for s in size)
    me.from_pydata([(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)], [],
                   [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.matrix_world = Matrix.Translation(P(*at))
    m = bpy.data.materials.new(name)
    m.diffuse_color = colour
    me.materials.append(m)
    return ob


def bring(path):
    """A model as one parent to move about."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    top = bpy.data.objects.new(os.path.basename(path), None)
    bpy.context.scene.collection.objects.link(top)
    for o in new:
        if o.parent is None:
            o.parent = top
    return top


def sheet(act, frames, out, times, views, size=300, paint=False):
    """Draws the clip: a row for each view, a picture for each moment. A view is (middle, half height, turn,
    pitch); the middle is a place (left, ahead, up) or a bone to stay with."""
    b = act.b
    scene = bpy.context.scene
    rig.write(b, act.name, frames, None)
    made, hands = [], []
    for thing in act.stage:
        if thing[0] == "box":
            made.append(box_model(*thing))
        else:
            top = bring(thing[0])
            top.matrix_world = thing[1] @ UPRIGHT.inverted()
            made += [top, *top.children_recursive]
    for h in act.held:
        top = bring(h["thing"])
        hands.append((top, h))
        made += [top, *top.children_recursive]
    shade = scene.display.shading
    scene.render.engine = "BLENDER_WORKBENCH"
    shade.light, shade.show_cavity = "STUDIO", True
    shade.color_type = "VERTEX" if paint else "TEXTURE"
    if paint:
        colour_fingers(b)
    scene.display.render_aa = "5"
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = size
    if scene.world is None:
        scene.world = bpy.data.worlds.new("w")
    scene.world.color = (.55, .55, .55)
    cam = scene.camera
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        scene.collection.objects.link(cam)
        scene.camera = cam
        cam.data.type, cam.data.clip_end = "ORTHO", 50
    whole = np.ones((len(views) * size, len(times) * size, 4), dtype=np.float32)
    for c, t in enumerate(times):
        f = min(len(frames) - 1, round(t * FPS))
        scene.frame_set(f)
        for top, h in hands:
            hand = b.hand[h["side"]]
            top.matrix_world = (frames[f][h["side"] + "Hand"] @ Matrix.Translation(hand["wrist"]) @ hand["frame"].to_4x4() @ h["at"]
                                @ h["turned"] @ Matrix.Scale(h["size"], 4) @ UPRIGHT.inverted())
            for o in (top, *top.children_recursive):
                o.hide_render = not h["since"] <= t <= h["until"]
        for r, (middle, half, turn, pitch) in enumerate(views):
            if isinstance(middle, str):
                at = b.head[middle]
                if middle.endswith("Hand"):
                    at = at + b.hand[middle[:-4]]["frame"] @ Vector((0, .09, 0))
                mid = frames[f][middle] @ at
            else:
                mid = P(*middle)
            a, e = math.radians(turn), math.radians(pitch)
            away = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
            cam.data.clip_start = .01
            # Close pictures start near the hand, so nothing stands in front of it.
            cam.location = mid + away * (.30 if half < .25 else 8)
            cam.rotation_euler = (-away).to_track_quat("-Z", "Y").to_euler()
            cam.data.ortho_scale = half * 2
            path = out + ".part.png"
            scene.render.filepath = path
            bpy.ops.render.render(write_still=True)
            img = bpy.data.images.load(path, check_existing=False)
            px = np.empty(size * size * 4, dtype=np.float32)
            img.pixels.foreach_get(px)
            bpy.data.images.remove(img)
            px = px.reshape(size, size, 4)
            px[:2], px[:, :2] = 1, 1
            row = len(views) - 1 - r
            whole[row * size:(row + 1) * size, c * size:(c + 1) * size] = px
    os.remove(out + ".part.png")
    img = bpy.data.images.new("sheet", len(times) * size, len(views) * size)
    img.pixels.foreach_set(whole.ravel())
    img.filepath_raw, img.file_format = out, "PNG"
    img.save()
    for o in made:
        bpy.data.objects.remove(o)
    b.rig.animation_data.action = None


def colour_fingers(b):
    """Each finger its own colour: thumb red, then yellow, green, blue and purple."""
    tints = {"Thumb": (.9, .15, .1, 1), "Index": (.95, .8, .1, 1), "Middle": (.15, .7, .2, 1), "Ring": (.1, .4, .95, 1), "Little": (.6, .15, .8, 1)}
    for ob in bpy.context.scene.objects:
        if ob.type != "MESH" or not ob.vertex_groups or "fingers" in ob.data.color_attributes:
            continue
        layer = ob.data.color_attributes.new("fingers", "BYTE_COLOR", "POINT")
        names = {g.index: g.name for g in ob.vertex_groups}
        for v, d in zip(ob.data.vertices, layer.data):
            top = max(v.groups, key=lambda g: g.weight, default=None)
            n = names[top.group] if top else ""
            d.color = next((c for f, c in tints.items() if f in n), (.72, .68, .62, 1))
        ob.data.color_attributes.active_color = layer


def seats(act, frames):
    """Where each held thing is, frame by frame, in the game's space: set against the game's own hand it
    gives the seat to hang it at."""
    out = []
    for h in act.held:
        hand = act.b.hand[h["side"]]
        rows = []
        for now in frames:
            m = UPRIGHT.inverted() @ now[h["side"] + "Hand"] @ Matrix.Translation(hand["wrist"]) @ hand["frame"].to_4x4() @ h["at"] @ h["turned"]
            rows.append([round(v, 5) for row in m[:3] for v in row])
        out.append(dict(thing=h["thing"], side=h["side"], since=h["since"], until=h["until"], size=h["size"], rows=rows))
    return out


def save_seats(path, clip, said):
    had = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as handle:
            had = json.load(handle)
    had[clip] = said
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(had, handle)
