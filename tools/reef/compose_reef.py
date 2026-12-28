"""Lays out the reef (#1143) on the real bed, the way reefs grow, and writes reef_garden.tscn.

	py tools/reef/compose_reef.py GROUND.f32

GROUND.f32 is what tools/terrain/reef/reef_shape.py wrote. Change the layout here and run it again: the
scene is only ever written by this.

What it keeps to, from real reefs:
- Coral grows on rock, never on loose sand, so every head stands on something.
- From the shore out: seagrass and bare sand (the lagoon), scattered coral heads each in its ring of
  bare sand (what lives in the coral grazes the grass near it), the crowded crest, then ridges running
  straight down the slope with sand channels between them, then the wall and the drop.
- What grows depends on the light. Tables and antlers crowd the bright crest; round heads and tubes take
  over down the slope; fans hang on walls, across the current; at the bottom there's hardly anything.
"""
import math
import sys

import numpy as np

OUT = "scenes/prototype/intro/reef_garden.tscn"
ground = np.fromfile(sys.argv[1], dtype=np.float32).reshape(768, 512)


def bed(x, z):
    u, v = (x + 128) * 2, (z + 128) * 2
    i, j = int(u), int(v)
    a, b = u - i, v - j
    g = ground
    return float((g[j, i] * (1 - a) + g[j, i + 1] * a) * (1 - b)
                 + (g[j + 1, i] * (1 - a) + g[j + 1, i + 1] * a) * b)


nodes, subs = [], []
names = {}
TALL = {"rock_lump_a": 1.5, "rock_lump_b": 1.9, "rock_lump_c": 1.1, "rock_spire": 7.0, "rock_shelf": 3.3,
        "rock_arch": 7.05, "pillar_broken": 3.0}


def named(base):
    names[base] = names.get(base, 0) + 1
    return base + (str(names[base]) if names[base] > 1 else "")


def group(name, note):
    nodes.append(f'[node name="{name}" type="Node3D" parent="."]\neditor_description = "{note}"\n')
    group.now = name


def piece(model, x, z, turn=0.0, size=1.0, sink=0.0, y=None, lean=(0, 0), script="2_piece", more=""):
    """turn is in degrees: 0 looks along +z, 90 along +x."""
    y = bed(x, z) - sink if y is None else y
    # Nothing new breaks the water: the island must look from the shore as it always did.
    y = min(y, -1.25 - TALL.get(model, 0.0) * size)
    name = named("".join(w.title() for w in model.split("_")))
    if dug(x, z):
        return
    nodes.append(f'[node name="{name}" type="Node3D" parent="{group.now}"]\n'
                 f'position = Vector3({x:.2f}, {y:.2f}, {z:.2f})\n'
                 f'rotation = Vector3({math.radians(lean[0]):.3f}, {math.radians(turn):.3f}, '
                 f'{math.radians(lean[1]):.3f})\n'
                 f'scale = Vector3({size}, {size}, {size})\n'
                 f'script = ExtResource("{script}")\npiece = "{model}"\n{more}')


def dug(x, z):
    """Whether the Dark Cut has taken the ground there. Everything else keeps its place."""
    return group.now != "TheDarkCut" and (-69.5 < z < -51.5 and 11 < x < 38.5 or -60.5 < z < -53.5 and 2.5 < x < 12)


def lantern(x, z, turn=0.0, size=1.0, y=None, lean=(0, 0), ember=.16, power=5.0, more=""):
    piece("stone_lantern", x, z, turn, size, 0.05, y, lean, "4_lantern", f"in_the_way = false\nember = {ember}\npower = {power}\n" + more)


count_seed = [0]
dice = np.random.default_rng(1143)

# What grows where: (no deeper than, what, how thickly, sizes).
ZONES = [(-5.2, "coral_table coral_antler coral_antler coral_ruffle coral_brain coral_shelf anemone", 1.0, (.55, 1.35)),
         (-9.5, "coral_brain coral_ruffle coral_tubes coral_antler coral_shelf coral_fan", .85, (.55, 1.35)),
         (-14, "coral_fan coral_tubes coral_brain coral_ruffle", .6, (.55, 1.3)),
         (-99, "coral_fan coral_tubes", .3, (.6, 1.4))]


def grows(depth):
    return next(z for z in ZONES if depth > z[0])


