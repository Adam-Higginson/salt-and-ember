class_name Hearts
extends RefCounted
## The player's health, counted in half-hearts so a hit can cost half a heart
## without fractions: three hearts are six halves. Plain data with no node, so
## the rules can be tested on their own. See Combat in docs/gdd/combat.md.

## Emitted whenever the number of half-hearts changes.
signal changed(halves: int)
## Emitted once when the last half-heart goes.
signal emptied

const HALVES_PER_HEART: int = 2

## How many half-hearts a full bar holds.
var max_halves: int:
	get:
		return _max_halves

## How many half-hearts are left, from 0 to [member max_halves].
var halves: int:
	get:
		return _halves

var _max_halves: int = 0
var _halves: int = 0


func _init(hearts: int = 3) -> void:
	_max_halves = maxi(hearts, 1) * HALVES_PER_HEART
	_halves = _max_halves


## Takes [param amount] half-hearts away, stopping at none. Emits
## [signal emptied] if that was the last of them.
func hurt(amount: int = 1) -> void:
	if amount <= 0 or _halves == 0:
		return
	_halves = maxi(_halves - amount, 0)
	changed.emit(_halves)
	if _halves == 0:
		emptied.emit()


## Gives [param amount] half-hearts back, stopping at a full bar. Nothing for
## someone who is already down.
func heal(amount: int) -> void:
	if amount <= 0 or is_empty() or is_full():
		return
	_halves = mini(_halves + amount, _max_halves)
	changed.emit(_halves)


## Whether there's nothing to heal.
func is_full() -> bool:
	return _halves == _max_halves


## Makes the bar [param hearts] long, if it's shorter. What's added comes full.
func widen(hearts: int) -> void:
	var more: int = hearts * HALVES_PER_HEART - _max_halves
	if more <= 0:
		return
	_max_halves += more
	_halves += more
	changed.emit(_halves)


## Fills every heart again.
func refill() -> void:
	if _halves == _max_halves:
		return
	_halves = _max_halves
	changed.emit(_halves)


## Puts back [param left] half-hearts from a save. Never none: nobody comes back
## to a voyage already beaten.
func restore(left: int) -> void:
	var wanted: int = clampi(left, 1, _max_halves)
	if wanted == _halves:
		return
	_halves = wanted
	changed.emit(_halves)


## Whether the player is down to their last heart (or less of it), but not
## out: the moment to be afraid.
func is_last_heart() -> bool:
	return _halves > 0 and _halves <= HALVES_PER_HEART


## Whether no hearts are left.
func is_empty() -> bool:
	return _halves == 0
