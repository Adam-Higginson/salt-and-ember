extends Node
## From the beds to the front latch. The normal kitchen doorway still performs
## the actual exit so the player's camera and the window portals follow along.

signal outside

const Recordings = preload("res://scripts/night/night_recordings.gd")
const Facade = preload("res://scripts/intro/nells_facade.gd")
const CATCH: AudioStream = preload("res://assets/audio/ui/click_002.wav")
const GUST: AudioStream = preload("res://assets/audio/sea/soft_wind.wav")
const Voice = preload("res://scripts/night/night_voice.gd")
const Thunder = preload("res://scripts/night/night_thunder.gd")
const Bedtime = preload("res://scripts/intro/twins_bedtime.gd")
const NellsDoor = preload("res://scripts/intro/nells_door.gd")
const LAMP: PackedScene = preload("res://scenes/prototype/props/lantern.tscn")
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const PEAL: AudioStream = preload("res://assets/audio/intro/island_bells.mp3")
const SLAM: AudioStream = preload("res://assets/audio/combat/impactWood_light_002.ogg")
const LANDING: Vector3 = Vector3(-1.56, 3.64, 2.99)
const DOOR: Vector3 = Vector3(-1.56, 3.64, -0.52)
const STAIRS: Vector3 = Vector3(-3.19, 3.64, 2.91)
const THRESHOLD: Vector3 = Vector3(0.7, 0.02, -3.94)
const KITCHEN: Vector3 = Vector3(-2.11, 0.03, -2.25)
const FOOT: Vector3 = Vector3(-3.19, 0.03, -2.7)

var _facade: Facade
var _house: Node3D
var _walk: HomeWalk
var _player: Player3D
var _clem: Crewmate
var _nell: Crewmate
var _cook: CharacterModel
var _twin_walk: GroundWalker
var _nell_walk: GroundWalker
var _supper: Node
var _camera: Camera3D
var _lamp: Lantern
var _leaving: bool = false
var _heard_song: bool = false
var _alarm: AudioStreamPlayer
var _thunder: AudioStream
var _roof: AudioStreamPlayer


func setup(world: Node3D, player: Player3D) -> void:
	_facade = world.get_node(^"NellsCottageViews") as Facade
	_house = world.get_node(^"NellsCottage") as Node3D
	_walk = world.get_node(^"Walk") as HomeWalk
	_player = player
	_clem = world.get_node(^"Islanders/Twin") as Crewmate
	_nell = world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	_supper = world.get_node(^"Islanders/NellsSupper")
	_cook = _nell.get_node(^"Model/Character") as CharacterModel
	_twin_walk = _clem.get_node(^"Walker") as GroundWalker
	_nell_walk = _nell.get_node(^"Walker") as GroundWalker
	_walk.conversation.ended.connect(_ended)
	set_process(false)


func _ended(tree_id: StringName) -> void:
	if tree_id == &"out_of_nells" and _leaving:
		_leaving = false
		if is_instance_valid(_alarm):
			_alarm.stop()
			_alarm.queue_free()
		_twin_walk.stop()
		_twin_walk.follow_ground = true
		_clem.talk = &""
		if is_instance_valid(_roof):
			var fade: Tween = create_tween()
			fade.tween_property(_roof, "volume_db", -60.0, .65)
			fade.tween_callback(_roof.queue_free)
		outside.emit()
	elif tree_id == &"into_nells" and not _heard_song and _nell.is_present() \
			and not Game.dialogue.is_set(&"home_bedtime"):
		_heard_song = true
		_kitchen_song()


func _kitchen_song() -> void:
	await _wait(3.6)
	if not _house.visible or not _nell.is_present():
		return
	var hum: Hum = Hum.new()
	_nell.add_child(hum)
	hum.position.y = 1.3
	hum.loudness = 0.35
	hum.hum()
	await _wait(Hum.melody_seconds())
	hum.queue_free()
	# The hum carries upstairs, but Nell only addresses someone who stayed
	# beside her. Never interrupt a player on the stairs or at the beds.
	if _house.visible and _nell.is_present() and _player.controls_enabled \
			and _player.global_position.distance_to(_nell.global_position) < 2.8 \
			and _player.velocity.length() < 0.2 and not _walk.conversation.is_active():
		_walk.conversation.begin(&"night_story", _player, null, &"old_stone")