def growth(name, x, z, across, thick=1.0, top=None):
    """Coral on whatever rock is there, by how deep it is."""
    _, what, share, sizes = grows(bed(x, z) if top is None else top)
    many = max(int(across[0] * across[1] * math.pi * 2.6 * share * thick), 3)
    patch(name, what, round(x, 2), round(z, 2), many, across, sizes, max(many // 7, 2), rocks=True,
          steep=.2, highest=-.9)


def head(x, z, size=1.0, thick=1.0):
    """A coral head by itself: two or three rocks grown together, coral over all of it, bare sand round."""
    for i in range(3 if size > 1.1 else 2):
        a, r = dice.uniform(0, math.tau), 0 if i == 0 else size * 1.1
        piece("rock_lump_" + "abc"[int(dice.integers(3))], x + r * math.cos(a), z + r * math.sin(a),
              float(dice.uniform(0, 360)), round(float(size * (1 if i == 0 else dice.uniform(.5, .8))), 2),
              .25 * size)
    growth("Head", x, z, (round(1.7 * size, 2), round(1.6 * size, 2)), thick, bed(x, z) + size)


def spur(points, size=1.3, thick=1.0):
    """A ridge of reef running down the slope: rock shoulder to shoulder, coral along its back."""
    points = [np.array(p, float) for p in points]
    for a, b in zip(points, points[1:]):
        way = b - a
        length = float(np.hypot(*way))
        turn = math.degrees(math.atan2(way[0], way[1])) + 90
        steps = max(int(length / (2.1 * size)), 1)
        for i in range(steps):
            x, z = a + way * (i + .5) / steps + dice.uniform(-.45, .45, 2)
            piece("rock_lump_" + "cabca"[int(dice.integers(5))], float(x), float(z),
                  turn + float(dice.uniform(-30, 30)), round(float(size * dice.uniform(.8, 1.25)), 2), .35)
        x, z = (a + b) / 2
        growth("Spur", float(x), float(z), (round(abs(way[0]) / 2 + 1.5 * size, 2),
               round(abs(way[1]) / 2 + 1.1 * size, 2)), thick * .8, bed(float(x), float(z)) + 1)


def patch(name, pieces, x, z, count, across, sizes=(0.7, 1.3), clumps=3, rocks=False, steep=0.6,
          highest=-0.5, seen=55.0):
    count_seed[0] += 1
    if dug(x, z):
        return
    walls, rocks = (rocks, False) if not isinstance(rocks, bool) else (0, rocks)
    y = 0.0 if rocks else bed(x, z) + walls * 1.1 + .4 * (walls > 0)
    across = across if isinstance(across, tuple) else (across, across)
    pieces = ", ".join(f'"{p}"' for p in pieces.split())
    nodes.append(f'[node name="{named(name)}" type="Node3D" parent="{group.now}"]\n'
                 f'position = Vector3({x}, {y:.2f}, {z})\nscript = ExtResource("3_patch")\n'
                 f'pieces = PackedStringArray({pieces})\ncount = {count}\n'
                 f'across = Vector2({across[0]}, {across[1]})\nsizes = Vector2({sizes[0]}, {sizes[1]})\n'
                 f'clumps = {clumps}\nseed_value = {count_seed[0]}\non_rocks = {str(rocks).lower()}\n'
                 f'up_walls = {float(walls)}\nsteepness = {steep}\nhighest = {highest}\nseen_from = {seen}\n')


def stream(name, points, speed, round_):
    key = f"Curve{len(subs)}"
    pts = [np.array(p, float) for p in points]
    flat = []
    for i, p in enumerate(pts):
        way = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]) / 6.0
        flat += [*(-way), *way, *p]
    subs.append(f'[sub_resource type="Curve3D" id="{key}"]\n_data = {{\n"points": '
                f'PackedVector3Array({", ".join(f"{v:.2f}" for v in flat)}),\n"tilts": '
                f'PackedFloat32Array({", ".join("0" for _ in pts)})\n}}\npoint_count = {len(pts)}\n')
    nodes.append(f'[node name="{name}" type="Path3D" parent="{group.now}"]\n'
                 f'curve = SubResource("{key}")\nscript = ExtResource("5_stream")\n'
                 f'speed = {speed}\nround = {round_}\n')


# --- The shallows: joy. Pale sand, grass, small things. Open, so the light nets show. ---------
group("Shallows", "Off the beach and round the jetty: sand left bare on purpose, with grass at its "
      "edges and small things to find.")
patch("Meadow", "eelgrass", 26, -4, 420, (6, 3.4), (0.7, 1.35), 7, highest=-0.9)
patch("Meadow", "eelgrass", 17.5, -6, 260, (3.5, 2.4), (0.6, 1.2), 5, highest=-0.9)
patch("Meadow", "eelgrass", -16, -7, 420, (8, 3.5), (0.7, 1.3), 8, highest=-0.9)
patch("Meadow", "eelgrass", 48, 0, 380, (5, 6), (0.8, 1.5), 6)
for side in (-1.4, 1.4):
    for along in (-5, -1.5, 2):
        for i in range(5):
            a = float(dice.uniform(0, math.tau))
            out = .21 if i else .2
            piece("barnacles", 37.8 + side + out * math.sin(a), 9.5 + along + out * math.cos(a),
                  math.degrees(a), round(float(dice.uniform(.5, .95)), 2), y=float(-.45 - .33 * i),
                  lean=(90, 0), more="solid = false\nin_the_way = false\n")
