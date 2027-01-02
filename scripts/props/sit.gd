class_name Sit
extends Node3D
## A place to sit and look (#301): Interact sits you down, the camera
## settles on its framing, the music starts, and any button gets you up
## again. The home island's is at the summit mooring stone, looking down the
## chain to the buoy and the sun on the water. Built to be dropped on any
## island.
##
## Scene: [code]Reach[/code] (an [Interactable3D]: where you stand to use
## it), [code]Seat[/code] (a [Marker3D]: where you sit, facing along -Z),
## [code]View[/code] (a [Camera3D]: the framing, which the camera swings to)
## and [code]Music[/code] (an [AudioStreamPlayer]).
##
## With [member looks_freely] there is no framing and no music: you keep the camera, and get up
## by walking off or with Interact, jump or back. That is a seat for listening, and the [Hush] of the place knows you're in it.
## Its scene needs no View or Music. Somewhere that offers its own prompts, as First Voyage does,
## asks [method at] for the seat to offer, shows what it [method says] and passes on the [method press].
##
## Anything in the group [constant HIDDEN_GROUP] (the HUD, the help text) is
## hidden while you sit, and shown again after.

## The group of screen furniture (a CanvasItem or CanvasLayer) hidden while
## you sit.
const HIDDEN_GROUP: StringName = &"hides_while_sitting"
## Every seat that keeps the camera free.
const SEATS: StringName = &"listening_seats"
## Nearer than this to one of those, sitting comes before whatever else is in reach, in metres.
const AT_HAND: float = 1.2

## Emitted when you've sat down.
signal sat
## Emitted when you're up again and in control.
signal stood

## What Interact says.
@export var prompt_text: String = "Sit and watch the sunset"
## Seconds the camera takes to swing to the framing, and back.
@export var swing_seconds: float = 2.0
## Seconds after sitting before a button gets you up (so the press that sat
## you down doesn't stand you up again).
@export var settle_seconds: float = 1.2
## Seconds the music takes to fade in and out.
@export var music_fade: float = 3.0
## How loud the music is at its fullest, in decibels.
@export var music_db: float = -8.0
## You keep the camera and get up by moving, for somewhere to sit and listen.
@export var looks_freely: bool = false
## The flag that closes this seat once it's set. Empty for one that never closes.
@export var closed_by: StringName = &"home_first_watch"

## What a seat that keeps the camera free turns it to, like a fire. Empty looks out ahead and up.
@export var faces: Node3D = null

## How long it says which button gets you up, in seconds.
const TELLS: float = 4.0
## What a seat to listen in turns the view to: this far out from it and this far up, in metres.
const VIEW_OFF: float = 10.0
const VIEW_UP: float = 4.0
## How gently, and for how long, in seconds.
const VIEW_PACE: float = 2.2
const VIEW_SECONDS: float = 2.4
## How long the sitter takes to turn round to it, in seconds.
const TURNS: float = 0.3

var _player: Player3D = null
## The stick has been let go of since you sat down, so that walking up to it isn't walking off.
var _let_go: bool = false
var _sitting: bool = false
# What Player3D.take_controls gave, to tell whether something else has had them since.
var _controls: int = -1
var _since: float = 0.0
var _rest: Transform3D
var _rest_fov: float = 50.0
var _tween: Tween = null
var _music_tween: Tween = null
## What was hidden for the sit, and whether it was showing.
var _hidden: Dictionary[Node, bool] = {}

@onready var _reach: Interactable3D = $Reach
@onready var _seat: Marker3D = $Seat
@onready var _view: Camera3D = get_node_or_null(^"View")
@onready var _music: AudioStreamPlayer = get_node_or_null(^"Music")


func _ready() -> void:
	_reach.interacted.connect(use)
	_reach.describe_interact = func(_player_in: Player3D) -> String: return prompt()
	if _view != null:
		_rest = _view.global_transform
		_rest_fov = _view.fov
	set_process_unhandled_input(false)
	set_process(false)
	if looks_freely:
		add_to_group(SEATS)
	_loop_music()


