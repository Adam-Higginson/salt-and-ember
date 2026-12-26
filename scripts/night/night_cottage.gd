extends Node
## From the beds to the front latch. The normal kitchen doorway still performs
## the actual exit so the player's camera and the window portals follow along.

signal outside

const Recordings = preload("res://scripts/night/night_recordings.gd")
const ROOF_DB: float = -10.0
const GUST: AudioStream = preload("res://assets/audio/sea/soft_wind.wav")
const Thunder = preload("res://scripts/night/night_thunder.gd")
const NightStage = preload("res://scripts/night/night_stage.gd")
const House = preload("res://scripts/night/night_house.gd")
const Bedtime = preload("res://scripts/intro/twins_bedtime.gd")
const Visitor = preload("res://scripts/night/night_visitor.gd")
const NellsDoor = preload("res://scripts/intro/nells_door.gd")
const DoorPull = preload("res://scripts/night/door_pull.gd")
const LAMP: PackedScene = preload("res://scenes/prototype/props/lantern.tscn")
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const PEAL: AudioStream = preload("res://assets/audio/intro/island_bells.mp3")
const LANDING: Vector3 = Vector3(-1.56, 3.64, 2.99)
const DOOR: Vector3 = Vector3(-1.56, 3.64, -0.52)
## Where Nell stands to wake you, and where she stops at the front door.
const NELL_AT_BED: Vector3 = Vector3(-2.0, 3.64, -3.0)
## And where she stands when the bedroom door opens, seen from the beds.
const NELL_ON_LANDING: Vector3 = Vector3(-1.62, 3.64, 0.3)
const DOOR_EYE: Vector3 = Vector3(-1.47, 4.42, -3.5)
const DOOR_TARGET: Vector3 = Vector3(-1.56, 4.6, -1.2)
## Down at the height of a mattress, where the light comes in.
const UNDER_THE_DOOR_EYE: Vector3 = Vector3(-1.5, 4.12, -2.8)
const UNDER_THE_DOOR: Vector3 = Vector3(-1.6, 4.0, -1.2)
## The bedroom before anyone has lit anything.
const ASLEEP: Color = Color(0.6, 0.68, 0.95)
const TWIN_PILLOW: Vector3 = Vector3(0.36, 4.32, -3.3)
const INSIDE: Vector3 = Vector3(0.53, 0.02, -3.05)
# Nearly square on to the front door, so she is seen against it and through it.
const LEAVING_EYE: Vector3 = Vector3(-0.55, 1.72, 0.75)
const LEAVING_TARGET: Vector3 = Vector3(0.5, 1.02, -3.8)
# Where she stands to open the door, and just past it, where she turns to pull it shut.
# Off into the rain: down the steps and away, left of the flower pots, which hide
# whoever walks behind them.
const WAY_OUT: Array[Vector3] = [Vector3(0.65, 0, -4.6), Vector3(0.65, 0, -6.3),
		Vector3(2.3, 0, -9.0)]
const NELL_EYE: Vector3 = Vector3(-0.55, 1.3, -2.05)
const THRESHOLD: Vector3 = Vector3(0.7, 0.02, -3.94)
## How near the front door her lantern lights the far side of it too.
const SPILL_REACH: float = 3.0
## Where Nell's lamp hand is held as they walk, and how far the arm goes to it.
const LAMP_GRIP: Vector3 = Vector3(-0.36, 0.95, -0.3)
const LAMP_REACH: float = 0.45
## The same by the front door: up clear of the window seat, and back off the wall, where the
## lamp and the rod it hangs by would be inside the plaster.
const DOOR_GRIP: Vector3 = Vector3(-0.42, 1.14, -0.08)
const DOOR_REACH: float = 0.9
const KITCHEN: Vector3 = Vector3(-2.11, 0.03, -2.25)

## Everything between Nell leaving and Vale getting you out.
var house_night: House = House.new()
## The beat to start on, for trying one without playing up to it.
var first_beat: StringName = &"window"
## Whether Nell has woken you and gone already, for going back to a save.
var up_already: bool = false
var _house: Node3D
var _walk: HomeWalk
var _player: Player3D
var _clem: Crewmate
var _nell: Crewmate
var _cook: CharacterModel
var _twin_walk: GroundWalker
var _nell_walk: GroundWalker
var _supper: Node
var _stage: NightStage = NightStage.new()
var _lamp: Lantern
# Where their lantern arm is held.
var _grip: Marker3D
## The lantern's light as it falls through the front door, on the other side of it.
var _spill: OmniLight3D
var _leaving: bool = false
var _heard_song: bool = false
var _alarm: AudioStreamPlayer
var _thunder: AudioStream
var _roof: AudioStreamPlayer