patch("Shells", "scallop whelk starfish scallop", 24, -1, 34, (9, 4), (0.8, 1.5), 0, highest=-0.6)
patch("Shells", "whelk starfish scallop", 38, 1, 22, (5, 5), (0.8, 1.4), 0)
patch("Shells", "starfish whelk", -14, -5, 22, (9, 3), (0.8, 1.5), 0)
for x, z, t, s, m in [(31, -5, 40, .5, "a"), (32.4, -5.9, 200, .34, "c"), (20.6, -8.6, 100, .62, "c"),
                      (45, -4.5, 20, .7, "b"), (46.6, -5.6, 140, .5, "a"), (-20, -8, 60, .7, "a"),
                      (-10, -9.5, 10, .6, "c")]:
    piece("rock_lump_" + m, x, z, t, s, .15)

# --- The lagoon's coral heads: each one an island in the sand, thicker further out. -------------------
group("CoralHeads", "Coral heads standing by themselves on the sand between the beach and the crest, each in "
      "its ring of bare sand. Fish live in them.")
for x, z, size in [(32, -5.4, .55), (45.5, -5, .7), (21, -9.4, .6), (36.5, -9, .8), (-18, -10.6, .8),
                   (-3, -9.6, .6), (-24, -12, 1.0), (-1.5, -15.4, .9), (-12.5, -19.6, 1.0), (-4, -21.6, 1.2),
                   (2.6, -22.8, .9), (-21, -21.6, 1.2), (38.4, -14.4, 1.1), (34.8, -19.8, .9),
                   (-9.6, -26, 1.2), (4.2, -27.2, 1.1), (-1.8, -30, 1.0), (30, -22.6, 1.1), (-24.8, -27.4, 1.1),
                   (-43.4, -13.6, 1.1), (-49.6, -19, 1.2), (-42, -28, 1.1), (42.6, -29.6, 1.0),
                   (56.6, -14, .9), (57, -4, .8)]:
    head(x, z, size)

# --- The gate: where the sand falls away into the ravine, in sight of the jetty. -----------------
group("TheGate", "The first arch, straight out from the jetty's end. Its back almost breaks the water, "
      "so it is what you see from the deck and what you swim through first.")
piece("rock_arch", 28.6, -13.5, 14, 1.0, .5, more="in_the_way = false\n")
piece("rock_lump_b", 34.2, -12.4, 30, 1.2, .3)
piece("rock_lump_a", 23.0, -13.2, 160, 1.15, .3)
patch("OnTheArch", "coral_fan coral_ruffle coral_brain coral_antler anemone", 28.6, -13.5, 46, (6, 2.4),
      (.45, .95), 0, rocks=True, steep=.25)
# A lantern on its crown, just under the water, to be seen from the jetty. They mark every way on.
lantern(28.2, -13.4, 20, .8, y=round(bed(28.6, -13.5) - .5 + 7.05 - .35, 2), lean=(4, 0), ember=.7, power=2.4)
lantern(40.2, -20.6, 60, .95, lean=(0, 6), ember=.35)
lantern(-26.4, -20.2, 30, .95, lean=(5, 0), ember=.35)
patch("GateSkirt", "coral_tubes coral_brain coral_antler anemone urchin", 33.5, -14, 20, (2.6, 3),
      (.6, 1.2), 3, rocks=True)
patch("GateSkirt", "coral_shelf coral_antler coral_ruffle", 22.8, -15, 16, (2.4, 2.6), (.6, 1.1), 2,
      rocks=True)

# --- The garden: the brightest, fullest place. Everything else is quieter so that this isn't. ------
group("TheGarden", "The heart of the reef: a mound of coral four metres down. Big shapes first (the "
      "tables on the crown), thickets round them, fans on the ravine's edge facing the current.")
piece("rock_shelf", 13.2, -13.5, 205, .75, .4)
piece("rock_lump_c", 19.6, -18.6, 70, 1.1, .3)
piece("rock_lump_b", 11.2, -19.2, 20, 1.0, .3)
for x, z, size in [(16.6, -16.4, 1.5), (13.6, -18, 1.3), (18.6, -14.4, 1.2), (15.6, -20.6, 1.2), (20.4, -20.2, 1.1)]:
    head(x, z, size, 1.5)
