extends Node
## Clem comes too (#771). On a known path Clem runs a few steps ahead, in
## sight. Anywhere else they keep behind the player, on ground already walked.
## They hang back from a fight.

## How far the player gets before she sets off, and how near she comes.
const FAR: float = 3.0
const NEAR: float = 1.7
## How far apart the marks she follows are.
const STRIDE: float = 0.8
## Too far to catch up on foot: she is brought back out of sight.
const LOST: float = 16.0
## How far ahead Clem runs on a known path, and how far to one side of it.
const AHEAD: float = 3.4
const BESIDE: float = 0.55
## How far from the path the player can stray before Clem falls in behind.
const ASTRAY: float = 2.6

var _player: Player3D
var _twin: Crewmate
var _walker: GroundWalker
var _animator: CrewAnimator
var _trail: PackedVector3Array = PackedVector3Array()
var _again: float = 0.0
var _leading: bool = false
var _hiding: bool = false


func setup(player: Player3D, twin: Crewmate) -> void:
	_player = player
	_twin = twin
	_walker = twin.get_node(^"Walker") as GroundWalker
	_animator = twin.get_node(^"Animator") as CrewAnimator


## Brings Clem to the player's side, standing still and ready to walk.
func join() -> void:
	halt()
	_twin.set_present(true)
	_twin.directed = true
	# Her marks are where the player stood, so she keeps to bridges and boards
	# instead of the ground (or the seabed) below them.
	_walker.follow_ground = false
	_walker.personal_space = 0.0
	(_twin.get_node(^"Reach") as Interactable3D).enabled = false
	_trail.clear()
	# On a narrow path she must never be the thing in the way.
	_player.add_collision_exception_with(_twin)


## Stands Clem at the player's side and a little ahead, in sight, for a
## checkpoint. [param facing] is the way the player looks.
func appear(facing: Vector3) -> void:
	join()
	var ahead: Vector3 = Vector3(facing.x, 0.0, facing.z).normalized()
	var spot: Vector3 = _player.global_position + ahead * 0.9 - ahead.cross(Vector3.UP) * 1.1
	# A ray finds the quay's boards as well as the ground.
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			spot + Vector3.UP * 1.2, spot + Vector3.DOWN * 1.2)
	ray.exclude = [_player.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		spot = hit["position"]
	_twin.global_position = spot
	_twin.reset_physics_interpolation()
	_twin.face_towards(_player.global_position)


## Call each tick the player is free. [param fighting] keeps her out of it.
## [param way] is the path they are on, if there is one, and she goes no further
## along it than [param until] metres.
func step(delta: float, fighting: bool, way: Curve3D = null, until: float = INF) -> void:
	var here: Vector3 = _player.global_position
	if _player.is_on_floor() and (_trail.is_empty() or _trail[-1].distance_to(here) > STRIDE):
		_trail.append(here)
	var apart: float = _twin.global_position.distance_to(here)
	if fighting:
		if not _hiding or not _walker.is_walking:
			_stop_hiding()
			wait_here()
		return
	_stop_hiding()
	if apart > LOST and _trail.size() > 4:
		_twin.global_position = _trail[-4]
		_twin.reset_physics_interpolation()
		_trail = _trail.slice(-3)
		return
	_again -= delta
	if way != null and way.point_count > 1 and _lead(way, until):
		return
	if _leading:
		_leading = false
		_walker.follow_ground = false
		wait_here()
	if apart < NEAR:
		wait_here()
	elif apart > FAR and _again <= 0.0 and _trail.size() > 1:
		_again = 0.5
		# Drop what she has already passed, then follow the rest.
		var nearest: int = 0
		for i: int in _trail.size():
			if _trail[i].distance_to(_twin.global_position) \
					< _trail[nearest].distance_to(_twin.global_position):
				nearest = i
		_trail = _trail.slice(nearest)
		_walker.speed = clampf(apart * 1.3, 2.7, 5.6)
		if _trail.size() > 1:
			_walker.walk_via(_trail.slice(1))
			_animator.direct(&"Jog_Fwd", &"loop")


# Runs on ahead along the path. Returns false when following is better: the
# player has left the path, or she has gone as far as she should.
func _lead(way: Curve3D, until: float) -> bool:
	var here: Vector3 = _player.global_position
	var along: float = way.get_closest_offset(here)
	var off: Vector3 = way.sample_baked(along) - here
	var hers: float = way.get_closest_offset(_twin.global_position)
	if Vector2(off.x, off.z).length() > ASTRAY or absf(hers - along) > LOST:
		return false
	var goal: float = minf(along + AHEAD, minf(until, way.get_baked_length()))
	if goal < along:
		return false
	if hers > along + AHEAD * 1.7 or goal - hers < 0.6:
		wait_here()
		return true
	if _again > 0.0:
		return true
	_again = 0.3
	_leading = true
	_walker.follow_ground = true
	var points: PackedVector3Array = PackedVector3Array()
	var step_on: float = hers + 0.8
	# Past the goal, so she doesn't stop and start at every stride.
	var far: float = minf(goal + 2.0, minf(until, way.get_baked_length()))
	while step_on < far:
		var spot: Vector3 = way.sample_baked(step_on)
		var on: Vector3 = way.sample_baked(minf(step_on + 0.4, way.get_baked_length())) - spot
		points.append(spot + Vector3(-on.z, 0.0, on.x).normalized() * BESIDE)
		step_on += 0.8
	if points.is_empty():
		return true
	_walker.speed = clampf(4.4 + (goal - hers) * 0.6, 2.7, 6.4)
	_walker.walk_via(points)
	_animator.direct(&"Jog_Fwd", &"loop")
	return true


## Call each tick to have Clem run along [param way] to the end of it, and wait there
## for the player. Stopped partway, she sets off again from where she is.
func run_out(way: PackedVector3Array) -> void:
	var end: Vector3 = way[way.size() - 1]
	if LockOn.flat_distance(_twin.global_position, end) < 0.4:
		if _animator.is_directed() or _walker.is_walking:
			wait_here()
		return
	if _walker.is_walking and _leading:
		return
	halt()
	# The way runs out to sea, so whatever lies behind her is past.
	var ahead: PackedVector3Array = PackedVector3Array()
	for point: Vector3 in way:
		if point.z < _twin.global_position.z - 0.3:
			ahead.append(point)
	if ahead.is_empty():
		ahead.append(end)
	_leading = true
	_walker.follow_ground = false
	_walker.speed = 4.4
	_walker.walk_via(ahead)
	_animator.direct(&"Jog_Fwd", &"loop")


## Runs to [param spot], out of the way of a fight.
func hide_at(spot: Vector3) -> void:
	halt()
	_hiding = true
	_walker.follow_ground = true
	_walker.speed = 5.2
	_walker.walk_via(PackedVector3Array([spot]))
	_animator.direct(&"Jog_Fwd", &"loop")


func _stop_hiding() -> void:
	if _hiding:
		_hiding = false
		_walker.follow_ground = false
		halt()


## Stops where she is, watching the player.
func wait_here() -> void:
	halt()
	_twin.face_towards(_player.global_position)


## Stops the running, and the look of running. A scene that takes the controls must call this:
## nothing else will.
func halt() -> void:
	_leading = false
	_again = 0.0
	if _walker.is_walking:
		_walker.stop()
	if _animator.is_directed():
		_animator.release_pose()