func setup(world: Node3D, player: Player3D) -> void:
	_house = world.get_node(^"NellsCottage") as Node3D
	_walk = world.get_node(^"Walk") as HomeWalk
	_player = player
	add_child(_stage)
	_stage.setup(world, player)
	add_child(house_night)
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
		house_night.stop_following()
		_twin_walk.stop()
		_twin_walk.follow_ground = true
		_clem.talk = &""
		if is_instance_valid(_roof):
			var fade: Tween = create_tween()
			fade.tween_property(_roof, "volume_db", -60.0, .65)
			fade.tween_callback(_roof.queue_free)
		_stage.storm.finish()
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
	hero.scarf_off = true
	var sleeper: ShapeFace = hero.get_node_or_null(^"Face") as ShapeFace
	if sleeper != null:
		sleeper.eyes_closed = true
	await get_tree().process_frame
	var pillow: Vector3 = Vector3(-3.0, 4.32, -3.32)
	hero.global_position += _house.global_basis * (pillow - _head(hero, pillow))
	for person: Node3D in [_nell, _clem, _player]:
		person.reset_physics_interpolation()
	_dim_rooms()
	_stage.begin(_house.get_parent() as Node3D)
	# Nell is wearing the yellow coat that hangs here.
	(_house.get_node(^"Dressing/Entrance/Oilskins") as Node3D).hide()
	_thunder = Recordings.clip(Recordings.ROLL, Thunder.new())
	var rain: AudioStream = Recordings.clip(Recordings.ROOF)
	if rain != null:
		_roof = _sound(rain, -20.0)
		_stage.hear_roof(_roof, ROOF_DB)
		_stage.lull(0.0, 2.8)
	var previous: Camera3D = get_viewport().get_camera_3d()
	var door: NellsDoor = _house.get_node(^"KitchenDoorway") as NellsDoor
	door.waiting_for_warning = true
	await _wait(0.24)
	if first_beat == &"window" and not up_already:
		await _wake(hero, sleeper, pillow, before)
		await _left_behind(previous)
	else:
		_skip_to_the_kitchen(hero, before)
		_stage.put(_player, KITCHEN, INSIDE)
		_stage.put(_clem, Vector3(-1.35, 0.03, -2.2), INSIDE)
		previous.make_current()
	house_night.setup(_house.get_parent() as Node3D, _stage)
	await house_night.play(first_beat)
	_stage.drop_camera()
	_leaving = true
	door.waiting_for_warning = false


func _skip_to_the_kitchen(hero: CharacterModel, before: Vector3) -> void:
	hero.position = before
	hero.set_process(true)
	hero.release_pose()
	hero.scarf_off = false
	var face: ShapeFace = hero.get_node_or_null(^"Face") as ShapeFace
	if face != null:
		face.eyes_closed = false
	_lamp.queue_free()
	(_house.get_node(^"Bedtime") as Bedtime).wake_up()