spur([(10.6, -15), (14.6, -14.6), (19.4, -16.6)], 1.25, 1.5)
spur([(12, -21), (16.6, -18.8), (21.6, -18)], 1.2, 1.5)
patch("Tables", "coral_table", 16.4, -16.6, 9, (3.6, 3), (1.1, 2.0), 3, seen=80, rocks=True)
patch("Brains", "coral_brain", 14.4, -17.6, 16, (5, 4), (.7, 1.9), 4, seen=70, rocks=True)
patch("Thicket", "coral_antler", 18.4, -14.6, 30, (3.6, 3.2), (.7, 1.5), 3, rocks=True)
patch("Thicket", "coral_antler coral_tubes", 11.6, -16.4, 24, (3, 3.4), (.7, 1.4), 3, rocks=True)
patch("Ruffles", "coral_ruffle coral_ruffle anemone", 15.8, -20.4, 26, (5, 2.4), (.6, 1.3), 4, rocks=True)
patch("Fans", "coral_fan", 20.6, -20.4, 14, (2.2, 2.8), (.8, 1.5), 2, steep=.3, rocks=True)
patch("Anemones", "anemone", 16, -16, 16, (6, 5), (.6, 1.2), 5, rocks=True)
patch("Small", "urchin starfish coral_brain", 16, -17, 30, (7, 6), (.4, .9), 0, rocks=True)
patch("OnShelf", "coral_ruffle coral_tubes coral_brain anemone", 13.2, -13.5, 18, (2.6, 1.8), (.4, .9), 0,
      rocks=True, steep=.3)

# --- The ravine: the road down. Walls of fans; the light narrows. -------------------------------
group("TheRavine", "The road from the garden to the drop. Its second arch is lower and darker than the "
      "first. A current runs down it: ride it, or swim along the wall out of it.")
piece("rock_shelf", 21.6, -28.6, 250, 1.0, .5)
piece("rock_shelf", 10.2, -33.2, 60, 1.05, .5)
piece("rock_arch", 8.6, -39.2, 58, 1.05, .8, more="in_the_way = false\n")
piece("rock_lump_a", 14.6, -33.0, 0, .9, .3)
piece("rock_lump_c", 4.8, -47.6, 80, 1.2, .3)
patch("RavineFans", "coral_fan coral_fan coral_tubes", 21.2, -28.4, 20, (3, 3), (.8, 1.7), 0, rocks=True,
      steep=.15)
patch("RavineFans", "coral_fan coral_ruffle", 9.6, -33.6, 18, (3, 2.4), (.7, 1.5), 0, rocks=True, steep=.15)
patch("OnSecondArch", "coral_fan coral_tubes coral_ruffle", 8.6, -39.2, 34, (4.6, 4.6), (.6, 1.3), 0,
      rocks=True, steep=.2)
patch("RavineFloor", "coral_brain coral_tubes urchin", 13, -36.5, 18, (4, 3), (.5, 1.2), 3)

for x, z, y_, n in [(26.4, -19, 2.2, 34), (18.5, -25.6, 3.4, 46), (13.4, -33.5, 4.2, 54), (10, -37.4, 4.4, 44),
                    (3.2, -42.6, 5, 54), (1.6, -49, 4.6, 54), (-1.4, -56.4, 3.6, 40), (-9, -66, 3.4, 40),
                    (-12.8, -71, 4, 36)]:
    patch("WallGrowth", "coral_fan coral_fan coral_tubes coral_ruffle", x, z, n, (2.4, 2.8), (.6, 1.6), 0,
          rocks=y_, steep=-1, seen=70)

# --- The table: the high meadow over the drowned landing, with spires standing round it. -----------
group("TheTable", "A broad flat top, five metres down, ringed with spires: the open country of the reef, "
      "where the silver shoal goes over.")
for x, z, t, s, l in [(-17.5, -30.5, 10, 1.05, (3, 0)), (-20.4, -32.2, 130, .8, (0, 5)),
                      (-24.5, -45, 220, 1.2, (0, -4)), (-13.6, -48.4, 70, 1.15, (4, 0)),
                      (19.8, -40.2, 300, 1.0, (0, 4)), (22.6, -47.4, 30, 1.25, (-3, 0)),
                      (34.5, -33, 90, 1.0, (0, 3)), (37.4, -35.2, 210, .7, (0, -5))]:
    piece("rock_spire", x, z, t, s, .6, lean=l)
