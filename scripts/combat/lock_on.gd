class_name LockOn
extends Node
## Lock-on: press the button and the thing worth fighting nearest to where you
## look becomes the [member target]; press again to let go. The player then
## faces it (so walking sideways circles it), the camera keeps both in view and
## a [LockArrow] hangs over it. A flick of the camera stick or the mouse goes to
## the next one that way. With nothing in reach, the button swings the camera
## round behind the player instead.
##
## A child of the [Player3D]. Any [Node3D] in the [constant GROUP] group can be
## locked on to, and leaves the group when it's no longer worth it. It may also
## have either of these, and works without them:
## [codeblock]
## func lock_point() -> Vector3       # where the arrow hangs, in the world
## func lock_sign() -> LockOn.Sign    # what to do about it right now
## [/codeblock]

## Emitted when the target changes (null when lock-on lets go).
signal target_changed(target: Node3D)

enum Mode {
	## Locked on while the button is held.
	HOLD,
	## Press to lock on, press again to let go.
	TOGGLE,
}

## What the arrow says about a target.
enum Sign {
	## Nothing to act on: watch it.
	WATCH,
	## A blow is coming that a pan is no answer to: get out of its way.
	DODGE,
	## The same, and it lands all round: back right off.
	CLEAR,
	## Strikes count now.
	STRIKE,
}

## How far above a target's origin the arrow hangs when it doesn't say.
const DEFAULT_HEIGHT: float = 1.5
## How far the mouse goes sideways, in pixels within [constant FLICK_SECONDS], to
## change target, and how far over the stick must be.
const FLICK_PIXELS: float = 130.0
const FLICK_SECONDS: float = 0.16
const FLICK_STICK: float = 0.75
## How many metres nearer something behind your view must be to win over
## something straight ahead.
const BEHIND_COST: float = 3.0

## Nodes in this group can be locked on to.
const GROUP: StringName = &"lock_on_target"

## Whether the button is toggled or held. (A settings menu can offer both
## later, as OoT did.)
@export var mode: Mode = Mode.TOGGLE
## How near something must be to lock on to it, in metres.
@export var reach: float = 9.0
## How far the target can get before lock-on lets go, in metres.
@export var release_distance: float = 12.0

## What's locked on to now, or null.
var target: Node3D:
	get:
		return _target

var _target: Node3D = null
## Whether the player means to be locked on, though a cutscene or a defeat has
## let go for them.
var _wanted: bool = false
var _arrow: LockArrow = LockArrow.new()
var _flick: float = 0.0
var _flick_left: float = 0.0
var _stick_ready: bool = true

@onready var _player: Player3D = get_parent() as Player3D


# Attached at once, not when ready: a player that never joins a scene would leave
# its arrow behind.
func _init() -> void:
	add_child(_arrow)


func _physics_process(delta: float) -> void:
	if _target != null and not _can_keep(_target):
		var fell: bool = _player.controls_enabled and not (is_instance_valid(_target)
				and _target.is_in_group(GROUP))
		var next: bool = fell and _wanted
		if _player.controls_enabled:
			_wanted = false
		release()
		# Beaten: on to the next, if there's more than one.
		if next:
			focus(_best())
	_flick_left -= delta
	if _flick_left <= 0.0:
		_flick = 0.0
	var stick: float = Input.get_axis(&"camera_left", &"camera_right")
	if absf(stick) < 0.35:
		_stick_ready = true
	elif absf(stick) > FLICK_STICK and _stick_ready:
		_stick_ready = false
		switch(signf(stick))


func _unhandled_input(event: InputEvent) -> void:
	if PadPress.pressed(event, &"lock_on"):
		get_viewport().set_input_as_handled()
		press()
	elif PadPress.released(event, &"lock_on"):
		let_go()
	elif event is InputEventMouseMotion and _target != null \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _flick_left <= 0.0:
			_flick_left = FLICK_SECONDS
		_flick += (event as InputEventMouseMotion).relative.x
		if absf(_flick) > FLICK_PIXELS:
			switch(signf(_flick))
			_flick = 0.0
			_flick_left = FLICK_SECONDS * 2.0


## The button going down: locks on to the best target in reach (see
## [method best]), or with none, turns the camera to look the way the player faces. In toggle mode a
## second press lets go.
func press() -> void:
	if not _player.controls_enabled:
		return
	if _target != null:
		if mode == Mode.TOGGLE:
			_wanted = false
			release()
		return
	var found: Node3D = _best()
	_wanted = found != null
	if found == null:
		_player.camera_rig.look_along(_player.facing)
		return
	_set_target(found)


