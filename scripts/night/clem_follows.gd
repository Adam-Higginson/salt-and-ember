extends Node
## Clem comes too (#771). After the shrine she keeps close behind the player,
## on ground they have already walked, and hangs back from a fight.

## How far the player gets before she sets off, and how near she comes.
const FAR: float = 3.0
const NEAR: float = 1.7
## How far apart the marks she follows are.
const STRIDE: float = 0.8
## Too far to catch up on foot: she is brought back out of sight.
const LOST: float = 16.0

var _player: Player3D
var _twin: Crewmate
var _walker: GroundWalker
var _animator: CrewAnimator
var _trail: PackedVector3Array = PackedVector3Array()
var _again: float = 0.0


func setup(player: Player3D, twin: Crewmate) -> void:
	_player = player
	_twin = twin
	_walker = twin.get_node(^"Walker") as GroundWalker
	_animator = twin.get_node(^"Animator") as CrewAnimator


## Brings her to the player's side, ready to walk.
func join() -> void:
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


## Stands her just behind the player, for a checkpoint.
func appear() -> void:
	join()
	_twin.global_position = _player.global_position + _player.camera_rig.global_basis.z * NEAR
	_twin.reset_physics_interpolation()
	_twin.face_towards(_player.global_position)


## Call each tick the player is free. [param fighting] keeps her out of it.
func step(delta: float, fighting: bool) -> void:
	var here: Vector3 = _player.global_position
	if _player.is_on_floor() and (_trail.is_empty() or _trail[-1].distance_to(here) > STRIDE):
		_trail.append(here)
	var apart: float = _twin.global_position.distance_to(here)
	if fighting:
		wait_here()
		return
	if apart > LOST and _trail.size() > 4:
		_twin.global_position = _trail[-4]
		_twin.reset_physics_interpolation()
		_trail = _trail.slice(-3)
		return
	_again -= delta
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


## Stops where she is, watching the player.
func wait_here() -> void:
	if _walker.is_walking:
		_walker.stop()
		_animator.release_pose()
	elif _animator.is_directed():
		_animator.release_pose()
	_twin.face_towards(_player.global_position)