piece("rock_shelf", -15.8, -35.4, 100, .8, .4)
piece("rock_lump_b", -5.8, -33.4, 40, 1.2, .3)
piece("rock_lump_a", 24.8, -44, 120, 1.2, .3)
patch("TableTop", "coral_table coral_brain coral_shelf", -10.5, -36.5, 16, (5, 3), (.8, 1.8), 4, seen=80, rocks=True)
patch("TableTop", "coral_antler coral_ruffle coral_tubes", -8.5, -34.5, 32, (6, 3), (.6, 1.3), 5, rocks=True)
patch("TableGrass", "eelgrass kelp_low", -13, -40.5, 90, (5, 2.6), (.7, 1.2), 5)
patch("SpireCoral", "coral_ruffle coral_fan coral_tubes", -18.5, -31, 26, (3.4, 3), (.5, 1.1), 0, rocks=True,
      steep=.2)
patch("SpireCoral", "coral_ruffle coral_brain coral_fan", 21.4, -43.6, 28, (4, 5.4), (.5, 1.2), 0, rocks=True,
      steep=.2)
patch("SpireCoral", "coral_ruffle coral_tubes coral_fan", 35.6, -34, 20, (3, 3), (.5, 1.1), 0, rocks=True,
      steep=.2)

# --- The crest: the crowded edge, where the light and the moving water are both strongest. ---------------
group("TheCrest", "The top edge of the reef, two to five metres down: coral shoulder to shoulder, tables over "
      "antlers, no sand showing. From here it goes down.")
spur([(33, -29.5), (28, -28.4), (24.6, -31.4), (23.4, -36)], 1.45, 1.35)
spur([(30, -33), (28.4, -38.6), (24.6, -41)], 1.35, 1.3)
spur([(-26, -31.6), (-23.8, -37), (-27, -41.4)], 1.3, 1.2)
spur([(-3.4, -33.6), (-8.6, -31.4), (-13.8, -33.4)], 1.2, 1.2)

# --- The slope: ridges running down it with sand between, as the waves cut them. ------------------------
group("TheSlope", "Ridges of reef running straight down to the drop with channels of clean sand between them: "
      "swim along a channel with coral either side. They get lower and barer as the light goes.")
for line, size in [([(-31, -39), (-32.6, -46), (-33, -52), (-35, -57)], 1.3),
                   ([(-39, -45), (-40, -51), (-42, -56)], 1.25),
                   ([(-15.6, -50), (-15.4, -55), (-16.6, -59.4)], 1.2),
                   ([(8.4, -46.4), (8.8, -52), (7.4, -59)], 1.4),
                   ([(15.6, -46), (16.4, -52), (15.8, -60)], 1.35),
                   ([(23.4, -49.4), (24.4, -55), (24, -61)], 1.35),
                   ([(31.4, -42), (32.6, -48), (33, -55)], 1.4),
                   ([(39.6, -44), (41, -49)], 1.3),
                   ([(-40.4, -34), (-42, -41), (-44, -47)], 1.25)]:
    spur(line, size, .95)

# --- The drowned landing: the discovery. The lantern shoal leads you to it. --------------------
group("TheLanding", "A stair somebody built, going down into the sea and stopping in the open water over "
      "the ravine. Four pillars lead to it. Its lanterns wake as you come near. Nobody in the game says "
      "whose it was: it only asks.")
piece("stair_flight", -1.6, -42.8, 75, 1.15, 1.05)
piece("wall_block", -5.0, -40.3, 75, .9, .75)
piece("wall_block", -5.6, -44.6, 80, .8, .7, lean=(0, 4))
# The two at the stair's head still stand nearly whole: they are what shows from far off.
for x, z, t, size, l in [(-6.0, -39.6, 0, 1.9, (0, 0)), (-10.4, -40.2, 80, 1.1, (0, 3)),
                         (-7.0, -45.2, 200, 1.65, (3, 0)), (-11.6, -45.4, 300, 1.1, (0, -7))]:
    piece("pillar_broken", x, z, t, size, .25, lean=l)
# One lantern is still up where it was put, high on the taller post.
lantern(-6.0, -39.6, 75, 1.1, y=round(bed(-6.0, -39.6) - .25 + 3.0 * 1.9 - .5, 2), ember=.8, power=3.0)
piece("pillar_broken", 3.6, -43.6, 40, 1.1, y=bed(3.6, -43.6) + .35, lean=(86, 0))
piece("wall_block", 2.6, -46.4, 20, .8, .3, lean=(0, 14))
lantern(-2.6, -40.0, 75, 1.05)
lantern(-3.4, -45.4, 75, 1.05)
lantern(3.2, -48.8, 10, 1.1, lean=(0, 7))
patch("LandingGrowth", "coral_ruffle coral_brain starfish kelp_low", -7, -42.6, 24, (6, 4), (.4, .9), 4)

# --- The quiet pool: a dark round hole, and something pale at the bottom of it. ------------------
group("TheQuietPool", "A hole in the reef thirteen metres down, ringed with kelp. Hardly any light and "
      "hardly any sound: a place to stop.")
