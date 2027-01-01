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
@export_file("*.ogg", "*.wav", "*.mp3") var recording: String = ""
## Which way distance works.
@export var falloff: Falloff = Falloff.NEAR
## Where the sound comes from.
@export var anchors: Array[Node3D] = []
## A line it comes from, such as the water's edge: the sound is at whichever
## point of it is nearest the listener.
@export var along: Path3D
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

## A name for this layer that zones can duck and muffle it by (#630), as well
## as its node's name and the groups in [BedLayers] ("sea", "wind", ...).
@export var layer: String = ""

## Whether something alive makes it, so that it goes quiet with the place it is in ([Hush]).
@export var living: bool = false

## Turned down from outside, 0 to 1, for the time of day (see [SoundHours]).
var gain: float = 1.0
## Its level now, 0 to 1 (before the volume's maximum), for inspection.
var level: float = 0.0

var _bed: SoundBed = null
var _own_bus: bool = false


func _ready() -> void:
	bus = Ambience.BUS
	pitch_scale = pitch
	_bed = get_parent() as SoundBed
	if _bed == null:
		# A layer in a scene of its own belongs to the world's bed.
		_bed = get_tree().get_first_node_in_group(SoundBed.GROUP) as SoundBed
	if not Ambience.has_sound(recording):
		set_process(false)
		return
	var stream_in: AudioStream = looping_copy(recording)
	if stream_in == null:
		set_process(false)
		return
	stream = stream_in
	_apply()
	play()


func _process(_delta: float) -> void:
	_apply()


## A copy of the recording at [param path], set to loop round for ever, or
## null if the file isn't here.
##
## A WAV needs its loop boundaries as well as its mode: left at 0 the loop is
## zero samples long, and the layer falls silent the moment it starts (#432).
## It's a copy because [method @GDScript.load] hands back one shared resource
## to every scene and test that asks for the file.
static func looping_copy(path: String) -> AudioStream:
	var loaded: AudioStream = load(path) as AudioStream
	if loaded == null:
		return null
	var copy: AudioStream = loaded.duplicate() as AudioStream
	if copy is AudioStreamWAV:
		var wav: AudioStreamWAV = copy as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		# Whatever the import compressed it to, the length in seconds times
		# the rate is the sample count the loop wants (as MusicTrack does).
		wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
	elif copy is AudioStreamOggVorbis:
		(copy as AudioStreamOggVorbis).loop = true
	elif copy is AudioStreamMP3:
		(copy as AudioStreamMP3).loop = true
	return copy


## The level, 0 to 1, with the listener at [param listener], the sound
## coming from [param spots] and the wind at [param wind].
func level_for(listener: Vector3, spots: Array[Vector3], wind: float) -> float:
	var distance: float = BedMix.nearest_distance(listener, spots)
	var out: float = 0.0
	if falloff == Falloff.NEAR:
		out = BedMix.proximity(distance, near, far)
	else:
		out = BedMix.offshore(distance, near, far)
	if follows_wind:
		out *= BedMix.wind_gain(wind, wind_floor)
	return out


## The names zones can reach this layer by.
func layer_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray([str(name)])
	if not layer.is_empty():
		names.append(layer)
	return names


## Where its sound comes from now.
func sources() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for anchor: Node3D in anchors:
		if is_instance_valid(anchor):
			found.append(anchor.global_position)
	if at_boat and _bed != null and is_instance_valid(_bed.boat):
		found.append(_bed.boat.global_position)
	if is_instance_valid(along) and _bed != null:
		found.append(nearest_along(along, _bed.listener_position()))
	return found


## The point of [param line] nearest to [param point], both in the world.
static func nearest_along(line: Path3D, point: Vector3) -> Vector3:
	return line.to_global(line.curve.get_closest_point(line.to_local(point)))


func _apply() -> void:
	if _bed == null:
		return
	level = level_for(_bed.listener_position(), sources(), _bed.wind)
	var names: PackedStringArray = layer_names()
	var tree: SceneTree = get_tree()
	level *= AmbienceZone.gain_for(tree, names) * AmbienceZone.quiet_factor(tree) * gain
	if living:
		level *= 1.0 - Hush.at(tree, _bed.listener_position())
	volume_db = BedMix.to_db(level, max_db)
	var cutoff: float = AmbienceZone.cutoff_for(tree, names)
	# A layer only gets a bus of its own once something muffles it.
	if cutoff < BedLayers.OPEN_HZ and not _own_bus:
		_own_bus = true
		bus = BedLayers.layer_bus(str(name))
	if _own_bus:
		BedLayers.set_layer_cutoff(str(name), cutoff)
