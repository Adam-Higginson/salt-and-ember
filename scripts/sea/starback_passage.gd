extends Node3D
## One performance. The clip, water, spray and sound cues use the same clock.

const Spray := preload("res://scripts/sea/starback_spray.gd")
const SOUNDS: Dictionary[float, String] = {
	1.4: "res://assets/third_party/tripo/starback/roll.ogg",
	4.6: "res://assets/third_party/tripo/starback/breath.ogg",
	12.74: "res://assets/third_party/tripo/starback/runoff.ogg",
	15.84: "res://assets/third_party/tripo/starback/dive.ogg",
}

var _sea: Sea
var _clip: AnimationPlayer
var _spray: Spray
var _time: float = 0.0
var _voices: Array[AudioStreamPlayer3D] = []


func begin(surface: Sea, model: PackedScene) -> void:
	_sea = surface
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var body: Node3D = model.instantiate() as Node3D
	add_child(body)
	_clip = body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_clip.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_clip.play(_clip.get_animation_list()[0])
	_clip.advance(0.0)
	_spray = Spray.new()
	add_child(_spray)
	_spray.prepare(surface)
	var at: Vector3 = global_position
	var way: Vector3 = global_basis.z
	_sea.set_instance_shader_parameter(&"starback_route", Vector4(at.x, at.z, way.x, way.z))
	for cue: float in SOUNDS:
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		if ResourceLoader.exists(SOUNDS[cue]):
			voice.stream = load(SOUNDS[cue]) as AudioStream
		voice.unit_size = 24.0
		voice.max_distance = 140.0
		voice.max_db = 0.0
		voice.pitch_scale = 1.0
		_voices.append(voice)
		add_child(voice)


## Returns true once the last ripple has faded.
func advance(delta: float) -> bool:
	var previous: float = _time
	_time += delta
	if _time >= _clip.current_animation_length:
		return true
	_clip.advance(delta)
	_sea.set_instance_shader_parameter(&"starback_time", _time)
	_spray.draw_at(_time)
	var index: int = 0
	for cue: float in SOUNDS:
		var voice: AudioStreamPlayer3D = _voices[index]
		voice.position = Vector3(0.0, 1.0, minf(9.0, -16.6 + _time * 2.1))
		if previous < cue and cue <= _time and voice.stream != null:
			voice.play(_time - cue)
		index += 1
	return false


func stop() -> void:
	hide()
	_sea.set_instance_shader_parameter(&"starback_time", -1.0)
	for voice: AudioStreamPlayer3D in _voices:
		voice.stop()
