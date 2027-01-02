extends Node
## The air of the place, under everything: hollow in the hall, lower and darker
## the deeper you go, with drips where it's wet. Each fades into the next.

const Sounds = preload("res://scripts/great_mooring/sounds.gd")
const SILENT: float = -60.0
## Decibels a second. A long way down takes about as long as the stairs.
const EASE: float = 26.0
## Where each belongs: how loud in the high rooms, and in the deep ones.
const LEVELS: Dictionary[StringName, Vector2] = {
	&"hall_tone": Vector2(-4.0, SILENT),
	&"deep_tone": Vector2(SILENT, 0.0),
	&"dread": Vector2(SILENT, -14.0),
	&"drips": Vector2(-14.0, -10.0),
}
## The chain's own note, felt before it is heard and nearer in every room.
const CHAIN: Dictionary[String, float] = {
	"falls": -30.0, "mill": -25.0, "sluices": -22.0, "crossing": -19.0, "nest": -17.0, "chamber": -13.0,
}

## Where everything that happens in here is played, so that the rock answers it.
const CAVERN: StringName = &"MooringCavern"

var _ceiling: AudioEffectHardLimiter
var _echo: AudioEffectReverb
var _layers: Dictionary[StringName, AudioStreamPlayer] = {}
var _chain: AudioStreamPlayer
# How far the air is held down, in decibels, and for how much longer.
var _dipped: float = 0.0
var _dip_left: float = 0.0


func _ready() -> void:
	# The jaws and a launcher together would clip. Only while the dungeon is open.
	_ceiling = AudioEffectHardLimiter.new()
	_ceiling.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, _ceiling)
	_echo = _cavern()
	_echo.room_size = 0.75
	_echo.damping = 0.6
	_echo.spread = 0.9
	_echo.hipass = 0.12
	_echo.predelay_msec = 45.0
	_echo.wet = 0.2
	for title: StringName in LEVELS:
		var stream: AudioStream = Sounds.loop(title)
		if stream == null:
			continue
		var layer: AudioStreamPlayer = AudioStreamPlayer.new()
		layer.stream = stream
		layer.bus = &"Ambience"
		layer.volume_db = SILENT
		add_child(layer)
		layer.play()
		_layers[title] = layer
	_chain = AudioStreamPlayer.new()
	_chain.stream = _chain_note()
	_chain.bus = &"Ambience"
	_chain.volume_db = SILENT
	add_child(_chain)
	_chain.play()


# Made the first time and kept, like the game's other buses, so that the mixer never loses one
# while it may still be playing on it.
func _cavern() -> AudioEffectReverb:
	var bus: int = AudioServer.get_bus_index(CAVERN)
	if bus < 0:
		# The engine adds one without holding the mixer still.
		AudioServer.lock()
		AudioServer.add_bus()
		AudioServer.unlock()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, CAVERN)
		AudioServer.set_bus_send(bus, &"Master")
		AudioServer.add_bus_effect(bus, AudioEffectReverb.new())
	return AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb


# The same note as [ChainHum], with two more over it that a small speaker can play.
func _chain_note() -> AudioStreamWAV:
	var rate: int = 11025
	var seconds: float = 1.6
	var count: int = int(rate * seconds)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var t: float = float(i) / rate
		var level: float = ChainHum.sample(t, seconds, 55.0) * 0.8 \
				+ (0.6 + 0.4 * sin(TAU * t / seconds)) * (0.12 * sin(TAU * 165.0 * t) + 0.07 * sin(TAU * 220.0 * t))
		data.encode_s16(i * 2, roundi(clampf(level, -1.0, 1.0) * 32767.0))
	var note: AudioStreamWAV = AudioStreamWAV.new()
	note.format = AudioStreamWAV.FORMAT_16_BITS
	note.mix_rate = rate
	note.data = data
	note.loop_mode = AudioStreamWAV.LOOP_FORWARD
	note.loop_end = count
	return note


func _exit_tree() -> void:
	for i: int in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, i) == _ceiling:
			AudioServer.remove_bus_effect(0, i)


## The air drops back for [param seconds], so that what comes next is heard.
func dip(seconds: float) -> void:
	_dip_left = maxf(_dip_left, seconds)


## [param deep] is 0 in the high rooms and 1 at the bottom. A [param hushed]
## room holds its breath. Once the chain is [param awake] it sings for itself, and the
## air is lighter for it.
func breathe(delta: float, deep: float, hushed: bool, space: String = "", awake: bool = false) -> void:
	var hum: float = SILENT
	if CHAIN.has(space) and not hushed and not awake:
		hum = CHAIN[space]
	_chain.volume_db = move_toward(_chain.volume_db, hum, (EASE * 5.0 if hushed else 8.0) * delta)
	# The lower, the bigger the rock sounds.
	_echo.room_size = lerpf(0.72, 0.9, deep)
	_echo.wet = 0.08 if hushed else lerpf(0.18, 0.28, deep)
	_dip_left = maxf(0.0, _dip_left - delta)
	var was: float = _dipped
	_dipped = move_toward(_dipped, -9.0 if _dip_left > 0.0 else 0.0, (60.0 if _dip_left > 0.0 else 4.5) * delta)
	for title: StringName in _layers:
		var levels: Vector2 = LEVELS[title]
		var goal: float = SILENT if hushed else linear_to_db(
				lerpf(db_to_linear(levels.x), db_to_linear(levels.y), deep))
		if awake and not hushed:
			goal += 5.0 if title == &"drips" else -6.0
		var pace: float = EASE * (5.0 if hushed else 1.0)
		var layer: AudioStreamPlayer = _layers[title]
		layer.volume_db = move_toward(layer.volume_db - was, goal, pace * delta) + _dipped
