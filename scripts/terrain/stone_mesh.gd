@tool
class_name StoneMesh
extends RefCounted
## Rounded, irregular stones built in code (#306), for the paths' steps,
## stepping stones and pebbles: a slab with a wobbly outline (no two the same
## from their seed), a softly domed top, a bevelled rim and sides that flare a
## little as they go down into the ground. Each is a unit stone: x and z from
## -0.5 to 0.5, its top at y = 0 and its foot at y = -1, so scaling a
## MultiMesh instance to a stone's width, thickness and depth sizes it.

## How many corners round the outline.
const CORNERS: int = 20
## Two kinds: [code]PEBBLE[/code], round and soft (pebbles and rubble), and
## [code]SLAB[/code], a flat, squarer stone with a tight bevel and the odd
## chip out of its rim (steps and stepping stones: worn, not puffy).
## Each: how far the outline wobbles in and out (a share of its half width),
## how square it is (2 is round, higher is squarer), the bevel round the top's
## rim down the side (a share of the height) and in from the edge, how much
## the top domes up (a share of the height), how much wider the foot is than
## the rim, and how likely each rim corner is chipped.
const PEBBLE: Dictionary = {"wobble": 0.14, "square": 3.2, "bevel_down": 0.12,
		"bevel_in": 0.1, "dome": 0.05, "flare": 0.06, "chips": 0.0}
const SLAB: Dictionary = {"wobble": 0.07, "square": 6.0, "bevel_down": 0.05,
		"bevel_in": 0.03, "dome": 0.012, "flare": 0.02, "chips": 0.2}


## A stone shaped by [param seed_value]. Its vertex colours carry how deep
## into the stone each point is (white at the top, darker down the sides), so
## a shader can darken the parts near the ground.
static func build(seed_value: int, kind: Dictionary = PEBBLE) -> ArrayMesh:
	var wobble_by: float = kind["wobble"]
	var square: float = kind["square"]
	var bevel_down: float = kind["bevel_down"]
	var bevel_in: float = kind["bevel_in"]
	var dome: float = kind["dome"]
	var flare: float = kind["flare"]
	var chips: float = kind["chips"]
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

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rings from the top down: the domed middle, the top's flat, the rim's
	# bevel, the side, the foot.
	var rings: Array[Dictionary] = [
		{"scale": 0.0, "y": dome, "shade": 1.0},
		{"scale": 0.55, "y": dome * 0.7, "shade": 1.0},
		{"scale": 1.0 - bevel_in, "y": 0.0, "shade": 1.0},
		{"scale": 1.0 - bevel_in * 0.35, "y": -bevel_down * 0.35, "shade": 0.92},
		{"scale": 1.0, "y": -bevel_down, "shade": 0.82},
		{"scale": 1.0 + flare * 0.5, "y": -0.5, "shade": 0.55},
		{"scale": 1.0 + flare, "y": -1.0, "shade": 0.35},
		# A flat bottom, closed the way the dome closes the top: a ring of no
		# width. Without it the stone is a shell open underneath, and a camera
		# below a wall -- the seat looking up at the jetty steps, scene 1 --
		# sees straight through the courses to the sky behind.
		{"scale": 0.0, "y": -1.0, "shade": 0.35},
	]
	# Chips out of the rim: a corner of the top and bevel pulled in and down.
	var chipped: PackedFloat32Array = PackedFloat32Array()
	for i: int in CORNERS:
		chipped.append(rng.randf_range(0.04, 0.09) if rng.randf() < chips else 0.0)
	var points: Array[PackedVector3Array] = []
	var shades: PackedFloat32Array = PackedFloat32Array()
	for ring: Dictionary in rings:
		var row: PackedVector3Array = PackedVector3Array()
		var scale: float = ring["scale"]
		var y: float = ring["y"]
		for i: int in outline.size():
			var at: Vector2 = outline[i] * scale
			var drop: float = 0.0
			if scale > 0.9 and y > -0.2:
				# The rim's rings lose a chip: in and down.
				at *= 1.0 - chipped[i] * 0.5
				drop = chipped[i] * 1.5
			row.append(Vector3(at.x, y - drop + at.x * tilt.x + at.y * tilt.y, at.y))
		points.append(row)
		var shade: float = ring["shade"]
		shades.append(shade)
	for r: int in rings.size() - 1:
		for i: int in CORNERS:
			var j: int = (i + 1) % CORNERS
			var a: Vector3 = points[r][i]
			var b: Vector3 = points[r][j]
			var c: Vector3 = points[r + 1][j]
			var d: Vector3 = points[r + 1][i]
			var top: Color = Color(shades[r], shades[r], shades[r])
			var low: Color = Color(shades[r + 1], shades[r + 1], shades[r + 1])
			# Clockwise seen from outside: Godot's front faces.
			_vertex(st, a, top)
			_vertex(st, c, low)
			_vertex(st, b, top)
			_vertex(st, a, top)
			_vertex(st, d, low)
			_vertex(st, c, low)
	# Shared corners, so the normals are smooth and the stone reads rounded.
	st.index()
	st.generate_normals()
	return st.commit()


static func _vertex(st: SurfaceTool, at: Vector3, shade: Color) -> void:
	st.set_color(shade)
	st.add_vertex(at)
