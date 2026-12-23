@tool
class_name StoneMesh
extends RefCounted
## Rounded, irregular stones built in code (#306), for the paths' steps,
## stepping stones and pebbles: a slab with a wobbly outline (no two the same
## from their seed), a softly domed top, a bevelled rim and sides that flare a
## little as they go down into the ground. Each is a unit stone: x and z from
## -0.5 to 0.5, its top at y = 0 and its foot at y = -1, so scaling a
## MultiMesh instance to a stone's width, thickness and depth sizes it.
##
## Each stone carries two plainer versions of itself (#714), which Godot draws
## instead once it is far enough away that nobody could tell: half the
## corners and rings, then a quarter of the corners and only the rim. They
## are built here rather than by Godot's own simplifier, which exported games
## don't have.

## How many corners round the outline.
const CORNERS: int = 20
## The plainer versions: every how many corners each keeps, and which rings
## (of [method build]'s, top to bottom).
const PLAINER_EVERY: PackedInt32Array = [2, 4]
const PLAINER_RINGS: Array[PackedInt32Array] = [[0, 2, 4, 6, 7], [0, 4, 7]]
## How far each plainer version strays from the whole stone, at most, as a
## share of the stone's size: Godot draws it once that is under a pixel.
const PLAINER_ERROR: PackedFloat32Array = [0.04, 0.15]
## Two kinds: [code]PEBBLE[/code], round and soft (pebbles and rubble), and
## [code]SLAB[/code], a flat, squarer stone with a tight bevel and the odd
## chip out of its rim (steps and stepping stones: worn, not puffy).
## Each: how far the outline wobbles in and out (a share of its half width),
## how square it is (2 is round, higher is squarer), the bevel round the top's
## rim down the side (a share of the height) and in from the edge, how much
## the top domes up (a share of the height), how much wider the foot is than
## the rim, and how likely each rim corner is chipped. Optionally how big
## the stones drawn from it usually are, in metres ("size", 1 if not given):
## the plainer versions are drawn from as far away as a stone that size
## allows. Optionally how bright its rim is, its sides halfway down and
## its foot ("shades"), for stones whose sides show.
const PEBBLE: Dictionary = {"wobble": 0.14, "square": 3.2, "bevel_down": 0.12,
		"bevel_in": 0.1, "dome": 0.05, "flare": 0.06, "chips": 0.0, "size": 0.09}
const SLAB: Dictionary = {"wobble": 0.07, "square": 6.0, "bevel_down": 0.05,
		"bevel_in": 0.03, "dome": 0.012, "flare": 0.02, "chips": 0.2, "size": 0.45}
## A drystone wall's blocks, laid with their tops facing out, and the thin
## cope stones stood along it.
const BLOCK: Dictionary = {"wobble": 0.08, "square": 7.5, "bevel_down": 0.1,
		"bevel_in": 0.09, "dome": 0.06, "flare": 0.08, "chips": 0.0, "size": 0.45,
		"shades": Vector3(0.5, 0.7, 0.9)}
const COPE: Dictionary = {"wobble": 0.08, "square": 5.0, "bevel_down": 0.14,
		"bevel_in": 0.1, "dome": 0.05, "flare": 0.03, "chips": 0.4, "size": 0.45,
		"shades": Vector3(0.82, 0.8, 0.5)}


## A stone shaped by [param seed_value]. Its vertex colours carry how deep
## into the stone each point is (white at the top, darker down the sides), so
## a shader can darken the parts near the ground.
static func build(seed_value: int, kind: Dictionary = PEBBLE) -> ArrayMesh:
	var shape: Dictionary = _shape(seed_value, kind)
	var vertices: PackedVector3Array = shape["vertices"]
	var colours: PackedColorArray = shape["colours"]
	var whole: PackedInt32Array = triangles(seed_value, kind)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	# Shared corners, so the normals are smooth and the stone reads rounded.
	arrays[Mesh.ARRAY_NORMAL] = _normals(vertices, whole)
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = whole
	var plainer: Dictionary = {}
	for v: int in PLAINER_EVERY.size():
		plainer[PLAINER_ERROR[v] * size_of(kind)] = triangles(seed_value, kind, v)
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], plainer)
	return mesh


## The triangles of the stone [method build] makes from [param seed_value]
## and [param kind] (indices into its points), whole, or with [param version]
## 0 or 1 one of its plainer versions.
static func triangles(seed_value: int, kind: Dictionary, version: int = -1) -> PackedInt32Array:
	var shape: Dictionary = _shape(seed_value, kind)
	var first: PackedInt32Array = shape["first"]
	var widths: PackedInt32Array = shape["widths"]
	if version < 0:
		var every_ring: PackedInt32Array = PackedInt32Array()
		for r: int in first.size():
			every_ring.append(r)
		return _faces(first, widths, every_ring, 1)
	return _faces(first, widths, PLAINER_RINGS[version], PLAINER_EVERY[version])


