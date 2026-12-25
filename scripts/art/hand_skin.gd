class_name HandSkin
extends RefCounted
## The skin of a character's hands, for `tools/anim/motion.py` (#1006) to bend as the game
## does. A finger's joints can each be within a person's range while its skin is torn or its
## tip is inside the palm, and only the skin says so.

## A corner of the skin is the hand's when at least this much of it follows the hand's bones.
const MINE: float = 0.7


## For each side: its bones (name, parent, where each sits on its parent and its turn at rest),
## the corners of its skin at rest, up to eight bones and weights for each, the triangles, and
## how each bone holds the skin (twelve numbers: three rows of a matrix).
static func of(rig: Skeleton3D) -> Dictionary:
	var out: Dictionary = {}
	for side: String in ["Left", "Right"]:
		var hand: int = rig.find_bone(side + "Hand")
		if hand < 0:
			continue
		var bones: Array[int] = [hand]
		# Godot keeps a parent before its children.
		for bone: int in rig.get_bone_count():
			if bones.has(rig.get_bone_parent(bone)):
				bones.append(bone)
		var said: Array[Dictionary] = []
		for bone: int in bones:
			var at: Vector3 = rig.get_bone_pose_position(bone)
			var turn: Quaternion = rig.get_bone_rest(bone).basis.get_rotation_quaternion()
			said.append({"name": rig.get_bone_name(bone), "parent": bones.find(rig.get_bone_parent(bone)),
					"at": [at.x, at.y, at.z], "rest": [turn.x, turn.y, turn.z, turn.w]})
		var skins: Array[Dictionary] = []
		for found: Node in rig.find_children("*", "MeshInstance3D", true, false):
			_skins_of(found as MeshInstance3D, rig, bones, skins)
		out[side] = {"bones": said, "skins": skins, "size": rig.global_basis.get_scale().x}
	return out


static func _skins_of(body: MeshInstance3D, rig: Skeleton3D, bones: Array[int],
		skins: Array[Dictionary]) -> void:
	if body.skin == null or body.mesh == null or not body.visible:
		return
	# Which of the hand's bones each of the skin's holds is, or -1.
	var mine: PackedInt32Array = PackedInt32Array()
	var holds: Array[PackedFloat32Array] = []
	for bind: int in body.skin.get_bind_count():
		var bone: int = body.skin.get_bind_bone(bind)
		if bone < 0:
			bone = rig.find_bone(body.skin.get_bind_name(bind))
		mine.append(bones.find(bone))
		var held: Transform3D = body.skin.get_bind_pose(bind)
		var b: Basis = held.basis
		holds.append(PackedFloat32Array([b.x.x, b.y.x, b.z.x, held.origin.x,
				b.x.y, b.y.y, b.z.y, held.origin.y, b.x.z, b.y.z, b.z.z, held.origin.z]))
	for surface: int in body.mesh.get_surface_count():
		var arrays: Array = body.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_INDEX] == null:
			continue
		var follows: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var each: int = follows.size() / points.size()
		var kept: Dictionary[int, int] = {}
		var corners: PackedFloat32Array = PackedFloat32Array()
		var who: PackedInt32Array = PackedInt32Array()
		var much: PackedFloat32Array = PackedFloat32Array()
		for point: int in points.size():
			var share: float = 0.0
			for k: int in each:
				if mine[follows[point * each + k]] >= 0:
					share += weights[point * each + k]
			if share < MINE:
				continue
			kept[point] = kept.size()
			corners.append_array(PackedFloat32Array([points[point].x, points[point].y, points[point].z]))
			for k: int in each:
				var held_by: int = mine[follows[point * each + k]]
				who.append(follows[point * each + k] if held_by >= 0 else -1)
				much.append(weights[point * each + k] / share if held_by >= 0 else 0.0)
		if kept.is_empty():
			continue
		var triangles: PackedInt32Array = PackedInt32Array()
		for corner: int in range(0, index.size(), 3):
			if kept.has(index[corner]) and kept.has(index[corner + 1]) and kept.has(index[corner + 2]):
				for k: int in 3:
					triangles.append(kept[index[corner + k]])
		skins.append({"corners": corners, "who": who, "much": much, "each": each,
				"triangles": triangles, "bone": mine, "holds": holds})
