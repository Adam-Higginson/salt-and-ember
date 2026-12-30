extends RefCounted
## The player's hands and the counterweighted shutter share the clock of the lift.
## Both twins' clips are baked in Blender by tools/anim/lift_clips.py.

const BOY: String = "res://assets/placeholder/anims/lift/boy/Lift_Shutter.glb"
const GIRL: String = "res://assets/placeholder/anims/lift/girl/Lift_Shutter.glb"
const CLIP: StringName = &"Lift_Shutter"
const REACH: float = 0.36
const REST: float = 0.48
const CONTACT: float = 0.53
const HEAVE: float = 0.80
const RELEASE: float = 1.60
const DURATION: float = 2.40

var _body: CharacterModel
var _clock: AnimationPlayer
var _mode: AnimationMixer.AnimationCallbackModeProcess
var _time: float = 0.0


static func rise(seconds: float) -> float:
	# The counterweight takes the strain as the fingers peel back.
	var first: float = smoothstep(HEAVE, RELEASE + 0.10, seconds)
	var last: float = smoothstep(RELEASE, 2.10, seconds)
	return 0.90 * first + 1.65 * last


func start(player: Player3D) -> void:
	finish()
	var body: CharacterModel = player.get_node_or_null(^"Model/Character") as CharacterModel
	var source: String = BOY if Game.look == PlayerLook.Body.BOY else GIRL
	if not body or not ResourceLoader.exists(source) or not body.learn(CLIP, source):
		return
	if not body.direct(CLIP, &"hold", 0.0, 0.16):
		return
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
		_body.release_pose(0.15)
	_body = null
	_clock = null
