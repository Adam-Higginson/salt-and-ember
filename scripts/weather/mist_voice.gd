extends Node
## A low reply from the direction of the storm. Each night segment owns its
## delays and players, so leaving the scene cuts a pending answer short.

const Takes = preload("res://scripts/night/night_recordings.gd")
const TIDE: AudioStream = preload("res://assets/audio/sea/open_swell.wav")
const LINK: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")

var _listener: Node3D
var _weather: IslandStorm
var _number: int = 0
var _rest: float = 0.
var _wind: AudioStreamPlayer
var _surf: AudioStreamPlayer
var _silence: float = 0.
var _offshore: bool = false
var _roll: AudioStream
var _crack: AudioStream


## A finishing blow and the chain fracture each stack several transients.
## Leave the normal mix at unity and catch those peaks only while the
## sequence owns the sound. Other effects may have moved by the time it ends.
static func limit_peaks(sequence: Node) -> void:
	var bus: int = AudioServer.get_bus_index(&"Master")
	var peaks: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
	peaks.ceiling_db = -1.2
	AudioServer.add_bus_effect(bus, peaks)
	sequence.tree_exiting.connect(_remove_limit.bind(peaks), CONNECT_ONE_SHOT)


static func _remove_limit(peaks: AudioEffectHardLimiter) -> void:
	var bus: int = AudioServer.get_bus_index(&"Master")
	for index: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, index) == peaks:
			AudioServer.remove_bus_effect(bus, index)
			break


func follow(storm: IslandStorm, listener: Node3D, offshore: bool) -> void:
	_listener = listener
	_weather = storm
	_offshore = offshore
	_roll = Takes.clip(Takes.ROLL, TIDE)
	_crack = Takes.clip(Takes.CRACK, LINK)
	var lightning: Lightning = storm.weather.get_node_or_null(^"Lightning") as Lightning
	if lightning != null:
		lightning.struck.connect(_answer)
	if offshore:
		_wind = _layer(Takes.GALE)
		_surf = _layer(Takes.SEA)


func _layer(path: String) -> AudioStreamPlayer:
	var track: AudioStream = Takes.clip(path)
	if track == null:
		return null
	var bed: AudioStreamPlayer = AudioStreamPlayer.new()
	bed.stream = track
	bed.bus = Ambience.BUS
	bed.volume_db = -47.
	add_child(bed)
	bed.play()
	return bed


func _process(delta: float) -> void:
	_rest = maxf(0., _rest - delta)
	_silence = maxf(0., _silence - delta)
	if not _offshore:
		return
	# Give each blade room to sound before the gale returns.
	var space: float = smoothstep(.0, .72, _weather.since_catch)
	var hush: float = smoothstep(.0, .8, _silence)
	if _wind != null:
		var wind: float = -16. + space * 5. - hush * 16.
		_wind.volume_db = move_toward(_wind.volume_db, wind, delta * 28.)
	if _surf != null:
		var sea: float = -18. + _weather.keel.w * 5. - hush * 12.
		_surf.volume_db = move_toward(_surf.volume_db, sea, delta * 25.)


func _answer() -> void:
	if _rest > 0. or not is_instance_valid(_listener):
		return
	_rest = 3.8
	_number += 1
	var near: bool = _number % 3 == 2
	var arc: float = 2.39 * _number
	var away: Vector3 = Vector3(cos(arc), .42, sin(arc))
	var point: Vector3 = _listener.global_position + away * (9. if near else 18.)
	var answer: Tween = create_tween()
	answer.tween_interval(.18 if near else .68)
	if near:
		answer.tween_callback(at.bind(point, _crack, -12., .87))
		answer.tween_interval(.23)
	answer.tween_callback(at.bind(point, _roll, -10., .85 + .07 * sin(arc)))


func passage(start: Vector3, movement: Vector3) -> void:
	_silence = 3.5
	var wake: AudioStreamPlayer3D = at(start, Takes.clip(Takes.SURGE, TIDE), -11., .48)
	create_tween().tween_property(wake, "global_position", start + movement, 4.1)


func at(spot: Vector3, clip: AudioStream, level: float, pitch: float) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = clip
	voice.bus = Ambience.BUS
	voice.unit_size = 12.
	voice.max_db = level + 2.
	voice.volume_db = level
	voice.pitch_scale = pitch
	add_child(voice)
	voice.global_position = spot
	voice.finished.connect(voice.queue_free)
	# A public fallback swell may be a loop.
	var stop: Tween = voice.create_tween()
	stop.tween_interval(5.)
	stop.tween_property(voice, "volume_db", -60., .62)
	stop.tween_callback(voice.queue_free)
	voice.play()
	return voice