# You wake because something outside the room did not want to wake you. Nobody
# comes in until you have had time to think about who it is, and it is Nell,
# already dressed to go out. She makes it sound like nothing.
func _wake(hero: CharacterModel, sleeper: ShapeFace, pillow: Vector3, before: Vector3) -> void:
	var visitor: Visitor = Visitor.new()
	visitor.shut(_house, _stage)
	_cook.outfit_name = &"raincoat"
	_lamp.set_glow(0.0)
	var twin: CharacterModel = _clem.get_node(^"Model/Character") as CharacterModel
	var twin_before: Vector3 = twin.position
	var twin_face: ShapeFace = twin.get_node_or_null(^"Face") as ShapeFace
	await _lie_down(twin, twin_face)
	_stage.shot(pillow + Vector3(0.35, 0.63, 0.22), pillow + Vector3(0, 0.07, -0.04), 32.0)
	(_house.get_node(^"Bedtime") as Bedtime).wake_up()
	_stage.darken(ASLEEP, 0.1)
	_stage.dim_the_air(0.12, 0.1)
	_stage.lull(-4.0, 3.0)
	await _wait(3.0)
	visitor.step(0, -7.0)
	await _wait(2.9)
	visitor.step(1, -3.0)
	await _wait(0.7)
	if sleeper != null:
		sleeper.eyes_closed = false
	_stage.mood(_player, &"worried", 0.6)
	# Long enough to decide you imagined it.
	await _wait(2.6)
	twin.global_position += _house.global_basis * (TWIN_PILLOW - _head(twin, TWIN_PILLOW))
	_clem.reset_physics_interpolation()
	_stage.shot(TWIN_PILLOW + Vector3(-0.22, 0.63, 0.35), TWIN_PILLOW + Vector3(0.04, 0.07, 0), 32.0)
	await _wait(0.9)
	visitor.step(2, 0.0)
	await _wait(0.45)
	if twin_face != null:
		twin_face.eyes_closed = false
	_stage.mood(_clem, &"worried", 0.8)
	await _wait(1.5)
	await _stage.say(&"on_the_stairs")
	await _wait(0.4)
	_stage.shot(UNDER_THE_DOOR_EYE, UNDER_THE_DOOR, 62.0)
	_stage.creep(0.3, 13.0)
	await _wait(1.1)
	await visitor.light_comes(2.6)
	await visitor.feet_stop()
	# And then they just stand there.
	_stage.lull(-9.0, 1.5)
	await _wait(3.2)
	_stage.shot(Vector3(-1.72, 4.74, -1.78), Vector3(-2.02, 4.62, -1.2), 34.0)
	await _wait(0.5)
	await visitor.turn_ring()
	await _wait(0.35)
	_stage.put(_nell, NELL_ON_LANDING, DOOR_EYE)
	_nell.set_present(true)
	_hold_lamp()
	var dark: StandardMaterial3D = visitor.in_shadow(_nell)
	_stage.shot(DOOR_EYE + Vector3(0, 0, 0.3), DOOR_TARGET, 54.0)
	await visitor.open(3.4)
	await _wait(0.5)
	_silhouette()
	_stage.storm.strike(1.3, -8.0)
	await _wait(1.5)
	_stage.lull(0.0, 2.0)
	create_tween().tween_method(_lamp.set_glow, 0.0, 1.0, 0.8)
	visitor.out_of_shadow(_nell, dark, 0.8)
	twin.position = twin_before
	twin.set_process(true)
	# Standing leaves the shoulders as lying down had them, so start afresh.
	if twin.skeleton != null:
		twin.skeleton.reset_bone_poses()
	twin.direct(&"Idle", &"loop")
	twin.settle_direct(0.5)
	_clem.face_towards(_house.to_global(NELL_AT_BED))
	_clem.reset_physics_interpolation()
	_stage.darken(House.EVENING, 2.0)
	_stage.dim_the_air(_house.get_world_3d().environment.ambient_light_energy, 2.0)
	_stage.shot(Vector3(-1.86, 5.02, -1.5), NELL_ON_LANDING + Vector3(0, 1.4, 0), 36.0)
	await _wait(0.9)
	await _stage.say(&"only_me")
	_stage.put(_nell, NELL_AT_BED, pillow)
	visitor.queue_free()
	_stage.camera.environment = null
	_stage.shot(Vector3(-3.42, 4.86, -2.52), NELL_AT_BED + Vector3(0, 1.14, 0.06), 52.0)
	_sound(BELL, -24.0, 0.62)
	_beacon_sweep(1.0)
	await _wait(1.6)
	await _stage.say(&"start")
	_beacon_sweep(0.45)
	# Cut away to Clem while the player sits up on the edge of the mattress.
	_stage.shot(Vector3(-1.89, 4.91, -1.47), Vector3(-0.68, 4.74, -2.14), 39.0)
	_stage.mood(_clem, &"worried", 0.72)
	hero.position = before
	hero.set_process(true)
	hero.direct(&"Sitting_Idle", &"loop")
	hero.settle_direct(0.5)
	_player.face_towards(_player.global_position + Vector3.RIGHT)
	await get_tree().process_frame
	if hero.skeleton != null:
		var hips: int = hero.skeleton.find_bone(hero.bone_name("pelvis"))
		if hips >= 0:
			var centre: Vector3 = hero.skeleton.to_global(
					hero.skeleton.get_bone_global_pose(hips).origin)
			hero.global_position += _house.to_global(Vector3(-2.53, 4.39, -2.76)) - centre
	hero.reset_physics_interpolation()
	await _wait(1.1)
	_sound(BELL, -8.0, 0.77)
	_alarm = _sound(PEAL, -16.0, 1.08)
	await _wait(1.2)
	_stage.put(_nell, Vector3(-1.5, 3.64, -1.62), Vector3(-2.4, 0, -2.7))
	_stage.shot(Vector3(-2.45, 5.05, -3.35), Vector3(-1.0, 4.62, -1.4), 48.0)
	await _stage.say(&"harbour_bell")
	_flash()
	await _wait(1.0)
	_sound(_thunder, -7.0)
	await _stage.say(&"big_coat")
	(_clem.get_node(^"Model/Character") as CharacterModel).release_pose()
	hero.direct(&"Sitting_Exit")
	create_tween().tween_property(hero, "position", before, 0.95)
	_stage.send(_nell, PackedVector3Array([DOOR, LANDING]), 1.9)
	await _wait(2.6)
	hero.release_pose()
	hero.scarf_off = false
	# On the cut to the next shot, so it is never seen to appear.
	twin.scarf_off = false


