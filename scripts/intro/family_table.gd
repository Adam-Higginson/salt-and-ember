extends Node3D
## The meal continues in the family shot until the player dismisses it.
const SupperCamera = preload("res://scripts/intro/supper_camera.gd")
const Serving = preload("res://scripts/visuals/stew_serving.gd")
const Helpers = preload("res://scripts/intro/nells_supper.gd")
const SpoonGrip = preload("res://scripts/intro/spoon_grip.gd")

var _lens: SupperCamera
var _clock: float = 0.0
var _lantern: Dictionary[Node3D, Vector3] = {}
var _light: Flicker
var _energy: float
var _dishes: Serving.Dishes = Serving.Dishes.new()
var _servings: Array[Serving] = []
var _actors: Array[Node3D] = []
var _places: Array[Transform3D] = []
var _models: Array[CharacterModel] = []
var _poles: Array[Vector3] = []
var _hands: Array[Marker3D] = []
var _bowls: Array[Vector3] = []
var _hidden: Array[Node3D] = []
var _player: Player3D
var _fade: ScreenFade
var _hud: CanvasLayer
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
	# Lower the existing lamp into the composition while the table is occupied.
	for part: String in ["HangingLantern", "HangingLanternLitFlame", "HangingLanternLitCore"]:
		var prop: Node3D = room.get_node("Dressing/Supper/" + part) as Node3D
		_lantern[prop] = prop.position
		prop.position += Vector3(-0.37, -1.059, -0.41)
		prop.reset_physics_interpolation()
	_light = room.get_node("Dressing/Supper/HangingLantern/Light") as Flicker
	_energy = _light.base_energy
	_light.base_energy *= 0.44
	# Set the lens before the rig reads it, particularly on the two cuts.
	process_priority = _player.camera_rig.process_priority - 1
	_lens = SupperCamera.new()
	add_child(_lens)
	_lens.frame(0.0, _bowls[0], _bowls[0])
	_player.camera_rig.hold_shot(_lens, true)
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
		_grip.dining = true
		_grip.table_axes = global_basis.orthonormalized()
	model.reach_for = hand
	model.reach = 1.0
	model.hand_grip = 1.0
	var gaze: Marker3D = Marker3D.new()
	add_child(gaze)
	gaze.position = bowl + Vector3(0.24 * (1 - i), 0.16, 0.48)
	model.watch = gaze
	model.turn_head(0.92)
	var serving: Serving = Serving.new()
	add_child(serving)
	serving.position = bowl
	serving.set_table(i, _dishes)
	_servings.append(serving)
	if i == 1 and is_instance_valid(_grip):
		_grip.dining_contact.connect(serving.align_spoon)


func _process(delta: float) -> void:
	if _lens == null:
		return
	_clock += delta
	_elapsed = _lens.meal_time(_clock)
	for i: int in _models.size():
		var model: CharacterModel = _models[i]
		var phase: float = fmod(_elapsed + i * 1.58, 5.4)
		var lift: float = smoothstep(0.6, 1.87, phase) * (1.0 - smoothstep(2.3, 3.38, phase))
		var height: float = _servings[i].level(_elapsed)
		var dip: Vector3 = _bowls[i] + Vector3(0.012 * cos(phase * TAU / 5.4), height - 0.016, 0.0)
		var mouth: Vector3 = Vector3(0, 0.204, -0.234) if i == 1 else Vector3(0, 0.187, -0.142)
		var lip: Vector3 = _bowls[i] + mouth
		var tip: Vector3 = dip.lerp(lip, lift)
		tip.z += 0.028 * sin(PI * lift)
		tip.y += 0.056 * sin(PI * lift) * (1.0 - lift)
		if i == 1:
			# The wrist leads the spoon up and stays outside the rim of the bowl.
			_hands[i].position = _bowls[i] + Vector3(0.17, 0.194, -0.031).lerp(
					Vector3(0.175, 0.235, -0.146), lift)
			_hands[i].position.y += 0.029 * sin(PI * lift)
		else:
			_hands[i].position = tip + Vector3(0.105, 0.111 - lift * 0.136, -0.05)
		if i == 0:
			_lens.frame(_clock, _bowls[0], tip)
		if model.left_hand == null:
			continue
		var palm: Vector3 = model.left_hand.to_global(model.palm_contact(true))
		if i == 1 and is_instance_valid(_grip):
			_grip.lift = lift
			_grip.tip = to_global(tip)
			if not _grip.contact.is_zero_approx():
				palm = _grip.contact
		var end: Vector3 = to_global(tip)
		_servings[i].pose(end, palm, _elapsed, phase)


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
	for prop: Node3D in _lantern:
		prop.position = _lantern[prop]
		prop.reset_physics_interpolation()
	_light.base_energy = _energy
	for prop: Node3D in _hidden:
		prop.show()
	hide()
	if is_instance_valid(_grip):
		_grip.amount = 0.0
		_grip.dining = false
	_helpers.set_process(true)
	_player.set_physics_process(true)
	_player.camera_rig.release_shot(true)
	await _fade.fade_in(0.4)
	_hud.show()
	_player.controls_enabled = true
	queue_free()
