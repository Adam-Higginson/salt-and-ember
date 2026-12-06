"""Writes a drive.py batch that draws a tousled mop of hair on a VRoid character.

    python tools/vroid/hair_mop.py OUT_BATCH.json NAME [--remove GROUP_ID ...] [--seed N]
        [--clumps N] [--fringe N] [--length M] [--lift M] [--width W]

The batch adds a hand-drawn group to the back hair, draws the clumps into it,
takes off the front hair and the back hair groups named by --remove (the
preset's own, from list_hair_nodes), then reviews, saves NAME.vroid and
exports NAME.vrm.

Strand points are in the head's own space, in metres, as VRoid's hair tools
give them: the crown is near (0, 0, 0), y is up, z is forward, the head about
0.1 across each way from its middle at (0, -0.105, -0.015). Each clump starts
on the scalp, runs down and round it, and flicks out and up at its tip.
"""
import argparse
import json
import math
import random

CENTRE = (0.0, -0.105, -0.015)
RADII = (0.098, 0.108, 0.115)


def on_scalp(azimuth, elevation, off):
    """The point [off] metres out from the scalp: azimuth round from the front, elevation up from level."""
    way = (math.sin(azimuth) * math.cos(elevation), math.sin(elevation), math.cos(azimuth) * math.cos(elevation))
    return [CENTRE[i] + way[i] * (RADII[i] + off) for i in range(3)]


def clump(rng, azimuth, elevation, length, lift, swirl, floor):
    """One clump's points, root first."""
    # VRoid (2.17) drops a point closer than about 26 mm to the one before it.
    points = []
    steps = max(4, int(length / 0.034) + 2)
    reach = length / 0.105
    for step in range(steps):
        along = step / (steps - 1)
        # Down the scalp, drifting round it; the last third leaves the scalp and turns up.
        tip = max(0.0, (along - 0.6) / 0.4)
        here = max(floor, elevation - reach * along)
        round_ = azimuth + swirl * along
        off = 0.012 + lift * tip * tip
        point = on_scalp(round_, here, off)
        point[1] += lift * 0.9 * tip * tip
        point = [round(c, 4) for c in point]
        if points and math.dist(points[-1], point) < 0.03:
            continue
        points.append(point)
    if len(points) < 2:
        points.append([round(c, 4) for c in on_scalp(azimuth + swirl, floor, 0.012 + lift)])
    return points


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("out")
    parser.add_argument("name")
    parser.add_argument("--remove", nargs="*", default=[])
    parser.add_argument("--seed", type=int, default=7)
    parser.add_argument("--clumps", type=int, default=46)
    parser.add_argument("--length", type=float, default=0.12)
    parser.add_argument("--lift", type=float, default=0.04)
    parser.add_argument("--width", type=float, default=0.09)
    parser.add_argument("--fringe", type=int, default=9)
    args = parser.parse_args()
    rng = random.Random(args.seed)

    group = {"$from": "nodes", "path": ["nodes", -1, "id"]}
    batch = [
        {"name": "edit_hair_structure", "as": "brush", "arguments": {"category": "HairBack", "action": "add_brush"}},
        {"name": "list_hair_nodes", "as": "nodes", "arguments": {"category": "HairBack"}},
    ]
    strands = []
    # Round the crown in rings, then a fringe across the brow.
    for index in range(args.clumps):
        ring = index % 3
        azimuth = (index / args.clumps) * math.tau * 3.0 + rng.uniform(-0.25, 0.25)
        elevation = math.radians((78.0, 55.0, 35.0)[ring] + rng.uniform(-8.0, 8.0))
        front = math.cos(azimuth) > 0.5
        # Over the face the hair stops on the forehead (the brow is about 25 degrees below level); elsewhere it reaches the ears and nape.
        floor = math.radians(8.0 if front else -28.0)
        length = args.length * rng.uniform(0.7, 1.25) * (0.75 if front else 1.0)
        strands.append(clump(rng, azimuth, elevation, length, args.lift * rng.uniform(0.4, 1.5),
                             rng.uniform(-0.5, 0.5), floor))
    # A fringe: clumps from the top of the head forward and down to the brow, flicking sideways.
    for index in range(args.fringe):
        azimuth = -0.95 + 1.9 * (index + 0.5) / args.fringe + rng.uniform(-0.08, 0.08)
        strands.append(clump(rng, azimuth, math.radians(rng.uniform(58.0, 68.0)), rng.uniform(0.13, 0.16),
                             rng.uniform(0.008, 0.02), rng.choice((-1.0, 1.0)) * rng.uniform(0.2, 0.5),
                             math.radians(rng.uniform(-14.0, -2.0))))
    for points in strands:
        batch.append({"name": "draw_hair_strand", "arguments": {
            "category": "HairBack", "group_id": group, "points": points,
            "width": round(min(0.1, args.width * rng.uniform(0.8, 1.2)), 3), "thickness": 0.035}})
    batch.append({"name": "apply_hair_preset", "as": "nofront", "arguments": {"preset_id": "hair/HairFront/none"}})
    for old in args.remove:
        batch.append({"name": "edit_hair_structure", "arguments": {
            "category": "HairBack", "action": "remove", "node_id": old}})
    batch += [
        {"name": "capture_review", "as": "review", "arguments": {"label": args.name, "size": 768}},
        {"name": "save_as", "arguments": {"filename": args.name + ".vroid"}},
        {"name": "export_vrm", "as": "export", "arguments": {
            "filename": args.name + ".vrm", "version": 1, "title": args.name, "author": "salt-and-ember"}},
    ]
    with open(args.out, "w", encoding="utf-8") as handle:
        json.dump(batch, handle, indent=1)
    print("wrote", args.out, len(strands), "clumps")


if __name__ == "__main__":
    main()
