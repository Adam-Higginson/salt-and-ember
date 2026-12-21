extends Node3D
## Opening shot only. Leave the family here until the player dismisses it.
var _actors: Array[Node3D] = []
var _places: Array[Transform3D] = []
var _models: Array[CharacterModel] = []
var _poles: Array[Vector3] = []
var _hands: Array[Marker3D] = []
var _spoons: Array[Node3D] = []
var _bowls: Array[Vector3] = []
var _hidden: Array[Node3D] = []
var _player: Player3D
var _fade: ScreenFade
var _hud: CanvasLayer
const Helpers = preload("res://scripts/intro/nells_supper.gd")
const SpoonGrip = preload("res://scripts/intro/spoon_grip.gd")
var _grip: SpoonGrip
var _helpers: Helpers
var _elapsed: float = 0.0
var _shown: bool = false


func serve(room: Node3D, player: Player3D) -> void:
	_player = player
	_player.controls_enabled = false
	_player.reset_motion()
	_fade = room.get_node("../StewFade") as ScreenFade
	_hud = (room.get_node("../Walk") as HomeWalk).hud
	_hud.hide()
	await _fade.fade_out(0.45)
	_helpers = room.get_node("../Islanders/NellsSupper") as Helpers
	_helpers.set_process(false)
	_player.set_physics_process(false)
	_actors = [player, room.get_node("../Islanders/Neighbours/Nell") as Crewmate,
			room.get_node("../Islanders/Twin") as Crewmate]
	var bread: Node3D = room.get_node("Dressing/Worktop/BreadBasket") as Node3D
	_hidden.append(bread)
	bread.hide()
	for part: String in ["NellsTea", "LeafBowl", "NellsCoin1", "NellsCoin2", "NellsCoin3"]:
		var prop: Node3D = room.get_node("Dressing/Supper/" + part) as Node3D
		if prop.visible:
			_hidden.append(prop)
			prop.hide()
	for i: int in 3:
		var stool: Node3D = room.get_node("Dressing/Supper/Stool%d" % (i + 1)) as Node3D
		_seat(i, stool.global_position)
	# Give the rigs a frame to finish blending before fitting each pelvis
	# to its seat. Otherwise a turn into the shot can leave someone sunk.
	await get_tree().process_frame
	for i: int in _actors.size():
		var rig: Skeleton3D = _models[i].skeleton
		if rig == null:
			continue
		var hips: int = rig.find_bone(_models[i].bone_name("pelvis"))
		if hips >= 0:
			var centre: Vector3 = rig.to_global(rig.get_bone_global_pose(hips).origin)
			var at: Vector3 = (room.get_node("Dressing/Supper/Stool%d" % (i + 1)) as Node3D).global_position
			_actors[i].global_position += at + Vector3.UP * 0.60 - centre
			_actors[i].reset_physics_interpolation()
	var lens: Camera3D = Camera3D.new()
	add_child(lens)
	lens.fov = 38.0
	lens.position = Vector3(0.8, 1.37, 1.26)
	lens.look_at(to_global(Vector3(0.45, 0.96, -0.46)))
	_player.camera_rig.hold_shot(lens, true)
	await _fade.fade_in(0.7)
	_shown = true


func _seat(i: int, at: Vector3) -> void:
	var actor: Node3D = _actors[i]
	_places.append(actor.global_transform)
	actor.global_position = at
	var bowl: Vector3 = to_local(at) + Vector3(0.06 * (1 - i), 0.747, 0.39)
	_bowls.append(bowl)
	var target: Vector3 = to_global(bowl)
	if actor is Crewmate:
		var walker: GroundWalker = actor.get_node("Walker") as GroundWalker
		walker.stop()
		walker.set_physics_process(false)
		(actor as Crewmate).face_towards(target)
		var away: Vector3 = actor.to_local(target)
		(actor.get_node("Model") as Node3D).rotation.y = atan2(-away.x, -away.z)
	else:
		_player.face_towards(target)
	actor.reset_physics_interpolation()
	var model: CharacterModel = actor.get_node("Model/Character") as CharacterModel
	_models.append(model)
	model.direct(&"Sitting_Idle", &"loop")
	model.settle_direct(0.5)
	var rig: Skeleton3D = model.skeleton
	var hand: Marker3D = Marker3D.new()
	add_child(hand)
	_hands.append(hand)
	var arm: ArmReach = model.skeleton.get_node_or_null("ArmReach") as ArmReach if rig != null else null
	_poles.append(arm.elbow_pole if arm != null else Vector3.ZERO)
	if arm != null:
		arm.elbow_pole = global_basis * Vector3(0.65, -1.0, -0.34)
	if i == 1 and rig != null:
		_grip = _helpers.spoon_grip()
		_grip.amount = 1.0
	model.reach_for = hand
	model.reach = 1.0
	model.hand_grip = 1.0
	var gaze: Marker3D = Marker3D.new()
	add_child(gaze)
	gaze.position = bowl + Vector3(0.24 * (1 - i), 0.16, 0.48)
	model.watch = gaze
	model.turn_head(0.92)
	_bowl(bowl)
	var spoon: Node3D = Node3D.new()
	add_child(spoon)
	_spoons.append(spoon)
	_round(spoon, Vector3.ZERO, Vector3(0.006, 0.18, 0.006), Color("aa6134"))
	var scoop: MeshInstance3D = MeshInstance3D.new()
	var oval: SphereMesh = SphereMesh.new()
	oval.radius = 0.017
	oval.height = 0.041
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = Color("864425")
	oval.material = wood
	scoop.mesh = oval
	scoop.scale.z = 0.42
	scoop.position.y = -0.09
	spoon.add_child(scoop)


