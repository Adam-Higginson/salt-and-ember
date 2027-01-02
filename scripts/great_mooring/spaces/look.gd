extends Camera3D
## A short look at what a machine has just done. The player stands still for it, so
## nobody walks off a ledge unseeing, and any fresh press or push gives it back.
## A stick that was already held when it began doesn't count.

## Too soon to be an answer to what's on screen.
const GRACE: float = 0.25

var _player: Player3D
var _shot: Node3D
var _left: float = 0.0
var _age: float = 0.0
# Nothing gives the camera back before this: the second view has to be seen.
var _kept: float = GRACE
var _let_go: bool = false
var _cut: Tween
# Cuts straight back to the player from a far view, never flying through what's between.
var _cut_back: bool = false


## Looks at [param at] from [param from], both in the world.
func at_work(player: Player3D, from: Vector3, at: Vector3, seconds: float) -> bool:
	if not _may_begin(player):
		return false
	_place(from, at)
	if not hold(player, self, seconds, true):
		return false
	_cut_back = true
	return true


## Cuts to a second view, [param after] seconds into this one.
## Nothing the player presses ends this look for the first so many seconds.
func keep(seconds: float) -> void:
	_kept = seconds


func then(after: float, from: Vector3, at: Vector3) -> void:
	_kept = after + 1.0
	_cut = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_cut.tween_interval(after)
	_cut.tween_callback(_place.bind(from, at))


## Holds a camera that somebody else moves.
func hold(player: Player3D, shot: Node3D, seconds: float, cut: bool = false) -> bool:
	if not _may_begin(player):
		return false
	_player = player
	_shot = shot
	_left = seconds
	_age = 0.0
	_kept = GRACE
	_let_go = false
	_cut_back = false
	_player.controls_enabled = false
	_player.camera_rig.hold_shot(shot, cut)
	return true


func is_on() -> bool:
	return _shot != null


func finish(cut: bool = false) -> void:
	if _cut:
		_cut.kill()
		_cut = null
	if _shot == null:
		return
	if is_instance_valid(_player):
		_player.controls_enabled = true
		if _player.camera_rig.held_shot() == _shot:
			_player.camera_rig.release_shot(cut or _cut_back)
	_shot = null


func _place(from: Vector3, at: Vector3) -> void:
	fov = 62.0
	top_level = true
	global_transform = Transform3D(Basis.looking_at(at - from), from)
	reset_physics_interpolation()


func _may_begin(player: Player3D) -> bool:
	return _shot == null and player.controls_enabled and player.camera_rig.held_shot() == null


func _physics_process(delta: float) -> void:
	if _shot == null:
		return
	_age += delta
	_left -= delta
	var pushed: bool = Input.get_vector(&"move_left", &"move_right", &"move_up",
			&"move_down").length() > 0.4
	# In a look that keeps them a while, a stick pushed early has to be pushed again.
	var early: bool = _kept > GRACE and _age <= _kept
	_let_go = not pushed or _let_go and not early
	var asked: bool = _let_go and pushed
	for press: StringName in [&"interact", &"ui_accept", &"jump", &"lock_on"]:
		asked = asked or Input.is_action_just_pressed(press)
	if _left <= 0.0 or asked and _age > _kept:
		finish()


func _exit_tree() -> void:
	finish(true)
