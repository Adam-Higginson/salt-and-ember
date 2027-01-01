class_name ClawShoreGuard
extends ShoreGuard
## The shore guard for flying about by claw: miss the harbour and you're put on the last dry
## ground you passed over, not back up the hill where you last stood. Flying about, you can
## also drop into a slot between buildings with no way out, so the help you get at the
## waterline (#808) comes anywhere: push more than one way, get nowhere, and you're lifted out.

## You've gone into the sea at [param at], going [param velocity]. This is where swimming
## takes over: set [member swims] and the guard leaves you there.
signal entered_water(at: Vector3, velocity: Vector3)

## How far down to look for the ground you're passing over, in metres.
const DEPTH: float = 25.0
## The steepest ground worth putting anybody down on: how far up its face must point.
const LEVEL: float = 0.8

## Boxed in on every side, you can hop about without getting anywhere: this long inside
## [member pit_reach] metres is stuck too, in seconds.
@export var pit_seconds: float = 5.0
@export var pit_reach: float = 3.0

## Whether something else looks after the player in the water.
@export var swims: bool = false

var _wet: bool = false
var _pit_from: Vector3 = Vector3.INF
var _pit_time: float = 0.0


func _physics_process(delta: float) -> void:
	if player == null or terrain == null or not player.is_inside_tree():
		return
	var wet: bool = not is_safe(player.global_position)
	if wet and not _wet:
		entered_water.emit(player.global_position, player.velocity)
	_wet = wet
	if wet and swims:
		return
	if not wet and not player.is_on_floor():
		_mark_dry_ground()
	super._physics_process(delta)


func _mark_dry_ground() -> void:
	var at: Vector3 = player.global_position
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 0.5, at + Vector3.DOWN * DEPTH, HookAim.SOLID, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(look)
	if hit.is_empty():
		return
	var ground: Vector3 = hit["position"]
	var face: Vector3 = hit["normal"]
	if ground.y > deck_height and face.y > LEVEL:
		_last_safe = ground + Vector3.UP * 0.05
		_has_safe = true


func _watch_for_stuck(delta: float) -> void:
	if _helping or not player.controls_enabled:
		return
	var here: Vector3 = player.global_position
	# Hopping on the spot isn't getting anywhere.
	if (here - _stuck_from).slide(Vector3.UP).length() > stuck_reach:
		_stuck_time = 0.0
		_stuck_from = here
		if player.is_on_floor() and here.y > deck_height \
				and (_dry.is_empty() or _dry[-1].distance_to(here) > 3.0):
			_dry.append(here)
			if _dry.size() > 2:
				_dry.remove_at(0)
	if _pit_from.distance_to(here) > pit_reach:
		_pit_from = here
		_pit_time = 0.0
	var push: Vector3 = player.stick_direction().slide(Vector3.UP)
	if push.length() < 0.3 or _dry.is_empty():
		return
	push = push.normalized()
	if _stuck_time == 0.0:
		_first_push = push
		_tried_another = false
	_tried_another = _tried_another or push.dot(_first_push) < 0.3
	_stuck_time += delta
	if _stuck_time >= stuck_seconds and _tried_another:
		_bring_ashore()
		return
	_pit_time += delta
	if _pit_time >= pit_seconds:
		_pit_time = 0.0
		if _is_boxed_in(here):
			_bring_ashore()


# Walls all the way round, close by. A small room indoors is meant to be like that.
func _is_boxed_in(here: Vector3) -> bool:
	if MapInterior.room_at(player.get_tree(), here) != null:
		return false
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var from: Vector3 = here + Vector3.UP
	for i: int in 12:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * pit_reach
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way,
				HookAim.SOLID, [player.get_rid()])).is_empty():
			return false
	return true
