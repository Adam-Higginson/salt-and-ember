extends RefCounted
## How the thing in Nell's kitchen spends its time once you are hidden from it.
## It is drawn to warmth: it goes to the three mugs, then it comes for the candle
## if the candle still burns. Your choices change how close it comes. In here it
## never catches you: that is what hiding in time buys (see hunt_clock.gd). Kept
## apart from the staging so the rule can be tested.

enum Step { LISTENING, COMING, TURNED, PASSING, STILL, FOUND, DONE }

## It is somewhere else in the house, and you can only hear it.
const LISTENING_SECONDS: float = 9.0
const COMING_SECONDS: float = 10.0
## How long the candle lasts once the thing has turned towards it.
const TURNED_SECONDS: float = 12.0
## The steps go on past you after the light is out. Putting the candle out must
## never look like the thing that fetches help.
const PASSING_SECONDS: float = 9.0
const STILL_SECONDS: float = 5.5
## It was never gone.
const FOUND_SECONDS: float = 4.8

var step: Step = Step.LISTENING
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


func advance(delta: float) -> void:
	elapsed += delta
	if candle_lit and step >= Step.COMING:
		# It feels the flame from the start, and comes for it in earnest later.
		var early: bool = step == Step.COMING
		var pace: float = 0.35 / COMING_SECONDS if early else 0.65 / TURNED_SECONDS
		frost = minf(0.35 if early else 1.0, frost + pace * delta)
	match step:
		Step.LISTENING:
			_after(LISTENING_SECONDS, Step.COMING)
		Step.COMING:
			_after(COMING_SECONDS, Step.TURNED if candle_lit else Step.PASSING)
		Step.TURNED:
			if not candle_lit:
				_enter(Step.PASSING)
			elif elapsed >= TURNED_SECONDS:
				candle_lit = false
				_enter(Step.PASSING)
		Step.PASSING:
			_after(PASSING_SECONDS, Step.STILL)
		Step.STILL:
			_after(STILL_SECONDS, Step.FOUND)
		Step.FOUND:
			_after(FOUND_SECONDS, Step.DONE)


func _after(seconds: float, next: Step) -> void:
	if elapsed >= seconds:
		_enter(next)


func _enter(next: Step) -> void:
	step = next
	elapsed = 0.0