for i in range(9):
    a = i * math.tau / 9 + .3
    if i in (2, 3):
        continue   # the way in, from the east
    patch("PoolKelp", "kelp_tall", round(-34 + 10.4 * math.cos(a), 1), round(-22 + 10.4 * math.sin(a), 1), 4,
          1.9, (.6, 1.0), 1, steep=.1, seen=75)
piece("sea_pearl_shell", -34.4, -23.6, 60, 1.1, .1)
lantern(-37.4, -20.4, 120, 1.0, lean=(0, -9))
piece("rock_lump_c", -38, -24.4, 60, .9, .3)
piece("rock_lump_b", -30.8, -19.6, 200, .8, .3)
patch("PoolFloor", "coral_tubes anemone urchin", -34, -22, 20, (5, 5), (.4, .9), 4)

# --- The sand road: the east side. Kelp, and a boat that didn't come home. ------------------------
group("TheSandRoad", "East of the jetty: a road of sand between two stands of kelp, down to a small boat "
      "lying on its side.")
patch("KelpForest", "kelp_tall", 51.5, -11, 15, (4, 6), (.75, 1.1), 4, seen=80)
patch("KelpForest", "kelp_tall", 40.2, -21, 14, (3, 6), (.75, 1.1), 4, seen=80)
patch("KelpForest", "kelp_tall", 58, -20, 12, (4, 5), (.8, 1.15), 3, seen=80)
patch("KelpFoot", "kelp_low eelgrass kelp_low", 46, -15, 80, (9, 9), (.7, 1.3), 8)
piece("drowned_boat", 53, -28.4, 110, 1.35, .2, lean=(0, 6))
piece("net_float", 50.8, -26.6, 0, 1.0, .05)
piece("net_float", 55.4, -30.4, 60, .9, .05, lean=(12, 0))
piece("rock_lump_a", 57.4, -26, 60, 1.2, .3)
piece("rock_spire", 47.4, -35.6, 40, 1.1, .5)
patch("BoatGrowth", "coral_ruffle barnacles anemone starfish", 53, -28.4, 30, (3, 2.4), (.4, .8), 0,
      rocks=True, steep=.2)

# --- Under the falls: the way through, and the way home. ------------------------------------
group("UnderTheFalls", "A passage under the foot of the waterfall, bent so you can't see through it, with a "
      "breathing hole at its end that throws whoever came through back up on to the hill.")
cave_yaw = math.degrees(math.atan2(-5.5, 12.0))
piece("cave_roof", 5.9, -5.6, cave_yaw, 1.0, 0, y=-7.7, more="in_the_way = false\n")
# Set deep enough that the low stone on the cave side is no sill: from in the hole you swim straight out.
piece("vent_rocks", 2.9, 3.8, 180, .82, 0, y=bed(2.9, 3.8) - .65, more="in_the_way = false\n")
lantern(4.5, -3.2, 90, .8)
patch("CaveMouth", "coral_fan coral_tubes anemone coral_ruffle", 9.6, -13.2, 22, (3.4, 2.4), (.5, 1.1), 3,
      rocks=False, steep=.2)
patch("CaveFloor", "anemone urchin starfish", 5.5, -5.5, 14, (3, 6), (.5, .9), 5, steep=.4)
patch("OnTheCave", "coral_brain coral_ruffle kelp_low", 6.2, -6, 30, (4.4, 5.6), (.4, .9), 0, rocks=True,
      steep=.5, highest=-1.0)
nodes.append('[node name="Vent" type="Node3D" parent="UnderTheFalls"]\n'
             f'position = Vector3(2.9, {bed(2.9, 3.8) + .1:.2f}, 3.8)\nscript = ExtResource("6_vent")\n')

# --- The west: rougher and barer, so the reef isn't the same all the way round. --------------------
group("TheWest", "Round the west side: bare rock, urchins and grass, and the channel through to the back "
      "of the beach.")
piece("rock_arch", -62.2, 37.2, 100, .85, .6, more="in_the_way = false\n")
for x, z, t, s, m in [(-52, -8, 20, 1.3, "a"), (-54.5, -10, 100, 1.0, "b"), (-60, 6, 40, 1.4, "c"),
                      (-46, -16, 200, 1.2, "b"), (-65, 20, 10, 1.3, "a")]:
    piece("rock_lump_" + m, x, z, t, s, .3)
