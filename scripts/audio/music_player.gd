class_name MusicPlayer
extends Node
## Plays the score. It lives in the [code]Audio[/code] autoload, so music
## carries on over scene changes and into play until something asks for
## something else.
##
## Only one track is ever asked for at a time. Asking for the one already
## playing does nothing, so replaying a scene never starts it again from the
## top; asking for one on its way out brings it back from where it had got to.
## Fades are counted in physics ticks.

## Emitted when what's playing changes: something starts, stops or finishes
## fading.
signal changed
## Emitted when a recording starts from its beginning.
signal track_started(id: StringName)

## Seconds [method play] takes to bring a track in, unless told.
const DEFAULT_FADE: float = 1.0
## Seconds [method crossfade] takes, unless told.
const DEFAULT_CROSSFADE: float = 2.0
## Seconds [method stop] takes to fade out, unless told.
const DEFAULT_STOP: float = 2.0
## The most seconds [method play] gives the old track to get out of the way.
const HANDOVER: float = 0.5
## Seconds the music takes to drop under dialogue, and to come back.
const DUCK_SECONDS: float = 0.4
## Where a faded-out player sits, in decibels.
const SILENT_DB: float = -80.0

var _voices: Array[Voice] = []
## How far ducked: 0 not at all, 1 fully.
var _duck: float = 0.0
var _duck_target: float = 0.0


## One track sounding: the one asked for, or one fading away.
class Voice extends RefCounted:
	var id: StringName
	var track: MusicTrack
	var player: AudioStreamPlayer
	## From 0 (silent) to 1 (full).
	var level: float = 0.0
	## Where [member level] is heading: 1, or 0 for one on its way out.
	var target: float = 1.0
	## How much the level changes each second.
	var rate: float = 0.0

	func fade_to(new_target: float, seconds: float) -> void:
		target = new_target
		if seconds <= 0.0:
			level = target
			rate = 0.0
		else:
			rate = absf(target - level) / seconds


func _ready() -> void:
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	var finished_fading: bool = false
	for voice: Voice in _voices:
		var before: float = voice.level
		voice.level = move_toward(voice.level, voice.target, voice.rate * delta)
		if before != voice.level and voice.level == voice.target:
			finished_fading = true
	_duck = move_toward(_duck, _duck_target, delta / DUCK_SECONDS)
	_settle()
	if finished_fading:
		changed.emit()


## Plays [param track], called [param id], coming up over [param fade]
## seconds. Whatever else is on gets out of the way quickly (at once if
## [param fade] is 0).
func play(id: StringName, track: MusicTrack, fade: float = DEFAULT_FADE) -> void:
	_bring_in(id, track, fade, minf(fade, HANDOVER))


## Brings [param track] in as what's on goes out, both over [param seconds].
func crossfade(id: StringName, track: MusicTrack, seconds: float = DEFAULT_CROSSFADE) -> void:
	_bring_in(id, track, seconds, seconds)


## Fades everything out over [param fade] seconds.
func stop(fade: float = DEFAULT_STOP) -> void:
	if _voices.is_empty():
		return
	for voice: Voice in _voices:
		voice.fade_to(0.0, fade)
	_settle()
	changed.emit()


## Drops the music under dialogue, or lets it back. Only tracks with
## [member MusicTrack.duck_under_dialogue] hear it.
func set_ducked(ducked: bool) -> void:
	_duck_target = 1.0 if ducked else 0.0


## The track asked for, or &"" for silence (including while one fades out).
func current() -> StringName:
	var wanted: Voice = _wanted()
	return wanted.id if wanted != null else &""


## Whether anything is still fading in or out.
func is_fading() -> bool:
	for voice: Voice in _voices:
		if voice.level != voice.target:
			return true
	return false


## How many tracks are sounding, the ones fading out included.
func sounding() -> int:
	return _voices.size()


## How far up [param id] is, from 0 (silent or not on) to 1.
func level_of(id: StringName) -> float:
	var voice: Voice = _find(id)
	return voice.level if voice != null else 0.0


## The player [param id] is on, or null.
func player_of(id: StringName) -> AudioStreamPlayer:
	var voice: Voice = _find(id)
	return voice.player if voice != null else null


