class_name SafeReturn
extends Node
## Gets you out of anywhere the hook can drop you with no way out (#873): if you
## push more than one way and get nowhere, or fall out of the world, the screen
## dips and you're back where you last walked. The home island's [ShoreGuard]
## does the same at the waterline.

signal brought_back

## Footings nearer than this are the same place, in metres.
const APART: float = 1.5
const KEPT: int = 6
## Going faster than this, in metres per second, is getting somewhere, and wipes out
## time spent stuck this many times as fast as it built up.
const FREE_PACE: float = 0.6
const FREEING: float = 3.0

@export var player: Player3D
@export var fade: ScreenFade
## How long you can push and get nowhere, in seconds, and what counts as nowhere.
@export var stuck_seconds: float = 2.5
@export var stuck_reach: float = 0.8
## Below this is out of the world.
@export var bottom: float = -3.0

var _footings: PackedVector3Array = []
var _from: Vector3 = Vector3.INF
var _pushed: float = 0.0
var _first: Vector3 = Vector3.ZERO
var _tried_another: bool = false
var _helping: bool = false


func _ready() -> void:
	_footings.append(player.global_position)


func _physics_process(delta: float) -> void:
	if _helping:
		return
	var here: Vector3 = player.global_position
	if here.y < bottom:
		_bring_back()
		return
	if not player.controls_enabled:
		return
	if player.is_on_floor() and (_footings.is_empty()
			or _footings[_footings.size() - 1].distance_to(here) > APART):
		_footings.append(here)
		if _footings.size() > KEPT:
			_footings.remove_at(0)
	if here.distance_to(_from) > stuck_reach:
		_from = here
		_pushed = 0.0
		_first = Vector3.ZERO
		_tried_another = false
		return
	if player.get_real_velocity().slide(Vector3.UP).length() > FREE_PACE:
		# Small steps about, as when lining up a shot, aren't being stuck.
		_pushed = maxf(0.0, _pushed - delta * FREEING)
		if _pushed <= 0.0:
			_first = Vector3.ZERO
			_tried_another = false
		return
	var push: Vector3 = player.stick_direction()
	if push.length() < 0.5:
		return
	_pushed += delta
	if _first.is_zero_approx():
		_first = push.normalized()
	elif _first.dot(push.normalized()) < 0.5:
		_tried_another = true
	if _pushed >= stuck_seconds and _tried_another:
		_bring_back()


func _bring_back() -> void:
	var to: Vector3 = Vector3.INF
	for i: int in range(_footings.size() - 1, -1, -1):
		if _footings[i].distance_to(player.global_position) > APART:
			to = _footings[i]
			break
	if not to.is_finite():
		_pushed = 0.0
		return
	_helping = true
	var controls: int = player.take_controls()
	if fade != null:
		await fade.fade_out(0.3)
	player.global_position = to + Vector3.UP * 0.05
	player.reset_motion()
	player.reset_physics_interpolation()
	player.give_back_controls(controls)
	if fade != null:
		await fade.fade_in(0.4)
	_from = Vector3.INF
	_helping = false
	brought_back.emit()
