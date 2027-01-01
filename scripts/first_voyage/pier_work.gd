extends RefCounted
## Work the slack out of a coil on the planks, leaving the end of the
## jetty open to the player. Reuse the kneeling, two-handed island chore.
const FEET := Vector3(-67.54, 1.3, 70.49)
const COIL := preload("res://scenes/prototype/deck/deck_rope_coil.tscn")
const DOWN := "res://assets/third_party/characters/islanders/clips/Tend_Bed_Down.glb"
const WORK := "res://assets/third_party/characters/islanders/clips/Tend_Bed.glb"
const UP := "res://assets/third_party/characters/islanders/clips/Tend_Bed_Up.glb"

var _coil: Node3D
var _body: CharacterModel
var _lowering := 0.0


func tend(clem: Crewmate, delta: float, kneeling: bool = false) -> void:
	var hands := FEET + Vector3(-0.48, 0.0, -0.08)
	clem.face_towards(hands)
	if not is_instance_valid(_coil):
		_coil = COIL.instantiate() as Node3D
		clem.add_child(_coil)
		_coil.top_level = true
		_coil.global_position = hands
		_coil.scale = Vector3.ONE * 0.78
		_body = clem.get_node_or_null(^"Model/Character") as CharacterModel
		if _body == null or not ResourceLoader.exists(DOWN) or not ResourceLoader.exists(WORK):
			return
		if _body.learn(&"Tend_Bed_Down", DOWN) and _body.learn(&"Tend_Bed", WORK):
			if kneeling:
				clem.snap_turn()
				_body.direct(&"Tend_Bed", &"loop", 0.0, 0.0)
				return
			_body.direct(&"Tend_Bed_Down", &"hold", 0.0, 0.18)
			_lowering = _body.clip_length(&"Tend_Bed_Down")
	elif _lowering > 0.0:
		_lowering -= delta
		if _lowering <= 0.0:
			_body.direct(&"Tend_Bed", &"loop", 0.0, 0.12)


func finish() -> void:
	if is_instance_valid(_coil):
		_coil.queue_free()
		_coil = null
	if is_instance_valid(_body):
		_body.release_pose(0.2)
		if ResourceLoader.exists(UP) and _body.learn(&"Tend_Bed_Up", UP):
			_body.direct(&"Tend_Bed_Up", &"", 0.0, 0.15)
		_body = null
	_lowering = 0.0
