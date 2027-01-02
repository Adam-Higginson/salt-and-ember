"""Writes a rigged character out for the game, its skin's bones listed trunk first and fingers last:
the game can only hide a body under clothes by its first thirty. The way of it is Jo's."""
import json
import os
import struct

import bpy
import numpy as np


def export(rig, objs, path, order):
    bpy.ops.object.select_all(action="DESELECT")
    for o in [rig] + objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False, export_vertex_color="NONE",
                              export_image_format="AUTO", export_yup=True, export_morph=True, export_morph_normal=True, export_influence_nb=4,
                              export_def_bones=False)
    trunk_first(path, order)
    print("OUT", path, "%.1f MB" % (os.path.getsize(path) / 1e6))


def trunk_first(path, order):
    """Lists the skin's bones in our order: fingers last."""
    raw = bytearray(open(path, "rb").read())
    size = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + size])
    start = 20 + size + 8
    for number, skin in enumerate(doc.get("skins", [])):
        names = [doc["nodes"][j]["name"] for j in skin["joints"]]
        new = sorted(range(len(names)), key=lambda i: order.index(names[i]))
        where = np.argsort(new)
        skin["joints"] = [skin["joints"][i] for i in new]

        def view(k):
            a = doc["accessors"][k]
            v = doc["bufferViews"][a["bufferView"]]
            return a, start + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        a, at = view(skin["inverseBindMatrices"])
        m = np.frombuffer(bytes(raw[at:at + a["count"] * 64]), dtype=np.float32).reshape(-1, 16)
        raw[at:at + a["count"] * 64] = m[new].tobytes()
        for node in doc["nodes"]:
            if node.get("skin") != number or "mesh" not in node:
                continue
            for part in doc["meshes"][node["mesh"]]["primitives"]:
                a, at = view(part["attributes"]["JOINTS_0"])
                kind = {5121: np.uint8, 5123: np.uint16}[a["componentType"]]
                long = a["count"] * 4 * kind().itemsize
                old = np.frombuffer(bytes(raw[at:at + long]), dtype=kind)
                raw[at:at + long] = where[old].astype(kind).tobytes()
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    rest = bytes(raw[20 + size:])
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 20 + len(text) + len(rest)) + struct.pack("<I4s", len(text), b"JSON") + text + rest)
