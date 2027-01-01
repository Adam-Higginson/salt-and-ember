class_name RopeCord
extends MeshInstance3D
## The drawn rope of a [RopeSwing] (#1204): a line of points that is straight and tight
## from the pivot to the hands, bends there, and hangs loose below. Let go, all of it
## falls free, whips with the speed it had and settles. It is only for show.

## It has just been put on screen.
signal drawn

## The shader's own number of points is one more than this.
const LINKS: int = 16
## Of those, the links below the lower hand.
const TAIL_LINKS: int = 3
const SIDES: int = 8
const HEMP: Shader = preload("res://shaders/den_hemp.gdshader")
const GRAVITY: float = 9.8
const STIFF: float = 0.25

var radius: float = 0.018
## How long the loose end below your hands is, in metres.
var tail: float = 0.45

var _points: PackedVector3Array = []
var _previous: PackedVector3Array = []
var _look: ShaderMaterial = ShaderMaterial.new()
var _held: bool = false
var _grips: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _wave: Vector3 = Vector3.ZERO


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_look.shader = HEMP
	_look.set_shader_parameter(&"moving", true)
	_look.set_shader_parameter(&"near_fade", true)
	_look.set_shader_parameter(&"radius", radius)
	material_override = _look
	var strip := ImmediateMesh.new()
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in LINKS:
		for j: int in SIDES + 1:
			for k: int in [i, i + 1]:
				strip.surface_set_uv(Vector2(k * 0.2, float(j) / SIDES))
				strip.surface_add_vertex(Vector3(k, cos(j * TAU / SIDES), sin(j * TAU / SIDES)))
	strip.surface_end()
	mesh = strip


## Makes it a rope of [param thickness] metres' radius, [param bleached] by the sun from 0 to 1.
func paint(thickness: float, bleached: float) -> void:
	radius = thickness
	_look.set_shader_parameter(&"radius", radius)
	_look.set_shader_parameter(&"sun_bleached", bleached)


## Where the loose end is, and the way the last of it runs.
func loose_end() -> Transform3D:
	if _points.is_empty():
		return Transform3D(Basis.IDENTITY, _grips[2])
	var way: Vector3 = _points[LINKS - 1].direction_to(_points[LINKS])
	var turn: Basis = Basis.IDENTITY if way.is_zero_approx() else Basis(Quaternion(Vector3.DOWN, way))
	return Transform3D(turn, _points[LINKS])


## Held by the hands at [param upper] and [param lower], the run above them bowed by
## [param wave].
func hold(pivot: Vector3, upper: Vector3, lower: Vector3, wave: Vector3) -> void:
	_held = true
	_grips = [pivot, upper, lower]
	_wave = wave


## Nobody has it: it hangs towards [param end].
func free_to(pivot: Vector3, end: Vector3) -> void:
	_held = false
	_grips = [pivot, end, end]


## A tick of the loose parts, and of all of it when nobody holds it.
func step(delta: float) -> void:
	if _points.is_empty():
		_lay_straight()
		return
	var pivot: Vector3 = _grips[0]
	var held_to: int = LINKS - TAIL_LINKS if _held else 0
	if _held:
		_pin()
	var link: float = tail / TAIL_LINKS
	var run: float = pivot.distance_to(_grips[1]) + tail
	var way: Vector3 = pivot.direction_to(_grips[1])
	for i: int in range(held_to + 1, LINKS + 1):
		var now: Vector3 = _points[i]
		var pull: Vector3 = Vector3.DOWN * GRAVITY
		if not _held:
			# Back towards how it hangs, softly enough to whip about first.
			pull += (pivot + way * (run * i / LINKS) - now) * 14.0
		_points[i] += (now - _previous[i]) * 0.965 + pull * delta * delta
		_previous[i] = now
	for turn: int in 8:
		for i: int in range(held_to, LINKS):
			var span: Vector3 = _points[i + 1] - _points[i]
			var length: float = link if _held else run / LINKS
			var error: Vector3 = span - span.normalized() * length
			if i == held_to:
				_points[i + 1] -= error
			else:
				_points[i] += error * 0.5
				_points[i + 1] -= error * 0.5
	# A thick rope does not kink: each point leans towards the middle of its neighbours.
	for i: int in range(held_to + 1, LINKS):
		_points[i] = _points[i].lerp((_points[i - 1] + _points[i + 1]) * 0.5, STIFF)
	if not _held:
		_points[0] = pivot


## Puts what [method hold] said on screen.
func draw() -> void:
	if not is_inside_tree():
		return
	if _points.is_empty():
		_lay_straight()
	if _held:
		_pin()
	global_transform = Transform3D.IDENTITY
	var box: AABB = AABB(_points[0], Vector3.ZERO)
	for point: Vector3 in _points:
		box = box.expand(point)
	custom_aabb = box.grow(0.2)
	var run: Vector3 = _points[LINKS] - _points[0]
	var side: Vector3 = run.cross(Vector3.RIGHT)
	_look.set_shader_parameter(&"side", Vector3.BACK if side.length() < 0.01
			else run.cross(side).normalized())
	_look.set_shader_parameter(&"centres", _points)
	drawn.emit()


func _lay_straight() -> void:
	var pivot: Vector3 = _grips[0]
	var way: Vector3 = pivot.direction_to(_grips[1])
	var run: float = pivot.distance_to(_grips[1]) + tail
	_points.resize(LINKS + 1)
	for i: int in LINKS + 1:
		_points[i] = pivot + way * (run * i / LINKS)
	_previous = _points.duplicate()


# The run from the pivot through both hands, where nothing is simulated.
func _pin() -> void:
	var top: int = LINKS - TAIL_LINKS - 1
	var below: Vector3 = _points[LINKS - TAIL_LINKS]
	for i: int in top + 1:
		var along: float = float(i) / top
		_previous[i] = _points[i]
		_points[i] = _grips[0].lerp(_grips[1], along) + _wave * sin(along * PI)
	_previous[top + 1] = below
	_points[top + 1] = _grips[2]
	# The loose end comes with the hand.
	var moved: Vector3 = _grips[2] - below
	for i: int in range(top + 2, LINKS + 1):
		_points[i] += moved
		_previous[i] += moved
