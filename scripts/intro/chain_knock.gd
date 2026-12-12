class_name ChainKnock
extends Node3D
## The one small wrongness of the last evening (#440): the first time you put
## your hand on the chain at the summit, a moment later something far down it
## knocks, once. You hear it come up from below and feel one light tap, the
## hum carries on exactly in time, and the lantern waves it away.
##
## It is not a warning. Nothing is asked of you and there is nothing you could
## have done: keep it small enough to shrug off. Too faint is fine; if it
## makes you stop and look for a puzzle, it's too strong.
##
## It happens once a game: the [constant FLAG] is set as it sounds, so a
## restored save never plays it again. If you take your hand away before then,
## it comes as you turn to go (no earlier than [member earliest]), without the
## tap, so it is never lost.
##
## Tune it here in the Inspector (when, how loud, how hard the tap); the
## lantern's words are [code]chain_knock[/code] in
## [code]home_errand.dlg[/code].
##
## A child of a [SummitChain]. Scene: [code]Sound[/code] (an
## [AudioStreamPlayer3D] with the knock's recording).

## The knock has just sounded.
signal knocked
## A moment after the knock: time for somebody to say something.
signal heard

## Set as the knock sounds, so it happens once.
const FLAG: StringName = &"home_chain_knock"

## Seconds from your hand going on the chain to the knock: as the lantern's
## two lines about the hum finish (they're up about five seconds each).
## Keep it between two of the hum's rumbles, which last from 0 to 0.96 s of
## each 1.6 s throb: a tap during one replaces it, and the hum seems to skip.
@export var delay: float = 9.0
## The soonest it sounds, in seconds, however quickly you walk off.
@export var earliest: float = 2.0
## Seconds from the knock to [signal heard].
@export var answer_delay: float = 0.9
## How loud the knock is, in decibels: further below 0 is quieter.
@export_range(-60.0, 0.0) var volume_db: float = -22.0
## How fast the recording plays: lower is deeper and longer.
@export_range(0.1, 2.0) var pitch: float = 0.45
## How far below your hand the sound starts, in metres.
@export var from_below: float = 5.0
## Seconds the sound takes to come up the chain to your hand.
@export var rise_seconds: float = 0.9
## The controller tap, 0 to 1, on the weak motor. 0 turns it off.
@export_range(0.0, 1.0) var tap_strength: float = 0.15
## How long the tap lasts, in seconds.
@export var tap_seconds: float = 0.1

var _chain: SummitChain = null
# Seconds since the beat started, or -1 while it isn't running.
var _clock: float = -1.0
var _has_knocked: bool = false
# The clock when it sounded: the answer is timed from here.
var _knocked_at: float = 0.0
var _rise: Tween = null

@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_chain = get_parent() as SummitChain
	if _chain != null:
		_chain.touched.connect(_on_touched)


func _physics_process(delta: float) -> void:
	if _clock < 0.0:
		return
	_clock += delta
	if not _has_knocked:
		var held: bool = _chain.is_held()
		if (held and _clock >= delay) or (not held and _clock >= earliest):
			_knock(held)
	if _has_knocked and _clock >= _knocked_at + answer_delay:
		_clock = -1.0
		heard.emit()


## Whether the beat is under way: your hand has been on the chain and the
## knock hasn't been answered yet.
func is_pending() -> bool:
	return _clock >= 0.0


func _on_touched() -> void:
	if Game.dialogue.is_set(FLAG):
		return
	_clock = 0.0
	_has_knocked = false


# [param in_hand]: you're still touching it, so you feel it too.
func _knock(in_hand: bool) -> void:
	_has_knocked = true
	_knocked_at = _clock
	Game.dialogue.set_flag(FLAG)
	_sound.volume_db = volume_db
	_sound.pitch_scale = pitch
	_sound.position = Vector3.DOWN * from_below
	_sound.play()
	if _rise != null:
		_rise.kill()
	_rise = create_tween()
	_rise.tween_property(_sound, ^"position", Vector3.ZERO, rise_seconds)
	if in_hand and tap_strength > 0.0:
		for device: int in Input.get_connected_joypads():
			Input.start_joy_vibration(device, tap_strength, 0.0, tap_seconds)
	knocked.emit()
