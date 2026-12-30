extends Node3D
## Anchor this to the sill. The pawl is overhead and the timber lands underfoot.

const Takes = preload("res://scripts/night/night_recordings.gd")
const GRIT: AudioStream = preload("res://assets/audio/reef/sand_puff.wav")
const RUN: String = "res://assets/third_party/elevenlabs/sea/chain_runs.ogg"
const PAWL: String = "res://assets/third_party/elevenlabs/wood_gate/latch.ogg"
const LINKS: AudioStream = preload("res://assets/audio/ship/lantern_drop.ogg")
const CATCH: AudioStream = preload("res://assets/audio/combat/impactTin_medium_000.ogg")
const STRAIN: AudioStream = preload("res://assets/audio/ship/hull_creak_3.ogg")
const IRON: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_001.ogg")
const TIMBER: AudioStream = preload("res://assets/audio/ship/door_knock_2.ogg")
const BLOCK: AudioStream = preload("res://assets/audio/combat/impactWood_light_002.ogg")

var _moving: Array[AudioStreamPlayer3D] = []

@onready var _chain: AudioStream = Takes.clip(RUN, LINKS)
@onready var _pawl: AudioStream = Takes.clip(PAWL, CATCH)


func start_lift() -> void:
	_quiet()
	_play(BLOCK, 0.55, -11.0, 0.74)
	_moving.append(_play(STRAIN, 1.16, 1.0, 0.88))
	_moving.append(_play(_chain, 2.55, -8.0, 1.09))


func crumble() -> void:
	_play(GRIT, 2.8, -13.0, 0.78)


func latch() -> void:
	_quiet()
	_play(IRON, 2.32, 5.0, 0.8)
	_play(TIMBER, 2.32, 5.0, 0.55)
	_play(_pawl, 2.55, -4.0, 0.91)


func drop() -> void:
	_quiet()
	_play(BLOCK, 2.32, -11.0, 1.13)
	_moving.append(_play(_chain, 2.55, -9.0, 1.56))


func slam() -> void:
	_quiet()
	_play(TIMBER, 0.14, -5.0, 0.79)
	_play(IRON, 0.42, -11.0, 0.94)
	_play(_pawl, 2.55, -21.0, 1.32)


# End the run of links when the shutter stops, even if it reverses mid-drop.
func _quiet() -> void:
	for voice: AudioStreamPlayer3D in _moving:
		if is_instance_valid(voice):
			var fade: Tween = voice.create_tween()
			fade.tween_property(voice, ^"volume_db", -60.0, 0.09)
			fade.tween_callback(voice.queue_free)
	_moving.clear()


func _play(stream: AudioStream, height: float, db: float, pitch: float) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.position.y = height
	voice.unit_size = 5.0
	voice.max_distance = 20.0
	voice.volume_db = db
	voice.max_db = db + 2.0
	voice.pitch_scale = pitch
	# So that the cave answers it. The door is also opened by itself, with no cave.
	if AudioServer.get_bus_index(&"MooringCavern") > 0:
		voice.bus = &"MooringCavern"
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
	return voice
