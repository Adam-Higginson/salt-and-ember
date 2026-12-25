extends Node3D
## What the Hollow's place sounds like: the Grave of the Lanterns, with something in it.
##
## The deep and the water never stop. The fog over them falls away as a blow is drawn back,
## which is your warning, and nothing out in the dark makes a sound until it has fallen.

const FOG: AudioStreamOggVorbis = preload("res://assets/audio/grave/fog_dread.ogg")
const DEEP: AudioStreamOggVorbis = preload("res://assets/audio/grave/deep_dread.ogg")
const WATER: AudioStreamOggVorbis = preload("res://assets/audio/grave/deep_water.ogg")
const STIR: AudioStream = preload("res://assets/audio/grave/stir.ogg")
const FAR: Array[AudioStream] = [
	preload("res://assets/audio/grave/breath_out.ogg"),
	preload("res://assets/audio/grave/pull.ogg"),
	STIR,
]
## Not in the public repo, so it may not be there.
const SWAY: String = "res://assets/third_party/elevenlabs/sea/lamps_sway.ogg"
const SILENT: float = -60.0
## How many of the lamps are heard: from all round you, without nine voices going.
const SWAYING: int = 3
## Seconds for something far off to break off when a blow is drawn back.
const BREAK_OFF: float = 0.25
## Seconds for it to die away when the fight is won.
const DIE_AWAY: float = 1.5

@export_group("Always there")
## How loud each is as the fight begins (x) and with the mask nearly gone (y), in decibels.
@export var fog_level: Vector2 = Vector2(-10.0, -7.0)
@export var deep_level: Vector2 = Vector2(-15.0, -10.0)
@export var water_level: Vector2 = Vector2(-13.0, -8.0)
## Seconds for all of it to come up out of nothing.
@export var come_up_seconds: float = 3.0

@export_group("The hush before a blow")
## How far the fog falls away, and how far everything else does, in decibels.
@export var fog_drop: float = 24.0
@export var deep_drop: float = 4.0
## Seconds for the hush to fall, and to lift again.
@export var hush_seconds: float = 0.25
@export var lift_seconds: float = 0.7

@export_group("The lamps")
@export var sway_level: float = -5.0
## How much louder they swing as the swell of a heavy blow goes by, in decibels.
@export var swing: float = 12.0

@export_group("Out in the dark")
@export var far_level: float = -5.0
## The shortest and longest wait between sounds, in seconds, as the fight begins, and with
## the mask nearly gone.
@export var wait_early: Vector2 = Vector2(6.0, 11.0)
@export var wait_late: Vector2 = Vector2(3.0, 6.0)
## How far off they are, in metres.
@export var far_off: float = 17.0

## How near its end the fight is, from 0 to 1: all of it closes in.
var closeness: float = 0.0
## Whether a blow is drawn back.
var braced: bool = false
## Whether one is on its way.
var striking: bool = false

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _fog: AudioStreamPlayer
var _deep: AudioStreamPlayer
var _water: AudioStreamPlayer
var _groan: AudioStreamPlayer = AudioStreamPlayer.new()
var _far: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _lamps: Array[AudioStreamPlayer3D] = []
var _listener: Node3D
var _last_far: AudioStream
var _up: float = 0.0
var _hush: float = 0.0
var _near: float = 0.0
var _wait: float = 0.0
var _groan_level: float = 0.0
var _breaking_off: bool = false
var _broken_off: float = 0.0
var _over: bool = false


func _ready() -> void:
	_fog = _bed(FOG)
	_deep = _bed(DEEP)
	_water = _bed(WATER)
	add_child(_groan)
	_groan.stream = STIR
	add_child(_far)
	_far.unit_size = 14.0
	_far.attenuation_filter_db = -10.0
	set_process(false)


## Hangs the sound of swaying on some of [param posts], spread evenly round.
func hang(posts: Array[Node3D]) -> void:
	if ResourceLoader.exists(SWAY):
		hang_sound(load(SWAY) as AudioStreamOggVorbis, posts)


## Hangs [param sound] on some of [param posts], over and over.
func hang_sound(sound: AudioStreamOggVorbis, posts: Array[Node3D]) -> void:
	for i: int in SWAYING:
		var lamp: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		lamp.stream = _looped(sound)
		# Never two of them together.
		lamp.pitch_scale = 0.8 + 0.09 * i
		lamp.unit_size = 9.0
		posts[floori(float(i * posts.size()) / SWAYING)].add_child(lamp)
		lamp.position = Vector3(-0.38, 1.5, 0)
		_lamps.append(lamp)


