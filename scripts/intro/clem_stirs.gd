extends Node
## Clem takes the spoon for a moment, once the thyme is in (#952): up on Gran's
## stool for two turns of the pot, then back where they were. The stew is still
## the cook's: nothing about it changes. A cut covers getting up and down.

const CLIP: StringName = &"Stir_Pot"
## Long enough for two turns, in seconds.
const SECONDS: float = 2.8
## Where you wait, in the kitchen's space: beside the stool, out of Clem's way.
const ASIDE: Vector3 = Vector3(2.66, 0.0, 2.1)
const WOOD: Color = Color(0.55, 0.36, 0.2)

var busy: bool = false

var _cook: CharacterModel
var _spoon: Node3D
var _pot: Vector3


## Whether there is anyone to do it: Clem, here, with the clip.
func can_stir(clem: Crewmate) -> bool:
	if clem == null or not clem.is_present():
		return false
	var model: CharacterModel = clem.get_node_or_null(^"Model/Character") as CharacterModel
	return model != null and model.clip_length(CLIP) > 0.0


## Returns once Clem has handed the spoon back. [param pot] is the middle of the
## stew's surface.
func stir(player: Player3D, clem: Crewmate, hands: HandCooking, shot: Marker3D,
		pot: Vector3) -> void:
	busy = true
	var kitchen: Node3D = get_parent().get_parent() as Node3D
	var walker: GroundWalker = clem.get_node(^"Walker") as GroundWalker
	var animator: CrewAnimator = clem.get_node(^"Animator") as CrewAnimator
	var model: CharacterModel = clem.get_node(^"Model/Character") as CharacterModel
	var turn: Node3D = clem.get_node(^"Model") as Node3D
	var was_clem: Transform3D = clem.global_transform
	var was_turn: float = turn.rotation.y
	var was_directed: bool = clem.directed
	var was_player: Transform3D = player.global_transform
	player.controls_enabled = false
	player.reset_motion()
	walker.stop()
	walker.set_physics_process(false)
	clem.directed = true
	clem.head.hush()
	player.global_position = kitchen.to_global(ASIDE)
	player.face_towards(pot)
	player.reset_physics_interpolation()
	hands.place_cook(clem, model, true)
	clem.face_towards(pot)
	turn.rotation.y = 0.0
	clem.look_at(Vector3(pot.x, clem.global_position.y, pot.z))
	clem.reset_physics_interpolation()
	animator.direct(CLIP, &"loop")
	_cook = model
	_pot = pot
	_spoon = _make_spoon()
	add_child(_spoon)
	_place_spoon()
	player.camera_rig.hold_shot(shot, true)
	await get_tree().create_timer(SECONDS, false).timeout
	_spoon.queue_free()
	_spoon = null
	animator.release_pose()
	hands.place_cook(clem, model, false)
	clem.global_transform = was_clem
	turn.rotation.y = was_turn
	clem.directed = was_directed
	walker.set_physics_process(true)
	clem.reset_physics_interpolation()
	player.global_transform = was_player
	player.reset_physics_interpolation()
	player.camera_rig.release_shot(true)
	player.controls_enabled = true
	busy = false


func _process(_delta: float) -> void:
	if _spoon != null:
		_place_spoon()


# From the fist down into the stew, following the clip's own circle.
func _place_spoon() -> void:
	if _cook.right_hand == null:
		return
	var fist: Vector3 = _cook.right_hand.to_global(_cook.palm_contact(false))
	var round_pot: Vector3 = Vector3(fist.x - _pot.x, 0.0, fist.z - _pot.z).limit_length(0.075)
	var tip: Vector3 = _pot + round_pot + Vector3.DOWN * 0.02
	var up: Vector3 = (fist - tip).normalized()
	var side: Vector3 = up.cross(Vector3.FORWARD).normalized()
	_spoon.global_transform = Transform3D(Basis(side, up, side.cross(up)), tip)
	(_spoon.get_child(0) as Node3D).position.y = (fist.distance_to(tip) + 0.04) / 2.0
	(_spoon.get_child(0) as Node3D).scale.y = fist.distance_to(tip) + 0.04


func _make_spoon() -> Node3D:
	var spoon: Node3D = Node3D.new()
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = WOOD
	wood.roughness = 0.8
	var handle: CylinderMesh = CylinderMesh.new()
	handle.top_radius = 0.009
	handle.bottom_radius = 0.008
	handle.height = 1.0
	handle.material = wood
	var bowl: SphereMesh = SphereMesh.new()
	bowl.radius = 0.028
	bowl.height = 0.03
	bowl.material = wood
	for part: Mesh in [handle, bowl]:
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.mesh = part
		spoon.add_child(mesh)
	return spoon
