"""Puts otter Nell together on human Nell's skeleton, with bones of their own for
her ears and the loose ends of her scarf. Her clothes are human Nell's, unchanged.

    blender -b --factory-startup -P together.py -- PARTS_FOLDER OUT_FOLDER"""
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "nell")]
import bmesh
import bpy
import math

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import head as H
import assemble as A
import scarf as S
import trim as T
from cloth import join
from shapes import only, points_of, smooth


def more_bones(rig, order):
    """Ears and scarf ends hang off her head, after every bone the clips know."""
    only(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    edit = rig.data.edit_bones

    def add(name, parent, head, tail):
        bone = edit.new(name)
        bone.head, bone.tail = tuple(H.world(np.array(head))), tuple(H.world(np.array(tail)))
        bone.parent = edit[parent]
        order.append(name)
    for side, s in (("Left", 1), ("Right", -1)):
        root = T.EAR * [s, 1, 1]
        add(side + "Ear", "Head", root - [s * 14, 0, 2], root + [s * 8, 0, 4])
    for which in range(len(S.TAILS)):
        parent = "Head"
        for j in range(S.JOINTS):
            t = j / (S.JOINTS - 1)
            here = S.tail(np.array(t), np.array(0.0), which)
            there = S.tail(np.array(min(t + 0.3, 1.0)), np.array(0.0), which) if j < S.JOINTS - 1 else here + [0, 0, -8]
            add("Scarf_%d_%d" % (which, j), parent, here, there)
            parent = "Scarf_%d_%d" % (which, j)
    bpy.ops.object.mode_set(mode="OBJECT")


def pin(obj, rig, shares):
    """Hangs a piece on bones by name: shares(points in millimetres) gives each its pull."""
    pull = shares(H.local(points_of(obj).astype(np.float64)))
    obj.vertex_groups.clear()
    for name, amount in pull.items():
        group = obj.vertex_groups.new(name=name)
        for v in np.nonzero(amount > 0.003)[0]:
            group.add([int(v)], float(amount[v]), "REPLACE")
    obj.parent = rig
    obj.modifiers.new("Armature", "ARMATURE").object = rig


def ease(top, rounds=14):
    """Shares the pull of the arm out over the shoulder and collarbone, so the wool bends
    there in a curve and doesn't fold on itself."""
    points = points_of(top).astype(np.float64)
    names = [g.name for g in top.vertex_groups]
    pull = np.zeros((len(points), len(names)))
    for v in top.data.vertices:
        for g in v.groups:
            pull[v.index, g.group] = g.weight
    edge = np.empty(len(top.data.edges) * 2, dtype=np.int64)
    top.data.edges.foreach_get("vertices", edge)
    a, b = edge.reshape(-1, 2).T
    count = np.bincount(np.r_[a, b], minlength=len(points))[:, None]
    here = (smooth(0.05, 0.09, np.abs(points[:, 0])) * smooth(0.40, 0.33, np.abs(points[:, 0])) * smooth(0.98, 1.06, points[:, 2]))[:, None]
    for _ in range(rounds):
        near = np.zeros_like(pull)
        np.add.at(near, a, pull[b])
        np.add.at(near, b, pull[a])
        pull = pull + (near / np.maximum(count, 1) - pull) * 0.7 * here
    # The game follows four bones a point.
    order = np.sort(pull, axis=1)[:, -4][:, None] if pull.shape[1] > 4 else 0
    pull = np.where(pull >= order, pull, 0)
    pull = pull / np.maximum(pull.sum(1, keepdims=True), 1e-9)
    for g, name in enumerate(names):
        group = top.vertex_groups[name]
        group.remove(list(range(len(points))))
        for v in np.nonzero(pull[:, g] > 0.002)[0]:
            group.add([int(v)], float(pull[v, g]), "REPLACE")


def close_neck(face, body):
    """Lays the foot of the head's neck onto her chest, easing the whole neck to it so it never
    turns in, and sinks the rim of her chest inside. The neck's fur hangs over the join."""
    tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    middle = np.array([0, 0.012])
    p = points_of(face).astype(np.float64)
    up = p[:, 2] - p[:, 2].min()
    out = p[:, :2] - middle
    far = np.linalg.norm(out, axis=1)
    round_ = np.arctan2(out[:, 0], -out[:, 1])
    at, by = [], []
    for i in np.nonzero(up < 0.0015)[0]:
        way = Vector((*(out[i] / far[i]), 0))
        hit = tree.ray_cast(Vector((*middle, p[i, 2])) + way * 0.2, -way, 0.2)
        if hit[0] is not None:
            at.append(round_[i])
            by.append(math.hypot(hit[0].x - middle[0], hit[0].y - middle[1]) + 0.0006 - far[i])
    assert len(at) > 20, "the neck has no chest to land on"
    sort = np.argsort(at)
    move = np.interp(round_, np.array(at)[sort], np.array(by)[sort], period=2 * math.pi) * smooth(0.040, 0.0, up)
    print("OUT neck moved %.1f to %.1f mm at its foot" % (min(by) * 1000, max(by) * 1000))
    push = np.zeros_like(p)
    push[:, :2] = out / np.maximum(far, 1e-6)[:, None] * move[:, None]
    for key in face.data.shape_keys.key_blocks:
        co = np.empty(p.size, dtype=np.float32)
        key.data.foreach_get("co", co)
        key.data.foreach_set("co", (co.reshape(-1, 3) + push).astype(np.float32).ravel())
    face.data.vertices.foreach_set("co", (p + push).astype(np.float32).ravel())
    c = points_of(body).astype(np.float64)
    c[:, :2] -= (c[:, :2] - middle) * (0.12 * smooth(1.270, 1.279, c[:, 2]))[:, None]
    body.data.vertices.foreach_set("co", c.astype(np.float32).ravel())


def one_light(face, body):
    """Turns the light on the top of her chest slowly from the way her neck faces to its own.
    The slope changes sharply there, and any lamp would pick the join out."""
    p, q = points_of(face).astype(np.float64), points_of(body).astype(np.float64)
    turned = np.empty(len(p) * 3, dtype=np.float32)
    face.data.vertex_normals.foreach_get("vector", turned)
    ring = p[:, 2] < p[:, 2].min() + 0.012
    ring &= p[:, 2] > p[:, 2].min() + 0.003
    n = turned.reshape(-1, 3)[ring]
    round_ = np.arctan2(p[ring, 0], -(p[ring, 1] - 0.012))
    sort = np.argsort(round_)
    at = np.arctan2(q[:, 0], -(q[:, 1] - 0.012))
    neck = np.stack([np.interp(at, round_[sort], n[sort, i], period=2 * math.pi) for i in range(3)], -1)
    own = np.empty(len(q) * 3, dtype=np.float32)
    body.data.vertex_normals.foreach_get("vector", own)
    own = own.reshape(-1, 3)
    t = (smooth(1.180, 1.268, q[:, 2]) * smooth(0.120, 0.080, np.abs(q[:, 0])))[:, None]
    made = own * (1 - t) + neck * t
    made /= np.maximum(np.linalg.norm(made, axis=1, keepdims=True), 1e-6)
    body.data.normals_split_custom_set_from_vertices(made.tolist())


def by_ear(p):
    out = smooth(69, 78, np.abs(p[:, 0]))
    return {"Head": 1 - out, "LeftEar": out * (p[:, 0] > 0), "RightEar": out * (p[:, 0] < 0)}


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(A.OUT, exist_ok=True)
    rig, order = A.skeleton()
    more_bones(rig, order)
    got = {}
    for part in ("head", "trim", "scarf", "limbs", "dress"):
        with bpy.data.libraries.load(os.path.join(A.PARTS, part + ".blend")) as (there, here):
            here.objects = there.objects
        for o in here.objects:
            if o and o.type == "MESH":
                bpy.context.scene.collection.objects.link(o)
                got[part if part == "dress" else o.name] = o
    face, body, scarf = got["Face"], got["Body"], got["Scarf"]
    eyes = join([got["LeftEye"], got["RightEye"]], "Eyes")
    bpy.context.view_layer.update()
    close_neck(face, body)
    for obj, kind in ((face, "face"), (eyes, "eyes"), (body, "body")):
        A.hang(obj, rig, order, kind)
    top = got["dress"]
    A.hang(top, rig, order, "top")
    ease(top)
    A.export(rig, [top], "cardigan", order)
    pin(got["Ears"], rig, by_ear)
    pin(got["Hoops"], rig, lambda p: {"LeftEar": (p[:, 0] > 0).astype(float), "RightEar": (p[:, 0] < 0).astype(float)})
    pin(got["Whiskers"], rig, lambda p: {"Head": np.ones(len(p))})
    scarf.parent = rig
    scarf.modifiers.new("Armature", "ARMATURE").object = rig
    every = [face, eyes, body, got["Ears"], got["Hoops"], got["Whiskers"], scarf]
    for o in every:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        many = [f for f in bm.faces if len(f.verts) > 4]
        if many:
            bmesh.ops.triangulate(bm, faces=many)
            bm.to_mesh(o.data)
        bm.free()
    one_light(face, body)
    A.export(rig, every, "nell", order)
    for name in ("head_coat", "head_form", "ears_coat", "ears_form", "body_coat", "body_form", "scarf_form"):
        shutil.copyfile(os.path.join(A.PARTS, "otter_%s.png" % name), os.path.join(A.OUT, "%s.png" % name))


main()
