extends "res://scripts/first_voyage/bay_joinery.gd"
## A good length of pine lashed across the wreck. Pull its lanyard with both
## hands before Rockclaw can get between us and the timber.

signal freed

const Guard = preload("res://scripts/first_voyage/bay_guard.gd")
const TREAD := "res://assets/third_party/tripo/stair_step/stair_step_light.fbx"
const HAUL := 1.58
const SEATED := Vector3(0.55, 0.71, 0.08)
const CANT := -0.37

var active: bool = false
var _guard: Guard
var _hero: Player3D
var _model: CharacterModel
var _time: float = 0.0
var _controls: int
var _grabs: Array[HandHold] = []
var _pulls: Array[Marker3D] = []
var _lines: Array[MeshInstance3D] = []
var _anchors: Array[Vector3] = []


func build(hero: Player3D) -> void:
	_hero = hero
	_model = hero.get_node(^"Model/Character") as CharacterModel
	_reset()
	# Long grain across the throat of the wreck, warm against the old blue paint.
	var beam := art(TREAD, Vector3.FORWARD * 0.054, Vector3(0.21, 0.108, 2.88), 0,
			Color(1.55, 1.29, 0.91))
	beam.basis = Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
	if beam.model == null:
		box(Vector3.ZERO, Vector3(2.88, 0.21, 0.108), faded)
	for sign_x: float in [-1.0, 1.0]:
		for wrap: int in 4:
			var loop := ring(Vector3((1.12 + wrap * 0.037) * sign_x, 0, 0),
					0.114, 0.021, ROPE)
			loop.rotation.z = PI * 0.5 + 0.035 * sin(wrap * 4.1)
			loop.scale.z = 0.66
		var line := rod(Vector3.ZERO, Vector3.UP, 0.019, ROPE)
		line.hide()
		_lines.append(line)
		_anchors.append(Vector3(1.17 * sign_x, 0, 0.085))
		_pulls.append(spot("Grip", Vector3.ZERO))


func nearby() -> bool:
	if not visible or active or not _hero.is_on_floor():
		return false
	var feet := get_parent_node_3d().to_local(_hero.global_position)
	return feet.z > 0.02 and feet.z < 1.76 and absf(feet.x - SEATED.x) < 1.52 \
			and absf(feet.y) < 0.73


func start(crab: Guard) -> void:
	if active or not _hero.controls_enabled:
		return
	active = true
	_guard = crab
	_time = 0.0
	_controls = _hero.take_controls()
	_hero.turn_towards(global_position, 0.22)
	# The twins already have the crouch and upward heave for a chest.
	# Both palms take the slack, pull in, then release when the knot slips.
	_model.act(&"Chest_Open", 0.0, 0.0, HAUL, CharacterModel.Pose.IDLE, 0.15)
	if _model.skeleton != null:
		for i: int in 2:
			var hand := HandHold.take(_model, i == 0, _pulls[i])
			hand.body = _model
			hand.elbow_pole = Vector3(-0.6 if i == 0 else 0.6, -1.0, 0)
			hand.amount = 0
			_grabs.append(hand)
	_haul(0)


func _physics_process(delta: float) -> void:
	if not active:
		return
	if not _hero.holds_controls(_controls) or not _guard.can_salvage():
		cancel()
		return
	_time += delta
	_haul(_time / HAUL)
	if _time >= HAUL:
		cancel()
		hide()
		freed.emit()


func _haul(t: float) -> void:
	var tug := smoothstep(0.26, 0.49, t) - 0.58 * smoothstep(0.5, 0.63, t) \
			+ 0.78 * smoothstep(0.65, 0.92, t)
	var lift := smoothstep(0.7, 1.0, t)
	position = SEATED + Vector3(0, 0.08 * lift, 0.045 * tug + 0.19 * lift)
	rotation.z = CANT + tug * 0.048 + 0.18 * lift
	var forward := (global_position - _hero.global_position).slide(Vector3.UP).normalized()
	var across := forward.cross(Vector3.UP)
	var handle := _hero.global_position + Vector3.UP * (0.70 + 0.075 * tug) \
			+ forward * (0.48 - 0.12 * tug)
	for i: int in 2:
		var side := -1.0 if i == 0 else 1.0
		var tie := to_global(_anchors[i])
		var grip := handle + across * side * 0.14
		var axis := (tie - grip).normalized()
		var palm := -side * across.slide(axis).normalized()
		var fingers := palm.cross(axis) * side
		_pulls[i].global_transform = Transform3D(Basis(fingers.cross(palm), fingers, palm), grip)
		var line := _lines[i]
		line.visible = t > 0.20 and t < 0.97
		var tail := grip - axis * 0.075
		line.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, axis))
				.scaled_local(Vector3(1, tail.distance_to(tie), 1)), tail.lerp(tie, 0.5))
		if i < _grabs.size():
			var squeeze := smoothstep(0.19, 0.29, t) * (1.0 - smoothstep(0.88, 0.97, t))
			_grabs[i].curl = HandHold.CUPPED.lerp(HandHold.FIST, squeeze)
			_grabs[i].amount = smoothstep(0.04 + 0.04 * i, 0.23, t) * (1 - smoothstep(0.91, 1, t))


func cancel() -> void:
	if not active:
		return
	active = false
	for grab: HandHold in _grabs:
		grab.amount = 0.0
		grab.queue_free()
	_grabs.clear()
	_model.stop_acting(&"Chest_Open", 0.23)
	_hero.give_back_controls(_controls)
	_reset()


func _reset() -> void:
	position = SEATED
	rotation.z = CANT
	for line: MeshInstance3D in _lines:
		line.hide()
