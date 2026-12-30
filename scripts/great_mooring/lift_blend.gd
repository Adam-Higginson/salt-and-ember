extends SkeletonModifier3D
## The walk, lift and jog don't all key the fingers. Carry the actual drawn
## hands across those cuts, after the knife grip and running arm have posed them.
## Only the two travellers using this shutter get this final blend.

const BLEND: float = 0.14

var body: CharacterModel
var lifting: bool = false
var _clip: StringName
var _age: float = INF
var _last: Dictionary[int, Quaternion] = {}
var _from: Dictionary[int, Quaternion] = {}
var _secondary: Dictionary[int, bool] = {}


func watch(person: Node) -> void:
	for child: Node in person.find_children("*", "Node3D", true, false):
		var model: CharacterModel = child as CharacterModel
		if not model or not model.skeleton:
			continue
		body = model
		var rig: Skeleton3D = body.skeleton
		for i: int in rig.get_bone_count():
			var bone: String = rig.get_bone_name(i)
			if bone.contains("Hair_") or bone.ends_with("Toes"):
				_secondary[i] = true
			elif not (bone.ends_with("Arm") or bone.ends_with("Hand")
					or bone.ends_with("Metacarpal") or bone.ends_with("Proximal") or bone.ends_with("Intermediate")
					or bone.ends_with("Distal")):
				continue
			_last[i] = rig.get_bone_pose_rotation(i)
		rig.add_child(self)
		return
	queue_free()


func begin() -> void:
	lifting = true
	_from = _last.duplicate()
	_age = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var rig: Skeleton3D = get_skeleton()
	if not rig or not is_instance_valid(body):
		return
	var clip: StringName = body.current_clip()
	if lifting and clip != _clip:
		begin()
	_clip = clip
	_age += delta
	var weight: float = smoothstep(0.0, BLEND, _age)
	for i: int in _last:
		var turn: Quaternion = rig.get_bone_pose_rotation(i)
		if lifting and _secondary.has(i):
			var follow: float = 1.0 - exp(-26.0 * delta)
			turn = _last[i].slerp(turn, minf(follow, weight))
		elif weight < 1.0 and not _secondary.has(i):
			turn = _from[i].slerp(turn, weight)
		else:
			_last[i] = turn
			continue
		rig.set_bone_pose_rotation(i, turn)
		_last[i] = turn
