extends Node
## A second, heavier stride just behind the twins. It stops when they listen.

const Recordings = preload("res://scripts/night/night_recordings.gd")
const LEFT: AudioStream = preload("res://assets/audio/combat/footstep02.ogg")
const RIGHT: AudioStream = preload("res://assets/audio/combat/footstep04.ogg")
const RUSH: AudioStream = preload("res://assets/audio/combat/crab_lunge.tres")
const SNAP: AudioStream = preload("res://assets/audio/combat/swing.tres")

var _breath: AudioStream
var _cry: AudioStream
var _attack: AudioStream
var _wait: float = 1.15
var _stride: int = 0


func setup() -> void:
	_breath = Recordings.clip(Recordings.INHALE)
	_cry = Recordings.clip(Recordings.TWIN)
	_attack = Recordings.clip(Recordings.RUSH)
	if _breath == null:
		_breath = _voice(false)
	if _cry == null:
		_cry = _voice(true)


func step(moving: bool, delta: float) -> void:
	if not moving:
		_wait = maxf(_wait, 0.48)
		return
	_wait -= delta
	if _wait <= 0.0:
		var left: bool = _stride % 2 == 0
		_play(LEFT if left else RIGHT, -19.0 if left else -16.0, 0.67 if left else 0.59)
		_stride += 1
		_wait = 1.82 if _stride % 6 == 0 else (0.34 if left else 0.47)


func warning() -> void:
	_wait = 1.3
	_play(_breath, -7.0, 0.92)


func lunge() -> void:
	_wait = 1.0
	if _attack != null:
		_play(_attack, -4.0, 1.0)
		return
	_play(RUSH, -5.0, 0.62)
	_play(SNAP, -9.0, 0.55)


func scream() -> void:
	_wait = 1.4
	_play(_cry, -6.0, 1.0)


func finish() -> void:
	for child: Node in get_children():
		child.queue_free()


func _play(clip: AudioStream, db: float, pitch: float) -> void:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = clip
	sound.pitch_scale = pitch
	sound.volume_db = db
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


# Filtered breath alone for the warning. A sharp pitch rise breaks into
# air at the end of Clem's wordless cry.
func _voice(voiced: bool) -> AudioStreamWAV:
	const RATE: int = 11025
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 771
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(RATE * 2)
	var phase: float = 0.0
	var low: float = 0.0
	var mid: float = 0.0
	for i: int in RATE:
		var t: float = float(i) / RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.12)
		mid = lerpf(mid, noise, 0.54)
		var air: float = mid - low
		var sound: float = air * (0.6 + 0.55 * sin(t * TAU * 2.0))
		if voiced:
			var rise: float = smoothstep(0.03, 0.24, t) - smoothstep(0.32, 0.78, t)
			phase += TAU * (360.0 + 267.0 * rise + 15.0 * sin(40.0 * t)) / RATE
			var vowel: float = sin(phase) * 0.45 + sin(phase * 2.0) * 0.32
			sound = air * 0.24 + (vowel + sin(phase * 3.0) * 0.15) * rise
		sound *= smoothstep(0.0, 0.11, t) * (1.0 - smoothstep(0.54, 1.0, t))
		samples.encode_s16(i * 2, roundi(32767.0 * tanh(sound)))
	var clip: AudioStreamWAV = AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = samples
	return clip
