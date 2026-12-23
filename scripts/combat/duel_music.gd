class_name DuelMusic
extends AudioStreamPlayer
## The music under a story duel (#902): the lantern's tune over running drums. The drums and low
## strings carry it, and the brass joins as [member heat] rises. Both halves go round together
## (tools/audio/briar_fight.py). What was playing before comes back afterwards.

const DRUMS: AudioStreamOggVorbis = preload("res://assets/audio/briar/fight/duel_drums.ogg")
const BRASS: AudioStreamOggVorbis = preload("res://assets/audio/briar/fight/duel_brass.ogg")
const LOUD: float = -11.0
const SILENT: float = -60.0

## How hard the fight is going, 0 to 1.
var heat: float = 0.0

var _both: AudioStreamSynchronized = AudioStreamSynchronized.new()
var _brass: float = 0.0
var _before: StringName = &""
var _fade: Tween


func _ready() -> void:
	bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	_both.stream_count = 2
	var halves: Array[AudioStreamOggVorbis] = [DRUMS, BRASS]
	for i: int in 2:
		halves[i].loop = true
		_both.set_sync_stream(i, halves[i])
	_both.set_sync_stream_volume(1, SILENT)
	stream = _both
	set_process(false)


func strike_up() -> void:
	_before = Audio.music.current()
	if _before != &"":
		Audio.stop_music(0.5)
	if _fade != null:
		_fade.kill()
	heat = 0.0
	_brass = 0.0
	_both.set_sync_stream_volume(1, SILENT)
	volume_db = LOUD
	play()
	set_process(true)


## Gets out of the way of the last blow, and gives back what was playing.
func leave_off(seconds: float = 0.35) -> void:
	if not is_processing():
		return
	set_process(false)
	_fade = create_tween()
	_fade.tween_property(self, "volume_db", SILENT, seconds)
	_fade.tween_callback(stop)
	if _before != &"" and Audio.music.current() == &"":
		Audio.play_music(_before, 4.0)


func _process(delta: float) -> void:
	_brass = move_toward(_brass, heat, delta * 0.6)
	_both.set_sync_stream_volume(1, linear_to_db(maxf(_brass, 0.001)))
