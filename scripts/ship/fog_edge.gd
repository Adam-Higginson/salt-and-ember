@tool
class_name FogEdge
extends Node3D
## Where the fog is too thick to go on. Stands where it starts, its blue arrow
## (-Z) pointing into it. Going in, you slow, and before [member depth] metres
## you're turned back: no wall to bump, and never a step you can't take back.
##
## It holds no opinion about why. [member thickness] says how thick it is now: a
## lantern pushed back is 1, and a well one 0.

## You've pushed as far in as you'll get. Again only once you've come out.
signal turned_back

## How far in you can get, and how far to each side and up and down it goes, in metres.
@export var depth: float = 4.0
@export var half_width: float = 8.0
@export var half_height: float = 4.0
@export_range(0.0, 1.0) var thickness: float = 1.0
## How slowly you wade by the end of it, as a share of your walk.
@export_range(0.05, 1.0) var slowest: float = 0.28
@export var player: Player3D

var _said: bool = false
var _slowing: bool = false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or player == null:
		return
	var into: float = how_far_in(player.global_position)
	if into <= 0.0 or not player.controls_enabled:
		if _slowing:
			_slowing = false
			player.stride_factor = 1.0
		if into <= 0.0:
			_said = false
		return
	var share: float = into / depth
	var away: Vector3 = global_basis.z.normalized()
	var going_in: bool = player.velocity.dot(away) < -0.05
	# Only going in is slow. You can always get out at a walk.
	_slowing = true
	player.stride_factor = lerpf(1.0, slowest, smoothstep(0.0, 0.8, share)) if going_in else 1.0
	if share > 0.75:
		# It leans on you, harder the further you push.
		player.move_and_collide(away * smoothstep(0.75, 1.0, share) * 2.2 * delta)
		if not _said:
			_said = true
			turned_back.emit()


## How many metres into it [param point] is, 0 when it's outside or there's no fog.
func how_far_in(point: Vector3) -> float:
	if thickness < 0.5:
		return 0.0
	var at: Vector3 = to_local(point)
	if absf(at.x) > half_width or absf(at.y) > half_height:
		return 0.0
	return clampf(-at.z, 0.0, depth) if -at.z < depth * 2.0 else 0.0
