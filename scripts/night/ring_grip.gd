extends Node
## Keeps the ring on Nell's door in their hand for as long as this is in the tree: it
## follows each time their bones are posed, so it is never a frame behind, and hangs again
## as this leaves, whether the pull is over or the scene is freed partway through.

const DoorPull = preload("res://scripts/night/door_pull.gd")

var _ring: Node3D
var _rest: Transform3D
var _skeleton: Skeleton3D
var _time: Callable
var _hook: Vector3


## [param time] is asked for the clip's time at every pose.
func _init(ring: Node3D, skeleton: Skeleton3D, time: Callable) -> void:
	_ring = ring
	_rest = ring.transform
	_skeleton = skeleton
	_time = time


func _enter_tree() -> void:
	if _skeleton != null and _skeleton.find_bone(DoorPull.HAND) >= 0:
		_skeleton.skeleton_updated.connect(_follow)


func _exit_tree() -> void:
	if is_instance_valid(_skeleton) and _skeleton.skeleton_updated.is_connected(_follow):
		_skeleton.skeleton_updated.disconnect(_follow)
	if is_instance_valid(_ring):
		_ring.transform = _rest


func _follow() -> void:
	var t: float = _time.call()
	# Once let go, it falls from where it was: the hand is not chased.
	if t <= DoorPull.LET_GO:
		var frame: Node3D = _ring.get_parent() as Node3D
		_hook = frame.to_local(DoorPull.hook_of(_skeleton))
	DoorPull.turn_ring(_ring, _rest, t, _hook)