## Both positions are in cottage space. The landing is directly over the kitchen.
static func ready_for_warning(player: Vector3, twin: Vector3) -> bool:
	return player.y < 0.06 and twin.y < 0.06


func begin() -> void:
	_supper.set_process(false)
	_cook.watch = null
	_cook.reach_for = null
	_cook.reach = 0.0
	_cook.hand_grip = 0.0
	_nell_walk.stop()
	_twin_walk.stop()
	_nell_walk.follow_ground = false
	_twin_walk.follow_ground = false
	for actor: Crewmate in [_nell, _clem]:
		actor.directed = true
		actor.talk = &""
		actor.head.hush()
		actor.rest()
		actor.set_present(true)
	_nell.set_present(false)
	_nell.rotation.y = 0.0
	_clem.global_position = _house.to_global(Vector3(-0.63, 3.64, -2.14))
	_clem.rotation.y = PI * 0.5
	_player.global_position = _house.to_global(Vector3(-2.02, 3.64, -2.28))
	for slot: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(slot) == null and _player.toolbar.get_item(slot) == null:
			_player.toolbar.select(slot)
			break
	var hero: CharacterModel = _player.get_node(^"Model/Character") as CharacterModel
	var before: Vector3 = hero.position
	_clem.face_towards(_player.global_position)
	_player.face_towards(_player.global_position + Vector3.BACK)
	hero.hold(&"LayToIdle", 0.0)
	var sleeper: ShapeFace = hero.get_node_or_null(^"Face") as ShapeFace
	if sleeper != null:
		sleeper.eyes_closed = true
	await get_tree().process_frame
	var pillow: Vector3 = Vector3(-3.0, 4.32, -3.32)
	hero.global_position += _house.global_basis * (pillow - _head(hero, pillow))
	for person: Node3D in [_nell, _clem, _player]:
		person.reset_physics_interpolation()
	_dim_rooms()
	_thunder = Recordings.clip(Recordings.ROLL, Thunder.new())
	var rain: AudioStream = Recordings.clip(Recordings.ROOF)
	if rain != null:
		_roof = _sound(rain, -20.0)
		create_tween().tween_property(_roof, "volume_db", -10.0, 2.8)
	var previous: Camera3D = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.near = 0.025
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_house.add_child(_camera)
	await _wait(0.24)
	_shot(pillow + Vector3(0.35, 0.63, 0.22), pillow + Vector3(0, 0.07, -0.04), 32.0)
	_camera.make_current()
	# The first catch is heard in black. The second opens his eyes.
	_latch()
	await _wait(0.48)
	var bed: Bedtime = _house.get_node(^"Bedtime") as Bedtime
	bed.wake_up()
	await _wait(1.35)
	_latch()
	await _wait(0.26)
	if sleeper != null:
		sleeper.eyes_closed = false
	await _wait(0.72)
	_sound(GUST, -15.0, 0.83)
	_flash()
	await _wait(0.8)
	_sound(_thunder, -7.0)
	var sister: CharacterModel = _clem.get_node(^"Model/Character") as CharacterModel
	var expression: FacePerformer = sister.get_node_or_null(^"Face") as FacePerformer
	if expression != null:
		expression.set_mood(&"worried", 0.72, 0.25)
		expression.gaze_at(_player, 0.12)
	_shot(Vector3(-1.89, 4.91, -1.47), Vector3(-0.68, 4.74, -2.14), 39.0)
	# Cut away to Clem while he sits up on the edge of the mattress.
	hero.position = before
	hero.set_process(true)
	hero.direct(&"Sitting_Idle", &"loop")
	hero.settle_direct(0.5)
	_player.face_towards(_player.global_position + Vector3.RIGHT)
	await get_tree().process_frame
	if hero.skeleton != null:
		var hips: int = hero.skeleton.find_bone(hero.bone_name("pelvis"))
		if hips >= 0:
			var centre: Vector3 = hero.skeleton.to_global(hero.skeleton.get_bone_global_pose(hips).origin)
			hero.global_position += _house.to_global(Vector3(-2.53, 4.39, -2.76)) - centre
	hero.reset_physics_interpolation()
	hero.watch = _clem
	hero.turn_head(0.72, 0.56)
	await _wait(1.2)
	_sound(BELL, -6.0, 0.77)
	_alarm = _sound(PEAL, -10.0, 1.08)
	var doorway: Marker3D = Marker3D.new()
	_house.add_child(doorway)
	doorway.position = DOOR + Vector3.UP * 1.3
	sister.watch = doorway
	sister.turn_head(0.32, 0.36)
	if expression != null:
		expression.gaze_at(sister.watch, 0.1)
	await _wait(0.87)
	_shot(Vector3(-1.54, 4.94, -0.92), Vector3(-1.43, 4.55, -2.36), 62.0)
	await Voice.talk(_walk.conversation, &"start")
	hero.turn_head(0.0, 0.3)
	hero.watch = null
	hero.direct(&"Sitting_Exit")
	create_tween().tween_property(hero, "position", before, 0.95)
	sister.turn_head(0.0)
	sister.watch = null
	if expression != null:
		expression.release()
	doorway.queue_free()
	_clem.face_towards(_house.to_global(DOOR))
	_sound(BELL, -8.0, 0.8)
	await Voice.talk(_walk.conversation, &"harbour_bell")
	hero.release_pose()
	_player.face_towards(_house.to_global(DOOR))
	_shot(Vector3(-1.55, 4.82, -1.16), Vector3(-1.61, 4.58, 2.95), 54.0)
	await _wait(0.65)
	# On the switchback the player behind Clem can be mistaken for someone
	# blocking the next leg, leaving both twins stuck on the bottom step.
	var space: float = _twin_walk.personal_space
	_twin_walk.personal_space = 0.0
	var reach: Interactable3D = _clem.get_node(^"Reach") as Interactable3D
	var was_enabled: bool = reach.enabled
	reach.enabled = false
	_twin_walk.speed = 2.65
	var door: NellsDoor = _house.get_node(^"KitchenDoorway") as NellsDoor
	door.waiting_for_warning = true
	_twin_walk.walk_via(_way_down(), Vector3.RIGHT)
	await _wait(0.7)
	_player.camera_rig.look_along(Vector3.BACK)
	previous.make_current()
	_walk.hud.show()
	_player.controls_enabled = true
	# Keep control through the descent. Nell needs to see both twins.
	while true:
		await get_tree().physics_frame
		var here: Vector3 = _house.to_local(_player.global_position)
		if ready_for_warning(here, _house.to_local(_clem.global_position)):
			break
	_player.controls_enabled = false
	_player.reset_motion()
	_walk.hud.hide()
	_twin_walk.stop()
	_twin_walk.personal_space = space
	reach.enabled = was_enabled
	_camera.make_current()
	await _front_door()
	_clem.face_towards(_player.global_position)
	_player.face_towards(_clem.global_position)
	_twins_in_kitchen()
	await Voice.talk(_walk.conversation, &"alone")
	_clem.rest()
	_twin_walk.walk_to_point(_house.to_global(Vector3(-0.18, 0.03, -2.89)), Vector3.BACK)
	_player.face_towards(_house.to_global(THRESHOLD))
	_player.camera_rig.look_along(Vector3.RIGHT)
	previous.make_current()
	_camera.queue_free()
	_walk.hud.show()
	_leaving = true
	door.waiting_for_warning = false
	_player.controls_enabled = true


