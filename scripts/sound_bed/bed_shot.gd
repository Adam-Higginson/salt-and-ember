class_name BedShot
extends Node
## One occasional sound of the bed (#256): a gull, the chain creaking, the
## buoy's bell, a pot lid in the cottage. Every so often (a random gap between
## [member min_gap] and [member max_gap]) it plays one recording, picked at
## random, from one of its anchors, but only if you're within
## [member audible_range] of it, so the bell isn't ringing away on the far
## side of the island. The speaker is a 3D one, so the sound also comes from
## the right direction and dies away with distance.
##
## With no recordings it stays silent.

## The recordings to pick from.
@export_file("*.ogg", "*.wav", "*.mp3") var recordings: Array[String] = []
## Where the sound can come from.
@export var anchors: Array[Node3D] = []
## How far from an anchor you can be and still hear it, in metres.
@export var audible_range: float = 60.0
## The shortest wait between sounds, in seconds.
@export var min_gap: float = 8.0
## The longest wait between sounds, in seconds.
@export var max_gap: float = 24.0
## The volume, in decibels.
@export_range(-60.0, 6.0) var volume_db: float = -8.0
## How far the pitch varies, as a fraction: 0.1 is 10% either way.
@export_range(0.0, 0.5) var pitch_spread: float = 0.1
## How far from its anchor a sound can come from, sideways, in metres:
## gulls wheel about; a bell doesn't.
@export var scatter: float = 0.0
## How high above its anchor it sounds, in metres, as the gulls are.
@export var lift: float = 0.0

## How many sounds it has played, for tests.
var played: int = 0

var _streams: Array[AudioStream] = []
var _wait: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _speaker: AudioStreamPlayer3D = null
var _bed: SoundBed = null


func _ready() -> void:
	Seeding.apply(_rng, self, &"bed_shot")
	_bed = get_parent() as SoundBed
	for path: String in recordings:
		if Ambience.has_sound(path):
			_streams.append(load(path) as AudioStream)
	_speaker = AudioStreamPlayer3D.new()
	_speaker.bus = Ambience.BUS
	_speaker.volume_db = volume_db
	_speaker.unit_size = maxf(audible_range * 0.25, 1.0)
	_speaker.max_distance = audible_range * 1.5
	add_child(_speaker)
	_wait = next_gap()
	if _streams.is_empty():
		set_process(false)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = next_gap()
	if _bed != null:
		play_now(_bed.listener_position())


## Plays a sound if [param listener] is within range of an anchor. Returns
## whether it did.
func play_now(listener: Vector3) -> bool:
	if _streams.is_empty():
		return false
	var near_spots: Array[Vector3] = BedMix.within(listener, spots(), audible_range)
	if near_spots.is_empty():
		return false
	var spot: Vector3 = near_spots[_rng.randi_range(0, near_spots.size() - 1)]
	_speaker.global_position = spot + Vector3(
			_rng.randf_range(-scatter, scatter),
			lift,
			_rng.randf_range(-scatter, scatter))
	_speaker.stream = _streams[_rng.randi_range(0, _streams.size() - 1)]
	_speaker.pitch_scale = 1.0 + _rng.randf_range(-pitch_spread, pitch_spread)
	_speaker.play()
	played += 1
	return true


## Where its sounds can come from now.
func spots() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for anchor: Node3D in anchors:
		if is_instance_valid(anchor):
			found.append(anchor.global_position)
	return found


## Whether it has any recordings to play.
func is_audible() -> bool:
	return not _streams.is_empty()


## How long to wait before the next sound: between [member min_gap] and
## [member max_gap] seconds.
func next_gap() -> float:
	return _rng.randf_range(min_gap, max_gap)
