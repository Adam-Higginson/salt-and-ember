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
import numpy as np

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
    A.close_neck(face, body)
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
    A.export(rig, every, "nell", order)
    for name in ("head_coat", "head_form", "ears_coat", "ears_form", "body_coat", "body_form", "scarf_form"):
        shutil.copyfile(os.path.join(A.PARTS, "otter_%s.png" % name), os.path.join(A.OUT, "%s.png" % name))


main()
