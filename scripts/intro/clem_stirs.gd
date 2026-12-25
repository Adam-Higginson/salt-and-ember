extends Node
## Clem takes the spoon for a moment, once the thyme is in (#952): up on Gran's
## stool for two turns of the pot, then back where they were. The stew is still
## the cook's: nothing about it changes. A cut covers getting up and down.

const CLIP: StringName = &"Stir_Pot"
## Long enough for two turns, in seconds.
const SECONDS: float = 2.8
## Where you wait, in the kitchen's space: beside the stool, out of Clem's way.
const ASIDE: Vector3 = Vector3(2.66, 0.0, 2.1)
## The fist holds the spoon across the body, so Clem stands this far over from
## where the cook would, in their own space, to have the bowl in the stew.
const OVER: Vector3 = Vector3(-0.14, 0.0, 0.02)
const WOOD: Color = Color(0.55, 0.36, 0.2)
const HANDLE_RADIUS: float = 0.011
## The thumb presses the shaft beside the index finger, not out past it.
const THUMB_ON: float = 0.25
## How far the handle stands up out of the fist, in metres.
const STICKS_UP: float = 0.028

var busy: bool = false

var _fist: HandClasp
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
	var was_at_ease: bool = clem.at_ease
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
	# A turn made earlier would be made again on top of looking at the pot.
	clem.rest()
	turn.rotation.y = 0.0
	clem.look_at(Vector3(pot.x, clem.global_position.y, pot.z))
	var over: Vector3 = clem.global_basis * OVER
	clem.global_position += over
	if hands.step != null:
		hands.step.global_position += over
		hands.step.reset_physics_interpolation()
	clem.reset_physics_interpolation()
	animator.direct(CLIP, &"loop")
	_pot = pot
	_take_the_spoon(model)
	player.camera_rig.hold_shot(shot, true)
	await get_tree().create_timer(SECONDS, false).timeout
	_let_go()
	animator.release_pose()
	hands.place_cook(clem, model, false)
	clem.global_transform = was_clem
	turn.rotation.y = was_turn
	clem.directed = was_directed
	clem.at_ease = was_at_ease
	walker.set_physics_process(true)
	clem.reset_physics_interpolation()
	player.global_transform = was_player
	player.reset_physics_interpolation()
	player.camera_rig.release_shot(true)
	player.controls_enabled = true
	busy = false


func _process(_delta: float) -> void:
	if _spoon != null:
		_reach_into_the_pot()


# Clem's fingers close round the handle, and the spoon goes where the fist does.
func _take_the_spoon(model: CharacterModel) -> void:
	_spoon = _make_spoon()
	# Moved with the fist every frame, so never smoothed between physics ticks.
	_spoon.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_spoon)
	var grip: Marker3D = _spoon.get_node(^"Grip") as Marker3D
	_fist = HandClasp.close_on(model, false, grip, HANDLE_RADIUS, THUMB_ON)
	if _fist == null:
		_let_go()
		return
	_fist.amount = 0.0
	_fist.thing = _spoon
	_fist.leads = true


func _let_go() -> void:
	if is_instance_valid(_fist):
		_fist.queue_free()
	_fist = null
	if _spoon != null:
		_spoon.queue_free()
	_spoon = null


# As long below the fist as it takes to stand in the stew.
func _reach_into_the_pot() -> void:
	if not is_instance_valid(_fist):
		return
	var held: Transform3D = _fist.handle_in_hand()
	var steep: float = maxf(held.basis.y.y, 0.35)
	var below: float = clampf((held.origin.y - _pot.y + 0.02) / steep, 0.1, 0.45)
	var handle: MeshInstance3D = _spoon.get_node(^"Handle") as MeshInstance3D
	handle.position.y = (STICKS_UP - below) / 2.0
	handle.scale.y = below + STICKS_UP
	(_spoon.get_node(^"Bowl") as MeshInstance3D).position.y = -below


func _make_spoon() -> Node3D:
	var spoon: Node3D = Node3D.new()
	var grip: Marker3D = Marker3D.new()
	grip.name = "Grip"
	spoon.add_child(grip)
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = WOOD
	wood.roughness = 0.8
	var handle: CylinderMesh = CylinderMesh.new()
	handle.top_radius = HANDLE_RADIUS
	handle.bottom_radius = HANDLE_RADIUS * 0.85
	handle.height = 1.0
	handle.material = wood
	var bowl: SphereMesh = SphereMesh.new()
	bowl.radius = 0.028
	bowl.height = 0.03
	bowl.material = wood
	var parts: Dictionary[String, Mesh] = {"Handle": handle, "Bowl": bowl}
	for part: String in parts:
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.name = part
		mesh.mesh = parts[part]
		spoon.add_child(mesh)
	return spoon
