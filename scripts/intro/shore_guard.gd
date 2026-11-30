class_name ShoreGuard
extends Node
## Keeps the player on the home island (#294): you can wade into the shallows
## but not off into the sea. The island's land has no wall of its own at the
## shore, so after the player has moved each physics tick this checks the
## ground: if you're standing where the land has gone below [member wade_depth]
## under the sea and you aren't up on something (the jetty), you're put back
## where you last stood safely (on the ground, never partway through a fall)
## and stopped.

## The island's land.
@export var terrain: Terrain3D
## The player kept on it.
@export var player: Player3D
## How deep under the sea the land may be where you stand, in metres.
@export var wade_depth: float = 0.5
## Standing higher than this above the sea always counts as safe (the jetty's
## deck is 1.3 m up), so the jetty works over deep water.
@export var deck_height: float = 0.6

var _last_safe: Vector3 = Vector3.ZERO
var _has_safe: bool = false


func _ready() -> void:
	# After the player has moved this tick.
	process_physics_priority = 10


func _physics_process(_delta: float) -> void:
	if player == null or terrain == null or not player.is_inside_tree():
		return
	var here: Vector3 = player.global_position
	if is_safe(here):
		# Only somewhere you're standing: a spot partway through a fall off
		# the jetty would only put you back in the air.
		if player.is_on_floor():
			_last_safe = here
			_has_safe = true
	elif _has_safe:
		player.global_position = _last_safe
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()


## Whether [param spot] is somewhere you may stand: the land there is above
## [member wade_depth] under the sea, or you're high above it.
func is_safe(spot: Vector3) -> bool:
	if spot.y > deck_height:
		return true
	var ground: float = GroundSnap.height_at(terrain, spot.x, spot.z)
	return not is_nan(ground) and ground > -wade_depth
