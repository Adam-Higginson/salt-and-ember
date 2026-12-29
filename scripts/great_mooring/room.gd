extends "res://scripts/great_mooring/blockout.gd"
## Each room owns its puzzle. The expedition carries only completed milestones.

signal travelled(destination: int)
signal recorded
signal message_sent(message: String, seconds: float)

var player: Player3D
var clem: Crewmate
var previous: int
var room_id: int
var flags: Dictionary[String, bool] = {}
var follow: bool = true
var spawn: Vector3 = Vector3(0, 0.05, 8)
var look: Vector3 = Vector3.ZERO
var prompt: String = ""
var _closest: float = INF
var _target: Vector3
var _choice: Vector3
var _pressed: bool


func advance(delta: float) -> void:
	# Use last frame's visible choice so overlapping handles never both activate.
	_pressed = not prompt.is_empty() and Input.is_action_just_pressed(&"interact")
	_choice = _target
	_closest = INF
	prompt = ""
	tick(delta)


func tick(_delta: float) -> void:
	pass


func arrived() -> void:
	pass


func done(key: String) -> bool:
	return flags.get(key, false)


func mark(key: String) -> void:
	if not done(key):
		flags[key] = true
		recorded.emit()


func go(destination: int) -> void:
	travelled.emit(destination)


func say(message: String, seconds: float = 3.5) -> void:
	message_sent.emit(message, seconds)


func use(at: Vector3, label: String, reach: float = 2.1) -> bool:
	var distance: float = player.global_position.distance_to(at)
	if distance > reach:
		return false
	if distance < _closest:
		_closest = distance
		_target = at
		prompt = label
	if _pressed and at.distance_to(_choice) < 0.35:
		_pressed = false
		return true
	return false


func near(at: Vector3, reach: float = 2.1) -> bool:
	return player.global_position.distance_to(at) < reach


func lamp(at: Vector3, color: Color = GLOW, reach: float = 8.0, energy: float = 2.0) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	add_child(light)
