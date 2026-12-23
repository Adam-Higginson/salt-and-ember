extends Node3D
## The meal leads into a player-paced story at the table.
const Journal = preload("res://scripts/intro/supper_journal.gd")
const Song = preload("res://scripts/intro/supper_song.gd")
const SupperCamera = preload("res://scripts/intro/supper_camera.gd")
const Serving = preload("res://scripts/visuals/stew_serving.gd")
const Helpers = preload("res://scripts/intro/nells_supper.gd")
const Lookout = preload("res://scripts/intro/lookout.gd")
const SpoonGrip = preload("res://scripts/intro/spoon_grip.gd")

var _lens: SupperCamera
var _clock: float = 0.0
var _lantern: Dictionary[Node3D, Vector3] = {}
var _light: Flicker
var _energy: float
## Whether the lamp held its light still before supper.
var _still: bool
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
var _talk: Conversation
var _book: Journal
var _section: StringName
var _speaker: int = 1
var _cut: float
var _line_in_shot: int
var _song: Song
var _bell: AudioStreamPlayer
var _score: StringName
var _flames: Dictionary[Node3D, Transform3D] = {}
var _leaving_table: bool = false
var _pace: float
var _turn: float
var _space: float
var _hulls: Dictionary[Node3D, Vector3] = {}


func serve(room: Node3D, player: Player3D) -> void:
	_player = player
	_player.controls_enabled = false
	_player.reset_motion()
	_fade = room.get_node("../StewFade") as ScreenFade
	_hud = (room.get_node("../Walk") as HomeWalk).hud
	_hud.hide()
	await _fade.fade_out(0.45)
	_bell = AudioStreamPlayer.new()
	_bell.stream = Song.ship_bell()
	add_child(_bell)
	_helpers = room.get_node("../Islanders/NellsSupper") as Helpers
	_helpers.set_process(false)
	_player.set_physics_process(false)
	_actors = [player, room.get_node("../Islanders/Neighbours/Nell") as Crewmate,
			room.get_node("../Islanders/Twin") as Crewmate]
	var bread: Node3D = room.get_node("Dressing/Worktop/BreadBasket") as Node3D
	_hidden.append(bread)
	bread.hide()
	# The cooking is cleared away, so nothing lies across the notebook.
	for part: String in ["NellsTea", "LeafBowl", "NellsCoin1", "NellsCoin2", "NellsCoin3",
			"ChoppedLeek", "CarrotsAndLeeks", "Onion", "SecondOnion"]:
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
	var lamp: Lantern = room.get_node("Dressing/Supper/HangingLantern") as Lantern
	_still = lamp.still_light
	lamp.still_light = false # Its light comes down with it.
	for part: String in ["HangingLantern", "HangingLanternLitFlame", "HangingLanternLitCore"]:
		var prop: Node3D = room.get_node("Dressing/Supper/" + part) as Node3D
		_lantern[prop] = prop.position
		prop.position += Vector3(-0.37, -1.059, -0.41)
		if part != "HangingLantern":
			_flames[prop] = prop.transform
		prop.reset_physics_interpolation()
	_light = room.get_node("Dressing/Supper/HangingLantern/Light") as Flicker
	_energy = _light.base_energy
	_light.base_energy *= 0.44
	# Set the lens before the rig reads it, particularly on the two cuts.
	process_priority = _player.camera_rig.process_priority - 1
	_lens = SupperCamera.new()
	_book = Journal.new()
	_book.hide()
	add_child(_book)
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
	var animator: CrewAnimator = actor.get_node_or_null("Animator") as CrewAnimator
	if animator != null:
		animator.direct(&"Sitting_Idle", &"loop")
	else:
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
	if _shown and _clock >= 10.5 and _talk == null:
		_talk = Conversation.find(_player)
		_talk.line_said.connect(_line)
		_talk.cue.connect(_cue)
		_talk.ended.connect(_aside)
		_talk.set_aside.connect(_aside)
		_hud.show()
		if not _talk.play(&"family_table", _player, DialogueTree.START, false):
			_finish()
	if _section != &"":
		_frame()
	if _song != null:
		_perform(_clock - _cut)
	var rest: float = smoothstep(8.92, 9.8, _elapsed)
	for i: int in _models.size():
		var model: CharacterModel = _models[i]
		if _leaving_table and i == 2:
			continue
		var phase: float = fmod(minf(_elapsed + i * 1.58, 9.4), 5.4)
		model.reach = 1.0 - rest
		model.hand_grip = 1.0 - rest
		if _shown and _song == null and _section != &"" and model.watch != null:
			var other: int = _speaker if i != _speaker else (1 if i == 2 else 2)
			var look: Vector3 = _bowls[other] + Vector3(0, 0.288, 0.09)
			if _section == &"photograph" or (_section == &"remembers" and i == 1) \
					or (_section == &"passage" and (_clock - _cut < 2.0 or (i == 2 and _line_in_shot == 2))):
				look = _book.position
			elif _section == &"fog" and i == 1 and _line_in_shot == 1:
				look = Vector3(0.26, 1.27, 0.12)
			elif _section == &"harbour" and i == 1 and _line_in_shot == 0:
				look = Vector3(0.04, 1.03, 0.08)
			model.watch.position = model.watch.position.lerp(look, 1.0 - exp(-5.0 * delta))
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
		if i == 0 and _section == &"":
			_lens.frame(_clock, _bowls[0], tip)
		if model.left_hand == null:
			continue
		var palm: Vector3 = model.left_hand.to_global(model.palm_contact(true))
		if i == 1 and is_instance_valid(_grip):
			_grip.amount = 1.0 - rest
			_grip.lift = lift
			_grip.tip = to_global(tip)
			if not _grip.contact.is_zero_approx():
				palm = _grip.contact
		var end: Vector3 = to_global(tip)
		palm = palm.lerp(end + global_basis * Vector3(0.133, 0.056, -0.05), rest)
		_servings[i].pose(end, palm, _elapsed, phase)