func _round(parent: Node3D, at: Vector3, size: Vector3, colour: Color) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = size.x
	mesh.bottom_radius = size.z
	mesh.height = size.y
	var glaze: StandardMaterial3D = StandardMaterial3D.new()
	glaze.albedo_color = colour
	glaze.roughness = 0.42
	mesh.material = glaze
	part.mesh = mesh
	part.position = at
	parent.add_child(part)


func _bowl(at: Vector3) -> void:
	_round(self, at + Vector3.UP * 0.042, Vector3(0.117, 0.084, 0.065), Color("e8d6ae"))
	_round(self, at + Vector3.UP * 0.079, Vector3(0.119, 0.012, 0.117), Color("384d75"))
	_round(self, at + Vector3.UP * 0.086, Vector3(0.106, 0.004, 0.106), Color("c57535"))
	for i: int in 6:
		var spot: Vector3 = Vector3(cos(i * 2.3), 0, sin(i * 2.3)) * (0.026 + 0.01 * i)
		_round(self, at + spot + Vector3.UP * 0.089, Vector3(0.013, 0.006, 0.012),
				Color("ebd3a3") if i % 2 else Color("798648"))
	var steam: CPUParticles3D = PanFeel.make_steam()
	steam.position = at + Vector3.UP * 0.09
	steam.emission_sphere_radius = 0.046
	steam.amount = 8
	steam.lifetime = 0.9
	steam.scale_amount_min = 0.35
	steam.scale_amount_max = 0.7
	steam.initial_velocity_min = 0.12
	steam.initial_velocity_max = 0.23
	steam.emitting = true
	add_child(steam)


func _process(delta: float) -> void:
	_elapsed += delta
	for i: int in _models.size():
		var model: CharacterModel = _models[i]
		var phase: float = fmod(_elapsed + i * 1.58, 5.4)
		var lift: float = smoothstep(0.6, 1.87, phase) * (1.0 - smoothstep(2.3, 3.38, phase))
		var dip: Vector3 = _bowls[i] + Vector3(0.03, 0.09, 0)
		var lip: Vector3 = _bowls[i] + Vector3(0, 0.261 if i == 1 else 0.188, -0.18)
		var tip: Vector3 = dip.lerp(lip, lift)
		_hands[i].position = tip + Vector3(0.14 if i == 1 else 0.105, 0.08 - lift * 0.115, -0.05)
		if i == 1:
			_hands[i].position += Vector3(0.025, -0.077, -0.02)
		if model.left_hand == null:
			continue
		var palm: Vector3 = model.left_hand.to_global(model.palm_contact(true))
		if i == 1 and is_instance_valid(_grip):
			_grip.tip = to_global(tip)
			if not _grip.contact.is_zero_approx():
				palm = _grip.contact
		var end: Vector3 = to_global(tip)
		var dir: Vector3 = end.direction_to(palm)
		var length: float = clampf(palm.distance_to(end) + 0.036, 0.14, 0.27)
		var shaft: Basis = Basis(Quaternion(Vector3.UP, dir)).scaled_local(Vector3(1, length / 0.18, 1))
		_spoons[i].global_transform = Transform3D(shaft, end + dir * length * 0.5)


func _input(event: InputEvent) -> void:
	var back: bool = event is InputEventJoypadButton and event.is_pressed() \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if not _shown or not (back or event.is_action_pressed("ui_cancel")):
		return
	get_viewport().set_input_as_handled()
	_shown = false
	await _fade.fade_out(0.35)
	set_process(false)
	for i: int in _actors.size():
		_actors[i].global_transform = _places[i]
		_actors[i].reset_physics_interpolation()
		var model: CharacterModel = _models[i]
		if _actors[i] is Crewmate:
			(_actors[i].get_node("Walker") as GroundWalker).set_physics_process(true)
		if model.skeleton != null and model.skeleton.has_node("ArmReach"):
			(model.skeleton.get_node("ArmReach") as ArmReach).elbow_pole = _poles[i]
		model.release_pose()
		model.reach_for = null
		model.reach = 0.0
		model.hand_grip = 0.0
		model.watch = null
		model.turn_head(0.0)
	for prop: Node3D in _hidden:
		prop.show()
	hide()
	if is_instance_valid(_grip):
		_grip.amount = 0.0
	_helpers.set_process(true)
	_player.set_physics_process(true)
	_player.camera_rig.release_shot(true)
	await _fade.fade_in(0.4)
	_hud.show()
	_player.controls_enabled = true
	queue_free()
