extends "res://scripts/first_voyage/crows_bow.gd"
## The landing and winding stair share the bow's two batched surfaces.

const Sail = preload("res://scripts/first_voyage/crows_sail.gd")
const BENCH := "res://assets/third_party/tripo/nest_bench/seat.glb"
const SPYGLASS := "res://assets/third_party/tripo/summit_spyglass/model.glb"
const DECK := Vector3(1.5, 9.5, 8.14)
const TRIPOD := Vector3(0, 0, 1.25)
const BARREL := Vector3(-0.8, 0, 0.6)
const EYE_HEIGHT := 1.23
const LAND := 0.83
const START := Vector3(-3.1, -1.04, 3.65)
const ARRIVE := Vector3(-1.05, 9.5, 7.0)

var bend_light: OmniLight3D
var bend_paper: StandardMaterial3D = colour("ffaf50", 0.12)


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
	_wind()
	_grow_fork()


func _grow_fork() -> void:
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each knot gives the centre in den space and the radius in metres.
	# The bow and the stair bend rest on separate limbs.
	var start: int = _limb(skin, 0, [
			Vector4(-6, -1, -1.5, 1.64), Vector4(-5.6, 1.8, 0.12, 1.33),
			Vector4(-4.65, 3.8, 1.66, 1.33), Vector4(-3.08, 5.12, 3.2, 1.31),
			Vector4(-1.74, 5.29, 4.9, 1.2), Vector4(-0.43, 6.05, 6.15, 1.19),
			Vector4(0.44, 7, 7.26, 0.97), Vector4(1.55, 7.48, 8.72, 0.64),
			Vector4(1.5, 7.85, 9.9, 0.13)])
	start = _limb(skin, start, [
			Vector4(-6, -0.8, -1.45, 1.23), Vector4(-7.7, -0.03, 1.34, 0.91),
			Vector4(-9.46, 0.45, 3.2, 0.78), Vector4(-10.18, 2.22, 5.63, 0.6),
			Vector4(-9.45, 3.81, 7.05, 0.14)])
	start = _limb(skin, start, [
			Vector4(-3.08, 5.13, 3.2, 0.88), Vector4(-1.5, 5.15, 4.7, 0.75),
			Vector4(1.9, 6.8, 5.2, 0.53), Vector4(3.7, 8.1, 6.2, 0.37),
			Vector4(4.2, 9.14, 7.6, 0.08)])
	start = _limb(skin, start, [
			Vector4(-6.85, 3.3, -1.42, 1.27), Vector4(-5.8, 4.38, 0.21, 1.44),
			Vector4(-4.65, 5.7, 1.8, 1.32), Vector4(-4.37, 7.66, 3.1, 1.18),
			Vector4(-5.36, 9.05, 3.95, 1.22), Vector4(-7.21, 10.25, 4.12, 1.18),
			Vector4(-7.47, 11.47, 4.46, 1.1), Vector4(-6.83, 12.35, 4.85, 0.89),
			Vector4(-5.37, 13.99, 5, 0.76), Vector4(-3.54, 14.91, 5.28, 0.7),
			Vector4(-1.17, 14.74, 6.11, 0.49), Vector4(0.46, 15.1, 6.72, 0.4),
			Vector4(1.46, 14.69, 7.14, 0.33), Vector4(1.8, 13.31, 7.85, 0.34),
			Vector4(1.5, 13.5, 9.6, 0.26), Vector4(0, 13.4, 11.3, 0.16),
			Vector4(-2, 13.65, 11.9, 0.02)])
	start = _limb(skin, start, [
			Vector4(-6.82, 10.12, 4.12, 0.78), Vector4(-8.48, 11.16, 4.35, 0.73),
			Vector4(-9.53, 11.59, 4.9, 0.56), Vector4(-10.45, 12.68, 5.12, 0.46),
			Vector4(-10.32, 13.61, 5.01, 0.32), Vector4(-11.08, 14.23, 4.36, 0.29),
			Vector4(-10.77, 15.4, 2.62, 0.01)])
	start = _limb(skin, start, [
			Vector4(-4.6, 8.1, 3.38, 0.78), Vector4(-4.85, 9.76, 2.66, 0.72),
			Vector4(-3.45, 10.98, 2.47, 0.52), Vector4(-3.58, 11.79, 2.75, 0.45),
			Vector4(-4.36, 12.4, 3.21, 0.34), Vector4(-4.95, 12.51, 2.76, 0.25),
			Vector4(-5.44, 13.22, 2.3, 0.16), Vector4(-5.3, 14, 1.7, 0.01)])
	start = _limb(skin, start, [
			Vector4(-7.71, 11.19, 4.4, 0.53), Vector4(-8.81, 12.02, 4.5, 0.4),
			Vector4(-9.17, 12.79, 4, 0.24), Vector4(-8.76, 13.51, 3.84, 0.04)])
	_limb(skin, start, [
			Vector4(-5.65, 2.42, 0.21, 0.77), Vector4(-5.15, 1.12, 1.41, 0.64),
			Vector4(-4.52, 0.12, 1.88, 0.45), Vector4(-3.53, -0.93, 2.34, 0.22),
			Vector4(-3.44, -1.32, 2.55, 0.03)])
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/oak_bark.gdshader")
	paint.set_shader_parameter(&"drawn", true)
	paint.set_shader_parameter(&"sunlit", 0.43)
	paint.set_shader_parameter(&"mossy", 0.71)
	paint.set_shader_parameter(&"plate_dark", Color("392726"))
	paint.set_shader_parameter(&"plate_light", Color("805d43"))
	skin.set_material(paint)
	var fork := MeshInstance3D.new()
	fork.name = "Fork"
	fork.mesh = skin.commit()
	add_child(fork)
	_crown()


