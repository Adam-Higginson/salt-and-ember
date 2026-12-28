class_name ReefSurfSound
extends Node3D
## What the reef's shore waves sound like (#1143). A few listening places stand along the shore
## and watch [ReefSurf] for the crest going by, so each wave is heard as it is drawn: it breaks,
## and on the beach it then runs up the sand and drains back. The sounds are on
## [constant Ambience.BUS] with the island's own sea, so they are muffled from under the water.

const OWN: String = "res://assets/audio/reef/"
const BREAKS: Array[String] = [OWN + "surf_break_1.wav", OWN + "surf_break_2.wav",
		OWN + "surf_break_3.wav"]
const WASHES: Array[String] = [OWN + "surf_wash_1.wav", OWN + "surf_wash_2.wav",
		OWN + "surf_wash_3.wav"]
const DRAINS: Array[String] = [OWN + "surf_drain_1.wav", OWN + "surf_drain_2.wav",
		OWN + "surf_drain_3.wav"]
## The open beach, by x. Where the wave falls and where the water's edge is on each line are
## found from the seabed and the surf itself, so that they follow any change to either.
const BEACH: Array[float] = [-18.0, -14.0, -10.0]
## The stretch of z those are looked for in, from out at sea to the sand.
const FROM_Z: int = -12
const TO_Z: int = 10
## The wave has fallen once it is this broken, and the sand starts where the water is this shallow.
const FALLEN: float = 0.5
const EDGE_DEPTH: float = 0.35
## Along the front, where the swell washes the rocks.
const ROCKS: Array[Vector2] = [Vector2(-34.0, 11.0), Vector2(-4.0, 1.0), Vector2(8.0, -5.0),
		Vector2(20.0, 0.0), Vector2(38.0, 10.0)]
## How loud each sound is at its loudest, in decibels.
const BREAK_DB: float = -1.0
const WASH_DB: float = -6.0
const DRAIN_DB: float = -7.0
const ROCK_DB: float = -8.0
## A wave this tall or more is as loud as they get, in metres.
const FULL_TALL: float = 0.55
## Less than this is no wave to hear, in metres.
const LEAST_TALL: float = 0.07
## How often each place is looked at, in seconds.
const LOOK_EVERY: float = 0.15
## The wave runs up the sand for this long before it starts back, in seconds.
const RUN_UP: float = 1.5
## Not heard at all this far off, in metres. It fades evenly to there, with no steeper drop close
## by: a beach is a long thing to hear, not a point.
const FAR: float = 60.0
const VOICES: int = 12

@export var sea: ReefSea


## One listening place on the shore.
class Place:
	extends RefCounted

	var spot: Vector2
	## The water's edge inshore of it, on the beach only.
	var edge: Vector2
	var rock: bool = false
	## How far behind the last crest was, here and at the edge, when last looked at.
	var behind: float = 99.0
	var edge_behind: float = 99.0
	## How loud the last wave to fall here was, in decibels.
	var strength: float = -8.0


var _places: Array[Place] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _last: Dictionary[String, int] = {}
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _look_in: float = 0.0
var _next: int = 0
var _oldest: int = 0


func _ready() -> void:
	for x: float in BEACH:
		var place: Place = Place.new()
		place.edge = Vector2(x, _edge_z(x))
		place.spot = Vector2(x, _fall_z(x, place.edge.y))
		_places.append(place)
	for spot: Vector2 in ROCKS:
		var place: Place = Place.new()
		place.spot = spot
		place.rock = true
		_places.append(place)
	for i: int in VOICES:
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		voice.bus = Ambience.BUS
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.max_distance = FAR
		voice.attenuation_filter_cutoff_hz = 8000.0
		voice.attenuation_filter_db = -12.0
		add_child(voice)
		_voices.append(voice)


func _process(delta: float) -> void:
	if sea == null:
		return
	# A place at a time, so that they are never all worked out in the same frame.
	_look_in -= delta
	while _look_in <= 0.0 and not _places.is_empty():
		_look_in += LOOK_EVERY / _places.size()
		_look_at(_places[_next])
		_next = (_next + 1) % _places.size()


static func _edge_z(x: float) -> float:
	for z: int in range(FROM_Z, TO_Z):
		if ReefBed.at(Vector2(x, z)).x > -EDGE_DEPTH:
			return z
	return TO_Z


# The first spot coming in where any wave of a set has fallen, or else just short of the edge.
static func _fall_z(x: float, edge: float) -> float:
	var height: float = 0.85
	for z: int in range(FROM_Z, int(edge)):
		for i: int in 40:
			if ReefSurf.at(Vector2(x, z), i * 2.7, height).broken >= FALLEN:
				return z
	return edge - 2.0


func _look_at(place: Place) -> void:
	var wave: ReefSurf = sea.surf_at(place.spot)
	if _crest_passed(place.behind, wave) and wave.tall > LEAST_TALL:
		var size: float = clampf(wave.tall / FULL_TALL, 0.0, 1.0)
		place.strength = lerpf(-9.0, 0.0, size) + lerpf(-4.0, 1.0, wave.broken)
		var loud: float = (ROCK_DB if place.rock else BREAK_DB) + place.strength
		_play("break", BREAKS, place.spot, loud)
	place.behind = wave.behind
	if place.rock:
		return
	var shore: ReefSurf = sea.surf_at(place.edge)
	# The crest reaching the water's edge is when the run up the sand begins.
	if _crest_passed(place.edge_behind, shore):
		var strength: float = place.strength
		_play("wash", WASHES, place.edge, WASH_DB + strength)
		get_tree().create_timer(RUN_UP, false).timeout.connect(
				_play.bind("drain", DRAINS, place.edge, DRAIN_DB + strength))
	place.edge_behind = shore.behind


# Whether the crest has gone by since [param before]. A jump of more than a few metres is
# the next wave coming into view, not this one passing.
static func _crest_passed(before: float, wave: ReefSurf) -> bool:
	return before < 0.0 and wave.behind >= 0.0 and wave.behind - before < 2.0


# Any of a few, never the same twice running.
func _play(kind: String, paths: Array[String], spot: Vector2, volume: float) -> void:
	var last: int = _last.get(kind, 0)
	var turn: int = (last + _random.randi_range(1, paths.size() - 1)) % paths.size()
	_last[kind] = turn
	var voice: AudioStreamPlayer3D = _free_voice()
	voice.stream = load(paths[turn]) as AudioStream
	voice.position = Vector3(spot.x, 0.3, spot.y)
	voice.volume_db = volume
	voice.pitch_scale = _random.randf_range(0.93, 1.07)
	voice.play()


func _free_voice() -> AudioStreamPlayer3D:
	for voice: AudioStreamPlayer3D in _voices:
		if not voice.playing:
			return voice
	_oldest = (_oldest + 1) % _voices.size()
	return _voices[_oldest]
