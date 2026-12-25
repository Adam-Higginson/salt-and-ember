extends Node3D
## Gran's old stone, by daylight (#818). The twins stop at a place they half
## remember. Clem says who Gran told them was sleeping in there, knocks, and
## hums the end of her tune. Nothing answers, and they go on to fetch the flag.
## The storm night comes back to the same stone ([code]night_shrine.gd[/code]).

signal finished

const Boulder = preload("res://scripts/night/shrine_boulder.gd")
const BOULDER: String = "Boulder"
const TALK: StringName = &"old_shrine"
const KNOCK: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")
# Out from the carved face, and along it, in the world.
const FRONT: Vector3 = Vector3(-0.938, 0, -0.347)
const ACROSS: Vector3 = Vector3(-0.347, 0, 0.938)

var _walk: HomeWalk
var _player: Player3D
var _twin: Crewmate
var _stone: Node3D
var _hero: CharacterModel
var _clem: CharacterModel
var _camera: Camera3D
var _previous: Camera3D
var _key: OmniLight3D
var _knuckles: Marker3D
var _sequence: Tween
var _directed: bool
var _at_ease: bool
var _hud_visible: bool


## A spot on the ground [param forward] of the stone's middle, [param side] along its face.
static func site(stone: Node3D, forward: float, side: float) -> Vector3:
	var spot: Vector3 = stone.global_position + FRONT * forward + ACROSS * side
	spot.y = GroundSnap.height_or_sea(GroundSnap.terrain_in(stone.get_tree()), spot.x, spot.z)
	return spot


## The carved boulder where [param stone] stands, the same one by day and by
## night: the one already there, or a new one. Null without the art.
static func stand_boulder(stone: Node3D) -> Boulder:
	var wood: Node = stone.get_parent()
	var there: Boulder = wood.get_node_or_null(BOULDER) as Boulder
	if there != null:
		return there
	there = Boulder.new()
	there.name = BOULDER
	wood.add_child(there)
	if there.raise(stone, site(stone, 1.5, 0.0).y):
		return there
	wood.remove_child(there)
	there.queue_free()
	return null


func begin(walk: HomeWalk, twin: Crewmate, stone: Node3D) -> void:
	_walk = walk
	_player = walk.player
	_twin = twin
	_stone = stone
	_hero = _player.get_node(^"Model/Character") as CharacterModel
	_clem = (_twin.get_node(^"Animator") as CrewAnimator).character
	_directed = _twin.directed
	_at_ease = _twin.at_ease
	_twin.directed = true
	_twin.head.hush()
	_player.controls_enabled = false
	_player.reset_motion()
	# No knife in hand for this.
	var fighter: Duellist = _player.get_node(^"Duellist") as Duellist
	fighter.set_process(false)
	fighter.knife.hide()
	_previous = get_viewport().get_camera_3d()
	_hud_visible = _walk.hud.visible
	_walk.hud.hide()
	_twin.global_position = site(_stone, 1.68, 0.1)
	_player.global_position = site(_stone, 2.35, -0.8)
	for child: Node3D in [_player, _twin]:
		child.reset_physics_interpolation()
	_twin.face_towards(_stone.global_position)
	_player.face_towards(_stone.global_position)
	_knuckles = Marker3D.new()
	add_child(_knuckles)
	_knuckles.global_position = _at(1.2, 0.3, 1.1)
	_clem.reach_for = _knuckles
	_camera = Camera3D.new()
	_camera.near = 0.05
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_key = OmniLight3D.new()
	_key.light_color = Color("ffe2b8")
	_key.omni_range = 5.0
	_key.light_energy = 1.0
	_key.light_volumetric_fog_energy = 0.1
	add_child(_key)
	_camera.make_current()
	_play()


## Puts everything back, wherever it had got to.
func stop() -> void:
	if _sequence != null:
		_sequence.kill()
	if _walk.conversation.talking == TALK:
		_walk.conversation.drop()
	_clem.reach = 0.0
	_clem.hand_grip = 0.0
	_clem.reach_for = null
	for actor: CharacterModel in [_clem, _hero]:
		var face: FacePerformer = FacePerformer.of(actor)
		if face != null:
			face.release()
	if is_instance_valid(_previous):
		_previous.make_current()
	# Out from among the trees, so the camera has somewhere to stand.
	_player.global_position = site(_stone, 3.4, 0.0) + Vector3.UP * 0.05
	_player.reset_physics_interpolation()
	_twin.directed = _directed
	_twin.at_ease = _at_ease
	_walk.hud.visible = _hud_visible
	(_player.get_node(^"Duellist") as Duellist).set_process(true)
	_player.controls_enabled = true
	queue_free()


