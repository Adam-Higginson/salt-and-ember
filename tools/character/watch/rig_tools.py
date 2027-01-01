"""Small things rig.py and face.py share."""
import bpy
import numpy as np


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def points_of(obj):
    p = np.empty(len(obj.data.vertices) * 3, np.float32)
    obj.data.vertices.foreach_get("co", p)
    return p.reshape(-1, 3).astype(float)


def place(obj, p):
    obj.data.vertices.foreach_set("co", p.astype(np.float32).ravel())
    obj.data.update()


def only(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def above_jaw(spec, p):
    """How far a point is above the line between the head and the neck."""
    line = np.array(spec["jaw_line"])
    return p[:, 2] - np.interp(p[:, 1], line[:, 0], line[:, 1])