## The button coming up: in hold mode, lets go of the target.
func let_go() -> void:
	if mode == Mode.HOLD:
		stop()


## Lets go for good, until the player asks again: they've begun to do something else that
## needs the camera, such as aiming the chain launchers.
func stop() -> void:
	_wanted = false
	release()


## Locks on again after something let go for the player, if they still mean to
## be: they never pressed to let go, or are still holding the button.
func resume() -> void:
	if _target == null and _wanted and _player.controls_enabled:
		_set_target(_best())


## Locks on to [param what] without a press: something the player was locked on
## to has come back. Nothing for null, or if they hold to lock and aren't.
func focus(what: Node3D) -> void:
	if what == null or not _player.controls_enabled \
			or (mode == Mode.HOLD and not Input.is_action_pressed(&"lock_on")):
		return
	_wanted = true
	_set_target(what)


## Goes to the nearest other target on one side of this one, as seen from the
## player: left for a [param side] below nothing, right for above.
func switch(side: float) -> void:
	if _target == null:
		return
	var from: Vector3 = _player.global_position
	var ahead: Vector2 = _flat(_target.global_position - from)
	var found: Node3D = null
	var least: float = PI
	for candidate: Node3D in _candidates():
		if candidate == _target or flat_distance(from, candidate.global_position) > reach:
			continue
		var turn: float = ahead.angle_to(_flat(candidate.global_position - from)) * side
		if turn > 0.0 and turn < least:
			least = turn
			found = candidate
	if found != null:
		_set_target(found)


## Lets go of the target, if there is one.
func release() -> void:
	_set_target(null)


## The nearest of [param candidates] within [param max_distance] metres of
## [param from], measured flat along the ground, or null if none is.
static func nearest(from: Vector3, candidates: Array[Node3D], max_distance: float) -> Node3D:
	var best: Node3D = null
	var best_distance: float = max_distance
	for candidate: Node3D in candidates:
		var distance: float = flat_distance(from, candidate.global_position)
		if distance <= best_distance:
			best = candidate
			best_distance = distance
	return best


## The one of [param candidates] to lock on to from [param from], looking along
## [param looking]: the nearest, but one behind you has to be a good deal nearer.
static func best(from: Vector3, looking: Vector3, candidates: Array[Node3D],
		max_distance: float) -> Node3D:
	var found: Node3D = null
	var least: float = INF
	for candidate: Node3D in candidates:
		var distance: float = flat_distance(from, candidate.global_position)
		if distance > max_distance:
			continue
		var turn: float = absf(_flat(looking).angle_to(_flat(candidate.global_position - from)))
		var cost: float = distance + BEHIND_COST * turn / PI
		if cost < least:
			least = cost
			found = candidate
	return found


## Where the arrow over [param what] hangs.
static func point_of(what: Node3D) -> Vector3:
	if what.has_method(&"lock_point"):
		var point: Vector3 = what.call(&"lock_point")
		return point
	return what.global_position + Vector3.UP * DEFAULT_HEIGHT


## What [param what] says to do about it now.
static func sign_of(what: Node3D) -> Sign:
	if what.has_method(&"lock_sign"):
		var said: Sign = what.call(&"lock_sign")
		return said
	return Sign.WATCH


## The distance between two points ignoring height, in metres.
static func flat_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(to.x - from.x, to.z - from.z).length()


func _set_target(value: Node3D) -> void:
	if value == _target:
		return
	_target = value
	_player.lock_target = value
	_player.camera_rig.look_target = value
	_arrow.over = value
	target_changed.emit(value)


func _best() -> Node3D:
	return best(_player.global_position, -_player.camera_rig.camera.global_basis.z,
			_candidates(), reach)


static func _flat(way: Vector3) -> Vector2:
	return Vector2(way.x, way.z)


# Everything in the scene that can be locked on to.
func _candidates() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var candidate: Node3D = node as Node3D
		if candidate != null and candidate.is_visible_in_tree():
			found.append(candidate)
	return found


# Whether lock-on can stay on [param what]: it still exists, can still be
# locked on to, is near enough, and the player is free to act.
func _can_keep(what: Node3D) -> bool:
	if not is_instance_valid(what) or not what.is_in_group(GROUP) \
			or not what.is_visible_in_tree():
		return false
	if not _player.controls_enabled:
		return false
	return flat_distance(_player.global_position, what.global_position) <= release_distance