# The last safe adult leaving. You see her face while she says it, and then you
# see her go: out, along the front of the house, and away into the rain.
func _left_behind(previous: Camera3D) -> void:
	_stage.put(_player, Vector3(-1.62, 0.03, -1.15), INSIDE)
	_stage.put(_clem, Vector3(-0.95, 0.03, -0.95), INSIDE)
	_stage.put(_nell, INSIDE, Vector3(-1.4, 0, -1.6))
	_stage.shot(LEAVING_EYE, LEAVING_TARGET, 50.0)
	await _wait(2.3)
	_stage.shot(NELL_EYE, INSIDE + Vector3(0, 1.36, 0), 33.0)
	_stage.mood(_nell, &"worried", 0.75)
	await _wait(0.5)
	await _stage.say(&"stay")
	await _wait(1.2)
	await _stage.say(&"whatever")
	await _wait(0.7)
	_stage.shot(LEAVING_EYE, LEAVING_TARGET, 50.0)
	# Up to the door, its ring in their hand, out into the rain and gone (#995).
	_move_lamp_arm(DOOR_GRIP, DOOR_REACH, 0.0)
	_stage.send(_nell, PackedVector3Array([DoorPull.STAND]), 1.3, Vector3.FORWARD)
	while _nell_walk.is_walking:
		await get_tree().process_frame
	await _wait(0.2)
	await _open_by_hand()
	# Down again once they are past the seat.
	_move_lamp_arm(LAMP_GRIP, LAMP_REACH, 0.35)
	_stage.send(_nell, PackedVector3Array([Vector3(0.5, 0.02, -3.4), THRESHOLD]), 1.2,
			Vector3.ZERO, true)
	while _nell_walk.is_walking:
		await get_tree().process_frame
	_stage.send_outside(_nell, PackedVector3Array(WAY_OUT), 1.25, Vector3.ZERO, true)
	_warmth_behind()
	# Out to the side, where it is the last thing seen going into the dark.
	create_tween().tween_property(_grip, "position", Vector3(-0.46, 1.28, -0.12), 0.7) \
			.set_trans(Tween.TRANS_SINE)
	await _wait(3.8)
	# The wind takes it and bangs it to behind them.
	_sound(GUST, -4.0, 1.2)
	await _stage.shut_door()
	_nell_walk.stop()
	_nell_walk.follow_ground = false
	_cook.reach = 0.0
	_cook.reach_for = null
	_cook.hand_grip = 0.0
	_nell.set_present(false)
	_cook.outfit_name = &""
	_lamp.queue_free()
	await _wait(1.1)
	await _stage.latch()
	if is_instance_valid(_alarm):
		create_tween().tween_property(_alarm, "volume_db", -26.0, 6.0)
	# Nobody says anything. The house gets on with its own noises.
	await _wait(6.0)
	_stage.put(_player, KITCHEN, INSIDE)
	_stage.put(_clem, Vector3(-1.35, 0.03, -2.2), INSIDE)
	previous.make_current()


func _move_lamp_arm(to: Vector3, reach: float, after: float) -> void:
	var move: Tween = create_tween().set_parallel()
	move.tween_property(_grip, "position", to, 0.6).set_trans(Tween.TRANS_SINE).set_delay(after)
	move.tween_property(_cook, "reach", reach, 0.6).set_trans(Tween.TRANS_SINE).set_delay(after)


