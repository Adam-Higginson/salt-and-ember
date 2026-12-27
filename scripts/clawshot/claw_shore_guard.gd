class_name ClawShoreGuard
extends ShoreGuard
## The shore guard for flying about by claw: miss the harbour and you're put on the last dry
## ground you passed over, not back up the hill where you last stood.

## You've gone into the sea at [param at], going [param velocity]. This is where swimming
## takes over: set [member swims] and the guard leaves you there.
signal entered_water(at: Vector3, velocity: Vector3)

## How far down to look for the ground you're passing over, in metres.
const DEPTH: float = 25.0
## The steepest ground worth putting anybody down on: how far up its face must point.
const LEVEL: float = 0.8

## Whether something else looks after the player in the water.
@export var swims: bool = false

var _wet: bool = false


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
