extends MeshInstance3D
## A short, pinned rope. Its motion is cosmetic, with the rail taking the player's weight.
const LINKS: int = 16
const SIDES: int = 9
## Include the child’s shoulder beyond the fixed safety rail.
const REACH: float = 0.68
## How near the player must be, in metres, for a rope nobody is looking at to go on moving.
const NEAR: float = 4.0
# More than any point moves in one tick, so a rope this far clear of the player can't be brushed.
const CLEAR: float = 0.4
const FIBRE: Shader = preload("res://shaders/den_hemp.gdshader")

var _points: PackedVector3Array = []
var _previous: PackedVector3Array = []
var _length: float
var _player: Node3D
var _time: float
var _fibre := ShaderMaterial.new()
var _side: Vector3
var _seen: VisibleOnScreenNotifier3D


## One continuous winding. Adjacent turns have a small gap instead of coincident faces.
static func bind(post: Node3D, at: Vector3, axis: Vector3, radius: float,
		thickness: float, turns: int) -> void:
	var coil := MeshInstance3D.new()
	var paint := ShaderMaterial.new()
	paint.shader = FIBRE
	coil.material_override = paint
	coil.position = at
	coil.quaternion = Quaternion(Vector3.UP, axis.normalized())
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pitch: float = thickness * 2.06
	for i: int in turns * 20 + 1:
		var t: float = i / 20.0
		var radial := Vector3(cos(TAU * t), 0, sin(TAU * t))
		var centre: Vector3 = radial * radius + Vector3.UP * (t - turns * 0.5) * pitch
		for j: int in SIDES + 1:
			var angle: float = TAU * j / SIDES
			var normal: Vector3 = radial * cos(angle) + Vector3.UP * sin(angle)
			surface.set_normal(normal)
			surface.set_uv(Vector2(t * TAU * radius, float(j) / SIDES))
			surface.add_vertex(centre + thickness * normal)
			if i and j:
				var v: int = i * (SIDES + 1) + j
				for index: int in [v - SIDES - 2, v - 1, v, v, v - SIDES - 1, v - SIDES - 2]:
					surface.add_index(index)
	coil.mesh = surface.commit()
	post.add_child(coil)


func hang(start: Vector3, end: Vector3, player: Node3D) -> void:
	position = start
	_player = player
	_time = start.x
	_length = start.distance_to(end) * 1.014 / LINKS
	for i: int in LINKS + 1:
		var t: float = float(i) / LINKS
		_points.append((end - start) * t + Vector3.DOWN * (0.113 * sin(t * PI)))
	_previous = _points.duplicate()
	_side = (end - start).cross(Vector3.UP).normalized()
	_fibre.shader = FIBRE
	_fibre.set_shader_parameter(&"moving", true)
	_fibre.set_shader_parameter(&"side", _side)
	material_override = _fibre
	custom_aabb = AABB(Vector3.ZERO, Vector3.ZERO).expand(end - start).grow(0.8)
	_seen = VisibleOnScreenNotifier3D.new()
	_seen.aabb = custom_aabb
	add_child(_seen)
	# Keep the topology on the GPU. Only the simulated centres change each tick.
	var strip := ImmediateMesh.new()
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in LINKS:
		for j: int in SIDES + 1:
			var angle: float = j * TAU / SIDES
			for k: int in range(i, i + 2):
				strip.surface_set_uv(Vector2(k * _length, float(j) / SIDES))
				strip.surface_add_vertex(Vector3(k, cos(angle), sin(angle)))
	strip.surface_end()
	mesh = strip
	_fibre.set_shader_parameter(&"centres", _points)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var feet: Vector3 = to_local(_player.global_position)
	if feet.length_squared() > 225.0:
		return
	var nearby: bool = feet.length_squared() < NEAR * NEAR
	# The sway is only to be looked at. One within reach still yields behind the player's back.
	if not nearby and not _seen.is_on_screen():
		return
	_time += delta
	var wind: float = sin(_time * 2.13) * 0.95 + sin(_time * 3.5) * 0.43
	var force: Vector3 = Vector3.DOWN * 9.8 + _side * wind
	var brushed: bool = false
	for i: int in range(1, LINKS):
		var current: Vector3 = _points[i]
		var moved: Vector3 = current + (current - _previous[i]) * 0.966 + force * delta * delta
		_points[i] = moved
		_previous[i] = current
		brushed = brushed or Vector2(moved.x - feet.x, moved.z - feet.z).length() < REACH + CLEAR
	brushed = brushed and nearby
	for iteration: int in 7:
		_pull_taut()
		if brushed:
			_push_clear(feet)
	_fibre.set_shader_parameter(&"centres", _points)


# Draws every link back to its length. Each point is carried on to the next link rather than read
# back: this runs hundreds of times a tick, and the array is most of its cost.
func _pull_taut() -> void:
	var here: Vector3 = _points[0]
	for i: int in LINKS:
		var next: Vector3 = _points[i + 1]
		var span: Vector3 = next - here
		var error: Vector3 = span - span.normalized() * _length
		if i > 0:
			_points[i] = here + error * (1.0 if i == LINKS - 1 else 0.5)
		if i < LINKS - 1:
			next -= error * (1.0 if i == 0 else 0.5)
		here = next


func _push_clear(feet: Vector3) -> void:
	for i: int in range(1, LINKS):
		var offset: Vector3 = _points[i] - feet
		if offset.y < 0 or offset.y > 1.6:
			continue
		offset.y = 0
		if offset.length_squared() < REACH * REACH:
			_points[i] += (offset.normalized() * REACH - offset) * 0.22
