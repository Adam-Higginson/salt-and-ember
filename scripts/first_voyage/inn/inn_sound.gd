extends Node3D
## What is heard at the Needle & Net: the fire, crockery while there's somebody to use it, and
## the evening's voices. All of it goes through one audio bus, so that upstairs the floor dulls
## the lot and out on the quay the walls do. The sea outside is hushed by the scene's
## [AmbienceZone].

const BUS: StringName = &"NeedleAndNet"
const FIRE: AudioStreamOggVorbis = preload("res://assets/audio/ship/stove_fire.ogg")
const VOICES: AudioStreamWAV = preload("res://assets/audio/intro/quay_murmur.wav")
const CROCKERY: Array[AudioStream] = [
	preload("res://assets/audio/combat/glass_001.ogg"),
	preload("res://assets/audio/combat/glass_002.ogg"),
	preload("res://assets/audio/combat/glass_003.ogg"),
	preload("res://assets/audio/combat/impactWood_light_001.ogg"),
	preload("res://assets/audio/combat/impactWood_light_003.ogg"),
]
## What gets through, in hertz: in the room, through the boards overhead, and out of doors.
const ROOM_HZ: float = 16000.0
const UPSTAIRS_HZ: float = 650.0
const QUAY_HZ: float = 1500.0
const GLIDE: float = 3.0
const FIRE_DB: float = -13.0
const VOICES_DB: float = -21.0
const CROCKERY_DB: float = -25.0
## Seconds between one bowl or mug and the next.
const GAP: Vector2 = Vector2(5.0, 15.0)
## How many it takes to be company, Nell aside.
const COMPANY: int = 2

var _village: VillageDay
var _downstairs: RoomFloor
var _upstairs: RoomFloor
var _filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
var _hz: float = QUAY_HZ
var _talk: float = 0.0
var _wait: float = GAP.x
var _count_in: float = 0.0
var _guests: int = 0
var _nell_in: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _fire: AudioStreamPlayer3D = $Fire
@onready var _voices: AudioStreamPlayer3D = $Voices
@onready var _at_the_bar: AudioStreamPlayer3D = $Bar
@onready var _at_the_table: AudioStreamPlayer3D = $Table


func _enter_tree() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var bus: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_send(bus, &"Master")
		AudioServer.add_bus_effect(bus, _filter)


func _exit_tree() -> void:
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		AudioServer.remove_bus(bus)


func _ready() -> void:
	Seeding.apply(_rng, self, &"inn_sound")
	for player: AudioStreamPlayer3D in [_fire, _voices, _at_the_bar, _at_the_table] \
			as Array[AudioStreamPlayer3D]:
		player.bus = BUS
	var fire: AudioStreamOggVorbis = FIRE.duplicate() as AudioStreamOggVorbis
	fire.loop = true
	_fire.stream = fire
	_fire.volume_db = FIRE_DB
	_fire.play()
	_voices.stream = VOICES
	_voices.finished.connect(_voices.play)


func follow(village: VillageDay, downstairs: RoomFloor, upstairs: RoomFloor) -> void:
	_village = village
	_downstairs = downstairs
	_upstairs = upstairs


func _process(delta: float) -> void:
	if _village == null:
		return
	_count_in -= delta
	if _count_in <= 0.0:
		_count_in = 0.5
		_count_heads()
	var ears: Camera3D = get_viewport().get_camera_3d()
	if ears != null:
		var goal: float = hertz_at(ears.global_position)
		_hz = exp(lerpf(log(_hz), log(goal), 1.0 - exp(-GLIDE * delta)))
		_filter.cutoff_hz = _hz
	_talk = move_toward(_talk, 1.0 if _guests >= COMPANY else 0.0, delta / 4.0)
	_voices.volume_db = VOICES_DB + linear_to_db(maxf(_talk, 0.0001))
	if _voices.playing != (_talk > 0.0):
		_voices.playing = _talk > 0.0
	_wait -= delta
	if _wait <= 0.0:
		_wait = _rng.randf_range(GAP.x, GAP.y)
		_clink()


## What gets through to somebody listening at [param ears].
func hertz_at(ears: Vector3) -> float:
	if _downstairs.covers(ears):
		return ROOM_HZ
	return UPSTAIRS_HZ if _upstairs.covers(ears) else QUAY_HZ


func _count_heads() -> void:
	_guests = 0
	_nell_in = false
	for who: VillageDay.Resident in _village.residents.values():
		if who.body.is_present() and _downstairs.covers(who.body.global_position):
			if who.name == &"Nell":
				_nell_in = true
			else:
				_guests += 1


func _clink() -> void:
	var from: AudioStreamPlayer3D = null
	if _guests > 0 and (not _nell_in or _rng.randf() < 0.5):
		from = _at_the_table
	elif _nell_in:
		from = _at_the_bar
	if from == null:
		return
	from.stream = CROCKERY[_rng.randi_range(0, CROCKERY.size() - 1)]
	from.pitch_scale = _rng.randf_range(0.62, 0.85)
	from.volume_db = CROCKERY_DB + _rng.randf_range(-4.0, 0.0)
	from.play()