piece("rock_spire", -48.5, -29.5, 200, 1.1, .6, lean=(0, 4))
piece("rock_shelf", -57.5, -4.5, 30, .9, .5)
patch("Urchins", "urchin urchin starfish coral_brain", -54, -6, 44, (7, 9), (.7, 1.5), 7)
patch("WestGrass", "eelgrass kelp_low eelgrass", -46, -3, 220, (6, 8), (.7, 1.3), 7)
patch("WestCoral", "coral_brain coral_shelf coral_ruffle", -48, -14, 20, (5, 6), (.6, 1.5), 4)
patch("WestKelp", "kelp_tall", -66, 30, 14, (3, 8), (.7, 1.0), 4, seen=75)

# --- The lip and what is under it. ----------------------------------------------------------
group("TheLip", "The end of the reef: the last arch frames the dark. Life thins to nothing on purpose.")
# The very edge is broken rock, not a clean shelf of sand.
spur([(0.5, -72.5), (6.5, -75.5), (13, -74.5), (19, -70.5)], 1.15, .7)
spur([(31.5, -39.5), (36.5, -37.5), (41.5, -38.5)], 1.05, .8)
piece("rock_arch", -9.0, -63.0, 22, 1.45, 1.2, more="in_the_way = false\n")
piece("rock_spire", -32.6, -66, 80, 1.3, .7, lean=(-5, 0))
piece("rock_spire", 3.6, -66.5, 200, 1.0, .7, lean=(-6, 3))
piece("rock_shelf", 14, -63, 20, 1.2, .6)
for x, z, n in [(-6, -84, 26), (-24, -83, 26), (6, -88, 20), (22, -84, 20)]:
    patch("DropFans", "coral_fan coral_tubes", x, z, n, (6, 3), (.9, 2.2), 0, rocks=9.0, steep=-1, seen=80)
patch("LastFans", "coral_fan", -9, -63, 12, (7, 3), (.8, 1.6), 0, rocks=True, steep=.15)
patch("LastWeed", "kelp_low coral_tubes", -2, -57, 18, (12, 5), (.5, 1.0), 5)
lantern(-17.4, -60.6, 20, 1.15, lean=(-4, 5), ember=.45)
# And one more between it and the drowned landing, on a rock: from the chain they make a way to go.
piece("rock_lump_c", -11.0, -53.4, 40, 1.0, .25)
lantern(-11.0, -53.4, 40, 1.0, y=round(bed(-11.0, -53.4) - .25 + 1.1 - .1, 2), ember=.55)
stream("DownTheRavine", [(26, -7.5, -20), (18, -10, -26), (13, -12, -36), (3, -13.4, -42.5),
                         (-1, -15.5, -54), (-8.5, -17, -63), (-12, -18.5, -74)], 2.6, 3.4)
stream("AlongTheLip", [(10, -11, -68), (28, -9, -58), (42, -7.5, -44), (47, -5.6, -26), (44, -3.4, -10),
                       (38, -2, 0)], 2.2, 4.5)
stream("RoundTheWest", [(-8, -5, -18), (-26, -3.2, -12.5), (-44, -4.2, -6), (-56, -5, 8), (-64, -5.4, 24),
                        (-60, -5, 37)], 1.8, 4.0)

# --- The chain. ------------------------------------------------------------------------
group("TheChain", "Three links of an iron chain lie half buried across the sand by the last gate, each longer "
      "than a cottage. The rest goes over the edge and down. Never explained.")
piece("chain_giant", -25.4, -52.6, 6, 1.0, y=bed(-25.4, -52.6) + .1, lean=(84, 0), more="in_the_way = false\n")
piece("chain_giant", -23.8, -63.2, 82, 1.0, y=bed(-23.8, -63.2) + 1.3, lean=(9, 92), more="in_the_way = false\n")
piece("chain_giant", -22.2, -73.4, 8, 1.0, y=bed(-22.2, -72.0) + .3, lean=(97, 5), more="in_the_way = false\n")
patch("ChainGrowth", "coral_ruffle coral_fan coral_tubes", -24, -62, 26, (4.4, 13), (.4, 1.0), 0, rocks=True,
      steep=.3)


# --- The Dark Cut: the one place on the reef that is meant to be frightening. --------------------------
group("TheDarkCut", "A slot in the ravine's east wall, eighteen metres down. Bare on purpose: no coral, no fish, "
      "boulders wedged over it, and one lantern burning low at the far end. ReefCut says what is in there.")
piece("rock_lump_c", 5.4, -56.9, 96, 2.5, y=-15.6, lean=(6, 0), more="in_the_way = false\n")
piece("rock_lump_b", 8.8, -57.8, 84, 2.7, y=-16.6, lean=(0, 8), more="in_the_way = false\n")
piece("rock_shelf", 11.9, -58.8, 106, 1.25, y=-17.4, lean=(-5, 0), more="in_the_way = false\n")
piece("rock_lump_a", 3.4, -59.0, 30, 1.3, .3)
piece("rock_lump_b", 3.6, -53.4, 200, 1.4, .3)
piece("rock_lump_c", 15.4, -59.6, 40, 1.15, .3, more="in_the_way = false\n")
lantern(15.4, -59.6, 250, 1.2, y=round(bed(15.4, -59.6) + .82, 2), lean=(0, 5), ember=.5, power=5.0, more="wakes_at = 0.0\n")


