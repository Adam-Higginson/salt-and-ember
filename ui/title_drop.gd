class_name TitleDrop
extends CanvasLayer
## The game's title, dropped over the picture once (#231): SALT AND EMBER,
## there all at once, white-hot for a moment as if the lightning were still
## on it, then settling to a pale gold, held, and fading away. The game
## opens quietly, so this is the real title: it comes just after the
## lightning has shown her carved name on the stern of the ship that has
## found you, over her looming above you.
##
## Display only: a script says when, with [code]@title_drop[/code] (see
## [TitleDropCues]). It shows once; asked again, it does nothing.

## Emitted the moment the title appears.
signal dropped
## Emitted when it has gone again (faded, or cleared at once).
signal gone

## The colour the letters flash in, and the colour they settle to.
@export var flash_color: Color = Color(1.6, 1.6, 1.75, 1.0)
@export var settled_color: Color = Color(0.95, 0.88, 0.7, 1.0)
## How long the white of the flash takes to settle, in seconds.
@export var settle_seconds: float = 1.4
## How much bigger the letters start, settling to their size as the flash
## dies (1 is no change).
@export var start_scale: float = 1.06

## Whether the title has been dropped (it only ever is once).
var has_dropped: bool:
	get:
		return _dropped

## Whether it's on screen now.
var is_showing: bool:
	get:
		return visible and _letters.modulate.a > 0.001

var _dropped: bool = false
var _tween: Tween = null

@onready var _letters: Control = $Letters


func _ready() -> void:
	_letters.modulate.a = 0.0
	hide()


## Drops the title: there at once, held for [param hold_seconds], then faded
## over [param fade_seconds]. Waits until it's gone. Returns false, doing
## nothing, if it has dropped before.
func drop(hold_seconds: float, fade_seconds: float) -> bool:
	if _dropped:
		return false
	_dropped = true
	show()
	_letters.pivot_offset = _letters.size * 0.5
	_letters.scale = Vector2.ONE * start_scale
	_letters.modulate = flash_color
	dropped.emit()
	# All at once: the white settles, the letters ease to their size over the
	# whole time, and after the hold they fade. On physics ticks, like the
	# cutscene's waits, so it's the same length on any machine.
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_parallel()
	_tween.tween_property(_letters, "modulate", settled_color,
			minf(settle_seconds, hold_seconds)).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_OUT)
	_tween.tween_property(_letters, "scale", Vector2.ONE, hold_seconds + fade_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_letters, "modulate:a", 0.0, fade_seconds).set_delay(hold_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.finished.connect(_put_away)
	await gone
	return true


## Takes it off the screen at once (a skipped cutscene). It still counts as
## dropped if it was.
func clear() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	if visible:
		_put_away()


func _put_away() -> void:
	_tween = null
	_letters.modulate.a = 0.0
	hide()
	gone.emit()
