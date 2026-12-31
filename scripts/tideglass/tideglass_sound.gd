extends Node
## One brass strike per find, one purse sound for a cluster.
var _last_pitch: int = -1
var _tuck := AudioStreamPlayer.new()
var _delay := Timer.new()


func _ready() -> void:
	_tuck.stream = preload("res://assets/audio/ui/leather.wav")
	_tuck.volume_db = 3.0
	add_child(_tuck)
	_delay.wait_time = 0.06
	_delay.one_shot = true
	_delay.timeout.connect(_tuck.play.bind(0.0))
	add_child(_delay)


func strike() -> void:
	var tick: AudioStreamPlayer = AudioStreamPlayer.new()
	tick.stream = preload("res://assets/audio/ui/brass.wav")
	_last_pitch = (_last_pitch + randi_range(1, 3)) % 4
	tick.pitch_scale = 1.23 + _last_pitch * 0.045
	tick.volume_db = 3.0
	add_child(tick)
	tick.play()
	var fade: Tween = tick.create_tween()
	fade.tween_interval(0.095)
	fade.tween_property(tick, "volume_db", -48.0, 0.12)
	fade.tween_callback(tick.queue_free)
	# A cluster lands together in one purse.
	if _delay.is_stopped() and not _tuck.playing:
		_delay.start()