func _head(model: CharacterModel, fallback: Vector3) -> Vector3:
	var rig: Skeleton3D = model.skeleton
	if rig != null:
		var bone: int = rig.find_bone(model.bone_name("Head"))
		if bone >= 0:
			return _house.to_local(rig.to_global(rig.get_bone_global_pose(bone).origin))
	return fallback


func _latch() -> void:
	_facade.lift_latch()
	_sound(CATCH, -9.0, 0.64)
	await _wait(0.29)
	_sound(Recordings.clip(Recordings.SHUTTER, SLAM), -11.0, 1.04)


func _front_door() -> void:
	var inside: Vector3 = Vector3(0.53, 0.02, -3.05)
	_shot(Vector3(-1.1, 1.54, -1.24), Vector3(0.42, 1.07, -3.85), 50.0)
	# Settle Clem clear of the stair post while the camera holds on the latch.
	_clem.global_position = _house.to_global(KITCHEN)
	_clem.reset_physics_interpolation()
	_clem.face_towards(_house.to_global(inside))
	# A player who raced to the latch can otherwise block Nell's first step.
	var here: Vector3 = _house.to_local(_player.global_position)
	if here.x > -0.7 and here.z < -2.0:
		_player.global_position = _house.to_global(Vector3(-1.34, 0.03, -2.1))
		_player.reset_physics_interpolation()
	_player.face_towards(_house.to_global(inside))
	await _wait(2.0)
	_latch()
	await _wait(0.52)
	_facade.swing_door(true)
	_sound(GUST, -6.0, 1.42)
	_sound(SLAM, -6.0, 0.63)
	var spill: OmniLight3D = OmniLight3D.new()
	spill.light_color = Color("94bcff")
	spill.omni_range = 4.6
	spill.light_energy = 3.8
	_house.add_child(spill)
	spill.position = Vector3(0.72, 1.85, -3.69)
	await _wait(0.34)
	_nell.set_present(true)
	_nell.global_position = _house.to_global(THRESHOLD)
	# The walker turns the body, while face_towards turns its child model.
	# Align both before the first stride so they never counter-rotate.
	_face_for_stride(inside)
	_nell_walk.speed = 2.25
	_nell_walk.walk_to_point(_house.to_global(inside))
	await _wait(0.65)
	_nell_walk.stop()
	_nell.face_towards(_house.to_global(THRESHOLD))
	_facade.swing_door(false)
	create_tween().tween_property(spill, "light_energy", 0.0, 0.43)
	await _wait(0.42)
	_sound(SLAM, -3.0, 0.55)
	spill.queue_free()
	var grip: Marker3D = Marker3D.new()
	_house.add_child(grip)
	grip.position = Vector3(0.29, 1.16, -3.78)
	_cook.reach_for = grip
	create_tween().tween_property(_cook, "reach", 1.0, 0.24)
	await _wait(0.3)
	_latch()
	# Hold on her back. She listens before checking for the children.
	await _wait(1.64)
	await create_tween().tween_property(_cook, "reach", 0.0, 0.24).finished
	_cook.reach_for = null
	_nell.face_towards(_house.to_global(FOOT))
	_shot(Vector3(-1.37, 1.44, -2.38), Vector3(0.5, 1.41, -3.06), 42.0)
	await Voice.talk(_walk.conversation, &"awake")
	grip.global_position = _lamp.global_position + Vector3.UP * 0.16
	_cook.reach_for = grip
	create_tween().tween_property(_cook, "reach", 1.0, 0.46)
	await _wait(0.5)
	_cook.hand_grip = 1.0
	set_process(true)
	_sound(CATCH, -10.0, 0.9)
	create_tween().tween_property(_cook, "reach", 0.0, 0.6)
	await Voice.talk(_walk.conversation, &"hurry")
	_cook.reach_for = null
	grip.queue_free()
	_twins_in_kitchen()
	await Voice.talk(_walk.conversation, &"this")
	_shot(Vector3(-1.47, 1.46, -2.61), Vector3(0.48, 1.32, -3.05), 40.0)
	await Voice.talk(_walk.conversation, &"stay")
	_nell.face_towards(_house.to_global(THRESHOLD))
	await _wait(0.78)
	_nell.face_towards(_house.to_global(FOOT))
	await Voice.talk(_walk.conversation, &"whatever")
	_shot(Vector3(-1.1, 1.54, -1.24), Vector3(0.42, 1.07, -3.85), 50.0)
	_nell.face_towards(_house.to_global(THRESHOLD))
	_latch()
	await _wait(0.36)
	_facade.swing_door(true)
	await _wait(0.39)
	_face_for_stride(THRESHOLD)
	_nell_walk.walk_to_point(_house.to_global(THRESHOLD))
	await _wait(0.51)
	_nell_walk.stop()
	_facade.swing_door(false)
	set_process(false)
	_cook.hand_grip = 0.0
	_nell.set_present(false)
	_lamp.queue_free()
	await _wait(0.44)
	_sound(SLAM, -4.0, 0.57)
	await _wait(2.0)
	_latch()
	await _wait(1.18)


