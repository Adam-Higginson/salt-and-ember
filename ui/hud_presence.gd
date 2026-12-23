class_name HudPresence
extends RefCounted
## How much of each part of the HUD can be seen (Adam, 23 December 2026). A part
## shows while it's needed and for a little after something wakes it, then fades
## out so the view is clear. [Hud3D] says what is needed and draws the answer.
##
## With "HUD: Always on" in the settings, or high contrast, everything stays.

enum Part { HEARTS, TOOLBAR, COINS }

## How long a part stays once it has changed, and when you ask to see it all.
const LINGER_SECONDS: float = 3.0
const GLANCE_SECONDS: float = 4.0
const RISE_SECONDS: float = 0.12
const FALL_SECONDS: float = 0.6

var _left: Array[float] = []
var _strength: Array[float] = []


func _init() -> void:
	for part: Part in Part.values():
		_left.append(GLANCE_SECONDS)
		_strength.append(1.0)


## Shows [param part] for [param seconds], or longer if it was staying longer.
func wake(part: Part, seconds: float = LINGER_SECONDS) -> void:
	_left[part] = maxf(_left[part], seconds)


## Shows everything for a moment.
func glance() -> void:
	for part: Part in Part.values():
		wake(part, GLANCE_SECONDS)


## Called every frame the HUD can be seen, with the parts [param needed] now.
## [param stays] keeps them all.
func step(needed: Array[Part], stays: bool, delta: float) -> void:
	for part: Part in Part.values():
		step_part(part, stays or needed.has(part), delta)


## The same for [param part] alone, for when the others are put away.
func step_part(part: Part, needed: bool, delta: float) -> void:
	if needed or not GameSettings.fades_hud():
		wake(part)
	else:
		_left[part] = maxf(0.0, _left[part] - delta)
	if _left[part] > 0.0:
		_strength[part] = move_toward(_strength[part], 1.0, delta / RISE_SECONDS)
	else:
		_strength[part] = move_toward(_strength[part], 0.0, delta / FALL_SECONDS)


## Shows [param part] at once, for when the game is about to stop.
func show_now(part: Part) -> void:
	_strength[part] = 1.0


## How plain [param part] is to see, from 0 (gone) to 1.
func strength(part: Part) -> float:
	return _strength[part]