# The stone's points, ring by ring from the top, with their shades, where
# each ring starts among them and how many points it has.
static func _shape(seed_value: int, kind: Dictionary) -> Dictionary:
	var wobble_by: float = kind["wobble"]
	var square: float = kind["square"]
	var bevel_down: float = kind["bevel_down"]
	var bevel_in: float = kind["bevel_in"]
	var dome: float = kind["dome"]
	var flare: float = kind["flare"]
	var chips: float = kind["chips"]
	var shades: Vector3 = kind.get("shades", Vector3(0.82, 0.55, 0.35))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var outline: PackedVector2Array = PackedVector2Array()
	var phase: float = rng.randf() * TAU
	var lumps: Array[float] = [rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0),
			rng.randf_range(-1.0, 1.0)]
	for i: int in CORNERS:
		var angle: float = TAU * i / CORNERS
		var c: float = cos(angle)
		var s: float = sin(angle)
		# A superellipse: square-ish with rounded corners.
		var r: float = pow(pow(absf(c), square) + pow(absf(s), square), -1.0 / square)
		var wobble: float = 1.0 + wobble_by * (lumps[0] * sin(angle * 2.0 + phase) * 0.6
				+ lumps[1] * sin(angle * 3.0 + phase * 1.7) * 0.4
				+ lumps[2] * rng.randf_range(-0.5, 0.5))
		outline.append(Vector2(c, s) * r * 0.5 * wobble)
	# Fit it back into the unit square.
	var extent: Vector2 = Vector2.ZERO
	for p: Vector2 in outline:
		extent = Vector2(maxf(extent.x, absf(p.x)), maxf(extent.y, absf(p.y)))
	for i: int in outline.size():
		outline[i] = Vector2(outline[i].x * 0.5 / extent.x, outline[i].y * 0.5 / extent.y)
	var tilt: Vector2 = Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03))

	# Rings from the top down: the domed middle, the top's flat, the rim's
	# bevel, the side, the foot.
	var rings: Array[Dictionary] = [
		{"scale": 0.0, "y": dome, "shade": 1.0},
		{"scale": 0.55, "y": dome * 0.7, "shade": 1.0},
		{"scale": 1.0 - bevel_in, "y": 0.0, "shade": 1.0},
		{"scale": 1.0 - bevel_in * 0.35, "y": -bevel_down * 0.35, "shade": 0.92},
		{"scale": 1.0, "y": -bevel_down, "shade": shades.x},
		{"scale": 1.0 + flare * 0.5, "y": -0.5, "shade": shades.y},
		{"scale": 1.0 + flare, "y": -1.0, "shade": shades.z},
		# A flat bottom, closed the way the dome closes the top: a ring of no
		# width. Without it the stone is a shell open underneath, and a camera
		# below a wall -- the seat looking up at the jetty steps, scene 1 --
		# sees straight through the courses to the sky behind.
		{"scale": 0.0, "y": -1.0, "shade": shades.z},
	]
	# Chips out of the rim: a corner of the top and bevel pulled in and down.
	var chipped: PackedFloat32Array = PackedFloat32Array()
	for i: int in CORNERS:
		chipped.append(rng.randf_range(0.04, 0.09) if rng.randf() < chips else 0.0)
	# One point for each corner of each ring, ring by ring; a ring of no width
	# (the dome's middle, the bottom's) is a single point.
	var vertices: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var first: PackedInt32Array = PackedInt32Array()
	var widths: PackedInt32Array = PackedInt32Array()
	for ring: Dictionary in rings:
		var scale: float = ring["scale"]
		var y: float = ring["y"]
		var shade: float = ring["shade"]
		var width: int = CORNERS if scale > 0.0 else 1
		first.append(vertices.size())
		widths.append(width)
		for i: int in width:
			var at: Vector2 = outline[i] * scale
			var drop: float = 0.0
			if scale > 0.9 and y > -0.2:
				# The rim's rings lose a chip: in and down.
				at *= 1.0 - chipped[i] * 0.5
				drop = chipped[i] * 1.5
			vertices.append(Vector3(at.x, y - drop + at.x * tilt.x + at.y * tilt.y, at.y))
			colours.append(Color(shade, shade, shade))
	return {"vertices": vertices, "colours": colours, "first": first, "widths": widths}


## How big the stones of [param kind] usually are, in metres (1 if it
## doesn't say).
static func size_of(kind: Dictionary) -> float:
	var size: float = kind.get("size", 1.0)
	return size


# The triangles joining the [param kept] rings (indices into [param first]
# and [param widths]) through every [param every]th corner. Clockwise seen
# from outside: Godot's front faces. A ring of one point closes it as a fan.
static func _faces(first: PackedInt32Array, widths: PackedInt32Array,
		kept: PackedInt32Array, every: int) -> PackedInt32Array:
	var faces: PackedInt32Array = PackedInt32Array()
	for n: int in kept.size() - 1:
		var upper: int = kept[n]
		var lower: int = kept[n + 1]
		for i: int in range(0, CORNERS, every):
			var j: int = (i + every) % CORNERS
			var a: int = first[upper] + (i if widths[upper] > 1 else 0)
			var b: int = first[upper] + (j if widths[upper] > 1 else 0)
			var c: int = first[lower] + (j if widths[lower] > 1 else 0)
			var d: int = first[lower] + (i if widths[lower] > 1 else 0)
			if a != b:
				faces.append_array([a, c, b])
			if c != d:
				faces.append_array([a, d, c])
	return faces


# Smooth normals: each point's faces' normals added up, the bigger faces
# counting for more.
static func _normals(vertices: PackedVector3Array,
		faces: PackedInt32Array) -> PackedVector3Array:
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(vertices.size())
	for t: int in range(0, faces.size(), 3):
		var a: Vector3 = vertices[faces[t]]
		var b: Vector3 = vertices[faces[t + 1]]
		var c: Vector3 = vertices[faces[t + 2]]
		# Clockwise from outside, so this points out.
		var face: Vector3 = (c - a).cross(b - a)
		for k: int in 3:
			normals[faces[t + k]] += face
	for i: int in normals.size():
		normals[i] = normals[i].normalized()
	return normals
