class_name WorkSounds
extends Node3D
## The quiet sound of what somebody is doing with their hands: a pen on paper, a net being mended,
## a snore. A child of a [Crewmate] with a [CrewAnimator]. Each sound goes round for as long as its
## clip plays, and fades in and out with it.

## How long a sound takes to come and go, in seconds.
const FADE: float = 0.5
const SILENT_DB: float = -60.0

## The sound that goes with each clip, by the clip's name. Written as paths, so that somebody
## without the sound pack just hears nothing.
@export var sounds: Dictionary[StringName, String] = {}
## How loud they are, in decibels.
@export var volume_db: float = -8.0
## How far off they can be heard, in metres. Short: these are for somebody in the same room.
@export var reach: float = 9.0

var _voice: AudioStreamPlayer3D = null
var _playing: String = ""
var _loudness: float = 0.0

@onready var _animator: CrewAnimator = get_node_or_null(^"../Animator") as CrewAnimator


func _ready() -> void:
	_voice = AudioStreamPlayer3D.new()
	_voice.max_distance = reach
	_voice.unit_size = 2.0
	_voice.volume_db = SILENT_DB
	_voice.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	add_child(_voice)


func _process(delta: float) -> void:
	var wanted: String = sounds.get(_animator.animation, "") if _animator != null else ""
	if wanted != _playing and is_zero_approx(_loudness):
		_start(wanted)
	var aim: float = 1.0 if wanted == _playing and not wanted.is_empty() else 0.0
	_loudness = move_toward(_loudness, aim, delta / FADE)
	_voice.volume_db = maxf(volume_db + linear_to_db(maxf(_loudness, 0.001)), SILENT_DB)


## The sound going round now, or nothing.
func playing() -> String:
	return _playing if _voice.playing else ""


func _start(path: String) -> void:
	_playing = path
	_voice.stop()
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	_voice.stream = load(path) as AudioStream
	# Somewhere into it, so two people at the same work aren't in step.
	_voice.play(randf() * _voice.stream.get_length())
