class_name Stamina
extends RefCounted
## The breath a player has for sprinting, swimming and wild swings (#1182, #1207), as a full or
## part-full ring. Spend it and it
## comes back after a pause. Spend it all and they are winded: nothing more until it's full.
##
## It knows nothing of what spends it, so anything tiring can share the one ring.

## The last of it went.
signal emptied
## Something was asked for that there isn't the breath for, so whoever draws the ring can say so.
signal refused

## At or below this share of the ring, it's running low.
const LOW: float = 0.25

## How much is left, from 0 to 1.
var left: float = 1.0
## Whether it was all spent and hasn't filled again since.
var is_winded: bool = false

## A meal speeds up filling after the ordinary rest delay.
var meal_recovery: float = 1.0

var _rested: float = 0.0


func is_full() -> bool:
	return left >= 1.0


func is_low() -> bool:
	return left <= LOW


## Uses [param share] of the ring. Does nothing while winded.
func spend(share: float) -> void:
	if not is_winded:
		tire(share)


## Uses [param share] of the ring even while winded: for what can be done on part of a breath.
func tire(share: float) -> void:
	if share <= 0.0:
		return
	_rested = 0.0
	if left <= 0.0:
		return
	left = maxf(0.0, left - share)
	if left <= 0.0:
		is_winded = true
		emptied.emit()


## One big gasp: at least [param share] of the ring at once, and no longer winded.
func gasp(share: float) -> void:
	left = clampf(maxf(left, share), 0.0, 1.0)
	is_winded = false


## Rests for [param delta] seconds: after [param pause] seconds of it the ring fills, taking
## [param refill_seconds] from empty.
func rest(delta: float, pause: float, refill_seconds: float) -> void:
	var before: float = _rested
	_rested += delta
	# Only the part of this step that came after the pause fills it.
	var filling: float = _rested - maxf(before, pause)
	if filling <= 0.0:
		return
	left = minf(1.0, left + filling * meal_recovery / maxf(refill_seconds, 0.001))
	if is_full():
		is_winded = false


## Fills it at once.
func refill() -> void:
	left = 1.0
	is_winded = false
	_rested = 0.0
