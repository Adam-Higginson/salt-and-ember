class_name CrabCycle
extends RefCounted
## A crab's fight, as a state machine: it is always in exactly one
## [enum State], and moves to the next when that state's time runs out.
##
## Engaged, it loops: windup (the tell you read), attack (the hit lands as
## this starts), opening (it's tired: strike now), and round again. For the
## last moment of the windup it's committed: it stops turning, so it lunges
## where it was aiming and a dodge gets out of the way. A parried hit
## staggers it instead, which is a longer opening; a perfect parry, or a
## fillet as it lunges, flips it onto its back, the longest opening of all.
## Strikes while it's open wear its health away, and when it's gone the crab
## dies.
##
## Plain data with no node: [method tick] moves time on, so tests can step it
## exactly. [Crab] owns one and acts it out.

## Emitted when the crab moves to a new state.
signal state_changed(state: State)
## Emitted at the moment its attack lands (as ATTACK starts).
signal attacked
## Emitted once, when the last strike kills it.
signal died

enum State {
	## Not fighting: nobody is near.
	IDLE,
	## Rearing up: the tell before the attack.
	WINDUP,
	## Lunging. The hit landed as this started.
	ATTACK,
	## Worn out after attacking: strikes count.
	OPENING,
	## Knocked back by a parry: strikes count, for longer.
	STAGGERED,
	## Dead. It never fights again.
	DEAD,
	## On its back, legs flailing: strikes count, for longest.
	FLIPPED,
}

## How long it rears up before attacking, in seconds.
var windup_seconds: float = 0.8
## How long, at the end of the windup, it's committed to where it's aiming,
## in seconds.
var commit_seconds: float = 0.2
## How long the lunge lasts before it tires, in seconds.
var attack_seconds: float = 0.25
## How long it stays open after an attack, in seconds.
var opening_seconds: float = 1.2
## How long a parry staggers it, in seconds.
var stagger_seconds: float = 1.5
## How long it lies on its back once flipped, in seconds.
var flip_seconds: float = 3.0
## How much health it has: the damage, from strikes while it's open, that kills it.
var health: int = 80
## The most damage one opening can do, or 0 for no limit. At the limit it breaks
## free, so a long fight is won over many openings and not in one lucky one.
var opening_limit: int = 0
## The same once it is on its back, or 0 for the same as any other: a perfect parry earns more.
var flipped_limit: int = 0
## The most damage it can have taken for now, or 0 for no limit: a fight in
## stages ends each one here, however hard the last blow was.
var hold_at: int = 0
## How many attacks it makes before it tires, one straight after another.
var blows: int = 1
## How long it rears up before each attack after the first, in seconds.
var follow_seconds: float = 0.6

## The state it's in now.
var state: State:
	get:
		return _state

## How much damage strikes have done so far.
var damage_taken: int:
	get:
		return _damage

## How far through the current state it is, from 0 to 1 (0 in states that
## don't end by themselves).
var progress: float:
	get:
		var length: float = _length_of(_state)
		return clampf(_time / length, 0.0, 1.0) if length > 0.0 else 0.0

## Seconds spent in the current state.
var time_in_state: float:
	get:
		return _time

var _state: State = State.IDLE
var _damage: int = 0
## Damage done since it last opened up.
var _this_opening: int = 0
## Which attack of the run it is on, from 0.
var _blow: int = 0
## Seconds spent in the current state.
var _time: float = 0.0


## Starts the fight, from idle: it begins to rear up.
func engage() -> void:
	if _state == State.IDLE:
		_enter(State.WINDUP)


## Stops fighting (the player has gone), keeping the damage it has taken.
func disengage() -> void:
	if _state != State.DEAD and _state != State.IDLE:
		_enter(State.IDLE)


## Forgets the damage it has taken and stops fighting: it's whole again, or
## still carries [param damage]. Does nothing once dead.
func reset(damage: int = 0) -> void:
	if _state == State.DEAD:
		return
	_damage = damage
	_enter(State.IDLE)


## Moves time on by [param delta] seconds, changing state as each runs out.
func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	_time += delta
	# A long tick can run through more than one state.
	var length: float = _length_of(_state)
	while length > 0.0 and _time >= length:
		var left_over: float = _time - length
		_enter(_after(_state))
		_time = left_over
		length = _length_of(_state)


## Whether a strike would count right now.
func is_open() -> bool:
	return _state == State.OPENING or _state == State.STAGGERED or _state == State.FLIPPED


## Whether it's at the end of its windup, committed to lunging where it aims:
## it doesn't turn to follow any more.
func is_committed() -> bool:
	return _state == State.WINDUP and _time >= tell_seconds() - commit_seconds


## How long it rears up before the attack it is on, in seconds.
func tell_seconds() -> float:
	return windup_seconds if _blow == 0 else follow_seconds


## Whether this attack comes straight after another, with no opening between.
func is_following_up() -> bool:
	return _blow > 0


## A knife strike doing [param damage]. Counts only while the crab is open,
## and returns whether it did. Once the damage reaches its [member health], it
## dies.
func take_strike(damage: int = 1) -> bool:
	if not is_open():
		return false
	var dealt: int = maxi(damage, 0)
	var limit: int = flipped_limit if _state == State.FLIPPED and flipped_limit > 0 \
			else opening_limit
	if limit > 0:
		dealt = mini(dealt, limit - _this_opening)
	if hold_at > 0:
		dealt = clampi(hold_at - _damage, 0, dealt)
	_damage += dealt
	_this_opening += dealt
	if _damage >= health:
		_enter(State.DEAD)
		died.emit()
	elif (limit > 0 and _this_opening >= limit) \
			or (hold_at > 0 and _damage >= hold_at):
		_enter(State.IDLE)
	return true


## Its attack was parried: it's knocked back, staggered, or if
## [param perfect], flipped onto its back. Only while attacking. With another
## blow to come only a perfect parry stops it.
func parry(perfect: bool = false) -> void:
	if _state == State.ATTACK and (perfect or _blow + 1 >= blows):
		_enter(State.FLIPPED if perfect else State.STAGGERED)


## Flips it onto its back, if it's lunging: caught mid-attack. Returns
## whether it flipped.
func flip() -> bool:
	if _state != State.ATTACK:
		return false
	_enter(State.FLIPPED)
	return true


## Leaves it open to a strike, as if worn out, until time next moves on.
func tire() -> void:
	if _state != State.DEAD and _state != State.OPENING:
		_enter(State.OPENING)


## Snaps it out of being open: it rears up at once.
func rouse() -> void:
	if _state != State.DEAD:
		_enter(State.WINDUP)


func _enter(next: State) -> void:
	if next != State.ATTACK:
		_blow = _blow + 1 if next == State.WINDUP and _state == State.ATTACK else 0
	_state = next
	_time = 0.0
	_this_opening = 0
	state_changed.emit(next)
	if next == State.ATTACK:
		attacked.emit()


# How long [param of] lasts, in seconds, or 0 if it doesn't end by itself.
func _length_of(of: State) -> float:
	match of:
		State.WINDUP:
			return tell_seconds()
		State.ATTACK:
			return attack_seconds
		State.OPENING:
			return opening_seconds
		State.STAGGERED:
			return stagger_seconds
		State.FLIPPED:
			return flip_seconds
	return 0.0


# The state that follows [param of] when its time runs out.
func _after(of: State) -> State:
	match of:
		State.WINDUP:
			return State.ATTACK
		State.ATTACK:
			return State.WINDUP if _blow + 1 < blows else State.OPENING
	# An opening, a stagger or a flip ends with it rearing up again.
	return State.WINDUP
