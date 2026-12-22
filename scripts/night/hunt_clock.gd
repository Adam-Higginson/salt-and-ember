extends RefCounted
## How long you have to hide in Nell's house (#834). It stands in the doorway for
## a moment, then it comes, by the way you went, slowly at first and then not. It
## catches whoever it reaches, and nobody who is hidden. Kept apart from the
## staging so the rule can be tested.

## How long it only stands there.
const STANDS: float = 4.0
## What its lurching pace is multiplied by as it sets off, and how much is added
## every second. It never stops quickening, so nobody can run rings round it.
const SETS_OFF: float = 0.8
const QUICKENS: float = 0.2
## How near it has to be.
const REACH: float = 1.05

var elapsed: float = 0.0
var hidden: bool = false
var caught: bool = false


## [param gap] is how far it is from the player, in metres.
func advance(delta: float, gap: float) -> void:
	if hidden or caught:
		return
	elapsed += delta
	caught = elapsed > STANDS and gap < REACH


## What to multiply its pace by now: nothing while it stands in the doorway.
func haste() -> float:
	if elapsed <= STANDS:
		return 0.0
	return SETS_OFF + QUICKENS * (elapsed - STANDS)


## Out of its sight. False when it is too late.
func hide() -> bool:
	hidden = hidden or not caught
	return hidden
