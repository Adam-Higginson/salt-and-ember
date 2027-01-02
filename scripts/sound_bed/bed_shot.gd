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

## A sound a zone has ducked below this much of itself isn't played at all.
const MIN_GAIN: float = 0.05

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

@export_group("Alive")
## Whether something alive makes it, so that it goes quiet with the place it is in ([Hush]).
## Anything you could walk up to needs a body, and a [WildVoice] instead: a sound that hasn't
## one is listed with the reason in [code]data/life/no_body.txt[/code].
@export var living: bool = false
## It stops, and doesn't start, while you are this near where it comes from, in metres.
@export var shy_metres: float = 0.0

@export_group("Zone")
## An [AmbienceZone] this sound belongs to (#630): it only plays while the
## listener is in the zone.
@export var zone: AmbienceZone
## With a zone: play round the listener, at a random bearing and a distance in
## this range (metres), rather than from anchors.
@export var ring: Vector2 = Vector2(5.0, 14.0)
## Whether to sound round the listener rather than from anchors.
@export var around_listener: bool = false
## A name zones can quieten it by, as well as its node's name.
@export var layer: String = ""

## How often it sounds against its gaps, for the time of day (see [SoundHours]): 2 is twice as
## often, and 0 not at all.
var often: float = 1.0
## How many sounds it has played, for tests.
var played: int = 0

var _streams: Array[AudioStream] = []
var _wait: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _speaker: AudioStreamPlayer3D = null
var _bed: SoundBed = null
var _own_bus: bool = false


func _ready() -> void:
	Seeding.apply(_rng, self, &"bed_shot")
	_bed = get_parent() as SoundBed
	for path: String in recordings:
		if Ambience.has_sound(path):
			_streams.append(load(path) as AudioStream)
	_speaker = AudioStreamPlayer3D.new()
	_speaker.bus = Ambience.BUS
	# So the places' reverb areas (AmbienceZone) reach it.
	_speaker.area_mask = 1
	_speaker.volume_db = volume_db
	_speaker.unit_size = maxf(audible_range * 0.25, 1.0)
	_speaker.max_distance = audible_range * 1.5
	add_child(_speaker)
	_wait = next_gap()
	if _streams.is_empty():
		set_process(false)


func _process(delta: float) -> void:
	# A sound already playing follows the zones as the listener moves.
	if _speaker.playing and is_inside_tree() and (not _apply_zones() or _is_hiding()):
		_speaker.stop()
	_wait -= delta * often * (Hush.rate(_quiet()) if living else 1.0)
	if _wait > 0.0 or often <= 0.0:
		return
	_wait = next_gap()
	play_now(_listener())


## Plays a sound if [param listener] is within range of an anchor. Returns
## whether it did.
func play_now(listener: Vector3) -> bool:
	if _streams.is_empty():
		return false
	if zone != null and not zone.active:
		return false
	var spot: Vector3 = Vector3.ZERO
	if around_listener:
		var angle: float = _rng.randf() * TAU
		var reach: float = _rng.randf_range(minf(ring.x, ring.y), maxf(ring.x, ring.y))
		spot = listener + Vector3(cos(angle), 0.0, sin(angle)) * reach
	else:
		var near_spots: Array[Vector3] = BedMix.within(listener, spots(), audible_range)
		if near_spots.is_empty():
			return false
		spot = near_spots[_rng.randi_range(0, near_spots.size() - 1)]
	spot += Vector3(_rng.randf_range(-scatter, scatter), lift,
			_rng.randf_range(-scatter, scatter))
	if zone != null and around_listener:
		# Godot gives a sound the reverb of the place it comes from, so it is put
		# inside the zone last, after the offsets.
		spot = zone.inside_point(spot)
	_speaker.global_position = spot
	if is_inside_tree() and (not _apply_zones() or _is_hiding()):
		return false
	_speaker.stream = _streams[_rng.randi_range(0, _streams.size() - 1)]
	_speaker.pitch_scale = 1.0 + _rng.randf_range(-pitch_spread, pitch_spread)
	_speaker.play()
	played += 1
	return true


## The names zones can reach this sound by.
func layer_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray([str(name)])
	if not layer.is_empty():
		names.append(layer)
	return names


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


# How quiet it has gone where this sounds: its zone, or wherever it last came from.
func _quiet() -> float:
	if not is_inside_tree():
		return 0.0
	if zone != null:
		var hush: Hush = Hush.of(zone)
		return hush.amount if hush != null else 0.0
	return Hush.at(get_tree(), _speaker.global_position)


# Whether whatever makes it has stopped, for a noise or for you standing over it.
func _is_hiding() -> bool:
	if living and Hush.rate(_quiet()) <= 0.0:
		return true
	if shy_metres <= 0.0:
		return false
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	return player != null \
			and player.global_position.distance_to(_speaker.global_position) < shy_metres


# Applies what the zones leave this sound: its volume, and a bus of its own to
# muffle it on. Returns false when it would be inaudible anyway.
func _apply_zones() -> bool:
	var names: PackedStringArray = layer_names()
	var tree: SceneTree = get_tree()
	var gain: float = AmbienceZone.gain_for(tree, names)
	# A near-silence hushes every spot sound but the ones of the zone that asked.
	if zone == null or zone.silence <= 0.0:
		gain *= AmbienceZone.quiet_factor(tree)
	if gain < MIN_GAIN:
		return false
	_speaker.volume_db = volume_db + linear_to_db(gain)
	var cutoff: float = AmbienceZone.cutoff_for(tree, names)
	if cutoff < BedLayers.OPEN_HZ or _own_bus:
		_own_bus = true
		_speaker.bus = BedLayers.layer_bus(str(name))
		BedLayers.set_layer_cutoff(str(name), cutoff)
	# Godot sends a sound inside a reverb area to the area's bus only, past its
	# own bus, so a muffled sound must stay out of the areas to keep its filter
	# (it is heard dry); an open one takes the place's reverb.
	_speaker.area_mask = 1 if cutoff > BedLayers.OPEN_HZ * 0.98 else 0
	return true


# Where the ears are: the bed's, else the zone's, else the camera's.
func _listener() -> Vector3:
	if _bed != null:
		return _bed.listener_position()
	if zone != null:
		return zone.listener_position()
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera.global_position if camera != null else Vector3.ZERO
