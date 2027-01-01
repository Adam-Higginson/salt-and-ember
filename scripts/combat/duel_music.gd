class_name DuelMusic
extends AudioStreamPlayer
## The music under a story duel (#902): the lantern's tune over running drums, in three parts that
## go round together (tools/audio/briar_fight.py). Drums and strings carry it, and the brass joins
## as [member heat] rises. The knife's blows are notes too, so the parts that sing get out of their
## way while the drums keep going. What was playing before comes back afterwards.

const PARTS: Array[AudioStreamOggVorbis] = [
	preload("res://assets/audio/briar/fight/duel_drums.ogg"),
	preload("res://assets/audio/briar/fight/duel_strings.ogg"),
	preload("res://assets/audio/briar/fight/duel_brass.ogg"),
]
const LOUD: float = -11.0
const SILENT: float = -60.0
## How far the tune drops for a blow, how long it stays there, and how long it takes back, in
## decibels and seconds.
const ROOM: float = 12.0
const STAY: float = 0.25
const RETURN: float = 0.5
## And how far for a blow on its way, so that you hear the fist go up.
const WARY: float = 4.0

## How hard the fight is going, 0 to 1.
var heat: float = 0.0
## Something is about to come down on you.
var wary: bool = false
## How loud it plays, in decibels.
var loud: float = LOUD

var _together: AudioStreamSynchronized = AudioStreamSynchronized.new()
var _brass: float = 0.0
var _since: float = 9.0
var _down: float = 0.0
var _before: StringName = &""
var _fade: Tween


func _ready() -> void:
	bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	_together.stream_count = PARTS.size()
	for i: int in PARTS.size():
		var part: AudioStreamOggVorbis = PARTS[i]
		part.loop = true
		_together.set_sync_stream(i, part)
	stream = _together
	set_process(false)


func strike_up() -> void:
	var playing_now: StringName = Audio.music.current()
	if playing_now != &"":
		_before = playing_now
		Audio.stop_music(0.5)
	if _fade != null:
		_fade.kill()
	heat = 0.0
	_brass = 0.0
	_down = 0.0
	_since = 9.0
	_mix()
	volume_db = loud
	play()
	set_process(true)


## Goes down with whoever was beaten, and brings nothing back in its place.
func fall_silent() -> void:
	if not is_processing():
		return
	set_process(false)
	_fade = create_tween()
	_fade.tween_property(self, "volume_db", SILENT, 1.0)
	_fade.tween_callback(stop)


## Makes room for a blow of the knife.
func step_back() -> void:
	_since = 0.0


## Gets out of the way of the last blow, the tune [param at_once], and gives back what was playing.
func leave_off(seconds: float = 0.35, at_once: bool = false) -> void:
	if not is_processing():
		return
	set_process(false)
	_fade = create_tween()
	_fade.tween_property(self, "volume_db", SILENT, seconds)
	if at_once:
		_fade.parallel().tween_method(func(down: float) -> void:
			_down = down
			_mix(), _down, -SILENT, 0.06)
	_fade.tween_callback(stop)
	if _before != &"" and Audio.music.current() == &"":
		Audio.play_music(_before, 4.0)


func _process(delta: float) -> void:
	_brass = move_toward(_brass, heat, delta * 0.6)
	_since += delta
	var most: float = WARY if wary else 0.0
	if _since < STAY:
		_down = move_toward(_down, ROOM, delta * ROOM / 0.03)
	else:
		_down = move_toward(_down, most, delta * ROOM / RETURN)
	_mix()


func _mix() -> void:
	_together.set_sync_stream_volume(1, -_down)
	_together.set_sync_stream_volume(2, linear_to_db(maxf(_brass, 0.001)) - _down)