# Takes the ring, turns it and pulls, stepping back, then leaves the door to the wind.
func _open_by_hand() -> void:
	var animator: CrewAnimator = _nell.get_node(^"Animator") as CrewAnimator
	_cook.watch = null
	if not animator.direct(DoorPull.CLIP, &"hold"):
		_stage.open_door()
		return
	# The clip holds the lamp arm itself, bent and with the hand right. The game's hold
	# would pull it straight and turn the hand about.
	create_tween().tween_property(_cook, "reach", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	var ring: Node3D = _stage.facade.door_ring()
	var rest: Transform3D = ring.transform
	var latched: bool = false
	var pulling: bool = false
	var t: float = 0.0
	var length: float = _cook.clip_length(DoorPull.CLIP)
	# Once their bones are posed, so the ring is never a frame behind the hand.
	var into_hand: Callable = func() -> void:
		var frame: Node3D = ring.get_parent() as Node3D
		# The clip's own time: a lambda keeps the `t` it was made with.
		DoorPull.turn_ring(ring, rest, _cook.clip_time(),
				frame.to_local(DoorPull.hook_of(_cook.skeleton)))
	_cook.skeleton.skeleton_updated.connect(into_hand)
	while t < length - 0.02:
		await get_tree().physics_frame
		# physics_frame still fires while the game is paused.
		if get_tree().paused:
			continue
		t = minf(maxf(t + get_physics_process_delta_time(), _cook.clip_time()), length)
		_nell.global_position = _house.to_global(
				DoorPull.STAND + DoorPull.STEP_BACK * DoorPull.pulled(t))
		if not latched and t >= DoorPull.LATCH_AT:
			latched = true
			_stage.latch()
		if t >= DoorPull.PULL_FROM and t < DoorPull.LET_GO:
			if not pulling:
				pulling = true
				_stage.storm.door(true)
				_sound(GUST, -6.0, 1.42)
				_stage.storm.strike(1.0, -7.0)
			_stage.facade.drag_door(DoorPull.PULL_ANGLE * DoorPull.pulled(t))
		elif t >= DoorPull.LET_GO and pulling:
			pulling = false
			_stage.facade.swing_door(true)
	_cook.skeleton.skeleton_updated.disconnect(into_hand)
	ring.transform = rest
	_nell.reset_physics_interpolation()
	animator.release_pose()
	# At once, or the walk lets the arm drop onto the seat as it takes over.
	_cook.reach = DOOR_REACH


func _hold_lamp() -> void:
	var grip: Marker3D = Marker3D.new()
	_nell.get_node(^"Model").add_child(grip)
	grip.position = LAMP_GRIP
	_grip = grip
	_cook.reach_for = grip
	_cook.reach = LAMP_REACH
	_cook.hand_grip = 1.0
	set_process(true)


# Clem asleep, with their head on the other bed's pillow.
func _lie_down(twin: CharacterModel, face: ShapeFace) -> void:
	_clem.face_towards(_clem.global_position + _house.global_basis * Vector3.LEFT)
	twin.hold(&"LayToIdle", 0.0)
	twin.scarf_off = true
	if face != null:
		face.eyes_closed = true
	await get_tree().process_frame
	twin.global_position += _house.global_basis * (TWIN_PILLOW - _head(twin, TWIN_PILLOW))
	_clem.reset_physics_interpolation()


# The storm in the landing window, behind whoever has opened the door.
func _silhouette() -> void:
	var behind: OmniLight3D = OmniLight3D.new()
	behind.light_color = Color("b9cfff")
	behind.light_energy = 9.0
	behind.omni_range = 5.5
	behind.shadow_enabled = true
	behind.position = Vector3(-1.75, 5.35, 2.7)
	_house.add_child(behind)
	var flicker: Tween = create_tween()
	flicker.tween_property(behind, "light_energy", 1.5, 0.16)
	flicker.tween_property(behind, "light_energy", 7.0, 0.07)
	flicker.tween_property(behind, "light_energy", 0.0, 1.1).set_trans(Tween.TRANS_EXPO)
	flicker.tween_callback(behind.queue_free)


# The beacon's light going over the bedroom wall. It is weaker each time.
func _beacon_sweep(strength: float) -> void:
	var beam: SpotLight3D = SpotLight3D.new()
	beam.light_color = Color("ffe2b0")
	beam.light_energy = 0.0
	beam.spot_range = 7.0
	beam.spot_angle = 13.0
	_house.add_child(beam)
	beam.position = Vector3(-1.47, 5.05, -3.3)
	beam.rotation = Vector3(-0.04, PI + 0.95, 0)
	var turn: Tween = create_tween().set_parallel()
	turn.tween_property(beam, "rotation:y", PI - 0.95, 3.6)
	turn.tween_property(beam, "light_energy", 5.0 * strength, 1.2)
	turn.tween_property(beam, "light_energy", 0.0, 1.3).set_delay(2.3)
	turn.chain().tween_callback(beam.queue_free)


func _head(model: CharacterModel, fallback: Vector3) -> Vector3:
	var rig: Skeleton3D = model.skeleton
	if rig != null:
		var bone: int = rig.find_bone(model.bone_name("Head"))
		if bone >= 0:
			return _house.to_local(rig.to_global(rig.get_bone_global_pose(bone).origin))
	return fallback




# Carried after the pose is final each frame, or the lantern trails their hand by one.
# Their body may not be there yet when they pick it up, or at all without the art.
func _process(_delta: float) -> void:
	if not is_instance_valid(_cook) or _cook.skeleton == null:
		_carry_lamp()
	elif not _cook.skeleton.skeleton_updated.is_connected(_carry_lamp):
		_cook.skeleton.skeleton_updated.connect(_carry_lamp)


func _carry_lamp() -> void:
	if not is_instance_valid(_lamp) or _lamp.is_queued_for_deletion():
		return
	var hand: Node3D = _cook.left_hand
	var at: Vector3 = hand.to_global(_cook.palm_contact(true)) if is_instance_valid(hand) \
			else _nell.to_global(Vector3(-0.36, 0.92, -0.23))
	# Where she is drawn, not where the last tick put her: unless she has just been put
	# somewhere else, when what is drawn is still behind.
	var drawn: Transform3D = _nell.get_global_transform_interpolated()
	if drawn.origin.distance_to(_nell.global_position) > 0.5:
		drawn = _nell.global_transform
	_lamp.global_position = drawn * _nell.to_local(at)
	_spill_through_door()


# The house and the island are two places joined at the door. The lantern lights both, or
# Nell goes dark for a moment as she crosses.
func _spill_through_door() -> void:
	var light: OmniLight3D = _lamp.get_node(^"Light") as OmniLight3D
	if not is_instance_valid(_spill):
		_spill = light.duplicate() as OmniLight3D
		_spill.set_script(null)
		_spill.top_level = true
		_lamp.add_child(_spill)
	# The house is high above the island: which side she is on is plain from her height.
	var outside: bool = _house.to_local(_nell.global_position).y < -10.0
	var at: Vector3 = light.global_position
	var indoors: Vector3 = _stage.facade.indoors(at) if outside else at
	_spill.global_position = indoors if outside else _stage.facade.outdoors(at)
	_spill.light_energy = light.light_energy
	_spill.light_color = light.light_color
	_spill.omni_range = light.omni_range
	# Only by the door: nothing of it reaches through a wall.
	_spill.visible = light.visible \
			and _house.to_local(indoors).distance_to(THRESHOLD + Vector3.UP) < SPILL_REACH


func _dim_rooms() -> void:
	var tint: CanvasLayer = CanvasLayer.new()
	tint.layer = 0
	add_child(tint)
	var shade: ColorRect = ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = House.EVENING
	var multiply: CanvasItemMaterial = CanvasItemMaterial.new()
	multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	shade.material = multiply
	_stage.tint = shade
	_stage.night = House.EVENING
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
	# It is put in her hand every frame. Eased between ticks it trails her: left hanging as
	# she turns, and left indoors as she goes out through the door.
	_lamp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_lamp)
	_lamp.global_position = _house.to_global(Vector3(-0.07, 1.33, -3.67))


# The room's light doesn't reach the island, so as she crosses, the same warmth is at her back
# out there, and she walks out of it.
func _warmth_behind() -> void:
	var warmth: OmniLight3D = OmniLight3D.new()
	warmth.light_color = Color("ffc28a")
	warmth.light_energy = 0.4
	warmth.omni_range = 2.8
	warmth.light_volumetric_fog_energy = 0.0
	add_child(warmth)
	warmth.global_position = _stage.facade.outdoors(_house.to_global(Vector3(0.2, 1.7, -3.2)))
	warmth.reset_physics_interpolation()
	var fade: Tween = create_tween()
	fade.tween_property(warmth, "light_energy", 0.0, 1.6).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(warmth.queue_free)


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
