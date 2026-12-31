extends Node3D
## Water falling from the seams of the lamp. Sample previous lip positions
## directly, like the kitchen pour, so the shot can be scrubbed either way.
const WATER := -0.10
const HALF_G := 4.905
# Location on the rim, initial width and duration of each rivulet.
const SEAMS: Array[Vector4] = [
	Vector4(-0.100, 0.054, 0.013, 1.57),
	Vector4(-0.032, 0.109, 0.007, 0.73),
	Vector4(0.066, 0.087, 0.011, 1.16),
	Vector4(0.109, -0.017, 0.006, 0.54)]
# Returns the base of the lamp and its tilt around world Z at a time in seconds.
var pose_at: Callable
var _mesh := ImmediateMesh.new()
var _paint := ShaderMaterial.new()
var _right := Vector3.RIGHT
var _now := 0.0
var _pose := Vector4.ZERO
var _begun: bool = false


func build() -> void:
	var spray := MeshInstance3D.new()
	spray.mesh = _mesh
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = preload("res://shaders/lantern_runoff.gdshader")
	_paint.render_priority = 9
	add_child(spray)


func sample(seconds: float, foot: Vector3, angle: float) -> void:
	_mesh.clear_surfaces()
	if seconds < 2.73:
		return
	_begun = false
	_now = seconds
	_pose = Vector4(foot.x, foot.y, foot.z, angle)
	var camera := get_viewport().get_camera_3d()
	if camera:
		_right = camera.global_basis.x.slide(Vector3.UP).normalized()
	for seam: Vector4 in SEAMS:
		_drain(seam)
	if _begun:
		_mesh.surface_end()


func _lip(at: float, seam: Vector4) -> Vector3:
	var pose: Vector4 = pose_at.call(at) if pose_at.is_valid() and at != _now else _pose
	return Vector3(pose.x + cos(pose.w) * seam.x, pose.y + sin(pose.w) * seam.x,
			pose.z + seam.y)


func _drain(seam: Vector4) -> void:
	# Find when this edge clears the water, including the tilt of the base.
	var start := 2.83
	if pose_at.is_valid():
		var low := start
		var high := 4.8
		for i: int in 12:
			var mid := (low + high) * 0.5
			if _lip(mid, seam).y < WATER + 0.004:
				low = mid
			else:
				high = mid
		start = high
	if _now <= start or _lip(_now, seam).y <= WATER:
		return
	var age := _now - start
	var clear := _lip(start, seam)
	var seed := 24.0 * seam.x
	if age < 0.94:
		_wave(clear, age, 0.90, 0.31, 0.012)
		for i: int in 5:
			_spray(clear, age, seed + i * 2.31)
	# At most a third of a second of water is in flight at a time.
	var previous := Vector3.ZERO
	var width := 0.0
	var phase := 0.0
	for i: int in 30:
		var flight := maxf(0.0, age - seam.w) + i / 80.0
		if flight > age or flight > 0.42:
			break
		var at := _now - flight
		var p := _lip(at, seam)
		var drift := 15.0 * at + seed
		p.x += flight * 0.035 * sin(drift)
		p.z += flight * 0.023 * cos(drift * 1.3)
		p.y -= HALF_G * flight * flight + 0.29 * flight
		var flow := 1.0 - smoothstep(0.1, seam.w, at - start)
		var radius := seam.z * (0.14 + 0.86 * flow) * (1.0 - flight * 1.8)
		radius *= 1.0 + 0.21 * sin(at * 46.0) + 0.15 * cos(67.0 * at + seed)
		if i > 0:
			_strip(previous, p, _right * width, _right * radius, phase, drift, Color.BLACK)
		previous = p
		width = radius
		phase = drift
		if p.y <= WATER:
			break
	# Emit separate beads after the flow breaks. Use the same ballistic
	# landing position for the impact, the bounce and the expanding ring.
	var release := start + 0.19 + seam.z * 9.0
	for i: int in 10:
		if release > _now:
			break
		var point := _lip(release, seam)
		var fall := _now - release
		var speed := 0.39
		var travel := (sqrt(speed * speed + 4.0 * HALF_G * maxf(0, point.y - WATER)) - speed) / (2.0 * HALF_G)
		var push := Vector3(sin(seed + i), 0, cos(seed + i)) * 0.12
		var size := (0.007 + seam.z * 0.36) * (1.0 - i * 0.034)
		if fall < travel:
			_bead(point + push * fall - Vector3.UP * (speed + HALF_G * fall) * fall, size, 1.57)
		elif fall - travel < 0.56:
			var impact := point + push * travel
			impact.y = WATER
			_wave(impact, fall - travel, 0.55, 0.19, 0.009)
			_spray(impact, fall - travel, seed + i)
		release += (0.11 + i * i * 0.0064) * (1.0 + 0.21 * sin(i * 5.0 + seed))


func _spray(contact: Vector3, age: float, seed: float) -> void:
	var up := 0.64 + 0.32 * cos(seed)
	if age < 0.0 or age * HALF_G >= up:
		return
	var velocity := Vector3(0.38 * cos(seed), up - HALF_G * age, 0.38 * sin(seed))
	_bead(Vector3(contact.x, WATER, contact.z) + velocity * age, 0.0052, 1.24)


func _bead(p: Vector3, radius: float, stretch: float) -> void:
	var height := Vector3.UP * radius * stretch
	_strip(p - height, p + height, _right * radius, _right * radius, -1, 1, Color.GREEN)


func _wave(origin: Vector3, age: float, life: float, radius: float, width: float) -> void:
	if age <= 0 or age >= life:
		return
	var t := age / life
	var centre := Vector3(origin.x, WATER + 0.006, origin.z)
	var reach := 0.015 + radius * t
	var ink := Color(1, 0, 0, smoothstep(0.0, 0.08, t) * (1.0 - t * t))
	var last := Vector3.RIGHT
	for i: int in range(1, 33):
		var a := i * TAU / 32.0
		var edge := Vector3(cos(a), 0, sin(a))
		_strip(centre + last * reach, centre + edge * reach, last * width, edge * width,
				(a - TAU / 32.0) * 6 + age, a * 6 + age, ink)
		last = edge


func _strip(a: Vector3, b: Vector3, u: Vector3, v: Vector3, s: float, t: float, ink: Color) -> void:
	if not _begun:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _paint)
		_begun = true
	_mesh.surface_set_color(ink)
	_vertex(a - u, -1, s)
	_vertex(a + u, 1, s)
	_vertex(b - v, -1, t)
	_vertex(a + u, 1, s)
	_vertex(b + v, 1, t)
	_vertex(b - v, -1, t)


func _vertex(at: Vector3, u: float, v: float) -> void:
	_mesh.surface_set_uv(Vector2(u, v))
	_mesh.surface_add_vertex(at)
