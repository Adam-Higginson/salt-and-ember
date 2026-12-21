extends Node3D
## Vale reads from his palm-sized list. The spine follows the animated hand
## so the pages turn with him even when the player takes time to read.

class PalmUp extends SkeletonModifier3D:
	var forward: Vector3

	func _process_modification() -> void:
		var rig: Skeleton3D = get_skeleton()
		var hand: int = rig.find_bone("LeftHand")
		if hand < 0:
			return
		var pose: Transform3D = rig.get_bone_global_pose(hand)
		var direction: Vector3 = (rig.global_basis.inverse() * forward).normalized()
		pose.basis = Basis(Quaternion(pose.basis.y.normalized(), direction)) * pose.basis
		rig.set_bone_global_pose(hand, pose)


var _grip: PalmUp
var _holder: Crewmate
var _model: CharacterModel
var _target: Marker3D
var _cover: Node3D
var _closing: Tween
var _previous_watch: Node3D
var _previous_turn: float


func open_in_hand(holder: Crewmate) -> void:
	_holder = holder
	_model = (_holder.get_node(^"Animator") as CrewAnimator).character
	hide()
	if _model == null or _model.left_hand == null or _model.skeleton == null:
		return
	_previous_watch = _model.watch
	_previous_turn = _model.head_turn
	_target = Marker3D.new()
	_holder.add_child(_target)
	_target.position = Vector3(-0.16, 1.31, -0.38)
	_grip = PalmUp.new()
	_grip.forward = -holder.global_basis.z
	_model.skeleton.add_child(_grip)
	_model.reach_for = _target
	_model.reach = 1.0
	_model.watch = _target
	_model.turn_head(0.75, 0.26)
	_cover = Node3D.new()
	add_child(_cover)
	# Both boards pivot around the centre seam. Leave a little of the
	# leather showing beyond the pages.
	for side: int in [-1, 1]:
		var board: Node3D = self if side < 0 else _cover
		_piece(board, Vector3(side * 0.074, -0.018, 0), Vector3(0.148, 0.008, 0.206),
				Color("65301f"))
		_piece(board, Vector3(side * 0.072, -0.008, 0), Vector3(0.14, 0.016, 0.196),
				Color("f1ce8f"))
		for i: int in 12:
			var width: float = 0.067 + 0.009 * ((i * 3 + side) % 5)
			_piece(board, Vector3(side * 0.074, 0.001, i * 0.014 - 0.08),
					Vector3(width, 0.001, 0.003), Color("604634"))
	_cover.rotation.z = 0.34
	_model.skeleton.skeleton_updated.connect(_place)
	_place()


func close() -> void:
	if _cover == null or _closing != null:
		return
	_closing = create_tween()
	_closing.tween_property(_cover, "rotation:z", PI, 0.42).set_trans(Tween.TRANS_SINE)
	_closing.tween_callback(_thump)
	_closing.tween_method(_model.turn_head, 0.75, 0.0, 0.36)


func put_away() -> void:
	if _target != null:
		_model.skeleton.skeleton_updated.disconnect(_place)
		_model.reach_for = null
		_model.reach = 0.0
		_model.watch = _previous_watch
		_model.turn_head(_previous_turn)
		_grip.queue_free()
		_target.queue_free()
	hide()
	queue_free()


func _place() -> void:
	var palm: Vector3 = _model.left_hand.to_global(_model.palm_contact(true))
	global_basis = _holder.global_basis * Basis(Vector3.RIGHT, 0.08)
	global_position = palm + global_basis * Vector3(0.06, 0.065, -0.11)
	show()


func _piece(parent: Node3D, at: Vector3, size: Vector3, colour: Color) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var finish: StandardMaterial3D = StandardMaterial3D.new()
	finish.albedo_color = colour
	box.material = finish
	part.mesh = box
	parent.add_child(part)
	part.position = at


func _thump() -> void:
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	sound.stream = preload("res://assets/audio/ui/bookClose.ogg")
	sound.volume_db = -10.0
	add_child(sound)
	sound.play()
