extends Node
## Optional automated sparring partner for recording the real encounter.
## Launch arena.tscn with -- --hollow-demo. F6 always leaves control to the player.

var _elapsed: float = 0.0
var _last: int = -1
var _next_cut: float = 0.0
var _blocked: bool = false
var _camera: Camera3D
var _detail: bool = false

@onready var _enemy: Crab = $"../Hollow"
@onready var _hero: Player3D = $"../Player"
@onready var _hud: CanvasLayer = $"../Hud3D"


func _ready() -> void:
	if not "--hollow-demo" in OS.get_cmdline_user_args():
		set_physics_process(false)
		return
	_detail = "--hollow-detail" in OS.get_cmdline_user_args()
	_camera = Camera3D.new()
	_hud.hide()
	add_child(_camera)
	_camera.position = Vector3(0.52, 1.18, 4.95)
	_camera.look_at(Vector3.UP * 0.96)
	_camera.fov = 36.0
	_camera.make_current()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _detail:
		var track: float = smoothstep(1.65, 3.65, _elapsed)
		_camera.position = Vector3(-2.25 + 0.8 * track, 0.46 - 0.16 * track, 2.96)
		_camera.look_at(Vector3(-0.67, 0.78 - 0.43 * smoothstep(1.78, 2.35, _elapsed), 0.96))
		_camera.fov = 49.0
		if _elapsed > 4.06:
			get_tree().quit()
		return
	if is_instance_valid(_camera):
		var close: float = smoothstep(0.06, 1.65, _elapsed) * (1.0 - smoothstep(1.66, 2.58, _elapsed))
		var drop: float = smoothstep(1.55, 3.25, _elapsed)
		_camera.position = Vector3(0.52 - 0.28 * drop, 1.18 + 0.29 * close - 0.52 * drop,
				4.95 - 1.94 * close - 0.44 * drop)
		_camera.look_at(Vector3.UP * (0.96 + 0.52 * close - 0.14 * drop))
	if _elapsed > 3.73 and is_instance_valid(_camera):
		_camera.free()
		_hud.show()
		_button(&"lock_on", true)
	if not is_instance_valid(_enemy):
		Input.action_release("move_up")
		get_tree().quit()
		return
	var cycle: CrabCycle = _enemy.cycle
	if _last != cycle.state:
		var fighter: Duellist = _hero.get_node("Duellist") as Duellist
		print("Hollow duel ", snappedf(_elapsed, 0.01), " ", CrabCycle.State.keys()[cycle.state],
				" hp=", _enemy.health_left(), " hearts=", fighter.hearts.halves,
				" locked=", _hero.lock_target == _enemy)
		_last = cycle.state
		_blocked = false
	# Let the first attack land. Read the raised hand on the next one.
	if _elapsed > 7.0 and cycle.state == CrabCycle.State.WINDUP and cycle.progress > 0.88 \
			and not _blocked:
		_button(&"parry", true)
		_button(&"parry", false)
		_blocked = true
	if cycle.is_open() and _elapsed >= _next_cut:
		_button(&"use_tool", true)
		_button(&"use_tool", false)
		_next_cut = _elapsed + 0.34
	if cycle.is_open() and _enemy.position.distance_to(_hero.position) > 1.62:
		Input.action_press("move_up")
	else:
		Input.action_release("move_up")


func _button(action: StringName, pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	get_viewport().push_input(event)
