extends "res://scripts/first_voyage/crows_bow.gd"
## The landing and three timber flights share the bow's two batched surfaces.

const Sail = preload("res://scripts/first_voyage/crows_sail.gd")
const BENCH := "res://assets/third_party/tripo/nest_bench/seat.glb"
const SPYGLASS := "res://assets/third_party/tripo/summit_spyglass/model.glb"
const DECK := Vector3(1.5, 9.5, 8.14)
const TRIPOD := Vector3(0, 0, 1.25)
const BARREL := Vector3(-0.8, 0, 0.6)
const EYE_HEIGHT := 1.23
const LAND := 0.83
const START := Vector3(-3.1, -1.04, 3.65)
const LOW := Vector3(-9.55, 3.5, 3.65)
const HIGH := Vector3(-9.55, 5.15, 7.0)
const ARRIVE := Vector3(-1.05, 9.5, 7.0)


func build() -> void:
	name = "CrowsNest"
	position = DECK
	super.build()
	var sail := Sail.new()
	add_child(sail)
	sail.build()
	var seat := Vector3(1.75, 0, -0.25)
	var bench: ThirdPartyModel = art(BENCH, seat, Vector3(2.18, 0.99, 0.72), PI / 2)
	if not bench.model:
		box(seat + Vector3.UP * 0.44, Vector3(0.73, 0.12, 2.18), oak)
		for offset: float in [-0.85, 0.85]:
			box(seat + Vector3(0, 0.21, offset), Vector3(0.61, 0.42, 0.12), bark)
	solid(seat + Vector3.UP * 0.31, Vector3(0.68, 0.62, 2.1))
	var pivot: Vector3 = TRIPOD
	var scope := ThirdPartyModel.new()
	scope.path = SPYGLASS
	scope.fit_size = Vector3(0.88, 1.42, 1.4)
	scope.position = pivot
	scope.rotation.y = atan2(-BARREL.x, -BARREL.z)
	add_child(scope)
	if not scope.model:
		rod(pivot, pivot + Vector3.UP * EYE_HEIGHT, 0.07, oak)
		var axis: Vector3 = BARREL
		rod(pivot + Vector3.UP * EYE_HEIGHT - axis * 0.6,
				pivot + Vector3.UP * EYE_HEIGHT + axis * 0.6, 0.11, brass)
	solid(pivot + Vector3.UP * 0.63, Vector3(0.48, 1.26, 0.48))


func _braces() -> void:
	super._braces()
	_landing(START)
	_landing(LOW)
	_landing(HIGH)
	_flight(START, LOW, 17)
	_flight(LOW, HIGH, 6)
	_flight(HIGH, ARRIVE, 20, false)
	# Closed sides of the turns, open on the two meeting flights.
	for foot: Vector3 in [LOW, HIGH]:
		_rail(foot + Vector3(-0.76, 0, -0.76), foot + Vector3(-0.76, 0, 0.76))
		var edge: float = -0.76 if foot == LOW else 0.76
		_rail(foot + Vector3(-0.76, 0, edge), foot + Vector3(0.76, 0, edge))
	_timber(Vector3(-9.55, 2.7, 4.1) - DECK, Vector3(-9.55, 4.83, 7) - DECK,
			0.24, 0.29, DARK)
	_grow_fork()


