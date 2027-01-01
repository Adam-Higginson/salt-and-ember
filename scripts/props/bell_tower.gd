class_name BellTower
extends Node3D
## The island's bell tower (#301): two bells under a roof on open posts and, on
## the beam at head height, a [Find] with the carving of a ship among lanterns.
## Built of parts so the bells can swing and the carving can sit where you can
## reach it. The posts and roof are the Tripo model (#899) where the art is
## installed, and our own timber frame where it isn't.
##
## It's also where the bells are rung (#297's sundown peal, and the alarm
## at the break, #229): [method ring] and [method ring_alarm].
##
## Each bell swings as a pendulum about its own origin and has its own voice, so
## one goes on ringing while the other is struck.
##
## Scene: [code]Bells[/code] (a [Node3D] per bell, hung from the top beam) and
## [code]Strike[/code] (an [AudioStreamPlayer3D], copied for each bell), and
## [code]Rope[/code], drawn up and down by the first bell.

## The group the tower is in, so others can find it without a path:
## [code]get_tree().get_first_node_in_group(BellTower.GROUP)[/code].
const GROUP: StringName = &"bell_tower"
## Radians and radians a second below which a bell hangs still again.
const STILL: float = 0.002
## Metres the rope is drawn up or let down for each radian the bell swings.
const ROPE_TRAVEL: float = 0.4
## How far a strike carries to the animals, in metres: everywhere on the island.
const CARRIES: float = 200.0

## Emitted as each bell is struck: [param index] counts from 0 within the ring.
signal struck(index: int)
## Emitted whenever a bell sounds, in a ring or not: [param which] is the bell.
signal sounded(which: int)
## Emitted when a ring has finished: [param count] strikes.
signal rang(count: int)

## The strike, where the art is installed. Without it [code]Strike[/code] plays
## the plain one it has in the scene.
@export_file("*.ogg", "*.wav") var recording: String = ""
## How far a struck bell swings, in degrees.
@export var swing_degrees: float = 27.0
## Seconds a bell takes to swing there and back.
@export var swing_seconds: float = 1.9
## How quickly a swing dies away: the share it loses each second, about.
@export var swing_drag: float = 0.32
## Seconds between strikes of the sundown peal.
@export var peal_gap: float = 2.2
## Seconds between strikes of the alarm.
@export var alarm_gap: float = 0.45
## How many strikes the alarm has.
@export var alarm_count: int = 14
## The tune a whole peal makes, for any animal that copies them ([Tune]).
@export var tune: Tune = null

var _ringing: bool = false
var _speeds: PackedFloat32Array = []
var _voices: Array[AudioStreamPlayer3D] = []
## How loud the scene has a strike, out in the open.
var _out_db: float = 0.0

@onready var _bells: Node3D = $Bells
@onready var _strike: AudioStreamPlayer3D = $Strike
@onready var _rope: Node3D = $Rope


func _ready() -> void:
	add_to_group(GROUP)
	if not recording.is_empty() and ResourceLoader.exists(recording):
		_strike.stream = load(recording) as AudioStream
	_speeds.resize(bell_count())
	_out_db = _strike.volume_db
	for i: int in bell_count():
		var voice: AudioStreamPlayer3D = _strike
		if i > 0:
			voice = _strike.duplicate() as AudioStreamPlayer3D
			add_child(voice)
		# Lower for each bell along: the second sits a third under the first.
		voice.pitch_scale = 1.0 - 0.16 * float(i)
		voice.global_position = _bell(i).global_position
		_voices.append(voice)


func _process(delta: float) -> void:
	var pull: float = pow(TAU / swing_seconds, 2.0)
	var step: float = minf(delta, 0.05)
	for i: int in bell_count():
		var bell: Node3D = _bell(i)
		if is_zero_approx(bell.rotation.x) and is_zero_approx(_speeds[i]):
			continue
		_speeds[i] -= (pull * bell.rotation.x + 2.0 * swing_drag * _speeds[i]) * step
		bell.rotation.x += _speeds[i] * step
		if absf(bell.rotation.x) < STILL and absf(_speeds[i]) < STILL:
			bell.rotation.x = 0.0
			_speeds[i] = 0.0
	if bell_count() > 0:
		_rope.position.y = -ROPE_TRAVEL * _bell(0).rotation.x


## Whether a ring is under way.
func is_ringing() -> bool:
	return _ringing


## How many bells hang here.
func bell_count() -> int:
	return _bells.get_child_count()


## Rings [param count] strikes, [param gap] seconds apart (the sundown peal's
## gap by default), the bells taking turns. Emits [signal struck] for each and
## [signal rang] at the end. Does nothing if a ring is already under way.
## With a [param beat], each strike waits for it instead of for the gap: whoever has the rope
## says when they start to haul. The bell swings out with the pull, the rope coming down in
## their hands, and sounds at the end of it, [method swing_out_seconds] later.
func ring(count: int = 1, gap: float = -1.0, beat: Callable = Callable()) -> void:
	if _ringing or count <= 0 or bell_count() == 0:
		return
	_ringing = true
	var step: float = peal_gap if gap < 0.0 else gap
	for i: int in count:
		if beat.is_valid():
			await beat.call()
			# The rope hangs from the first bell, so that one goes with every pull.
			_push(0)
			if i % bell_count() != 0:
				_push(i % bell_count())
			await get_tree().create_timer(swing_out_seconds(), false).timeout
			_sound(i % bell_count())
		else:
			strike(i % bell_count())
		struck.emit(i)
		if not beat.is_valid():
			await get_tree().create_timer(step, false).timeout
	_ringing = false
	if tune != null and gap < 0.0 and count >= tune.notes.size():
		Tune.sound(get_tree(), tune, global_position, CARRIES)
	rang.emit(count)


## Seconds from a bell being pushed to the top of its swing.
func swing_out_seconds() -> float:
	return swing_seconds / 4.0


## Rings the alarm: many quick strikes (for the break, #229).
func ring_alarm() -> void:
	ring(alarm_count, alarm_gap)


## Sets the bells swinging without a sound, for a shot that opens on them
## already moving: the first is at the top of its swing in [param seconds], when
## [method ring] should strike it, and each other one [member peal_gap] later.
func swing_up(seconds: float) -> void:
	var rate: float = TAU / swing_seconds
	for i: int in bell_count():
		var until: float = seconds + peal_gap * float(i)
		_bell(i).rotation.x = _side(i) * deg_to_rad(swing_degrees) * cos(rate * until)
		_speeds[i] = _side(i) * deg_to_rad(swing_degrees) * rate * sin(rate * until)


## Strikes the one bell [param which] (0 for the first), by itself.
func strike(which: int) -> void:
	_push(which)
	_sound(which)


func _bell(index: int) -> Node3D:
	return _bells.get_child(index) as Node3D


func _side(index: int) -> float:
	return 1.0 if index % 2 == 0 else -1.0


func _push(which: int) -> void:
	# Pushed on the way it's going, by just enough to make the swing a full one.
	var way: float = signf(_speeds[which]) if absf(_speeds[which]) > STILL else _side(which)
	var short: float = pow(deg_to_rad(swing_degrees), 2.0) - pow(_bell(which).rotation.x, 2.0)
	_speeds[which] = way * TAU / swing_seconds * sqrt(maxf(short, 0.0))


func _sound(which: int) -> void:
	_voices[which].volume_db = _out_db \
			+ (Indoors.WALLS_DB if Indoors.shut_out(_voices[which]) else 0.0)
	_voices[which].play()
	Commotion.tolled(get_tree(), _bell(which).global_position, CARRIES)
	sounded.emit(which)
