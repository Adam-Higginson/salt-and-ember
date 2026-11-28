class_name BedLoop
extends AudioStreamPlayer
## One looping layer of the sound bed (#256): the waves at the jetty, the
## swell and wind of the open sea. It plays all the time on the Ambience bus
## and only its volume changes, by where you are ([method level_for]).
##
## Two falloffs: NEAR is loud close to its anchors (the jetty, the
## boat's hull) and fades by [member far]; OFFSHORE is silent near
## the anchors (the island) and builds to full beyond [member far].
##
## A layer with [member follows_wind] is scaled by the bed's wind (see
## [member SoundBed.wind]). With no recording (a fresh clone, CI) it stays
## silent and the rest of the bed carries on.

enum Falloff { NEAR, OFFSHORE }

## The recording to loop.
@export_file("*.ogg", "*.wav") var recording: String = ""
## Which way distance works.
@export var falloff: Falloff = Falloff.NEAR
## Where the sound comes from.
@export var anchors: Array[Node3D] = []
## Whether the boat's hull is one of its anchors.
@export var at_boat: bool = false
## NEAR: the distance, in metres, inside which it's full. OFFSHORE: the
## distance inside which it's silent.
@export var near: float = 5.0
## NEAR: the distance at which it's gone. OFFSHORE: where it's full.
@export var far: float = 40.0
## The volume at full level, in decibels.
@export_range(-60.0, 6.0) var max_db: float = -8.0
## Whether the bed's wind scales it.
@export var follows_wind: bool = false
## How much of it is left in a dead calm, when [member follows_wind].
@export_range(0.0, 1.0) var wind_floor: float = 0.25
## Playback pitch; below 1 slows and deepens a recording.
@export_range(0.25, 2.0) var pitch: float = 1.0

## Its level now, 0 to 1 (before the volume's maximum), for inspection.
var level: float = 0.0

var _bed: SoundBed = null


func _ready() -> void:
	bus = Ambience.BUS
	pitch_scale = pitch
	_bed = get_parent() as SoundBed
	if not Ambience.has_sound(recording):
		set_process(false)
		return
	var stream_in: AudioStream = load(recording) as AudioStream
	if stream_in is AudioStreamOggVorbis:
		(stream_in as AudioStreamOggVorbis).loop = true
	elif stream_in is AudioStreamWAV:
		(stream_in as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream = stream_in
	_apply()
	play()


func _process(_delta: float) -> void:
	_apply()


## The level, 0 to 1, with the listener at [param listener], the sound
## coming from [param sources] and the wind at [param wind].
func level_for(listener: Vector3, sources: Array[Vector3], wind: float) -> float:
	var distance: float = BedMix.nearest_distance(listener, sources)
	var out: float = 0.0
	if falloff == Falloff.NEAR:
		out = BedMix.proximity(distance, near, far)
	else:
		out = BedMix.offshore(distance, near, far)
	if follows_wind:
		out *= BedMix.wind_gain(wind, wind_floor)
	return out


## Where its sound comes from now.
func sources() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for anchor: Node3D in anchors:
		if is_instance_valid(anchor):
			found.append(anchor.global_position)
	if at_boat and _bed != null and is_instance_valid(_bed.boat):
		found.append(_bed.boat.global_position)
	return found


func _apply() -> void:
	if _bed == null:
		return
	level = level_for(_bed.listener_position(), sources(), _bed.wind)
	volume_db = BedMix.to_db(level, max_db)
