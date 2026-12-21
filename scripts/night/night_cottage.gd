extends Node
## From the beds to the front latch. The normal kitchen doorway still performs
## the actual exit so the player's camera and the window portals follow along.

signal outside

const Voice = preload("res://scripts/night/night_voice.gd")
const Bedtime = preload("res://scripts/intro/twins_bedtime.gd")
const LAMP: PackedScene = preload("res://scenes/prototype/props/lantern.tscn")
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const PEAL: AudioStream = preload("res://assets/audio/intro/island_bells.mp3")
const SLAM: AudioStream = preload("res://assets/audio/combat/impactWood_light_002.ogg")
const LANDING: Vector3 = Vector3(-1.56, 3.64, 2.99)
const DOOR: Vector3 = Vector3(-1.56, 3.64, -0.52)
const STAIRS: Vector3 = Vector3(-3.19, 3.64, 2.91)
const FOOT: Vector3 = Vector3(-3.19, 0.03, -2.7)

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
var _thunder: AudioStreamWAV


func setup(world: Node3D, player: Player3D) -> void:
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
	_nell.global_position = _house.to_global(LANDING)
	_nell.rotation.y = 0.0
	_clem.global_position = _house.to_global(Vector3(-0.47, 3.64, -2.04))
	_clem.rotation.y = PI * 0.5
	_player.global_position = _house.to_global(Vector3(-2.02, 3.64, -2.28))
	for slot: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(slot) == null and _player.toolbar.get_item(slot) == null:
			_player.toolbar.select(slot)
			break
	var hero: CharacterModel = _player.get_node(^"Model/Character") as CharacterModel
	var before: Vector3 = hero.position
	hero.direct(&"Sitting_Idle", &"loop")
	hero.settle_direct(0.5)
	_clem.face_towards(_player.global_position)
	_player.face_towards(_player.global_position + Vector3.RIGHT)
	await get_tree().process_frame
	if hero.skeleton != null:
		var hips: int = hero.skeleton.find_bone(hero.bone_name("pelvis"))
		if hips >= 0:
			var centre: Vector3 = hero.skeleton.to_global(hero.skeleton.get_bone_global_pose(hips).origin)
			hero.global_position += _house.to_global(Vector3(-2.53, 4.39, -2.76)) - centre
	for person: Node3D in [_nell, _clem, _player]:
		person.reset_physics_interpolation()
	_dim_rooms()
	_thunder = _rumble()
	_sound(BELL, -5.0, 0.76)
	var previous: Camera3D = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.near = 0.025
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_house.add_child(_camera)
	_shot(Vector3(-1.52, 4.78, -0.66), Vector3(-1.55, 4.49, -2.36), 58.0)
	_camera.make_current()
	await _wait(1.15)
	_alarm = _sound(PEAL, -9.0, 1.08)
	var bed: Bedtime = _house.get_node(^"Bedtime") as Bedtime
	bed.wake_up()
	await _wait(0.65)
	_flash()
	await _wait(0.4)
	_sound(_thunder, -4.0)
	await Voice.talk(_walk.conversation, &"start")
	hero.direct(&"Sitting_Exit")
	create_tween().tween_property(hero, "position", before, 0.95)
	_nell_walk.speed = 2.15
	_nell_walk.walk_to_point(_house.to_global(DOOR))
	_clem.face_towards(_house.to_global(DOOR))
	_sound(BELL, -7.0, 0.8)
	await Voice.talk(_walk.conversation, &"harbour_bell")
	# A quick reader can finish the line before Nell reaches the landing.
	var arrival: SceneTreeTimer = get_tree().create_timer(2.0, false)
	while _nell_walk.is_walking and arrival.time_left > 0.0:
		await get_tree().physics_frame
	hero.release_pose()
	_player.face_towards(_house.to_global(DOOR))
	_shot(Vector3(-1.56, 4.59, -2.86), Vector3(-1.56, 4.85, -0.52), 42.0)
	_nell.face_towards(_player.global_position)
	await Voice.talk(_walk.conversation, &"awake")
	_nell.face_towards(_clem.global_position)
	await Voice.talk(_walk.conversation, &"hurry")
	_shot(Vector3(-1.5, 5.08, -1.09), Vector3(-0.65, 4.68, -2.13), 40.0)
	await Voice.talk(_walk.conversation, &"this")
	_shot(Vector3(-1.71, 4.87, -2.09), Vector3(-1.53, 4.94, -0.55), 40.0)
	_nell.face_towards(_player.global_position)
	await Voice.talk(_walk.conversation, &"stay")
	_nell.rest()
	_nell_walk.walk_to_point(_house.to_global(Vector3(-1.57, 3.64, 0.65)), Vector3.FORWARD)
	await _wait(1.05)
	await Voice.talk(_walk.conversation, &"whatever")
	_nell_walk.walk_via(_way_down())
	_shot(Vector3(-1.55, 4.82, -1.16), Vector3(-1.61, 4.58, 2.95), 54.0)
	await _wait(2.35)
	_shot(Vector3(-1.55, 4.68, -0.72), Vector3(-1.17, 4.64, -2.28), 59.0)
	_clem.face_towards(_player.global_position)
	_player.face_towards(_clem.global_position)
	await _wait(1.65)
	_nell_walk.stop()
	_nell.set_present(false)
	_lamp.queue_free()
	set_process(false)
	_sound(SLAM, -6.0, 0.54)
	await Voice.talk(_walk.conversation, &"alone")
	_clem.rest()
	_twin_walk.speed = 2.65
	var path: PackedVector3Array = _way_down()
	path.insert(0, _house.to_global(Vector3(-1.12, 3.64, -1.72)))
	path.insert(1, _house.to_global(DOOR))
	_twin_walk.walk_via(path, Vector3.BACK)
	await _wait(1.2)
	_player.face_towards(_house.to_global(DOOR))
	_player.camera_rig.look_along(Vector3.BACK)
	previous.make_current()
	_camera.queue_free()
	_walk.hud.show()
	_leaving = true
	_player.controls_enabled = true


func _way_down() -> PackedVector3Array:
	return PackedVector3Array([
		_house.to_global(LANDING), _house.to_global(STAIRS),
		_house.to_global(Vector3(-3.19, 3.64, 2.6)), _house.to_global(FOOT),
		_house.to_global(Vector3(-0.18, 0.03, -2.89))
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
	_lamp = LAMP.instantiate() as Lantern
	_lamp.scale = Vector3.ONE * 0.68
	_lamp.light_energy = 1.7
	_lamp.light_range = 3.1
	_lamp.casts_shadows = false
	add_child(_lamp)
	set_process(true)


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


# Two low-passed noise bands for the distant rolling thunder after the flash.
func _rumble() -> AudioStreamWAV:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 771
	var clip: AudioStreamWAV = AudioStreamWAV.new()
	clip.mix_rate = 11025
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(clip.mix_rate * 8)
	var low: float = 0.0
	var mid: float = 0.0
	for i: int in clip.mix_rate * 4:
		var t: float = float(i) / clip.mix_rate
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.063)
		mid = lerpf(mid, low, 0.1)
		var roll: float = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.3, 4.0, t))
		var sample: float = (mid * 3.4 + low * exp(-5.0 * t)) * roll
		bytes.encode_s16(i * 2, clampi(roundi(sample * 32767.0), -32767, 32767))
	clip.data = bytes
	return clip
