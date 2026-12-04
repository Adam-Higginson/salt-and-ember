@tool
class_name SeAudition
extends Node
## Listening to something in the editor. There is one player, so only one thing
## plays at a time.

## What is playing, or nothing, changed.
signal changed

var _player: AudioStreamPlayer
## Names what is playing, "" for nothing.
var _key: String = ""


func _init() -> void:
	name = "Audition"
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_player.finished.connect(_on_finished)


## Plays [param stream], called [param key], as loud and as high as asked, in
## place of whatever was playing. Returns false, changing nothing, if there's
## nothing to play.
func play(key: String, stream: AudioStream, volume_db: float = 0.0, pitch_scale: float = 1.0,
		bus: StringName = &"Master") -> bool:
	if stream == null or not is_inside_tree():
		return false
	_player.stop()
	_player.stream = stream
	_player.volume_db = volume_db
	_player.pitch_scale = pitch_scale
	_player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	_player.play()
	_key = key
	changed.emit()
	return true


func stop() -> void:
	if _key.is_empty():
		return
	_player.stop()
	_key = ""
	changed.emit()


## What is playing, or "".
func key() -> String:
	return _key


func is_playing(which: String = "") -> bool:
	return not _key.is_empty() and (which.is_empty() or _key == which)


## How far in, in seconds.
func position() -> float:
	return _player.get_playback_position() if not _key.is_empty() else 0.0


## How long it is, in seconds, 0 if unknown.
func length() -> float:
	if _key.is_empty() or _player.stream == null:
		return 0.0
	return _player.stream.get_length()


func _exit_tree() -> void:
	stop()


func _on_finished() -> void:
	_key = ""
	changed.emit()