def shy(model, x, z, size, sink, near, wary, squash):
    """Folds away when you come fast or close, and comes out again when you keep still."""
    name = named("Shy" + model.title())
    nodes.append(f'[node name="{name}" type="Node3D" parent="{group.now}"]\n'
                 f'position = Vector3({x:.2f}, {bed(x, z) - .02:.2f}, {z:.2f})\n'
                 f'rotation = Vector3(0, {dice.uniform(0, math.tau):.2f}, 0)\n'
                 f'script = ExtResource("9_shy")\nhidden_offset = Vector3(0, {-sink * size:.2f}, 0)\n'
                 f'hidden_scale = Vector3{squash}\nnear = {near}\nwary = {wary}\n'
                 f'patience = {dice.uniform(1.4, 2.8):.1f}\n')
    nodes.append(f'[node name="Body" type="Node3D" parent="{group.now}/{name}"]\n'
                 f'scale = Vector3({size}, {size}, {size})\nscript = ExtResource("2_piece")\n'
                 f'piece = "{model}"\nsolid = false\nin_the_way = false\n')


# --- The shy ones: gardens of anemones that shut as you pass and open round you if you wait. -------
group("TheShyOnes", "Swim through and they fold like a wave. Keep still among them and they open again, "
      "nearest last. Whelks draw down into the sand.")
for x, z, many, across in [(33.6, -7.2, 9, 1.7), (24.6, -11, 8, 1.6), (17.8, -11.2, 9, 1.8), (-34.6, -19.4, 12, 2.4),
                           (-7, -13.4, 8, 1.7), (3.5, -46.5, 7, 1.6)]:
    for i in range(many):
        a, r_ = dice.uniform(0, math.tau), across * math.sqrt(dice.uniform(.05, 1))
        shy("anemone", x + r_ * math.cos(a), z + r_ * math.sin(a), round(float(dice.uniform(.6, 1.25)), 2),
            .02, 1.1, round(float(dice.uniform(2.6, 4.2)), 1), "(0.55, 0.22, 0.55)")
    for i in range(3):
        a = dice.uniform(0, math.tau)
        shy("whelk", x + across * 1.4 * math.cos(a), z + across * 1.4 * math.sin(a),
            round(float(dice.uniform(.8, 1.2)), 2), .28, 1.0, 3.2, "(1, 1, 1)")


def chain(name, top, bottom, sag, link, extra="", script="7_chain"):
    nodes.append(f'[node name="{name}" type="MultiMeshInstance3D" parent="TheChain"]\n'
                 f'cast_shadow = 0\nscript = ExtResource("{script}")\ntop = Vector3{top}\n'
                 f'bottom = Vector3{bottom}\nsag = {sag}\nlink_length = {link}\n{extra}')


chain("TheGreatChain", (-21.4, -17.5, -80.5), (-38, -165, -140), 7.0, 14.0)
# The chain everybody on the island knows is only the thin end of it.
chain("TheKnownChain", (-20, -5, -114), (-23, -92, -110), 2.0, 7.0,
      'link_model = "res://assets/third_party/meshy/chain_link/model/model.glb"\n', "8_hanging")

head = '[gd_scene format=3]\n\n' + "\n".join(
    f'[ext_resource type="{t}" path="res://{p}" id="{i}"]' for t, p, i in [
        ("Script", "scripts/reef/reef_garden.gd", "1_garden"), ("Script", "scripts/reef/reef_piece.gd", "2_piece"),
        ("Script", "scripts/reef/reef_patch.gd", "3_patch"), ("Script", "scripts/reef/reef_lantern.gd", "4_lantern"),
        ("Script", "scripts/reef/reef_stream.gd", "5_stream"), ("Script", "scripts/reef/reef_vent.gd", "6_vent"),
        ("Script", "scripts/reef/reef_chain.gd", "7_chain"),
        ("Script", "scripts/intro/hanging_chain.gd", "8_hanging"),
        ("Script", "scripts/reef/reef_shy.gd", "9_shy")]) + "\n\n"
with open(OUT, "w", encoding="utf-8", newline="\n") as out:
    out.write(head + "\n".join(subs) + '\n[node name="ReefGarden" type="Node3D"]\n'
              'script = ExtResource("1_garden")\n\n' + "\n".join(nodes))
print("wrote", OUT, len(nodes), "nodes")
