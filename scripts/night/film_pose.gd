extends SkeletonModifier3D
## Plays a recorded shot on a character's bones, over whatever their own
## animation is doing. A modifier's poses last one frame, so taking this node
## away gives the body back exactly as it was. Hair is left to its springs.

const HAIR: String = "HairSprings"

## Where the recording was measured from, in the world.
var home: Transform3D = Transform3D.IDENTITY
## How many seconds into the shot.
var at: float = 0.0
## How much of the shot given to [method blend_with] shows, 0 to 1.
var share: float = 0.0

var _shot: Animation
var _other: Animation
var _turns: Dictionary[int, int] = {}
var _grip: Animation
var _grip_loose: Animation
var _gripped: Dictionary[int, int] = {}
var _hips: int = -1
var _place: int = -1
var _spin: int = -1


## Joins [param rig] after its own modifiers and before its hair.
func join(rig: Skeleton3D) -> void:
	rig.add_child(self)
	var springs: Node = rig.get_node_or_null(HAIR)
	if springs != null:
		rig.move_child(self, springs.get_index())


## Takes up [param shot], reading the tracks that start with [param who].
func cut_to(shot: Animation, who: String) -> void:
	_shot = shot
	_other = null
	_grip = null
	_gripped.clear()
	at = 0.0
	_turns.clear()
	var rig: Skeleton3D = get_skeleton()
	_hips = rig.find_bone("Hips")
	_place = shot.find_track(NodePath(who + ":Hips"), Animation.TYPE_POSITION_3D)
	_spin = shot.find_track(NodePath(who + ":Hips"), Animation.TYPE_ROTATION_3D)
	for bone: int in rig.get_bone_count():
		var path: NodePath = NodePath(who + ":" + rig.get_bone_name(bone))
		var track: int = shot.find_track(path, Animation.TYPE_ROTATION_3D)
		if track >= 0 and bone != _hips:
			_turns[bone] = track
	# A cut isn't a movement: don't let the hair swing from the last shot.
	var springs: SpringBoneSimulator3D = rig.get_node_or_null(HAIR) as SpringBoneSimulator3D
	if springs != null:
		springs.reset()


## Lays [param other] over the shot that's up, by [member share]: the same
## moments, played another way.
func blend_with(other: Animation) -> void:
	_other = other


## Lays the hands of [param grip] over the shot that's up: the bones it has
## tracks for go as it says. [param loose] is the same while nobody hauls,
## given by [member share]; it may be null.
func grip_with(grip: Animation, loose: Animation, who: String) -> void:
	_grip = grip
	_grip_loose = loose
	_gripped.clear()
	var rig: Skeleton3D = get_skeleton()
	for bone: int in rig.get_bone_count():
		var path: NodePath = NodePath(who + ":" + rig.get_bone_name(bone))
		var track: int = grip.find_track(path, Animation.TYPE_ROTATION_3D)
		if track >= 0:
			_gripped[bone] = track


func _process_modification() -> void:
	var rig: Skeleton3D = get_skeleton()
	if rig == null or _shot == null or _hips < 0 or _place < 0:
		return
	for bone: int in _turns:
		rig.set_bone_pose_rotation(bone, _turn(_turns[bone]))
	for bone: int in _gripped:
		rig.set_bone_pose_rotation(bone, _held(_gripped[bone]))
	# The hips are where they stood on the island, wherever the actor's root is.
	var stood: Transform3D = home * Transform3D(Basis(_turn(_spin)), _spot())
	rig.set_bone_global_pose(_hips, rig.global_transform.affine_inverse() * stood)


func _turn(track: int) -> Quaternion:
	var turn: Quaternion = _shot.rotation_track_interpolate(track, at)
	if _other != null and share > 0.0:
		var same: int = _other.find_track(_shot.track_get_path(track), Animation.TYPE_ROTATION_3D)
		if same >= 0:
			turn = turn.slerp(_other.rotation_track_interpolate(same, at), share)
	return turn


func _held(track: int) -> Quaternion:
	var turn: Quaternion = _grip.rotation_track_interpolate(track, at)
	if _grip_loose != null and share > 0.0:
		var same: int = _grip_loose.find_track(_grip.track_get_path(track), Animation.TYPE_ROTATION_3D)
		if same >= 0:
			turn = turn.slerp(_grip_loose.rotation_track_interpolate(same, at), share)
	return turn


func _spot() -> Vector3:
	var spot: Vector3 = _shot.position_track_interpolate(_place, at)
	if _other != null and share > 0.0:
		var same: int = _other.find_track(_shot.track_get_path(_place), Animation.TYPE_POSITION_3D)
		if same >= 0:
			spot = spot.lerp(_other.position_track_interpolate(same, at), share)
	return spot