func _frame() -> void:
	_lens.story_frame(_section, _clock - _cut, _book.position, to_local(_actors[2].global_position))


func _line(speaker: Person) -> void:
	_speaker = 2 if speaker != null and speaker.id == &"twin" else 1
	_line_in_shot += 1
	if _section != _talk.section():
		_line_in_shot = 0
		_section = _talk.section()
		if _section == &"passage":
			_player.face_towards(_book.global_position)
			(_actors[2] as Crewmate).face_towards(_book.global_position)
		if _section == &"window":
			_frame_sails()
		elif _section == &"before_dark":
			_restore_sails()
		_cut = _clock
		_book.visible = _section != &"start"
		_frame()
	var face: ShapeFace = _models[1].get_node_or_null("Face") as ShapeFace
	if face != null:
		var smiling: bool = _section == &"start" or (_section == &"remembers" and _line_in_shot == 0)
		face.set_mood(&"smile" if smiling else &"neutral", 0.55)


func _cue(cue: StringName, _args: PackedStringArray) -> void:
	if cue == &"leave_table" and _section == &"bell":
		_to_window(_talk.hold(self))
		return
	if cue != &"hum_together" or _song != null:
		return
	var hold: int = _talk.hold(self)
	_score = Audio.music.current()
	if _score != &"":
		Audio.stop_music(0.45)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 16
	add_child(layer)
	_song = Song.new()
	_song.shot_changed.connect(_shot)
	_song.learned.connect(func() -> void: Game.dialogue.set_flag(&"home_grans_song"))
	_song.finished.connect(_listen.bind(hold))
	layer.add_child(_song)
	_shot(&"song")


func _listen(hold: int) -> void:
	_song.set_process_input(false)
	_bell.play()
	# Let the sound reach the table before Clem turns or the words appear.
	await get_tree().create_timer(0.24, false).timeout
	if not _shown:
		return
	_section = &"bell"
	_cut = _clock
	await get_tree().create_timer(1.12, false).timeout
	if _shown:
		_talk.release(hold)