func _crown() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1154
	var card := QuadMesh.new()
	card.size = Vector2(0.39, 0.39)
	var spray := MultiMesh.new()
	spray.transform_format = MultiMesh.TRANSFORM_3D
	spray.use_custom_data = true
	spray.mesh = card
	var tips: Array[Vector3] = [
		Vector3(-2, 13.73, 11.9), Vector3(-1, 13.88, 11.5), Vector3(0.25, 14.1, 11.45),
		Vector3(1.7, 14.0, 10.35), Vector3(1.9, 14.14, 9.45), Vector3(2, 13.84, 7.4),
		Vector3(0, 15.64, 6.0), Vector3(-3.8, 15.62, 4.6),
		Vector3(-5.45, 14.61, 1.72), Vector3(-8.1, 15.58, 3.14),
		Vector3(-10.86, 15.16, 2.65), Vector3(-11.02, 14.32, 4.88),
		Vector3(-8.99, 13.65, 4.27), Vector3(-5.12, 13.39, 2.86),
		Vector3(-1.66, 15.63, 6.38)]
	spray.instance_count = tips.size() * 164
	for i: int in spray.instance_count:
		var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var p: Vector3 = tips[i % tips.size()] - DECK
		p += dir * Vector3(1.51, 0.68, 1.21) * rng.randf_range(0.46, 1.0)
		var basis_leaf := Basis(Quaternion(Vector3.BACK, dir))
		basis_leaf = basis_leaf.rotated(dir, rng.randf() * TAU)
		basis_leaf = basis_leaf.scaled(Vector3.ONE * rng.randf_range(0.7, 1.3))
		spray.set_instance_transform(i, Transform3D(basis_leaf, p))
		spray.set_instance_custom_data(i, Color(dir.x * 0.5 + 0.5, dir.y * 0.4 + 0.6,
				dir.z * 0.5 + 0.5))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/oak_spray.gdshader")
	paint.set_shader_parameter(&"spray", preload("res://assets/placeholder/shrine_wood/oak_spray.png"))
	paint.set_shader_parameter(&"gold", 0.64)
	paint.set_shader_parameter(&"shine", 0.65)
	var leaves := MultiMeshInstance3D.new()
	leaves.name = "Crown"
	leaves.multimesh = spray
	leaves.material_override = paint
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(leaves)


func _limb(skin: SurfaceTool, base: int, knots: Array[Vector4]) -> int:
	const SIDES := 32
	const CUTS := 6
	var line: Array[Vector3] = []
	for knot: Vector4 in knots:
		line.append(Vector3(knot.x, knot.y, knot.z))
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
		# Twist the ridges and the painted grain together along each limb.
		var turn: float = distance * 0.29 + 0.21 * sin(distance * 0.93)
		var girth: float = lerpf(knots[i].w, knots[i + 1].w, f)
		for j: int in SIDES + 1:
			var a: float = TAU * j / SIDES
			var normal: Vector3 = axis.rotated(tangent, a)
			var theta: float = a + turn
			var warp: float = 0.105 * sin(3 * theta) + 0.062 * cos(5 * theta + distance * 0.43)
			warp += 0.039 * sin(9 * theta - distance * 0.55) + 0.032 * sin(distance * 3 + a)
			var slope: float = 0.315 * cos(3 * theta) - 0.31 * sin(5 * theta + distance * 0.43)
			slope += 0.351 * cos(9 * theta - distance * 0.55) + 0.032 * cos(distance * 3 + a)
			var surface: Vector3 = (normal - tangent.cross(normal) * (slope / (1.0 + warp))).normalized()
			var radius: float = girth * (1.0 + warp)
			skin.set_normal(surface)
			skin.set_color(Color(0.74 + 1.5 * warp, surface.y, 0))
			skin.set_uv(Vector2(theta * 1.55, distance * 0.94))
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


