class_name BellTower
extends Node3D
## The island's bell tower (#301): an open timber frame on a stone footing,
## two bells under its roof and, on the beam at head height, a [Find] with the
## carving of a ship among lanterns. A greybox, built of parts so the bells
## can swing and the carving can sit where you can reach it.
##
## It's also where the bells are rung (#297's sundown peal, and the alarm
## at the break, #229): [method ring] and [method ring_alarm].
##
## Scene: [code]Bells[/code] (a [Node3D] per bell, hung from the top beam, each
## swung about its own origin) and [code]Strike[/code] (an
## [AudioStreamPlayer3D]).

## The group the tower is in, so others can find it without a path:
## [code]get_tree().get_first_node_in_group(BellTower.GROUP)[/code].
const GROUP: StringName = &"bell_tower"

## Emitted as each bell is struck: [param index] counts from 0 within the ring.
signal struck(index: int)
## Emitted when a ring has finished: [param count] strikes.
signal rang(count: int)

## How far a struck bell swings, in degrees.
@export var swing_degrees: float = 22.0
## Seconds between strikes of the sundown peal.
@export var peal_gap: float = 2.2
## Seconds between strikes of the alarm.
@export var alarm_gap: float = 0.45
## How many strikes the alarm has.
@export var alarm_count: int = 14

var _ringing: bool = false

@onready var _bells: Node3D = $Bells
@onready var _strike: AudioStreamPlayer3D = $Strike


func _ready() -> void:
	add_to_group(GROUP)


## Whether a ring is under way.
func is_ringing() -> bool:
	return _ringing


## How many bells hang here.
func bell_count() -> int:
	return _bells.get_child_count()


## Rings [param count] strikes, [param gap] seconds apart (the sundown peal's
## gap by default), the bells taking turns. Emits [signal struck] for each and
## [signal rang] at the end. Does nothing if a ring is already under way.
func ring(count: int = 1, gap: float = -1.0) -> void:
	if _ringing or count <= 0 or bell_count() == 0:
		return
	_ringing = true
	var step: float = peal_gap if gap < 0.0 else gap
	for i: int in count:
		_strike_bell(i)
		await get_tree().create_timer(step, false).timeout
	_ringing = false
	rang.emit(count)


## Rings the alarm: many quick strikes (for the break, #229).
func ring_alarm() -> void:
	ring(alarm_count, alarm_gap)


func _strike_bell(index: int) -> void:
	var bell: Node3D = _bells.get_child(index % bell_count()) as Node3D
	var side: float = 1.0 if index % 2 == 0 else -1.0
	var swing: float = deg_to_rad(swing_degrees) * side
	var tween: Tween = create_tween()
	tween.tween_property(bell, "rotation:x", swing, 0.35).set_trans(Tween.TRANS_SINE)
	tween.tween_property(bell, "rotation:x", -swing * 0.5, 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_property(bell, "rotation:x", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	_strike.global_position = bell.global_position
	_strike.pitch_scale = 1.0 - 0.18 * float(index % bell_count())
	_strike.play()
	struck.emit(index)
