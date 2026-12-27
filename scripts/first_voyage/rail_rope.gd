extends MeshInstance3D
## A short, pinned rope. Its motion is cosmetic, with the rail taking the player's weight.
const LINKS: int = 16
const SIDES: int = 9
const REACH: float = 0.56

var _points: PackedVector3Array = []
var _previous: PackedVector3Array = []
var _length: float
var _player: Node3D
var _time: float
var _surface := ImmediateMesh.new()


func hang(start: Vector3, end: Vector3, player: Node3D) -> void:
	position = start
	_player = player
	_time = start.x
	_length = start.distance_to(end) * 1.014 / LINKS
	for i: int in LINKS + 1:
		var t: float = float(i) / LINKS
		_points.append((end - start) * t + Vector3.DOWN * (0.113 * sin(t * PI)))
	_previous = _points.duplicate()
	var fibre := ShaderMaterial.new()
	fibre.shader = preload("res://shaders/den_hemp.gdshader")
	material_override = fibre
	mesh = _surface
	_draw_strands()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var feet: Vector3 = to_local(_player.global_position)
	if feet.length_squared() > 225.0:
		return
	_time += delta
	var wind: float = sin(_time * 2.13) * 0.95 + sin(_time * 3.5) * 0.43
	var force := Vector3(0, -9.8, wind)
	for i: int in range(1, LINKS):
		var current: Vector3 = _points[i]
		_points[i] += (current - _previous[i]) * 0.966 + force * delta * delta
		_previous[i] = current
	for iteration: int in 7:
		for i: int in LINKS:
			var span: Vector3 = _points[i + 1] - _points[i]
			var error: Vector3 = span - span.normalized() * _length
			if i > 0:
				_points[i] += error * (1.0 if i == LINKS - 1 else 0.5)
			if i < LINKS - 1:
				_points[i + 1] -= error * (1.0 if i == 0 else 0.5)
		for i: int in range(1, LINKS):
			var offset: Vector3 = _points[i] - feet
			if offset.y < 0 or offset.y > 1.6:
				continue
			offset.y = 0
			if offset.length_squared() < REACH * REACH:
				_points[i] += (offset.normalized() * REACH - offset) * 0.22
	_draw_strands()


func _draw_strands() -> void:
	_surface.clear_surfaces()
	_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in LINKS:
		for j: int in SIDES + 1:
			for k: int in range(i, i + 2):
				var axis: Vector3 = _points[mini(k + 1, LINKS)] - _points[maxi(k - 1, 0)]
				var up: Vector3 = Vector3.BACK.cross(axis).normalized()
				var across: Vector3 = axis.normalized().cross(up)
				var angle: float = j * TAU / SIDES
				var normal: Vector3 = up * cos(angle) + across * sin(angle)
				_surface.surface_set_normal(normal)
				_surface.surface_set_uv(Vector2(k * _length, float(j) / SIDES))
				_surface.surface_add_vertex(_points[k] + normal * 0.033)
	_surface.surface_end()
