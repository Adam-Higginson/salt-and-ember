extends RefCounted
## Rock and fern clusters made from seeded cross-sections, grouped by finish.

const Finish = preload("res://scripts/great_mooring/finish.gd")

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _surfaces: Dictionary[Color, SurfaceTool] = {}


func _init(seed_value: int = 39432) -> void:
	rng.seed = seed_value


func bake(parent: Node3D) -> void:
	for tint: Color in _surfaces:
		var surface: SurfaceTool = _surfaces[tint]
		surface.generate_normals()
		surface.set_material(Finish.surface(tint, false, true))
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = surface.commit()
		parent.add_child(view)
	_surfaces.clear()


func rock(at: Vector3, size: Vector3, tint: Color, axes: Basis = Basis.IDENTITY,
		fracture: float = 0.14, count: int = 9) -> void:
	# Flat crown with chipped bevel, uneven skirt and broad broken facets.
	var st: SurfaceTool = _surface(tint)
	var lower: PackedVector3Array = []
	var middle: PackedVector3Array = []
	var upper: PackedVector3Array = []
	for i: int in count:
		var angle: float = (i + rng.randf_range(-0.14, 0.14)) * TAU / count
		var side: Vector3 = Vector3(cos(angle), 0, sin(angle))
		side /= pow(pow(absf(side.x), 3.4) + pow(absf(side.z), 3.4), 1.0 / 3.4)
		side *= rng.randf_range(1.0 - fracture, 1.0 + fracture)
		var foot: Vector3 = side * rng.randf_range(0.93, 1.08) + Vector3.DOWN
		var lip: Vector3 = side + Vector3.UP * rng.randf_range(0.47, 0.78)
		var cap: Vector3 = side * rng.randf_range(0.82, 0.94) + Vector3.UP
		lower.append(at + axes * (size * foot * 0.5))
		middle.append(at + axes * (size * lip * 0.5))
		upper.append(at + axes * (size * cap * 0.5))
	for i: int in count:
		var j: int = (i + 1) % count
		_tri(st, upper[i], upper[j], at + axes.y * size.y * 0.5)
		_tri(st, lower[j], lower[i], at - axes.y * size.y * 0.5)
		_tri(st, upper[i], middle[i], middle[j])
		_tri(st, upper[i], middle[j], upper[j])
		_tri(st, middle[i], lower[i], lower[j])
		_tri(st, middle[i], lower[j], middle[j])


func fern(at: Vector3, size: float) -> void:
	var shadow: SurfaceTool = _surface(Color("496122"))
	var light: SurfaceTool = _surface(Color("afba47"))
	var mid: SurfaceTool = _surface(Color("77982c"))
	for i: int in 13:
		var dir: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + at.z)
		var crosswise: Vector3 = dir.cross(Vector3.UP)
		var reach: float = size * rng.randf_range(0.74, 1.12)
		var arch: float = rng.randf_range(1.55, 2.66)
		var last: Vector3 = at
		var shade: SurfaceTool = light if arch > 2.2 else mid
		for j: int in 10:
			var t: float = (j + 1) * 0.1
			var h: float = t * (arch - t * 1.65)
			var point: Vector3 = at + reach * (dir * t + Vector3.UP * h)
			var tip: Vector3 = point - last
			var span: float = (0.31 - 0.24 * t) * reach
			for side: float in [-1, 1]:
				var edge: Vector3 = crosswise * side
				var fin: Vector3 = point + (edge - Vector3.UP * 0.38) * span + tip * 0.56
				var centre: Vector3 = last + tip * 0.49 + edge * span * 0.56
				_leaf(shade, last, centre, fin)
				_leaf(mid if side > 0 else shadow, centre, point, fin)
				_leaf(shade, last, point, centre)
			last = point


func _surface(tint: Color) -> SurfaceTool:
	if not _surfaces.has(tint):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		_surfaces[tint] = st
	return _surfaces[tint]


func _leaf(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, c, b, a)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Project along the largest normal component so even steep facets have
	# metre-scale texture instead of their mineral veins stretching to stripes.
	var axis: int = (b - a).cross(c - a).abs().max_axis_index()
	for v: Vector3 in [a, b, c]:
		match axis:
			Vector3.AXIS_X: st.set_uv(Vector2(v.z, v.y))
			Vector3.AXIS_Y: st.set_uv(Vector2(v.x, v.z))
			_: st.set_uv(Vector2(v.x, v.y))
		st.add_vertex(v)