## What's playing, as plain data for the live link, or {} when it's silent.
## Keys: [code]track[/code], [code]title[/code], [code]position[/code],
## [code]length[/code], [code]loop[/code], [code]fading[/code] ("in", "out",
## "crossfade" or ""), [code]ducked[/code] and [code]silent[/code] (the
## recording isn't on this machine).
func now_playing() -> Dictionary:
	var voice: Voice = _wanted()
	if voice == null:
		# Nothing's asked for: the loudest of what's on its way out.
		for going: Voice in _voices:
			if voice == null or going.level > voice.level:
				voice = going
	if voice == null:
		return {}
	var others_going: bool = false
	for other: Voice in _voices:
		if other != voice and other.target == 0.0:
			others_going = true
	var fading: String = ""
	if voice.target == 0.0:
		fading = "out"
	elif others_going:
		fading = "crossfade"
	elif voice.level < 1.0:
		fading = "in"
	var stream: AudioStream = voice.player.stream
	return {
		"track": String(voice.id),
		"title": voice.track.title,
		"position": voice.player.get_playback_position() if stream != null else 0.0,
		"length": stream.get_length() if stream != null else 0.0,
		"loop": voice.track.loop,
		"fading": fading,
		"ducked": voice.track.duck_under_dialogue and _duck > 0.5,
		"silent": stream == null,
	}


func _bring_in(id: StringName, track: MusicTrack, in_seconds: float,
		out_seconds: float) -> void:
	var wanted: Voice = _wanted()
	if wanted != null and wanted.id == id:
		# Already on: carry on from where it is. An edited track is heard.
		wanted.track = track
		_settle()
		return
	var voice: Voice = _find(id)
	for other: Voice in _voices:
		if other != voice:
			other.fade_to(0.0, out_seconds)
	if voice == null:
		voice = _new_voice(id, track, in_seconds)
	else:
		voice.track = track
		voice.fade_to(1.0, in_seconds)
	_settle()
	changed.emit()


func _new_voice(id: StringName, track: MusicTrack, in_seconds: float) -> Voice:
	var voice: Voice = Voice.new()
	voice.id = id
	voice.track = track
	voice.player = AudioStreamPlayer.new()
	voice.player.bus = track.bus if AudioServer.get_bus_index(track.bus) >= 0 else &"Master"
	voice.player.stream = track.load_stream()
	voice.fade_to(1.0, in_seconds)
	_voices.append(voice)
	add_child(voice.player)
	_apply(voice)
	if voice.player.stream != null:
		voice.player.finished.connect(_on_finished.bind(voice))
		voice.player.play()
		track_started.emit(id)
	return voice


# Applies the volumes, drops what has faded away, and rests when there's
# nothing on.
func _settle() -> void:
	for voice: Voice in _voices.duplicate():
		if voice.level <= 0.0 and voice.target <= 0.0:
			_remove(voice)
		else:
			_apply(voice)
	if _voices.is_empty():
		# The next track starts ducked or not as things are by then.
		_duck = _duck_target
	set_physics_process(not _voices.is_empty())


# Equal power: halfway through a crossfade is as loud as either end.
func _apply(voice: Voice) -> void:
	var db: float = voice.track.volume_db + linear_to_db(sin(voice.level * PI * 0.5))
	if voice.track.duck_under_dialogue:
		db += voice.track.duck_db * _duck
	voice.player.volume_db = maxf(db, SILENT_DB)


func _remove(voice: Voice) -> void:
	_voices.erase(voice)
	voice.player.stop()
	voice.player.queue_free()


func _find(id: StringName) -> Voice:
	for voice: Voice in _voices:
		if voice.id == id:
			return voice
	return null


# The voice for the track asked for, or null.
func _wanted() -> Voice:
	for voice: Voice in _voices:
		if voice.target > 0.0:
			return voice
	return null


# A track that doesn't loop has reached its end.
func _on_finished(voice: Voice) -> void:
	if not _voices.has(voice):
		return
	_remove(voice)
	set_physics_process(not _voices.is_empty())
	changed.emit()
