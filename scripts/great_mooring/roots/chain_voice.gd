extends Node3D
## Everything the chain chamber sounds like, played from the chain itself.
## Recordings the public build doesn't have fall back to ones it does.

const Sounds = preload("res://scripts/great_mooring/sounds.gd")
const Takes = preload("res://scripts/night/night_recordings.gd")
const RUN: String = "res://assets/third_party/elevenlabs/sea/chain_runs.ogg"
const GROAN: String = "res://assets/third_party/elevenlabs/opening/chain_groan.ogg"
const PART: String = "res://assets/third_party/elevenlabs/sea/link_parts.ogg"
const FLAME: String = "res://assets/third_party/elevenlabs/sea/beacon_catch.ogg"
const LINKS: AudioStream = preload("res://assets/audio/ship/lantern_drop.ogg")
const CREAK: AudioStream = preload("res://assets/audio/ship/hull_creak_3.ogg")
const GRIT: AudioStream = preload("res://assets/audio/reef/sand_puff.wav")
const TOOTH: AudioStream = preload("res://assets/audio/combat/impactTin_medium_000.ogg")
const IRON: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_001.ogg")
const IRON_LOW: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_003.ogg")
const TIMBER: AudioStream = preload("res://assets/audio/ship/door_knock_2.ogg")
const RUMBLE: AudioStream = preload("res://assets/audio/briar/fight/rumble_1.ogg")
const DEEP: AudioStream = preload("res://assets/audio/grave/deep_water.ogg")
const BED_DB: float = -15.0

## Whether even the air should hold still.
var is_hushed: bool = false

var _bed: AudioStreamPlayer3D
var _fade: Tween
# Both jaws on their runners, for as long as they take.
var _grind: AudioStreamPlayer3D

@onready var _run: AudioStream = Takes.clip(RUN, LINKS)
@onready var _groan: AudioStream = Takes.clip(GROAN, CREAK)
@onready var _part: AudioStream = Takes.clip(PART, IRON)
@onready var _flame: AudioStream = Takes.clip(FLAME, LINKS)


func _ready() -> void:
	# Black water a long way down. It stops when the jaws shut.
	_bed = AudioStreamPlayer3D.new()
	_bed.stream = DEEP
	_bed.bus = &"Ambience"
	_bed.unit_size = 14.0
	_bed.volume_db = BED_DB
	_bed.finished.connect(_bed.play)
	add_child(_bed)
	_bed.play()


## One turn of the windlass. Each is lower and heavier than the last.
func haul(turn: int) -> void:
	_play(_run, -5.0 + turn, 0.92 - 0.09 * turn)
	# The last turn is the heaviest by some way.
	_play(_groan, -5.0 + 2.0 * turn + (3.0 if turn == 3 else 0.0), 1.02 - 0.08 * turn)
	_play(GRIT, -13.0, 0.8)


## The pawl drops, there under your hands at [param at].
func catch_tooth(at: Vector3) -> void:
	_play(TOOTH, -2.0, 0.78, at)
	_play(IRON_LOW, -10.0, 0.7, at)


func close_jaws() -> void:
	_play(_groan, -7.0, 1.12)
	_grind = _play(Sounds.clip(&"stone_drags"), -1.0, 0.78)


## Shut. Then nothing at all, the water included.
func slam() -> void:
	if is_instance_valid(_grind):
		_grind.queue_free()
	_play(Sounds.clip(&"jaws_slam"), 9.0, 0.95)
	_play(IRON_LOW, 0.0, 0.48)
	_play(TIMBER, -3.0, 0.5)
	_ease_bed(-60.0, 0.5)
	is_hushed = true


## Something below takes hold of the other end.
func answer() -> void:
	_play(RUMBLE, 5.0, 0.62)
	# Its first real crack is a while in, and it belongs with the light in the link.
	_play(_part, 7.0, 0.7, global_position, 2.2)
	_play(IRON_LOW, 3.0, 0.6)
	_play(Sounds.clip(&"chain_wakes"), 9.0, 0.9, global_position, 0.4)


## Far up in the dark the first link shifts, as someone small looks up at it.
func stir() -> void:
	_ease_bed(BED_DB - 8.0, 0.25)
	_play(_groan, 14.0, 0.7, global_position + Vector3.UP * 14.0, 0.5, 20.0)
	_play(_part, 2.0, 0.55, global_position + Vector3.UP * 14.0, 2.2, 20.0)
	get_tree().create_timer(2.6, false).timeout.connect(func() -> void:
		if not is_hushed:
			_ease_bed(BED_DB, 2.0))


func settle() -> void:
	is_hushed = false
	_ease_bed(BED_DB - 5.0, 3.0)


func catch_flame(at: Vector3) -> void:
	_play(_flame, randf_range(-12.0, -6.0), randf_range(1.15, 1.35), at)


func _ease_bed(db: float, seconds: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_bed, ^"volume_db", db, seconds)


func _play(stream: AudioStream, db: float, pitch: float, at: Vector3 = global_position,
		from: float = 0.0, near: float = 9.0) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.unit_size = near
	voice.max_distance = 70.0
	voice.volume_db = db
	voice.max_db = db + 3.0
	voice.bus = &"MooringCavern"
	voice.pitch_scale = pitch
	add_child(voice)
	voice.global_position = at
	voice.finished.connect(voice.queue_free)
	# The sound used in place of a recording may be over before that.
	var over: bool = stream != null and from >= stream.get_length()
	voice.play(0.0 if over else from)
	return voice