func _grow_fork() -> void:
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Centres in den space, thickness falls away towards each tip.
	var start: int = _limb(skin, 0, [Vector3(-6, -1, 0), Vector3(-5.5, 2, 1.1), Vector3(-4.4, 3.9, 2.6),
			Vector3(-1.6, 5.45, 4.9), Vector3(0.6, 6.4, 7.1), Vector3(1.5, 7.45, 8.6),
			Vector3(1.5, 7.85, 9.9)], [1.6, 1.38, 1.03, 0.96, 0.84, 0.6, 0.16])
	start = _limb(skin, start, [Vector3(-6, -0.8, 0), Vector3(-7, 1.3, 1.95),
			Vector3(-9.55, 2.45, 3.9), Vector3(-9.5, 3.28, 5.86),
			Vector3(-9.55, 4.84, 7)], [1.23, 1.03, 0.81, 0.61, 0.14])
	start = _limb(skin, start, [Vector3(-4.4, 3.9, 2.6), Vector3(-1.5, 5.1, 4.7),
			Vector3(1.9, 6.8, 5.2), Vector3(3.7, 8.1, 6.2),
			Vector3(4.2, 9.14, 7.6)], [0.81, 0.67, 0.53, 0.37, 0.08])
	_limb(skin, start, [Vector3(-5.9, 5, 0.7), Vector3(-3.5, 9.4, 2.6),
			Vector3(-1.9, 12.8, 4.6), Vector3(0, 13.5, 6), Vector3(1.8, 13.13, 7.6),
			Vector3(1.5, 13.5, 9.6), Vector3(0, 13.4, 11.3), Vector3(-2, 13.65, 11.9)],
			[0.88, 0.68, 0.58, 0.48, 0.34, 0.26, 0.16, 0.02])
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/oak_bark.gdshader")
	paint.set_shader_parameter(&"drawn", true)
	paint.set_shader_parameter(&"sunlit", 0.48)
	skin.set_material(paint)
	var fork := MeshInstance3D.new()
	fork.mesh = skin.commit()
	add_child(fork)
	_crown()


func _crown() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1154
	var card := QuadMesh.new()
	card.size = Vector2(0.73, 0.73)
	var spray := MultiMesh.new()
	spray.transform_format = MultiMesh.TRANSFORM_3D
	spray.use_custom_data = true
	spray.mesh = card
	var tips: Array[Vector3] = [
		Vector3(-2, 13.73, 11.9), Vector3(-1, 13.88, 11.5), Vector3(0.25, 14.1, 11.45),
		Vector3(1.7, 14.0, 10.35), Vector3(1.9, 14.14, 9.45), Vector3(2, 13.84, 7.4),
		Vector3(0, 14.14, 6.0), Vector3(-2.2, 13.5, 4.6)]
	spray.instance_count = tips.size() * 85
	for i: int in spray.instance_count:
		var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var p: Vector3 = tips[i % tips.size()] - DECK
		p += dir * Vector3(1.35, 0.74, 1.23) * rng.randf_range(0.46, 1.0)
		var basis_leaf := Basis(Quaternion(Vector3.BACK, dir))
		spray.set_instance_transform(i, Transform3D(basis_leaf, p))
		spray.set_instance_custom_data(i, Color(dir.x * 0.5 + 0.5, dir.y * 0.4 + 0.6,
				dir.z * 0.5 + 0.5))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/oak_spray.gdshader")
	paint.set_shader_parameter(&"spray", preload("res://assets/placeholder/shrine_wood/oak_spray.png"))
	paint.set_shader_parameter(&"gold", 0.64)
	paint.set_shader_parameter(&"shine", 0.65)
	var leaves := MultiMeshInstance3D.new()
	leaves.multimesh = spray
	leaves.material_override = paint
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(leaves)


func _limb(skin: SurfaceTool, base: int, line: Array[Vector3],
		radii: Array[float]) -> int:
	const SIDES := 24
	const CUTS := 6
	var axis := Vector3.RIGHT
	var last: Vector3 = line[0]
	var distance: float = 0.0
	var rings: int = (line.size() - 1) * CUTS + 1
	for k: int in rings:
		var i: int = mini(floori(float(k) / CUTS), line.size() - 2)
		var f: float = float(k - i * CUTS) / CUTS
		var p: Vector3 = line[i].cubic_interpolate(line[i + 1], line[maxi(i - 1, 0)],
				line[mini(i + 2, line.size() - 1)], f)
		var tangent: Vector3 = (p - last if k else line[1] - last).normalized()
		axis = axis.slide(tangent).normalized()
		distance += last.distance_to(p)
		last = p
		for j: int in SIDES + 1:
			var a: float = TAU * j / SIDES
			var normal: Vector3 = axis.rotated(tangent, a)
			var warp: float = 0.08 * sin(5 * a + distance * 0.5) + 0.04 * cos(9 * a)
			var radius: float = lerpf(radii[i], radii[i + 1], f) * (1.0 + warp)
			skin.set_normal(normal)
			skin.set_color(Color(0.75 + 2 * warp, normal.y, 0))
			skin.set_uv(Vector2(a, distance))
			skin.add_vertex(p - DECK + radius * normal)
			if k and j:
				var v: int = base + k * (SIDES + 1) + j
				for index: int in [v - SIDES - 2, v - 1, v, v, v - SIDES - 1, v - SIDES - 2]:
					skin.add_index(index)
	return base + rings * (SIDES + 1)


