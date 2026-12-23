class_name Sneaker
extends Node3D
## Sneaking and noise (#873). C crouches and stands up again;
## on a controller, easing the stick gently is enough. Everything the player
## does makes a noise that carries so many metres, and anything with ears in
## [constant EARS] hears it if it's that near.
##
## Put it after the player in the scene: it slows them after the [Duellist] has
## set how fast they go.

const EARS: StringName = &"ears"
const ACTION: StringName = &"sneak"
## How fast you creep, as a share of your walk.
const PACE: float = 0.5
## How far each kind of step carries, in metres.
const CREEP: float = 1.2
const WALK: float = 5.0
const RUN: float = 12.0
const LAND: float = 8.0
const CUT: float = 7.0
## A stick pushed less than this far is a creep.
const GENTLE_STICK: float = 0.6

@export var player: Player3D
## Whether they can crouch. Off, it only makes their noises.
@export var can_sneak: bool = true

## How far the noise being made now carries, in metres.
var loudness: float = 0.0

var _toggled: bool = false
var _burst: float = 0.0
var _bend: SneakBend = null

@onready var _duellist: Duellist = player.get_node("Duellist") as Duellist
@onready var _character: CharacterModel = player.get_node("Model/Character") as CharacterModel


## Makes a noise at [param at] that carries [param metres].
static func noise(tree: SceneTree, at: Vector3, metres: float) -> void:
	if metres > 0.0:
		tree.call_group(EARS, &"hear", at, metres)


func _ready() -> void:
	# Added only where there is a Sneaker, so everywhere else the controls are as they were.
	if not InputMap.has_action(ACTION):
		InputMap.add_action(ACTION)
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = KEY_C
		InputMap.action_add_event(ACTION, key)
	player.landed.connect(func(drop: float, _from: Vector3) -> void:
		if drop > 0.4:
			burst(LAND * (0.5 if is_sneaking() else 1.0)))
	_duellist.cut_started.connect(func(_cut: KnifeCut) -> void: burst(CUT))
	_duellist.hurt.connect(func(_halves: int) -> void: _toggled = false)


func _unhandled_input(event: InputEvent) -> void:
	if can_sneak and event.is_action_pressed(ACTION) and player.controls_enabled:
		get_viewport().set_input_as_handled()
		_toggled = not _toggled


func _physics_process(delta: float) -> void:
	if player.is_sprinting() or player.is_dodging():
		_toggled = false
	if _toggled:
		player.stride_factor *= PACE
	var made: float = maxf(_steps(), _burst)
	_burst = 0.0
	noise(get_tree(), player.global_position, made)
	# It rings on a moment, so the meter can be read.
	loudness = maxf(made, move_toward(loudness, 0.0, 16.0 * delta))


func _process(delta: float) -> void:
	if _bend == null or not is_instance_valid(_bend):
		_bend = SneakBend.fit(_character)
	if _bend != null:
		_bend.amount = move_toward(_bend.amount, 1.0 if is_sneaking() else 0.0, delta * 5.0)


## Whether they're crouched, by the key or a gentle stick.
func is_sneaking() -> bool:
	if not can_sneak or not player.controls_enabled or not player.is_on_floor():
		return false
	var stick: float = Input.get_vector("move_left", "move_right", "move_up", "move_down").length()
	return _toggled or (stick > 0.05 and stick < GENTLE_STICK)


## A single sound, such as a landing.
func burst(metres: float) -> void:
	_burst = maxf(_burst, metres)


func _steps() -> float:
	if not player.controls_enabled or not player.is_on_floor():
		return 0.0
	var pace: float = player.get_real_velocity().slide(Vector3.UP).length()
	if is_sneaking():
		return CREEP * minf(1.0, pace / (player.speed * PACE))
	if pace <= player.speed:
		return WALK * pace / player.speed
	return remap(pace, player.speed, player.speed * player.sprint_factor, WALK, RUN)