func _process(delta: float) -> void:
	_since += delta
	if not looks_freely:
		return
	if not _player.holds_controls(_controls):
		# A scene or somebody talking has them now: just stop sitting.
		stand_up()
		return
	var push: float = Input.get_vector("move_left", "move_right", "move_up", "move_down").length()
	_let_go = _let_go or push < 0.2
	if _let_go and _since >= settle_seconds and push > 0.5:
		stand_up()
	elif _since >= TELLS:
		_say("")


func _unhandled_input(event: InputEvent) -> void:
	if not _sitting or _since < settle_seconds:
		return
	if _gets_up(event) if looks_freely else _is_press(event):
		get_viewport().set_input_as_handled()
		stand_up()


func _gets_up(event: InputEvent) -> bool:
	return [&"interact", &"jump", &"ui_cancel", &"menu_back"].any(
			func(action: StringName) -> bool: return event.is_action_pressed(action))


# What the corner says Interact does, while you keep the camera.
func _say(words: String) -> void:
	var detector: InteractionDetector3D = \
			_player.get_node_or_null(^"InteractionDetector") as InteractionDetector3D
	if detector != null and _sitting:
		detector.set_busy(words, "")
	elif detector != null:
		detector.clear_busy()


# Whether [param event] is a key, mouse button or pad button going down.
func _is_press(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	if key != null:
		return key.pressed and not key.echo
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse != null:
		return mouse.pressed
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	return pad != null and pad.pressed


## What Interact says, or "" while you're sitting.
func prompt() -> String:
	return "" if _sitting or _is_closed() else prompt_text


## The seat [param player] is in, or else the nearest one at hand to sit in, or null.
static func at(player: Player3D) -> Sit:
	var nearest: Sit = null
	for node: Node in player.get_tree().get_nodes_in_group(SEATS):
		var seat: Sit = node as Sit
		if seat.is_sitting():
			return seat
		if not player.controls_enabled or not player.is_on_floor() or seat.prompt().is_empty():
			continue
		var away: float = seat.away_from(player)
		if away < AT_HAND and (nearest == null
				or away < nearest.away_from(player)):
			nearest = seat
	return nearest


## How far [param player] is from where you sit, in metres.
func away_from(player: Player3D) -> float:
	return player.global_position.distance_to(_seat.global_position)


## What Interact does here now: sits you down or, for a little while after that, gets you up.
func says() -> String:
	if _sitting:
		return "Get up" if _since < TELLS else ""
	return prompt()


## Interact, for somewhere that offers its own prompts.
func press(player: Player3D) -> void:
	if not _sitting:
		use(player)
	elif _since >= settle_seconds:
		stand_up()


## Whether you're sitting here.
func is_sitting() -> bool:
	return _sitting


## Sits [param player] down: they're set on the seat and held, the camera
## swings to the framing and the music fades in.
func use(player: Player3D) -> void:
	if _sitting or _is_closed():
		return
	_sitting = true
	_player = player
	_since = 0.0
	set_process(true)
	set_process_unhandled_input(true)
	if looks_freely:
		_controls = player.take_controls()
	else:
		player.controls_enabled = false
	player.global_position = _seat.global_position
	player.velocity = Vector3.ZERO
	# The model turns on its own inside the player, so it is the one to point.
	player.turn_towards(_seat.global_position - _seat.global_basis.z, TURNS)
	if looks_freely:
		_let_go = false
		_look_out(player)
		_say("Get up")
		_settle_down(true)
		sat.emit()
		return
	_hide_screen()
	_swing_to_view()
	_start_music()
	sat.emit()


## Gets up: the camera swings back, the music fades, and you're in control.
func stand_up() -> void:
	if not _sitting:
		return
	_sitting = false
	set_process(false)
	set_process_unhandled_input(false)
	if looks_freely:
		_say("")
		_settle_down(false)
		_player.give_back_controls(_controls)
		stood.emit()
		return
	_fade_music(-60.0, true)
	_swing_back()


# Eases the view round to what the seat looks out on. Moving the view takes it back.
func _look_out(player: Player3D) -> void:
	var at: Vector3 = faces.global_position if faces != null else \
			_seat.global_position - _seat.global_basis.z * VIEW_OFF + Vector3.UP * VIEW_UP
	player.camera_rig.show_point(at, VIEW_PACE, VIEW_SECONDS)


func _is_closed() -> bool:
	return not closed_by.is_empty() and Game.dialogue.is_set(closed_by)


# Down on the seat in their own body, where they have a clip for it, and the place told.
func _settle_down(down: bool) -> void:
	Hush.sit(get_tree(), _seat.global_position, down)
	_player.reset_physics_interpolation()
	var body: CharacterModel = _player.get_node_or_null(^"Model/Character") as CharacterModel
	if body == null:
		return
	if down:
		body.direct(&"Sitting_Idle", &"loop", 0.0, 0.45)
	else:
		body.release_pose(0.35)


func _swing_to_view() -> void:
	var from: Camera3D = get_viewport().get_camera_3d()
	if from != null:
		_view.global_transform = from.global_transform
		_view.fov = from.fov
	_view.make_current()
	_kill_tween()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN_OUT)
	var start: Transform3D = _view.global_transform
	var start_fov: float = _view.fov
	_tween.tween_method(func(t: float) -> void:
			_view.global_transform = Transform3D(
					start.basis.slerp(_rest.basis, t), start.origin.lerp(_rest.origin, t))
			_view.fov = lerpf(start_fov, _rest_fov, t), 0.0, 1.0, swing_seconds)


