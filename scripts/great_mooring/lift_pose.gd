extends RefCounted
## The player's hands and the counterweighted shutter share the clock of the lift.
## Both twins' clips are baked in Blender by tools/anim/lift_clips.py.

const BOY: String = "res://assets/placeholder/anims/lift/boy/Lift_Shutter.glb"
const GIRL: String = "res://assets/placeholder/anims/lift/girl/Lift_Shutter.glb"
## The second version of the lift, to compare (tools/anim/lift_clips_new.py): it differs in
## how the hands let go and come down.
const BOY_NEW: String = "res://assets/placeholder/anims/lift/boy/Lift_Shutter_New.glb"
const GIRL_NEW: String = "res://assets/placeholder/anims/lift/girl/Lift_Shutter_New.glb"
const CLIP: StringName = &"Lift_Shutter"
const REACH: float = 0.36
const REST: float = 0.48
const CONTACT: float = 0.53
const HEAVE: float = 0.80
const RELEASE: float = 1.60
const DURATION: float = 2.40

## Whether to play the second version ([member Expedition.new_door_lift]).
static var plays_new: bool = false

var _knife: Duellist
var _body: CharacterModel
var _clock: AnimationPlayer
var _mode: AnimationMixer.AnimationCallbackModeProcess
var _time: float = 0.0


static func rise(seconds: float) -> float:
	# The counterweight takes the strain as the fingers peel back.
	var first: float = smoothstep(HEAVE, RELEASE + 0.10, seconds)
	var last: float = smoothstep(RELEASE, 2.10, seconds)
	return 0.90 * first + 1.65 * last


func prepare(player: Player3D) -> void:
	finish()
	# Free the knife hand on approach, before the fingers turn to meet the bar.
	var fighter: Duellist = player.get_node_or_null(^"Duellist") as Duellist
	if fighter and not fighter.knife_put_by:
		_knife = fighter
		_knife.knife_put_by = true


func start(player: Player3D) -> void:
	var body: CharacterModel = player.get_node_or_null(^"Model/Character") as CharacterModel
	var is_boy: bool = Game.look == PlayerLook.Body.BOY
	var source: String = BOY if is_boy else GIRL
	if plays_new:
		source = BOY_NEW if is_boy else GIRL_NEW
	if not body or not ResourceLoader.exists(source) or not body.learn(CLIP, source):
		return
	if not body.direct(CLIP, &"hold", 0.0, 0.16):
		return
	# Carry the last stride into the crouch while the boots settle.
	body._start_carry()
	_body = body
	_clock = body._animator
	_mode = _clock.callback_mode_process
	_clock.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_time = 0.0


func sample(seconds: float) -> void:
	if not is_instance_valid(_clock):
		return
	var next: float = clampf(seconds, _time, DURATION)
	_clock.advance(next - _time)
	_time = next


func finish() -> void:
	if is_instance_valid(_clock):
		_clock.callback_mode_process = _mode
	if is_instance_valid(_body):
		_body._start_carry()
		_body.release_pose(0.15)
	if is_instance_valid(_knife):
		if is_instance_valid(_body) and _knife.is_inside_tree() and _knife.is_knife_out():
			_return_knife(_knife.knife)
		_knife.knife_put_by = false
	_knife = null
	_body = null
	_clock = null


static func _return_knife(knife: Node3D) -> void:
	# Duellist uses the handle's visibility to tell the hand to close.
	# Let that grip settle before revealing the art (or the greybox blade).
	for child: Node in knife.get_children():
		var model: Node3D = child as Node3D
		if model and model.visible and model.name in [&"KnifeModel", &"Blade"]:
			model.hide()
			model.create_tween().tween_callback(model.show).set_delay(0.14)