func _shot(shot: StringName) -> void:
	_section = shot
	_cut = _clock
	for i: int in _models.size():
		var face: ShapeFace = _models[i].get_node_or_null("Face") as ShapeFace
		if face != null:
			face.set_mood(&"smile", 0.64 if shot == &"together" else (0.46 if i == 1 else 0.12))
		var other: int = 1 if shot == &"song" else 0
		if i == other:
			other = 2
		_models[i].watch.position = _bowls[other] + Vector3(0.0, 0.27, 0.18)


func _perform(seconds: float) -> void:
	if not _shown:
		return
	if _leaving_table:
		var clem: Vector3 = to_local(_actors[2].global_position)
		for i: int in 2:
			var target: Vector3 = clem + Vector3.UP * 1.24
			if _section == &"before_dark" and _speaker == 1 and i == 0:
				target = _bowls[1] + Vector3.UP * 0.29
			_models[i].watch.position = target
		return
	var face: ShapeFace = _models[1].get_node_or_null("Face") as ShapeFace
	if _section == &"song":
		var breath: float = smoothstep(0.0, 0.43, seconds)
		_models[1].watch.position = Vector3(0.53, 1.07 + breath * 0.14, 0.08)
		if face != null:
			face.closed_amount = breath * 1.12
	elif face != null:
		face.closed_amount = 0.0
	if _section == &"bell":
		var glance: float = smoothstep(0.14, 1.02, seconds)
		_models[2].watch.position = (_bowls[0] + Vector3(0, 0.27, 0.18)).lerp(
				Vector3(-1.6, 1.5, -4.01), glance)
		_models[1].watch.position = (_bowls[0] + Vector3.UP * 0.27).lerp(
				_bowls[2] + Vector3.UP * 0.27, smoothstep(0.5, 1.42, seconds))
	if _section == &"draught":
		var lean: float = smoothstep(1.24, 2.36, seconds) * (1.0 - smoothstep(2.63, 3.88, seconds))
		for prop: Node3D in _flames:
			var original: Transform3D = _flames[prop]
			var foot: Vector3 = original.origin - original.basis.y * 0.45
			var tilt: Basis = original.basis.rotated(Vector3.FORWARD, lean * 0.48)
			prop.transform = Transform3D(tilt, foot + tilt.y * 0.45)


## From the cottage the brig can sit directly behind the flagship. Space the
## three hulls across the panes for this insert only. Their paths keep running.
func _frame_sails() -> void:
	var pane: PortalWindow = get_node("../../Window") as PortalWindow
	if pane.outside == null:
		return
	var bearings: Dictionary[String, float] = {"ShipLeft": 0.27, "ShipRight": 0.37, "ShipTiny": 0.51}
	for ship: String in bearings:
		var hull: Node3D = get_node_or_null("../../../FarWorld/Ships/" + ship + "/Body") as Node3D
		if hull == null:
			continue
		_hulls[hull] = hull.position
		var place: Vector3 = pane.outside.to_local(hull.global_position)
		place.z = maxf(place.z, -465.0)
		place.x = -place.z * bearings[ship]
		hull.global_position = pane.outside.to_global(place)


func _restore_sails() -> void:
	for hull: Node3D in _hulls:
		if is_instance_valid(hull):
			hull.position = _hulls[hull]
	_hulls.clear()


func _exit_tree() -> void:
	_restore_sails()