# Each pair of marks spans four treads. The rise eases at the hairpin,
# where the inside edge is much shorter than the outside.
func _wind() -> void:
	var marks: Array[Vector2] = [
		Vector2(START.x - LAND, START.z), Vector2(-5.18, 3.87),
		Vector2(-6.54, 3.72), Vector2(-7.92, 3.32),
		Vector2(-9.26, 3.47), Vector2(-10.18, 4.48),
		Vector2(-10.29, 5.91), Vector2(-9.45, 7.05),
		Vector2(-8.04, 7.54), Vector2(-6.61, 7.34),
		Vector2(-5.28, 6.76), Vector2(-3.89, 6.46),
		Vector2(-2.45, 6.77), Vector2(ARRIVE.x, ARRIVE.z)]
	var ramp := PackedVector3Array()
	var edges: Array[Vector3] = []
	var lengths: Array[float] = [0.0]
	var posts: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var last: int = (marks.size() - 1) * 4
	for i: int in last + 1:
		var p: Vector3 = _along(marks, i)
		var dir: Vector3 = _along(marks, i + 1) - _along(marks, i - 1)
		if i == 0 or i == last:
			dir = Vector3.LEFT if i == 0 else Vector3.RIGHT
		var across: Vector3 = dir.cross(Vector3.UP).normalized()
		var a: Vector3 = p - across * LAND
		var b: Vector3 = p + across * LAND
		if i > 0:
			var run: float = minf(a.distance_to(edges[-2]), b.distance_to(edges[-1]))
			lengths.append(lengths[-1] + run)
		edges.append(a)
		edges.append(b)
	# Grade by the shorter edge so even the inside of a turn is walkable.
	var left: Vector3
	var right: Vector3
	for i: int in last + 1:
		var rise: float = lerpf(START.y, ARRIVE.y, lengths[i] / lengths[-1])
		var a: Vector3 = edges[i * 2] + Vector3.UP * rise
		var b: Vector3 = edges[i * 2 + 1] + Vector3.UP * rise
		if i > 0:
			_tread(left, right, a, b, i)
			ramp.append_array(PackedVector3Array([left, a, b, b, right, left]))
		left = a
		right = b
		if i % 4 == 0:
			for j: int in 2:
				var post: Vector3 = a.lerp(b, 0.04 if j == 0 else 0.96)
				if i > 0:
					_stringer(posts[j], post)
				if i < last:
					_post(post)
				# The outer post of the bend is visible from both flights.
				if i == 28 and j == 1:
					var lamp_at: Vector3 = post - DECK + Vector3.UP * 1.17
					lamp(lamp_at, bend_paper)
					bend_light = light_at(lamp_at, 0, 4.8)
					bend_light.light_volumetric_fog_energy = 0.0
				posts[j] = post
	# One continuous walking surface avoids ridges between sloping boxes.
	var floor_shape := ConcavePolygonShape3D.new()
	floor_shape.backface_collision = true
	floor_shape.set_faces(ramp)
	var floor_hit := CollisionShape3D.new()
	floor_hit.shape = floor_shape
	floor_hit.position = -DECK
	_body.add_child(floor_hit)


func _along(marks: Array[Vector2], tick: int) -> Vector3:
	var last: int = marks.size() - 1
	var step: int = clampi(tick, 0, last * 4)
	var i: int = mini(floori(step / 4.0), last - 1)
	var point: Vector2 = marks[i].cubic_interpolate(marks[i + 1], marks[maxi(0, i - 1)],
			marks[mini(last, i + 2)], (step - i * 4) / 4.0)
	return Vector3(point.x, 0, point.y)


func _stringer(a: Vector3, b: Vector3) -> void:
	_rope(a, b)
	var offset: Vector3 = DECK + Vector3.UP * 0.23
	_timber(a - offset, b - offset, 0.16, 0.27, DARK)
	var dir: Vector3 = b - a
	var slope: float = atan2(dir.y, dir.slide(Vector3.UP).length())
	solid((a + b) * 0.5 - DECK + Vector3.UP * 0.44,
			Vector3(0.13, 0.94, dir.length() + 0.04),
			Vector3(-slope, atan2(dir.x, dir.z), 0))


# The sides of each plank follow the two edges of the curve.
func _tread(a: Vector3, b: Vector3, c: Vector3, d: Vector3, index: int) -> void:
	var y: float = (a.y + c.y) * 0.5
	var corners: Array[Vector3] = []
	for point: Vector3 in [a, c, d, b]:
		corners.append(Vector3(point.x, y, point.z) - DECK)
	var down := Vector3.DOWN * 0.16
	var tint: Color = HONEY.lerp(DARK, 0.085 * (index % 3))
	var uv := Vector2(0.32, 0.03 + fposmod(index * 0.07561, 0.4))
	_face_board(corners[0], corners[1], corners[2], corners[3], tint, uv)
	_face_board(corners[1] + down, corners[0] + down, corners[3] + down, corners[2] + down,
			DARK, uv)
	for i: int in 4:
		var start: Vector3 = corners[i]
		var end: Vector3 = corners[(i + 1) % 4]
		_face_board(start, start + down, end + down, end, tint.darkened(0.12), uv)


func _face_board(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color,
		uv: Vector2) -> void:
	var normal: Vector3 = (d - a).cross(b - a).normalized()
	var u := Vector2(0.135 * a.distance_to(d), 0)
	var v := Vector2(0, 0.075 * a.distance_to(b))
	_vertex(_boards, a, normal, tint, uv)
	_vertex(_boards, b, normal, tint, uv + v)
	_vertex(_boards, c, normal, tint, uv + u + v)
	_vertex(_boards, c, normal, tint, uv + u + v)
	_vertex(_boards, d, normal, tint, uv + u)
	_vertex(_boards, a, normal, tint, uv)