func _face_for_stride(destination: Vector3) -> void:
	_nell.rest()
	var model: Node3D = _cook.get_parent() as Node3D
	model.rotation.y = 0.0
	var target: Vector3 = _house.to_global(destination)
	target.y = _nell.global_position.y
	if not _nell.global_position.is_equal_approx(target):
		_nell.look_at(target)
	_nell.reset_physics_interpolation()


func _twins_in_kitchen() -> void:
	_shot(Vector3(-0.57, 1.4, -3.37), Vector3(-2.63, 1.04, -2.56), 42.0)


func _way_down() -> PackedVector3Array:
	return PackedVector3Array([
		_house.to_global(DOOR), _house.to_global(LANDING), _house.to_global(STAIRS),
		_house.to_global(Vector3(-3.19, 3.64, 2.6)), _house.to_global(FOOT),
		_house.to_global(Vector3(-3.19, 0.03, -3.17)), _house.to_global(KITCHEN)
	])


func _process(_delta: float) -> void:
	var hand: Node3D = _cook.left_hand
	if is_instance_valid(hand):
		_lamp.global_position = hand.to_global(_cook.palm_contact(true))
	else:
		_lamp.global_position = _nell.to_global(Vector3(-0.36, 0.92, -0.23))


func _dim_rooms() -> void:
	var tint: CanvasLayer = CanvasLayer.new()
	tint.layer = 0
	add_child(tint)
	var shade: ColorRect = ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color("06153870")
	tint.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outside.connect(tint.queue_free, CONNECT_ONE_SHOT)
	for room: Node3D in [_house, _house.get_node(^"Upstairs") as Node3D]:
		for light: Node in room.get_children():
			if light is Light3D:
				(light as Light3D).light_energy *= 0.04
	var moon: OmniLight3D = OmniLight3D.new()
	moon.light_color = Color("92baff")
	moon.light_energy = 1.39
	moon.omni_range = 5.0
	moon.position = Vector3(-1.38, 5.32, -3.52)
	_house.add_child(moon)
	# Soft reflected light from the shelf candle reaches the stair foot.
	var bounce: OmniLight3D = OmniLight3D.new()
	bounce.position = Vector3(-2.02, 1.86, -3.52)
	bounce.light_color = Color("ffcca1")
	bounce.light_energy = 0.83
	bounce.omni_range = 2.7
	_house.add_child(bounce)
	_lamp = LAMP.instantiate() as Lantern
	_lamp.scale = Vector3.ONE * 0.68
	_lamp.light_energy = 1.7
	_lamp.light_range = 3.1
	_lamp.casts_shadows = false
	add_child(_lamp)
	_lamp.global_position = _house.to_global(Vector3(-0.07, 1.33, -3.67))


func _flash() -> void:
	var flash: OmniLight3D = OmniLight3D.new()
	flash.light_color = Color("dae9ff")
	flash.light_energy = 6.0
	flash.omni_range = 6.0
	flash.position = Vector3(-1.47, 5.44, -3.56)
	_house.add_child(flash)
	var pulse: Tween = create_tween()
	pulse.tween_property(flash, "light_energy", 0.0, 0.52).set_trans(Tween.TRANS_EXPO)
	pulse.tween_callback(flash.queue_free)


func _shot(eye: Vector3, target: Vector3, fov: float) -> void:
	_camera.position = eye
	_camera.look_at(_house.to_global(target))
	_camera.fov = fov
	_camera.reset_physics_interpolation()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _sound(clip: AudioStream, db: float, pitch: float = 1.0) -> AudioStreamPlayer:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(sound)
	sound.stream = clip
	sound.volume_db = db
	sound.pitch_scale = pitch
	sound.finished.connect(sound.queue_free)
	sound.play()
	return sound
