class_name WorkSounds
extends Node3D
## The quiet sound of what somebody is doing with their hands: a pen on paper, a net being mended,
## a snore. A child of a [Crewmate] with a [CrewAnimator]. Each sound goes round for as long as its
## clip plays, and fades in and out with it. One in [member once] is heard once, at its moment.

## How long a sound takes to come and go, in seconds.
const FADE: float = 0.5
const SILENT_DB: float = -60.0

## The sound that goes with each clip, by the clip's name. Written as paths, so that somebody
## without the sound pack just hears nothing.
@export var sounds: Dictionary[StringName, String] = {}
## A sound heard once in a clip: a book put into somebody's hands.
@export var once: Dictionary[StringName, String] = {}
## How many seconds into the clip each of those comes.
@export var once_at: Dictionary[StringName, float] = {}
## How loud they are, in decibels.
@export var volume_db: float = -8.0
## How far off they can be heard, in metres. Short: these are for somebody in the same room.
@export var reach: float = 9.0

var _voice: AudioStreamPlayer3D = null
var _playing: String = ""
var _loudness: float = 0.0
var _once_voice: AudioStreamPlayer3D = null
var _clip: StringName = &""
var _clip_time: float = 0.0

@onready var _animator: CrewAnimator = get_node_or_null(^"../Animator") as CrewAnimator
@onready var _character: CharacterModel = get_node_or_null(^"../Model/Character") as CharacterModel


func _ready() -> void:
	_voice = _new_voice()
	_voice.volume_db = SILENT_DB
	_once_voice = _new_voice()
	_once_voice.volume_db = volume_db


func _process(delta: float) -> void:
	var wanted: String = sounds.get(_animator.animation, "") if _animator != null else ""
	if wanted != _playing and is_zero_approx(_loudness):
		_start(wanted)
	var aim: float = 1.0 if wanted == _playing and not wanted.is_empty() else 0.0
	_loudness = move_toward(_loudness, aim, delta / FADE)
	_voice.volume_db = maxf(volume_db + linear_to_db(maxf(_loudness, 0.001)), SILENT_DB)
	if _character != null and not once.is_empty():
		hear_moment(_character.current_clip(), _character.clip_time())


## Plays the sound that comes in [param clip] if its moment has just gone by at [param seconds].
## Returns whether it did.
func hear_moment(clip: StringName, seconds: float) -> bool:
	var before: float = _clip_time if clip == _clip else 0.0
	_clip = clip
	_clip_time = seconds
	if not once.has(clip):
		return false
	var at: float = once_at.get(clip, 0.0)
	if before >= at or seconds < at or not ResourceLoader.exists(once[clip]):
		return false
	_once_voice.stream = load(once[clip]) as AudioStream
	_once_voice.play()
	return true


## The sound going round now, or nothing.
func playing() -> String:
	return _playing if _voice.playing else ""


func _new_voice() -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.max_distance = reach
	voice.unit_size = 2.0
	voice.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	add_child(voice)
	return voice


func _start(path: String) -> void:
	_playing = path
	_voice.stop()
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	_voice.stream = load(path) as AudioStream
	# Somewhere into it, so two people at the same work aren't in step.
	_voice.play(randf() * _voice.stream.get_length())
