"""Compares two GLBs: the original rig's bones, skin, mesh, UVs and texture."""
import json, struct, sys, hashlib, math

COMP = {5120: ("b", 1), 5121: ("B", 1), 5122: ("h", 2), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def load(path):
    data = open(path, "rb").read()
    jlen = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + jlen])
    bin_ = data[20 + jlen + 8:]
    return doc, bin_


def accessor(doc, bin_, i):
    a = doc["accessors"][i]
    bv = doc["bufferViews"][a["bufferView"]]
    fmt, size = COMP[a["componentType"]]
    n = NCOMP[a["type"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", size * n)
    out = []
    for k in range(a["count"]):
        out.append(struct.unpack_from("<" + fmt * n, bin_, off + k * stride))
    return out


def joints(doc):
    skin = doc["skins"][0]
    return {doc["nodes"][j]["name"]: (k, doc["nodes"][j]) for k, j in enumerate(skin["joints"])}


def close(a, b, eps=1e-5):
    return all(abs(x - y) <= eps for x, y in zip(a, b))


def main(a_path, b_path):
    A, Ab = load(a_path)
    B, Bb = load(b_path)
    ja, jb = joints(A), joints(B)
    print("joints:", len(ja), "->", len(jb))
    ibm_a = accessor(A, Ab, A["skins"][0]["inverseBindMatrices"])
    ibm_b = accessor(B, Bb, B["skins"][0]["inverseBindMatrices"])
    worst_t = worst_r = worst_ibm = 0.0
    for name, (ka, na) in ja.items():
        if name not in jb:
            print("MISSING", name)
            continue
        kb, nb = jb[name]
        ta, tb = na.get("translation", [0, 0, 0]), nb.get("translation", [0, 0, 0])
        ra, rb = na.get("rotation", [0, 0, 0, 1]), nb.get("rotation", [0, 0, 0, 1])
        sa, sb = na.get("scale", [1, 1, 1]), nb.get("scale", [1, 1, 1])
        worst_t = max(worst_t, max(abs(x - y) for x, y in zip(ta, tb)))
        dot = abs(sum(x * y for x, y in zip(ra, rb)))
        worst_r = max(worst_r, math.degrees(2 * math.acos(min(1.0, dot))))
        worst_ibm = max(worst_ibm, max(abs(x - y) for x, y in zip(ibm_a[ka], ibm_b[kb])))
        if not close(sa, sb):
            print("scale differs", name, sa, sb)
        # parent
    print("original joints: worst translation diff %.2e (file units), rotation %.4f deg, inverse bind %.2e"
          % (worst_t, worst_r, worst_ibm))
    pa = {doc["nodes"][c]["name"]: doc["nodes"][i]["name"] for doc in (A,) for i, n in enumerate(doc["nodes"]) for c in n.get("children", [])}
    pb = {doc["nodes"][c]["name"]: doc["nodes"][i]["name"] for doc in (B,) for i, n in enumerate(doc["nodes"]) for c in n.get("children", [])}
    print("parents changed:", [n for n in ja if pa.get(n) != pb.get(n)])
    print("new joints:", [n for n in jb if n not in ja])
    # mesh
    for doc, bin_, tag in ((A, Ab, "orig"), (B, Bb, "new ")):
        for m in doc["meshes"]:
            for p in m["primitives"]:
                at = p["attributes"]
                print(tag, m.get("name"), "verts", doc["accessors"][at["POSITION"]]["count"],
                      "indices", doc["accessors"][p["indices"]]["count"], "attrs", sorted(at))
    # positions and UVs, matched as sets (export may reorder)
    def geo(doc, bin_):
        out = []
        for m in doc["meshes"]:
            for p in m["primitives"]:
                at = p["attributes"]
                pos = accessor(doc, bin_, at["POSITION"])
                uv = accessor(doc, bin_, at["TEXCOORD_0"]) if "TEXCOORD_0" in at else [(0, 0)] * len(pos)
                out += [tuple(round(x, 4) for x in pp + uu) for pp, uu in zip(pos, uv)]
        return sorted(out)
    ga, gb = geo(A, Ab), geo(B, Bb)
    same = sum(1 for x, y in zip(ga, gb) if x == y)
    print("position+UV tuples identical: %d / %d (orig %d, new %d)" % (same, len(ga), len(ga), len(gb)))
    for doc, bin_, tag in ((A, Ab, "orig"), (B, Bb, "new ")):
        for im in doc.get("images", []):
            bv = doc["bufferViews"][im["bufferView"]]
            raw = bin_[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
            print(tag, "image", im.get("mimeType"), len(raw), "bytes, md5", hashlib.md5(raw).hexdigest()[:12])
        print(tag, "animations", [a.get("name") for a in doc.get("animations", [])])


main(sys.argv[1], sys.argv[2])
