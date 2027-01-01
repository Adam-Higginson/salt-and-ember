"""Check that the Great Mooring's map fits together and fits inside the island.

    py tools/mooring/map.py            # check; exit 1 if anything is wrong
    py tools/mooring/map.py --draw DIR # also draw plan.svg and side.svg
    py tools/mooring/map.py --write    # also write map_data.gd, which the rooms are built from

The numbers are in map.json. ground.csv is the lowest ground in each 2 m square.
"""
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).parent
MADE = HERE.parents[1] / "scripts" / "great_mooring" / "map_data.gd"
STEP = 0.5


def load():
    data = json.loads((HERE / "map.json").read_text(encoding="utf8"))
    rows = [line for line in (HERE / "ground.csv").read_text().splitlines() if line[0] != "#"]
    return data, [[float(v) for v in row.split(",")] for row in rows]


def ground(grid, x, z):
    return grid[int((z + 20) // 2)][int((x + 90) // 2)]


def inside(space, x, z, grow=0.0):
    if "disc" in space:
        cx, cz, r = space["disc"]
        return math.hypot(x - cx, z - cz) <= r + grow
    cx, cz, hx, hz = space["box"]
    a = math.radians(space["yaw"])
    dx, dz = x - cx, z - cz
    u, v = dx * math.cos(a) - dz * math.sin(a), dx * math.sin(a) + dz * math.cos(a)
    return abs(u) <= hx + grow and abs(v) <= hz + grow


def top_at(space, x, z):
    if "dome" not in space:
        return space["top"]
    cx, cz, r = space["disc"]
    t = min(1.0, math.hypot(x - cx, z - cz) / r)
    return space["top"] + (space["dome"] - space["top"]) * (1 - t * t)


def points(space):
    if "disc" in space:
        cx, cz, reach = space["disc"]
    else:
        cx, cz, hx, hz = space["box"]
        reach = math.hypot(hx, hz)
    n = int(reach / STEP) + 1
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            x, z = cx + i * STEP, cz + j * STEP
            if inside(space, x, z):
                yield x, z


def walked(space):
    """The heights a person can stand at in this space."""
    low = space.get("low", space.get("walk", space["floor"]))
    levels = [space.get("walk", space["floor"]), low, space.get("ledge", low)]
    if "floor_to" in space:
        return [(space["floor"], space["floor_to"])]
    return [(level, level) for level in levels]


def wheel_distance(wheel, p):
    ax, ay, az = wheel["axle"]
    a = math.radians(wheel["yaw"])
    dx, dy, dz = p[0] - ax, p[1] - ay, p[2] - az
    along = dx * math.sin(a) + dz * math.cos(a)
    out = math.hypot(dx * math.cos(a) - dz * math.sin(a), dy)
    return math.hypot(max(0, abs(along) - wheel["half"]), max(0, out - wheel["radius"]))


def check(data, grid):
    faults, notes = [], []
    spaces = {s["id"]: s for s in data["spaces"]}
    joined = {frozenset(j[:2]) for j in data["joins"]}
    # Inside the rock, with a metre to spare over every roof.
    for s in data["spaces"]:
        sky = s.get("skylight")
        spare, at = min((ground(grid, x, z) - top_at(s, x, z), (x, z)) for x, z in points(s)
                        if not sky or math.hypot(x - sky[0], z - sky[1]) > sky[2])
        if sky and ground(grid, sky[0], sky[1]) > s.get("dome", s["top"]):
            faults.append(f"{s['name']} has a skylight where the hill has no crack")
        notes.append(f"{s['name']:20} floor {s.get('walk', s['floor']):6.1f}  rock over the roof {spare:5.1f} m")
        if spare < data["cover"] and not s.get("open"):
            faults.append(f"{s['name']} comes within {spare:.1f} m of the surface at x {at[0]:.0f}, z {at[1]:.0f}")
    # Two spaces may share only the ground at their own join.
    names = list(spaces)
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            one, two = spaces[a], spaces[b]
            shared = [(x, z) for x, z in points(one) if inside(two, x, z)
                      and one["floor"] < top_at(two, x, z) - 0.01 and two["floor"] < top_at(one, x, z) - 0.01]
            if not shared:
                continue
            if frozenset((a, b)) not in joined:
                faults.append(f"{one['name']} runs into {two['name']} near x {shared[0][0]:.0f}, z {shared[0][1]:.0f}")
            elif len(shared) * STEP * STEP > 14:
                faults.append(f"{one['name']} and {two['name']} overlap by {len(shared) * STEP * STEP:.0f} m2 at their join")
    # A join is a place both spaces reach, at a height both can stand on.
    for a, b, (x, z), y in data["joins"]:
        for s in (spaces[a], spaces[b]):
            if not inside(s, x, z, 0.75):
                faults.append(f"The join {a} to {b} doesn't reach {s['name']}")
            lift = s["id"] == "hoist"
            if not lift and not any(lo - 0.3 <= y <= hi + 0.3 for lo, hi in walked(s)):
                faults.append(f"The join {a} to {b} is at {y}, which isn't a floor of {s['name']}")
    # Everything can be reached from the fall.
    seen, todo = {"mouth"}, ["mouth"]
    links = [j[:2] for j in data["joins"]] + [["hall", "well"], ["swallow", "shaft"]]
    while todo:
        here = todo.pop()
        for pair in links:
            if here in pair:
                other = pair[0] if pair[1] == here else pair[1]
                if other not in seen:
                    seen.add(other)
                    todo.append(other)
    faults += [f"{spaces[n]['name']} can't be reached" for n in names if n not in seen]
    # The chain runs straight from the summit to the hole in the chamber roof.
    chain = data["chain"]
    a, b = chain["from"], chain["to"]
    crossed, nearest = set(), 99.0
    for i in range(401):
        t = i / 400
        p = [a[k] + (b[k] - a[k]) * t for k in range(3)]
        nearest = min(nearest, wheel_distance(data["wheel"], p))
        for s in data["spaces"]:
            if inside(s, p[0], p[2], chain["gap"]) and s["floor"] - chain["gap"] < p[1] < top_at(s, p[0], p[2]) + chain["gap"]:
                crossed.add(s["id"])
    for n in crossed - set(chain["may_cross"]):
        faults.append(f"The chain comes too close to {spaces[n]['name']}")
    for n in set(chain["may_cross"]) - crossed:
        faults.append(f"The chain misses {spaces[n]['name']}")
    if nearest < data["wheel"]["gap"]:
        faults.append(f"The chain passes {nearest:.1f} m from the wheel")
    notes.append(f"The chain clears the wheel by {nearest:.1f} m")
    # Water only ever runs downhill.
    for (n1, p1), (n2, p2) in zip(data["water"], data["water"][1:]):
        if p2[1] > p1[1] + 0.01:
            faults.append(f"The water climbs from {n1} to {n2}")
    return faults, notes


def draw(data, grid, folder):
    k = 9
    tints = ["#e9b44c", "#c98a3c", "#8a9a5b", "#5f86a0", "#6d6a9c", "#4b7f86", "#845c74", "#8f6f8f", "#b2574a"]
    def tint(s):
        digit = s["name"][0]
        return tints[int(digit) - 1] if digit.isdigit() else "#d9d2c0"
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {120*k} {105*k}" font-family="sans-serif" font-size="13">',
           '<rect width="100%" height="100%" fill="#1d3a52"/>']
    X, Z = (lambda x: (x + 65) * k), (lambda z: (z - 22) * k)
    for z in range(22, 126, 2):
        for x in range(-64, 54, 2):
            g = ground(grid, x, z)
            if g > 0:
                v = 60 + int(min(g, 40) // 4) * 9
                out.append(f'<rect x="{X(x):.0f}" y="{Z(z):.0f}" width="{2*k+1}" height="{2*k+1}" fill="rgb({v},{v},{int(v*.85)})"/>')
    for s in sorted(data["spaces"], key=lambda s: s["floor"]):
        style = f'fill="{tint(s)}" fill-opacity=".72" stroke="#14202b" stroke-width="2"'
        if "disc" in s:
            cx, cz, r = s["disc"]
            out.append(f'<circle cx="{X(cx)}" cy="{Z(cz)}" r="{r*k}" {style}/>')
        else:
            cx, cz, hx, hz = s["box"]
            out.append(f'<rect x="{X(cx-hx)}" y="{Z(cz-hz)}" width="{2*hx*k}" height="{2*hz*k}" transform="rotate({-s["yaw"]} {X(cx)} {Z(cz)})" {style}/>')
    a, b = data["chain"]["from"], data["chain"]["to"]
    out.append(f'<line x1="{X(a[0])}" y1="{Z(a[2])}" x2="{X(b[0])}" y2="{Z(b[2])}" stroke="#2b1a14" stroke-width="7" stroke-dasharray="12 5"/>')
    out.append(f'<text x="{X(a[0])+8}" y="{Z(a[2])}" fill="#2b1a14">summit</text>')
    route = " ".join(f"{X(p[0]):.0f},{Z(p[2]):.0f}" for _, p in data["water"])
    out.append(f'<polyline points="{route}" fill="none" stroke="#7fd8ff" stroke-width="3" stroke-opacity=".8"/>')
    for s in data["spaces"]:
        if s["name"][0].isdigit():
            c = s.get("disc") or s["box"]
            dz = 5 if s["id"] == "well" else -9 if s["id"] == "hall" else 0
            out.append(f'<text x="{X(c[0])}" y="{Z(c[1]+dz)}" text-anchor="middle" fill="#fff" stroke="#14202b" stroke-width="3" paint-order="stroke">{s["name"]} ({s.get("walk", s["floor"]):g} m)</text>')
    (folder / "plan.svg").write_text("\n".join(out + ["</svg>"]), encoding="utf8")
    # Side view from the south, looking north: west is on the left, as in the plan.
    Y = lambda y: (44 - y) * k
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {120*k} {62*k}" font-family="sans-serif" font-size="13">',
           '<rect width="100%" height="100%" fill="#a9c4d4"/>', f'<rect y="{Y(0)}" width="100%" height="100%" fill="#1d3a52"/>']
    skin = " ".join(f"{X(x)},{Y(ground(grid, x, 83)):.0f}" for x in range(-64, 54, 2))
    out.append(f'<polygon points="{X(-64)},{Y(-18)} {skin} {X(52)},{Y(-18)}" fill="#6f6a58"/>')
    for s in sorted(data["spaces"], key=lambda s: -(s.get("disc") or s["box"])[1]):
        if "disc" in s:
            cx, _, half = s["disc"]
        else:
            cx, _, hx, hz = s["box"]
            a_ = math.radians(s["yaw"])
            half = hx * abs(math.cos(a_)) + hz * abs(math.sin(a_))
        roof = s.get("dome", s["top"])
        out.append(f'<rect x="{X(cx-half)}" y="{Y(roof)}" width="{2*half*k}" height="{(roof-s["floor"])*k}" fill="{tint(s)}" fill-opacity=".6" stroke="#14202b" stroke-width="2"/>')
    out.append(f'<line x1="{X(a[0])}" y1="{Y(a[1])}" x2="{X(b[0])}" y2="{Y(b[1])}" stroke="#2b1a14" stroke-width="7" stroke-dasharray="12 5"/>')
    for s in data["spaces"]:
        if s["name"][0].isdigit():
            c = s.get("disc") or s["box"]
            out.append(f'<text x="{X(c[0])}" y="{Y(s.get("walk", s["floor"]))-6}" text-anchor="middle" fill="#fff" stroke="#14202b" stroke-width="3" paint-order="stroke">{s["name"]}</text>')
    (folder / "side.svg").write_text("\n".join(out + ["</svg>"]), encoding="utf8")


def script(data):
    """The same numbers as GDScript, so the rooms can't drift away from the map."""
    out = ["extends RefCounted", "## Made by tools/mooring/map.py --write from map.json. Don't edit it by hand.", "##",
           "## A room is its centre (x, z), half its width and depth, its turn in degrees, the",
           "## height people walk at, its lowest ground and its roof, all in island metres.", "",
           "const ROOMS: Dictionary[String, Array] = {"]
    for s in data["spaces"]:
        x, z, hx, hz = s["box"] if "box" in s else [s["disc"][0], s["disc"][1], s["disc"][2], s["disc"][2]]
        row = [x, z, hx, hz, s.get("yaw", 0), s.get("walk", s["floor"]), s["floor"], s["top"]]
        out.append(f'\t"{s["id"]}": [{", ".join(str(float(v)) for v in row)}],')
    out += ["}", "const JOINS: Dictionary[String, Vector3] = {"]
    for a, b, (x, z), y in data["joins"]:
        out.append(f'\t"{a}/{b}": Vector3({float(x)}, {float(y)}, {float(z)}),')
    c, w = data["chain"], data["wheel"]
    out += ["}", f'const CHAIN_TOP: Vector3 = Vector3({", ".join(map(str, c["from"]))})',
            f'const CHAIN_END: Vector3 = Vector3({", ".join(map(str, c["to"]))})',
            f'const AXLE: Vector3 = Vector3({", ".join(map(str, w["axle"]))})',
            f'const WHEEL_YAW: float = {w["yaw"]}', ""]
    return "\n".join(out)


def main():
    data, grid = load()
    faults, notes = check(data, grid)
    if "--write" in sys.argv:
        MADE.write_text(script(data), encoding="utf8", newline="\n")
    elif not MADE.exists() or MADE.read_text(encoding="utf8") != script(data):
        faults.append("map_data.gd is out of date: run this again with --write")
    print("\n".join(notes))
    if "--draw" in sys.argv:
        draw(data, grid, Path(sys.argv[sys.argv.index("--draw") + 1]))
    print("\n".join("WRONG: " + f for f in faults) or "The map fits.")
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main())