func _to_window(hold: int) -> void:
	_leaving_table = true
	_section = &"to_window"
	_cut = _clock
	var twin: Crewmate = _actors[2] as Crewmate
	var walker: GroundWalker = twin.get_node("Walker") as GroundWalker
	var animator: CrewAnimator = twin.get_node("Animator") as CrewAnimator
	_pace = walker.speed
	_turn = walker.turn_speed
	_space = walker.personal_space
	var model: CharacterModel = _models[2]
	model.turn_head(0.0, 0.38)
	# Turn outwards as she stands so her knees clear the table edge.
	var rise: float = maxf(0.48, model.clip_length(&"Sitting_Exit"))
	twin.face_towards(to_global(Vector3(2.5, 0, -0.86)))
	await get_tree().create_timer(0.25, false).timeout
	if not _shown:
		return
	animator.direct(&"Sitting_Exit", &"hold")
	var stand: Tween = create_tween()
	stand.tween_property(twin, "global_position", to_global(Vector3(1.53, 0, -0.78)), rise) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await stand.finished
	if not _shown:
		return
	# Fold the model's turn into the body before the walker takes over.
	var body: Node3D = twin.get_node("Model") as Node3D
	model.watch = null
	twin.rotation.y += body.rotation.y
	body.rotation.y = 0
	walker.set_physics_process(true)
	walker.speed = 1.38
	walker.turn_speed = 340.0
	walker.personal_space = 0.0
	animator.release_pose()
	var window: Node3D = get_node("../../Marks/kitchen_window") as Node3D
	walker.walk_via(PackedVector3Array([to_global(Vector3(1.47, 0, -1.31)),
			to_global(Vector3(1.04, 0, -1.74)), window.global_position]), -window.global_basis.z)
	await walker.walk_ended
	if not _shown:
		return
	walker.speed = _pace
	walker.turn_speed = _turn
	walker.personal_space = _space
	await get_tree().create_timer(0.32, false).timeout
	if _shown:
		_talk.release(hold)


func _aside(tree_id: StringName) -> void:
	if tree_id == &"family_table":
		_finish()


func _input(event: InputEvent) -> void:
	var back: bool = event is InputEventJoypadButton and event.is_pressed() \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if not _shown or not (back or event.is_action_pressed("ui_cancel")):
		return
	get_viewport().set_input_as_handled()


func _finish() -> void:
	if not _shown:
		return
	_shown = false
	# Skipping the talk skips the line that starts it.
	Lookout.pick_up_after_supper()
	if _score != &"" and Audio.music.current() == &"":
		Audio.play_music(_score, 1.5)
	_player.controls_enabled = false
	_hud.hide()
	await _fade.fade_out(0.35)
	set_process(false)
	if _leaving_table:
		var walker: GroundWalker = _actors[2].get_node("Walker") as GroundWalker
		walker.stop()
		walker.speed = _pace
		walker.turn_speed = _turn
		walker.personal_space = _space
	for i: int in _actors.size():
		if i != 2 or not _leaving_table:
			_actors[i].global_transform = _places[i]
		_actors[i].reset_physics_interpolation()
		var model: CharacterModel = _models[i]
		if _song != null or i == 1:
			var face: ShapeFace = model.get_node_or_null("Face") as ShapeFace
			if face != null:
				face.express(&"")
				face.closed_amount = 0.0
		if _actors[i] is Crewmate:
			(_actors[i].get_node("Walker") as GroundWalker).set_physics_process(true)
		if model.skeleton != null and model.skeleton.has_node("ArmReach"):
			(model.skeleton.get_node("ArmReach") as ArmReach).elbow_pole = _poles[i]
		var animator: CrewAnimator = _actors[i].get_node_or_null("Animator") as CrewAnimator
		if animator != null:
			animator.release_pose()
		else:
			model.release_pose()
		model.reach_for = null
		model.reach = 0.0
		model.hand_grip = 0.0
		model.watch = null
		model.turn_head(0.0)
	for prop: Node3D in _lantern:
		if _flames.has(prop):
			prop.transform = _flames[prop]
		prop.position = _lantern[prop]
		prop.reset_physics_interpolation()
	(_light.get_parent() as Lantern).still_light = _still
	_light.base_energy = _energy
	for prop: Node3D in _hidden:
		prop.show()
	hide()
	if is_instance_valid(_grip):
		_grip.amount = 0.0
		_grip.dining = false
	_helpers.set_process(true)
	if _leaving_table:
		# Clem slips out during the fade. Lookout places her at the summit on exit.
		(_actors[2] as Crewmate).set_present(false)
		# Return at the clear end of the table with the way out in sight.
		_player.global_position = to_global(Vector3(1.82, 0.01, -0.42))
		var door: Vector3 = to_global(Vector3(0.7, 0.0, -3.75))
		_player.face_towards(door)
		_player.camera_rig.look_along(door - _player.global_position)
		_player.reset_physics_interpolation()
	_player.set_physics_process(true)
	_player.camera_rig.release_shot(true)
	await _fade.fade_in(0.4)
	_hud.show()
	_player.controls_enabled = true
	queue_free()
