class_name AdriftSound
extends Node3D
## What you hear with nothing round you but fog: your own breath, your kicks, and a
## bell. How far off the bell is has to be heard in how it sounds, since you can't see
## what it hangs on, so its loudness, its dullness and its echo all come from
## [member away].

## Each time it's struck.
signal tolled

const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const UNDER: AudioStream = preload("res://assets/audio/grave/plunge.ogg")
const BREATH: AudioStream = preload("res://assets/audio/grave/breath_out.ogg")
const STROKE: AudioStream = preload("res://assets/audio/grave/stroke.ogg")
const DIP: AudioStream = preload("res://assets/audio/water/pot_dip.wav")
const KNOCK: AudioStream = preload("res://assets/audio/ship/door_knock_2.ogg")
const WOOD: AudioStream = preload("res://assets/audio/combat/impactWood_light_000.ogg")
const GROAN: AudioStream = preload("res://assets/audio/ship/bow_groan.ogg")
const THUNDER: AudioStream = preload("res://assets/audio/ship/thunder_far.ogg")
const BUS: StringName = &"AdriftBell"
## Beneath it and far off: how loud, how dull, how much echo, and how long between.
const LOUD: Vector2 = Vector2(0.0, -10.0)
const DULL: Vector2 = Vector2(12000.0, 1300.0)
const ECHO: Vector2 = Vector2(0.08, 0.45)
const GAP: Vector2 = Vector2(3.6, 6.5)

@export var at_the_bell: Node3D
@export var ship_sounds: LostShipSound

## How far off the bell is: 0 beneath it, 1 as far as you ever are.
var away: float = 1.0
## Whether it's straight above, however far out the boat stopped.
var overhead: bool = false
## Whether it goes on by itself.
var tolling: bool = false

var _next: float = 0.0
var _bell: AudioStreamPlayer3D
var _filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
var _echo: AudioEffectReverb = AudioEffectReverb.new()
var _left: bool = false
var _found: bool = false
# How much longer the kicks keep out of a toll's way, in seconds.
var _quiet_for: float = 0.0
var _answering: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	Seeding.apply(_rng, self, &"adrift_sound")
	var index: int = AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, BUS)
	AudioServer.set_bus_send(index, Ambience.BUS)
	_echo.room_size = 0.9
	_echo.damping = 0.6
	AudioServer.add_bus_effect(index, _filter)
	AudioServer.add_bus_effect(index, _echo)
	_bell = AudioStreamPlayer3D.new()
	_bell.stream = BELL
	_bell.pitch_scale = 0.8
	_bell.bus = BUS
	_bell.area_mask = 0
	# Only which side it's on is left to Godot.
	_bell.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_bell.attenuation_filter_cutoff_hz = 20500.0
	_bell.max_db = 3.0
	add_child(_bell)


func _exit_tree() -> void:
	var index: int = AudioServer.get_bus_index(BUS)
	if index >= 0:
		AudioServer.remove_bus(index)


func _process(delta: float) -> void:
	_bell.global_position = at_the_bell.global_position
	_quiet_for = maxf(_quiet_for - delta, 0.0)
	if not tolling:
		return
	_next -= delta
	if _next <= 0.0:
		toll()


## Strikes it once.
func toll() -> void:
	if overhead:
		away = 0.0
	_next = lerpf(GAP.x, GAP.y, away)
	_quiet_for = 0.9
	var turned: float = _turned_away() if tolling and not _answering else 0.0
	_answering = false
	_bell.volume_db = lerpf(LOUD.x, LOUD.y, away) - 2.5 * turned
	_filter.cutoff_hz = maxf(DULL.x * pow(DULL.y / DULL.x, away) * lerpf(1.0, 0.5, turned), 1200.0)
	_echo.wet = lerpf(ECHO.x, ECHO.y, away)
	_bell.play()
	ship_sounds.duck(4.0, 0.9)
	tolled.emit()


## It rings [param seconds] from now, whenever it was going to.
func answer(seconds: float) -> void:
	_next = seconds
	_answering = true


## Out of the quiet: the water closes, and then the breath.
func surface() -> void:
	ship_sounds.open_up(2.5)
	_once(UNDER, -10.0, 1.2)
	await get_tree().create_timer(0.25, false).timeout
	if is_inside_tree():
		_once(BREATH, -7.0, 1.35)


func kick() -> void:
	_left = not _left
	_once(STROKE if _left else DIP, -22.0 if _quiet_for > 0.0 else -16.0,
			_rng.randf_range(0.9, 1.1) * (1.0 if _left else 0.75))


## Something big is keeping the wind off.
func lee() -> void:
	ship_sounds.duck(6.0, 4.0)


func thunder() -> void:
	await get_tree().create_timer(1.2, false).timeout
	if _found or not is_inside_tree():
		return
	_once(THUNDER, -8.0)
	await get_tree().create_timer(1.3, false).timeout
	if not _found and is_inside_tree():
		_once(GROAN, -12.0)


func knock(quieter: float = 0.0) -> void:
	_once(KNOCK, -8.0 + quieter, 0.55)
	_once(WOOD, -14.0 + quieter, 0.6)


## She's found: her own sounds take over.
func done() -> void:
	tolling = false
	_found = true
	ship_sounds.alone = false


# How far you're facing away from it, 0 to 1.
func _turned_away() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return 0.0
	var to: Vector3 = (at_the_bell.global_position - camera.global_position).normalized()
	return smoothstep(0.2, 1.0, -to.dot(-camera.global_basis.z) * 0.5 + 0.5)


func _once(stream: AudioStream, db: float, pitch: float = 1.0) -> void:
	var once: AudioStreamPlayer = AudioStreamPlayer.new()
	once.stream = stream
	once.volume_db = db
	once.pitch_scale = pitch
	add_child(once)
	once.finished.connect(once.queue_free)
	once.play()