func _landing(foot: Vector3) -> void:
	var centre: Vector3 = foot - DECK
	for i: int in 6:
		var mid: Vector3 = centre + Vector3(0, -0.07, (i - 2.5) * LAND / 3.0)
		_timber(mid - Vector3.RIGHT * LAND, mid + Vector3.RIGHT * LAND,
				LAND / 3.0 - 0.008, 0.14, HONEY)
	solid(centre - Vector3.UP * 0.09, Vector3(LAND * 2, 0.18, LAND * 2))


func _rail(a: Vector3, b: Vector3) -> void:
	var mid: Vector3 = (a + b) * 0.5 - DECK
	var yaw: float = atan2(b.x - a.x, b.z - a.z)
	solid(mid + Vector3.UP * 0.4, Vector3(0.13, 0.85, a.distance_to(b)), Vector3.UP * yaw)
	_post(a)
	_rope(a, b)


func _rope(a: Vector3, b: Vector3) -> void:
	var last: Vector3 = a - DECK + Vector3.UP * 0.85
	for i: int in range(1, 9):
		var t: float = i / 8.0
		var p: Vector3 = a.lerp(b, t) - DECK + Vector3.UP * (0.85 - t * (1.0 - t) * 0.44)
		_tube(last, p, 0.041, HEMP)
		last = p


func _post(p: Vector3) -> void:
	var at: Vector3 = p - DECK
	_timber(at - Vector3.UP * 0.31, at + Vector3.UP * 1.0, 0.142, 0.15, HONEY)
	for i: int in 3:
		var start: Vector3 = at + Vector3.UP * (0.78 + 0.042 * i)
		_tube(start, start + Vector3.UP * 0.041, 0.111, HEMP)


func _flight(a: Vector3, b: Vector3, count: int, turn: bool = true) -> void:
	var dir: Vector3 = (b - a).slide(Vector3.UP).normalized()
	var side: Vector3 = dir.cross(Vector3.UP)
	var base: Vector3 = a + dir * LAND
	var top: Vector3 = b - dir * (LAND if turn else 0.0)
	var run: float = (top - base).slide(Vector3.UP).length()
	var tilt: float = atan2(top.y - base.y, run)
	var axis := Vector3(-tilt, atan2(dir.x, dir.z), 0)
	var mid: Vector3 = (top + base) * 0.5 - DECK
	solid(mid - Vector3.UP * (0.065 / cos(tilt)),
			Vector3(1.66, 0.13, top.distance_to(base) + 0.12), axis)
	for i: int in count:
		var step: Vector3 = base.lerp(top, (i + 0.5) / count) - DECK - Vector3.UP * 0.065
		_timber(step - side * 0.85, step + side * 0.85,
				run / count + 0.045, 0.14, HONEY.lerp(DARK, 0.09 * (i % 3)))
	for signum: int in [-1, 1]:
		var edge: Vector3 = side * signum * 0.76
		var seat: Vector3 = edge - Vector3.UP * 0.23 - DECK
		_timber(base + seat, top + seat, 0.14, 0.25, DARK)
		solid(mid + edge + Vector3.UP * 0.43, Vector3(0.12, 0.85, top.distance_to(base)), axis)
		var sections: int = ceili(run / 1.55)
		var last: Vector3 = base + edge
		_post(last)
		for j: int in range(1, sections + 1):
			var post: Vector3 = base.lerp(top, float(j) / sections) + edge
			_rope(last, post)
			if turn or j < sections:
				_post(post)
			last = post
