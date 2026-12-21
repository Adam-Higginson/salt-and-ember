class_name ReturningFleet
extends Node
## During the title the three existing ships sail freely. Once ashore, each
## discovery lets them close a little more of the distance to the reef.
## They can never land by waiting, even when the player spends hours exploring.

## A course in the coordinates of FarWorld/Ships. Keep the anchorage outside
## the rowing area so the boat cannot run into a distant, non-solid hull.
const ANCHORAGES: Dictionary[StringName, Vector3] = {
	&"ShipLeft": Vector3(-108.0, 0.2, -268.0),
	&"ShipRight": Vector3(100.0, 0.2, -218.0),
	&"ShipTiny": Vector3(-25.0, 0.2, -327.0),
}

@export var ships_path: NodePath = ^"../../FarWorld/Ships"
## Speed of the leading vessel, in metres per second.
@export_range(1.0, 12.0) var speed: float = 5.5

var dialogue: DialogueState
var _courses: Array[Course] = []
var _target: float = 0.0


func _ready() -> void:
	set_process(false)
	var ships: Node = get_node_or_null(ships_path)
	if ships == null:
		# The cast is also previewed on its own, without the ocean.
		return
	for ship_name: StringName in ANCHORAGES:
		var ship: FarShip = ships.get_node_or_null(NodePath(ship_name)) as FarShip
		if ship != null:
			_courses.append(Course.new(ship, ANCHORAGES[ship_name]))
	if dialogue == null:
		dialogue = Game.dialogue
	dialogue.flag_changed.connect(_on_flag_changed)
	dialogue.restored.connect(_restore)
	_restore()


func _process(delta: float) -> void:
	advance(delta)


## Hold at the next approach point even if the player lingers.
func advance(delta: float) -> void:
	if _target <= 0.0:
		return
	var moving: bool = false
	for course: Course in _courses:
		if course.sail(_target, speed, delta):
			moving = true
	set_process(moving)


func _on_flag_changed(_flag: StringName, _value: int) -> void:
	var next: float = _progress()
	if next == _target:
		return
	if next == 0.0:
		_restore()
		return
	if _target == 0.0:
		for course: Course in _courses:
			course.depart()
	_target = next
	set_process(true)


func _restore() -> void:
	set_process(false)
	_target = _progress()
	for course: Course in _courses:
		course.reset()
		if _target > 0.0:
			course.depart()
			course.place_at(_target)


func _progress() -> float:
	if dialogue.is_set(&"home_reported") or dialogue.is_set(&"find_twins_flag"):
		return 1.0
	if dialogue.is_set(&"home_welcome"):
		return 0.92
	if dialogue.is_set(&"home_helped"):
		return 0.81
	if dialogue.is_set(&"home_notice"):
		return 0.68
	if dialogue.is_set(&"find_hideout_spyglass"):
		return 0.54
	if dialogue.is_set(&"quest.home_errand.started"):
		return 0.36
	return 0.0


class Course:
	var ship: FarShip
	var anchor: Vector3
	var original: Vector3
	var origin: Vector3
	var bearing: float
	var drift: float
	var heading: float
	var flag: Color


	func _init(vessel: FarShip, berth: Vector3) -> void:
		ship = vessel
		anchor = berth
		original = ship.position
		drift = ship.speed
		heading = ship.heading_degrees
		flag = ship.flag_color


	func reset() -> void:
		ship.position = original
		ship.speed = drift
		ship.heading_degrees = heading
		if ship.flag_color != flag:
			ship.flag_color = flag


	func depart() -> void:
		origin = ship.position
		var toward: Vector3 = anchor - origin
		bearing = atan2(toward.x, -toward.z)
		ship.speed = 0.0
		ship.flag_color = Color("19518c")
		# A built hull has a separate cloth quad. The painted ships carry
		# their own tapered mesh on the same mast pivot.
		var mast: Node3D = ship.get_node(^"Body/Pennant") as Node3D
		var cloth: MeshInstance3D = mast as MeshInstance3D
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = preload("res://shaders/returner_flag.gdshader")
		if cloth != null:
			cloth.scale *= Vector3(1.0, 1.9, 1.2)
			paint.set_shader_parameter("streamer", true)
		else:
			cloth = mast.get_node(^"Cloth") as MeshInstance3D
			cloth.scale = Vector3(1.5, 2.7, 1.0)
			cloth.position.z *= 1.5
			paint.set_shader_parameter("length_m", ship.hull_length)
		cloth.material_override = paint


	func place_at(fraction: float) -> void:
		ship.position = origin.lerp(anchor, fraction)
		ship.heading_degrees = wrapf(rad_to_deg(bearing), 0.0, 360.0)


	func sail(fraction: float, speed: float, delta: float) -> bool:
		var goal: Vector3 = origin.lerp(anchor, fraction)
		var distance: float = origin.distance_to(anchor)
		# Keep the escorts abreast. Otherwise the nearest vessel would
		# stop for long stretches while the smaller one caught up.
		var step: float = speed * delta * distance / 430.0
		var turn: float = deg_to_rad(18.0) * delta
		var current: float = deg_to_rad(ship.heading_degrees)
		var heading_now: float = rotate_toward(current, bearing, turn)
		ship.heading_degrees = wrapf(rad_to_deg(heading_now), 0.0, 360.0)
		ship.position = ship.position.move_toward(goal, step)
		return not ship.position.is_equal_approx(goal) or not is_zero_approx(
				angle_difference(heading_now, bearing))
