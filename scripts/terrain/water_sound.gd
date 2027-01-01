@tool
class_name WaterSound
extends AudioStreamPlayer3D
## The sound of the home stream: one stands at the foot of each [Waterfall], as
## loud and deep as the fall is tall, and one runs along the stream beside
## whoever is listening ([method follow]).
##
## The recordings are third-party and kept out of the repository. Without them,
## and in the editor, it stays silent. A zone can duck it by the names
## [code]Waterfalls[/code] and [code]Stream[/code] ([AmbienceZone]).

const FALLING: String = "res://assets/third_party/elevenlabs/home_stream/waterfall.ogg"
const RUNNING: String = "res://assets/third_party/elevenlabs/home_stream/brook.ogg"
## A fall this tall (metres) is as loud as any, and one this low the quietest.
const HEIGHTS: Vector2 = Vector2(0.65, 7.0)
## From the lowest fall to the tallest: how much quieter than the loudest (decibels), how
## high it is played, how near it is at its fullest and how far off it can be heard (metres).
const QUIETER: Vector2 = Vector2(-13.0, 0.0)
const PITCH: Vector2 = Vector2(1.4, 0.88)
const FULL_WITHIN: Vector2 = Vector2(1.6, 5.5)
const HEARD_TO: Vector2 = Vector2(14.0, 62.0)
## The running water: how near it is at its fullest and how far off it can be heard.
const RUN_FULL_WITHIN: float = 1.8
const RUN_HEARD_TO: float = 13.0
## Over a beach it is only a trickle: how much quieter (decibels), and how high.
const BEACH_QUIETER: float = -7.0
const BEACH_PITCH: float = 1.25
## How far outside where it can be heard it starts minding its volume, in metres.
const EARSHOT: float = 4.0

## How loud it is before anything hushes it, in decibels.
var full_db: float = 0.0

var _layer: String = ""
var _line: PackedVector3Array = PackedVector3Array()
var _beach: PackedFloat32Array = PackedFloat32Array()
# Everywhere the water runs, and everywhere it can be heard from.
var _heard_in: AABB = AABB()


## A fall [param height] metres tall, at [param loudest] decibels were it the tallest.
func fall(height: float, loudest: float) -> void:
	var might: float = sqrt(clampf(inverse_lerp(HEIGHTS.x, HEIGHTS.y, height), 0.0, 1.0))
	_layer = "Waterfalls"
	full_db = loudest + lerpf(QUIETER.x, QUIETER.y, might)
	pitch_scale = lerpf(PITCH.x, PITCH.y, might)
	unit_size = lerpf(FULL_WITHIN.x, FULL_WITHIN.y, might)
	max_distance = lerpf(HEARD_TO.x, HEARD_TO.y, might)
	# However near you stand, no louder than that.
	max_db = full_db
	_load(FALLING)


## Water running along [param line], heard from the nearest place on it.
## [param beach] is how much of a trickle over a beach it is at each point, 0 to 1.
func follow(line: PackedVector3Array, beach: PackedFloat32Array, loudest: float) -> void:
	_layer = "Stream"
	_line = line
	_beach = beach
	full_db = loudest
	unit_size = RUN_FULL_WITHIN
	max_distance = RUN_HEARD_TO
	max_db = full_db
	if not line.is_empty():
		_heard_in = AABB(line[0], Vector3.ZERO)
		for point: Vector3 in line:
			_heard_in = _heard_in.expand(point)
		_heard_in = _heard_in.grow(RUN_HEARD_TO + EARSHOT)
		_load(RUNNING)


func _ready() -> void:
	bus = Ambience.BUS
	volume_db = BedMix.SILENT_DB
	if stream == null or Engine.is_editor_hint():
		set_process(false)
		return
	_process(0.0)
	# Each starts somewhere else in the recording, or they would beat together.
	play(fposmod(get_index() * 0.618, 1.0) * stream.get_length())


func _process(_delta: float) -> void:
	var loud: float = full_db
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null and not _is_in_earshot(camera.global_position):
		return
	if not _line.is_empty() and camera != null:
		var row: int = nearest(camera.global_position)
		global_position = _line[row]
		loud += BEACH_QUIETER * _beach[row]
		pitch_scale = lerpf(1.0, BEACH_PITCH, _beach[row])
	volume_db = BedMix.to_db(left_by_the_zones(), loud)


func _is_in_earshot(ears: Vector3) -> bool:
	if not _line.is_empty():
		return _heard_in.has_point(ears)
	return ears.distance_to(global_position) < max_distance + EARSHOT


## How much of it, 0 to 1, the zones and a hushed sound bed leave.
func left_by_the_zones() -> float:
	return AmbienceZone.gain_for(get_tree(), PackedStringArray([_layer])) \
			* AmbienceZone.quiet_factor(get_tree())


## Which point of the running water is nearest to [param from].
func nearest(from: Vector3) -> int:
	var best: int = 0
	for i: int in _line.size():
		if from.distance_squared_to(_line[i]) < from.distance_squared_to(_line[best]):
			best = i
	return best


func _load(path: String) -> void:
	if Ambience.has_sound(path):
		stream = BedLoop.looping_copy(path)
