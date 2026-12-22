extends SkeletonModifier3D
## Plays a recorded shot on a character's bones, over whatever their own
## animation is doing. A modifier's poses last one frame, so taking this node
## away gives the body back exactly as it was. Hair is left to its springs.

const HAIR: String = "HairSprings"

## Where the recording was measured from, in the world.
var home: Transform3D = Transform3D.IDENTITY
## How many seconds into the shot.
var at: float = 0.0

var _shot: Animation
var _turns: Dictionary[int, int] = {}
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


func _process_modification() -> void:
	var rig: Skeleton3D = get_skeleton()
	if rig == null or _shot == null or _hips < 0 or _place < 0:
		return
	for bone: int in _turns:
		rig.set_bone_pose_rotation(bone, _shot.rotation_track_interpolate(_turns[bone], at))
	# The hips are where they stood on the island, wherever the actor's root is.
	var stood: Transform3D = home * Transform3D(
			Basis(_shot.rotation_track_interpolate(_spin, at)),
			_shot.position_track_interpolate(_place, at))
	rig.set_bone_global_pose(_hips, rig.global_transform.affine_inverse() * stood)
