extends "res://scripts/combat/rockclaw.gd"
## One of the two Rockclaws in front of the first shutter. They fight as he does on the
## beach, but take turns: while one swings or is stuck, the other keeps its distance.

const ShutterGuard = preload("res://scripts/great_mooring/shutter_guard.gd")
## How far off it waits for its turn, and how near the two may stand, in metres.
const WAITS_AT: float = 3.9
const ELBOW_ROOM: float = 2.3
## How far round from the other it waits, in radians.
const WAITS_ASIDE: float = 0.85
## It never leaves the open floor for the narrow foot of the stair, west of this.
const EDGE: float = -7.6
## Steps on the stair above are nothing to do with it.
const HEARS_UP: float = 2.0

## The ones still standing, this one among them. [code]falls.gd[/code] keeps it.
var fellows: Array[ShutterGuard] = []


func can_hear(at: Vector3, metres: float) -> bool:
	return at.y - global_position.y < HEARS_UP and super(at, metres)


## It has been told: whoever is there, it goes for them.
func rouse() -> void:
	if is_dead() or mood == Mood.FIGHTING:
		return
	var foe: Duellist = _find_duellist()
	if foe != null:
		_heed = foe.position()
	_start_fight()


## Once it is after them it doesn't lose them by turning its back. The stair is out of its reach.
func sees(who: Player3D) -> bool:
	if mood != Mood.FIGHTING:
		return super(who)
	return absf(who.global_position.y - global_position.y) < LOOKS_UP and _clear_path(who, false)


func _fight(delta: float) -> void:
	super(delta)
	if global_position.x < EDGE:
		velocity.x = maxf(velocity.x, 0.0)


# Nobody sneaks past these two, so there is nothing to tell.
func _show_dial() -> void:
	_dial.hide()


# No meat: the dungeon's save doesn't hold the bag, so quitting would lose it.
func _on_died() -> void:
	remove_from_group(GROUP)
	_shape.set_deferred(&"disabled", true)
	_skid = Vector3.ZERO
	died.emit()


func _on_duellist_defeated() -> void:
	if not is_dead():
		super()


func _approach(delta: float, distance: float, seen: bool) -> void:
	if seen and cycle.state == CrabCycle.State.IDLE and _is_anothers_turn():
		_bide(delta, distance)
	else:
		super(delta, distance, seen)
	if cycle.state != CrabCycle.State.IDLE:
		return
	for other: ShutterGuard in fellows:
		if other == self:
			continue
		var apart: Vector3 = -_flat(other.global_position)
		if apart.length() < ELBOW_ROOM and apart.length() > 0.01:
			velocity += apart.normalized() * 1.4


func _is_anothers_turn() -> bool:
	for other: ShutterGuard in fellows:
		if other != self and other.cycle.state != CrabCycle.State.IDLE:
			return true
	return false


# Beside the one whose turn it is, seen from where they stand, so that both stay in the
# picture and neither comes up behind the camera.
func _bide(delta: float, _distance: float) -> void:
	_circle = 0.3
	_turn_to(_heed, delta)
	var lead: Vector3 = Vector3.ZERO
	for other: ShutterGuard in fellows:
		if other != self and other.cycle.state != CrabCycle.State.IDLE:
			lead = (other.global_position - _heed).slide(Vector3.UP).normalized()
	var mine: Vector3 = (global_position - _heed).slide(Vector3.UP)
	var aside: float = signf(lead.cross(mine).y) * WAITS_ASIDE
	var way: Vector3 = _flat(_heed + lead.rotated(Vector3.UP, aside) * WAITS_AT)
	if way.length() < 0.35:
		return
	var step: Vector3 = way.normalized() * 1.7
	velocity.x = step.x
	velocity.z = step.z
