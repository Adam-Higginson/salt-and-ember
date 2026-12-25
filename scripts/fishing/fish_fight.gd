class_name FishFight
extends RefCounted
## The rules of the tug of war (#873), with no picture attached. The fish runs to one side.
## Lean against it and it tires; then there's a moment to yank it closer. Enough good yanks
## land it. Yank while it's still running and the hook slips. [FishTug] shows it.

signal changed(state: State)

enum State {
	RUNNING,
	TIRED,
	LANDED,
	LOST,
}

## Good yanks to land it.
const PULLS: int = 3
## How long a run lasts leaned into all the way, and not at all, in seconds.
const LEANING: float = 1.1
const IDLE: float = 3.4
## How long it's tired for, and how much of the next run is spent if you miss that.
const MOMENT: float = 1.3
const SECOND_WIND: float = 0.4
## A yank this soon after it starts to run does nothing, so a quick second press is safe.
const GRACE: float = 0.35
## It always ends: hold on this long and it gets away.
const LONGEST: float = 25.0

## How much of a run's tiring a badly timed yank undoes, when it doesn't lose the catch.
const SLIP: float = 0.35

var state: State = State.RUNNING
var pulls: int = 0
## Good yanks to land this one.
var needed: int = PULLS
## Whether it can't be lost: a yank too soon only lets out some chain, however long it takes.
var forgiving: bool = false
## How worn out this run has left it, 0 to 1.
var tired: float = 0.0
## Which way it's running: 1 to its catcher's right, -1 to their left.
var side: float = 1.0

var _in_state: float = 0.0
var _whole: float = 0.0


func _init(first_side: float = 1.0) -> void:
	side = signf(first_side) if first_side != 0.0 else 1.0


func is_over() -> bool:
	return state in [State.LANDED, State.LOST]


## Moves it on. [param lean] is how hard you're pulling against the way it's running: 1 all
## the way, 0 not at all, -1 giving it its head.
func step(delta: float, lean: float) -> void:
	if is_over():
		return
	_whole += delta
	_in_state += delta
	if _whole > LONGEST and not forgiving:
		_enter(State.LOST)
	elif state == State.TIRED:
		if _in_state > MOMENT:
			tired = SECOND_WIND
			_enter(State.RUNNING)
	elif lean > -0.3:
		tired += delta / lerpf(IDLE, LEANING, clampf(lean, 0.0, 1.0))
		if tired >= 1.0:
			_enter(State.TIRED)


## Heaves on the chain. Returns whether it did anything.
func yank() -> bool:
	if state == State.TIRED:
		pulls += 1
		tired = 0.0
		side = -side
		_enter(State.LANDED if pulls >= needed else State.RUNNING)
		return true
	if state == State.RUNNING and _in_state > GRACE:
		if forgiving:
			tired = maxf(0.0, tired - SLIP)
			return false
		_enter(State.LOST)
		return true
	return false


func _enter(next: State) -> void:
	state = next
	_in_state = 0.0
	changed.emit(next)