func _swing_back() -> void:
	_kill_tween()
	var rig_camera: Camera3D = _player.camera_rig.camera
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var start: Transform3D = _view.global_transform
	var start_fov: float = _view.fov
	_tween.tween_method(func(t: float) -> void:
			var goal: Transform3D = rig_camera.global_transform
			_view.global_transform = Transform3D(
					start.basis.slerp(goal.basis, t), start.origin.lerp(goal.origin, t))
			_view.fov = lerpf(start_fov, rig_camera.fov, t), 0.0, 1.0, swing_seconds * 0.5)
	_tween.tween_callback(_finish_standing)


func _finish_standing() -> void:
	_player.camera_rig.camera.make_current()
	_view.global_transform = _rest
	_view.fov = _rest_fov
	_player.controls_enabled = true
	_show_screen()
	stood.emit()


func _hide_screen() -> void:
	_hidden.clear()
	for node: Node in get_tree().get_nodes_in_group(HIDDEN_GROUP):
		var item: CanvasItem = node as CanvasItem
		var layer: CanvasLayer = node as CanvasLayer
		if item != null:
			_hidden[node] = item.visible
			item.visible = false
		elif layer != null:
			_hidden[node] = layer.visible
			layer.visible = false


func _show_screen() -> void:
	for node: Node in _hidden:
		if not is_instance_valid(node):
			continue
		var was_showing: bool = _hidden[node]
		var item: CanvasItem = node as CanvasItem
		var layer: CanvasLayer = node as CanvasLayer
		if item != null:
			item.visible = was_showing
		elif layer != null:
			layer.visible = was_showing
	_hidden.clear()


# The music plays round and round while you sit: a WAV needs its loop set.
func _loop_music() -> void:
	if _music == null:
		return
	var wav: AudioStreamWAV = _music.stream as AudioStreamWAV
	if wav == null:
		return
	wav = wav.duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	# Whatever the import compressed it to, the length in seconds times the
	# rate is the sample count the loop wants.
	wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
	_music.stream = wav


func _start_music() -> void:
	if _music == null or _music.stream == null:
		return
	_music.volume_db = -60.0
	_music.play()
	_fade_music(music_db, false)


func _fade_music(db: float, stop_after: bool) -> void:
	if _music == null:
		return
	# One fade at a time: an old fade-out must not stop a new sit's music.
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", db, music_fade)
	if stop_after:
		_music_tween.tween_callback(_music.stop)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
