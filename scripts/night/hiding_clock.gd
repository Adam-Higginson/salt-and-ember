extends RefCounted
## How the thing in Nell's kitchen spends its time while you hide from it. It
## is drawn to warmth: it goes to the three mugs, then to the candle if the
## candle still burns. Your choices change how close it comes, never whether
## you get out. Kept apart from the staging so the rule can be tested.

enum Step { COMING, MUGS, TURNED, PASSING, STILL, BOARD, DONE }

const MUGS: int = 3
const COMING_SECONDS: float = 7.5
const MUG_SECONDS: float = 6.5
## How long the candle lasts once the thing has turned towards it.
const TURNED_SECONDS: float = 14.0
## The steps go on past you after the light is out. Putting the candle out must
## never look like the thing that fetches help.
const PASSING_SECONDS: float = 12.0
const STILL_SECONDS: float = 5.5
const BOARD_SECONDS: float = 3.2

var step: Step = Step.COMING
## Seconds spent in this step.
var elapsed: float = 0.0
var candle_lit: bool = true
## Whether the player put the candle out themselves.
var pinched: bool = false
## How far the frost has come across the floor to you, from 0 to 1.
var frost: float = 0.0


## Puts the candle out by hand. False when it is out already.
func pinch() -> bool:
	if not candle_lit or step == Step.DONE:
		return false
	candle_lit = false
	pinched = true
	return true


## How cold a mug is, from steaming (0) to frozen (1).
func cold(mug: int) -> float:
	if step == Step.COMING:
		return 0.0
	if step != Step.MUGS:
		return 1.0
	return clampf(elapsed / MUG_SECONDS - mug, 0.0, 1.0)


## Which mug it is leaning over, or -1.
func mug_now() -> int:
	return mini(int(elapsed / MUG_SECONDS), MUGS - 1) if step == Step.MUGS else -1


func advance(delta: float) -> void:
	elapsed += delta
	if candle_lit and step >= Step.MUGS:
		# It feels the flame from the start, and comes for it in earnest later.
		var full: float = 0.35 if step == Step.MUGS else 1.0
		var pace: float = 0.35 / (MUG_SECONDS * MUGS) if step == Step.MUGS \
				else 0.65 / TURNED_SECONDS
		frost = minf(full, frost + pace * delta)
	match step:
		Step.COMING:
			_after(COMING_SECONDS, Step.MUGS)
		Step.MUGS:
			_after(MUG_SECONDS * MUGS, Step.TURNED if candle_lit else Step.PASSING)
		Step.TURNED:
			if not candle_lit:
				_enter(Step.PASSING)
			elif elapsed >= TURNED_SECONDS:
				candle_lit = false
				_enter(Step.PASSING)
		Step.PASSING:
			_after(PASSING_SECONDS, Step.STILL)
		Step.STILL:
			_after(STILL_SECONDS, Step.BOARD)
		Step.BOARD:
			_after(BOARD_SECONDS, Step.DONE)


func _after(seconds: float, next: Step) -> void:
	if elapsed >= seconds:
		_enter(next)


func _enter(next: Step) -> void:
	step = next
	elapsed = 0.0
