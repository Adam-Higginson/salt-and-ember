extends RefCounted
## How long you have to hide in Nell's house once the door is open (#834).
## Nothing shows itself. When the time is up it has you, unless you are hidden.
## Kept apart from the staging so the rule can be tested.

## Long enough to get lost once on the way to any of the hiding places.
const SECONDS: float = 20.0

var elapsed: float = 0.0
var hidden: bool = false
var caught: bool = false


func advance(delta: float) -> void:
	if hidden or caught:
		return
	elapsed += delta
	caught = elapsed >= SECONDS


## How close it has come, from 0 as the door opens to 1 when it has you.
func nearness() -> float:
	return clampf(elapsed / SECONDS, 0.0, 1.0)


## Out of its sight. False when it is too late.
func hide() -> bool:
	hidden = hidden or not caught
	return hidden