func _play() -> void:
	_sequence = create_tween()
	_sequence.tween_method(_arrive, 0.0, 1.0, 2.6)
	_say(&"start")
	_sequence.tween_callback(_remembers)
	_say(&"gran")
	_sequence.tween_callback(_at_the_stone)
	_sequence.tween_property(_clem, ^"hand_grip", 1.0, 0.3)
	_sequence.parallel().tween_property(_clem, ^"reach", 0.8, 0.55).set_trans(Tween.TRANS_SINE)
	for i: int in 3:
		_sequence.tween_property(_clem, ^"reach", 1.0, 0.09)
		_sequence.tween_callback(_knock)
		_sequence.tween_property(_clem, ^"reach", 0.8, 0.17)
	_sequence.tween_interval(0.35)
	_say(&"hello")
	_sequence.tween_property(_clem, ^"reach", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	_sequence.parallel().tween_property(_clem, ^"hand_grip", 0.0, 0.5)
	# Long enough to wonder. Nothing happens.
	_sequence.tween_callback(_listening)
	_sequence.tween_interval(1.6)
	_say(&"asleep")
	_sequence.tween_callback(_two_of_them)
	_sequence.tween_callback(_hum)
	_sequence.tween_interval(Hum.melody_seconds())
	_say(&"tune")
	_sequence.tween_callback(finished.emit)


# The stone, with the twins small in front of it.
func _arrive(t: float) -> void:
	_frame(_at(lerpf(5.6, 5.0, smoothstep(0.0, 1.0, t)), 1.1, 1.5), _at(1.6, -0.1, 1.15), 44.0)


func _remembers() -> void:
	_twin.face_towards(_player.global_position)
	_player.face_towards(_twin.global_position)
	_look(_clem, &"smile", 0.6)
	_look(_hero, &"smile", 0.3)
	_frame(_at(4.1, -0.95, 1.3), _at(1.95, -0.2, 1.0), 34.0)


func _at_the_stone() -> void:
	_twin.face_towards(_knuckles.global_position)
	_player.face_towards(_knuckles.global_position)
	_look(_clem, &"smile", 0.25)
	_frame(_at(2.75, 2.2, 1.45), _at(1.7, 0.1, 1.02), 38.0)


func _listening() -> void:
	_frame(_at(2.55, 1.6, 1.3), _at(1.75, 0.0, 1.04), 32.0)


func _two_of_them() -> void:
	_twin.face_towards(_player.global_position)
	_player.face_towards(_twin.global_position)
	_look(_clem, &"smile", 0.9)
	_look(_hero, &"smile", 0.6)
	_frame(_at(4.4, 0.3, 1.3), _at(2.1, -0.35, 0.95), 34.0)


func _knock() -> void:
	_sound(KNOCK, -9.0, 1.35)


func _hum() -> void:
	_sound(Hum.recording(), -11.0, 1.0)


func _sound(stream: AudioStream, volume: float, pitch: float) -> void:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = volume
	sound.pitch_scale = pitch
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


func _say(section: StringName) -> void:
	_sequence.tween_callback(func() -> void:
		var shot: Tween = _sequence
		shot.pause()
		if _walk.conversation.begin(TALK, null, null, section):
			await _walk.conversation.ended
			await get_tree().process_frame
		if shot.is_valid():
			shot.play())


func _at(forward: float, side: float, height: float) -> Vector3:
	return site(_stone, forward, side) + Vector3.UP * height


func _frame(eye: Vector3, target: Vector3, fov: float) -> void:
	_camera.global_position = eye
	_camera.look_at(target)
	_camera.fov = fov
	_key.global_position = eye.lerp(target, 0.35) + Vector3.UP * 0.5


func _look(actor: CharacterModel, mood: StringName, much: float) -> void:
	var face: FacePerformer = FacePerformer.of(actor)
	if face != null:
		face.set_mood(mood, much, 0.35)