## Starts it, round [param listener].
func begin(listener: Node3D) -> void:
	_listener = listener
	_up = 0.0
	_hush = 0.0
	_near = closeness
	_over = false
	_breaking_off = false
	_wait = _random.randf_range(wait_early.x, wait_early.y)
	_mix()
	for bed: AudioStreamPlayer in [_fog, _deep, _water]:
		bed.play()
	for i: int in _lamps.size():
		_lamps[i].volume_db = _lamp_level()
		_lamps[i].play(3.1 * i)
	set_process(true)


func stop() -> void:
	set_process(false)
	for bed: AudioStreamPlayer in [_fog, _deep, _water, _groan]:
		bed.stop()
	for lamp: AudioStreamPlayer3D in _lamps:
		lamp.stop()
	_far.stop()


## The vast thing under you, turning over. It breaks off, like anything far off, for a blow
## or for [method hold_still].
func groan(pitch: float, level: float) -> void:
	_breaking_off = false
	_broken_off = 0.0
	_groan_level = level
	_groan.pitch_scale = pitch
	_groan.volume_db = level
	_groan.play()


## The fight is won: whatever is out in the dark dies away, and nothing more comes.
func let_go() -> void:
	_over = true
	var away: Tween = create_tween()
	away.tween_property(_far, "volume_db", SILENT, DIE_AWAY)
	away.tween_callback(_far.stop)


## Nothing far off is heard for [param seconds], so that something else can be.
func hold_still(seconds: float) -> void:
	_wait = maxf(_wait, seconds)
	_breaking_off = true


## Swings the lamps that can be heard: [param post_swing] says how far one hanging at a
## place in the world is thrown about, from 0 to 1.
func swing_lamps(post_swing: Callable) -> void:
	for lamp: AudioStreamPlayer3D in _lamps:
		var thrown: float = post_swing.call((lamp.get_parent() as Node3D).global_position)
		# It is caught at once and goes on swinging after,
		# but never over the next blow being drawn back.
		var wanted: float = _lamp_level() + swing * thrown * (1.0 - _hush)
		lamp.volume_db = maxf(wanted, move_toward(lamp.volume_db, _lamp_level(),
				get_process_delta_time() * lerpf(8.0, 60.0, _hush)))


func _process(delta: float) -> void:
	_up = move_toward(_up, 1.0, delta / come_up_seconds)
	_hush = move_toward(_hush, 1.0 if braced else 0.0,
			delta / (hush_seconds if braced else lift_seconds))
	_near = move_toward(_near, closeness, delta * 0.25)
	_mix()
	_break_off(delta)
	_wait_for_the_dark(delta)


func _mix() -> void:
	var up: float = lerpf(-40.0, 0.0, sqrt(_up))
	_fog.volume_db = up + lerpf(fog_level.x, fog_level.y, _near) - fog_drop * _hush
	_deep.volume_db = up + lerpf(deep_level.x, deep_level.y, _near) - deep_drop * _hush
	_water.volume_db = up + lerpf(water_level.x, water_level.y, _near) - deep_drop * _hush


func _lamp_level() -> float:
	return sway_level + lerpf(-40.0, 0.0, sqrt(_up)) - deep_drop * _hush


# Whatever could be taken for a blow, or hide one, is gone before it falls.
func _break_off(delta: float) -> void:
	_breaking_off = _breaking_off or braced
	if not _breaking_off:
		return
	_broken_off = minf(_broken_off + delta / BREAK_OFF, 1.0)
	_far.volume_db = lerpf(far_level, SILENT, _broken_off)
	_groan.volume_db = lerpf(_groan_level, SILENT, _broken_off)
	if _broken_off >= 1.0:
		_far.stop()
		_groan.stop()
		_breaking_off = false
		_broken_off = 0.0


# Something, somewhere out past the lamps.
func _wait_for_the_dark(delta: float) -> void:
	if _far.playing or _groan.playing:
		return
	_wait -= delta
	if _wait > 0.0 or braced or striking or _over:
		return
	_wait = _random.randf_range(lerpf(wait_early.x, wait_late.x, _near),
			lerpf(wait_early.y, wait_late.y, _near))
	var others: Array[AudioStream] = FAR.filter(
			func(sound: AudioStream) -> bool: return sound != _last_far)
	_last_far = others[_random.randi() % others.size()]
	_breaking_off = false
	_broken_off = 0.0
	_far.stream = _last_far
	_far.pitch_scale = _random.randf_range(0.55, 0.8)
	_far.volume_db = far_level
	var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _random.randf_range(0.0, TAU))
	_far.global_position = _listener.global_position + way * far_off + Vector3.UP
	_far.play()


func _bed(stream: AudioStreamOggVorbis) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = _looped(stream)
	player.volume_db = SILENT
	add_child(player)
	return player


# A copy, because the Grave plays some of the same sounds once each.
func _looped(stream: AudioStreamOggVorbis) -> AudioStreamOggVorbis:
	var copy: AudioStreamOggVorbis = stream.duplicate() as AudioStreamOggVorbis
	copy.loop = true
	return copy
