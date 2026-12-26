extends Node3D
## The promise on the way to bed (#807). Clem has stopped above the harbour to
## look at the ships. They ask for a promise and hum it, and the player hums it
## back. The same three notes and the same word return on the jetty that night.
##
## This node stands where Clem stands, facing (-Z) the water.

const NightNotice = preload("res://scripts/night/night_notice.gd")
const FLAG: StringName = &"home_little_promise"
const TALK: StringName = &"the_promise"
## How close the player comes before Clem speaks up.
const NEAR: float = 4.2
## Clem is already here by the time the player is this far from the quay.
const AHEAD: float = 26.0
## Their pace up the steps from the harbour, and how near the way up they must be to
## set off along it, in metres.
const CLIMB_SPEED: float = 3.2
const ON_THE_WAY: float = 2.5
## From the quay to the foot of the steps, for Clem still down there: a voyage loaded as the
## news ended has nobody else to walk them off it.
const OFF_THE_QUAY: Array[Vector3] = [Vector3(30.85, 1.62, 10.86), Vector3(32.4, 1.62, 12.8),
		Vector3(33.7, 1.62, 15.45)]
const Quay = preload("res://scripts/intro/quay_gathering.gd")
const ON_THE_QUAY: float = 6.0
const Ambush = preload("res://scripts/intro/woodland_ambush.gd")

var _clem: CharacterModel
var _camera: Camera3D
var _previous: Camera3D
var _key: OmniLight3D
var _notice: NightNotice = NightNotice.new()
var _sequence: Tween
var _waiting: bool = false
var _playing: bool = false
var _asking: bool = false

@onready var _world: Node3D = get_parent() as Node3D
@onready var _walk: HomeWalk = $"../Walk"
@onready var _twin: Crewmate = $"../Islanders/Twin"
@onready var _walker: GroundWalker = $"../Islanders/Twin/Walker"
@onready var _cottage: Node3D = $"../NellsCottage"
@onready var _ambush: Ambush = get_node_or_null(^"../Islanders/Lookout/Ambush") as Ambush


func _ready() -> void:
	add_child(_notice)


## Whether the twins are on their way to bed and haven't promised yet.
func is_due() -> bool:
	return Game.dialogue.is_set(&"home_bedtime") and not Game.dialogue.is_set(FLAG) \
			and not Game.dialogue.is_set(&"home_twins_asleep") \
			and not _cottage.is_visible_in_tree()


func _physics_process(_delta: float) -> void:
	if _playing:
		return
	if not is_due():
		_waiting = false
		return
	var player: Player3D = _walk.player
	if player == null or not player.controls_enabled or _walk.conversation.is_active():
		return
	_lead_up()
	var apart: float = player.global_position.distance_to(global_position)
	if not _waiting and apart < AHEAD and not _in_view(_twin.global_position) \
			and not _in_view(global_position):
		_wait_here()
	if _waiting and apart < NEAR and player.is_on_floor():
		_begin()


# Once their words on the quay are said, Clem goes on up to the ships where you can see
# them, rather than standing at the foot of the steps until they're found at the top (#1060).
func _lead_up() -> void:
	if _waiting or _walker.is_walking or not _twin.is_present() \
			or (_ambush != null and _ambush.beat != Ambush.Beat.OFF):
		return
	var way: Path3D = $"../NellsWay"
	var here: Vector3 = way.to_local(_twin.global_position)
	var there: Vector3 = way.to_local(global_position)
	var from: float = way.curve.get_closest_offset(here)
	var to: float = way.curve.get_closest_offset(there)
	var points: PackedVector3Array = []
	if way.curve.sample_baked(from).distance_to(here) > ON_THE_WAY:
		if _twin.global_position.distance_to(Quay.START) > ON_THE_QUAY:
			return
		points.append_array(PackedVector3Array(OFF_THE_QUAY))
		from = 0.0
	elif from > to + 0.5:
		return
	if _twin.global_position.distance_to(global_position) < 0.6:
		_waiting = true
		_twin.face_towards(to_global(Vector3.FORWARD * 4.0))
		return
	# Onto the path first, rather than cutting the corner to its next bend.
	points.append(way.to_global(way.curve.sample_baked(from)))
	for i: int in way.curve.point_count:
		var spot: Vector3 = way.curve.get_point_position(i)
		var along: float = way.curve.get_closest_offset(spot)
		if along > from + 0.5 and along < to - 0.5:
			points.append(way.to_global(spot))
	points.append(global_position)
	_walker.speed = CLIMB_SPEED
	_walker.follow_ground = true
	_walker.walk_via(points)


# Clem had a head start. Never move them while the player could be watching.
func _wait_here() -> void:
	_waiting = true
	_walker.stop()
	_twin.global_position = global_position
	_twin.face_towards(to_global(Vector3.FORWARD * 4.0))
	_twin.reset_physics_interpolation()


func _in_view(spot: Vector3) -> bool:
	var eye: Camera3D = get_viewport().get_camera_3d()
	return eye != null and eye.global_position.distance_to(spot) < 40.0 \
			and eye.is_position_in_frustum(spot + Vector3.UP)


func _begin() -> void:
	_playing = true
	var player: Player3D = _walk.player
	_clem = (_twin.get_node(^"Animator") as CrewAnimator).character
	player.controls_enabled = false
	player.reset_motion()
	_walk.hud.hide()
	# No knife in hand for this.
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	fighter.set_process(false)
	fighter.knife.hide()
	_previous = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.near = 0.05
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_key = OmniLight3D.new()
	_key.light_color = Color("ffd3a0")
	_key.omni_range = 5.0
	_key.light_energy = 0.0
	add_child(_key)
	player.global_position = to_global(Vector3(0.85, 0.0, 0.05))
	player.global_position.y = _ground(player.global_position)
	player.reset_physics_interpolation()
	var ships: Vector3 = to_global(Vector3(0.4, 0.0, -6.0))
	player.face_towards(ships)
	_twin.face_towards(ships)
	_camera.make_current()
	_sequence = create_tween()
	_sequence.tween_method(_from_behind, 0.0, 1.0, 2.4)
	_say(&"start")
	_sequence.tween_callback(_side_by_side)
	_say(&"choose")
	_sequence.tween_callback(_asks)
	_say(&"promise")
	_sequence.tween_callback(_hum.bind(1.0))
	_sequence.tween_interval(Hum.melody_seconds())
	_sequence.tween_callback(_prompt)


func _unhandled_input(event: InputEvent) -> void:
	if not _asking or not event.is_action_pressed(&"interact"):
		return
	get_viewport().set_input_as_handled()
	_asking = false
	_notice.clear()
	_sequence = create_tween()
	_sequence.tween_callback(_answers)
	_sequence.tween_interval(Hum.melody_seconds())
	_sequence.tween_callback(_side_by_side)
	_say(&"settled")
	_sequence.tween_callback(_finish)


func _exit_tree() -> void:
	if _sequence != null:
		_sequence.kill()


# Two small figures over the harbour, and three ships' lamps.
func _from_behind(t: float) -> void:
	_frame(Vector3(0.4, 1.75, lerpf(4.0, 3.4, smoothstep(0.0, 1.0, t))),
			Vector3(0.4, 1.0, -3.0), 42.0)


func _side_by_side() -> void:
	var player: Player3D = _walk.player
	player.face_towards(_twin.global_position + (-global_basis.z) * 0.5)
	_twin.face_towards(player.global_position + (-global_basis.z) * 0.5)
	_look(_twin_face(), &"smile", 1.0)
	_look(_hero_face(), &"smile", 0.5)
	_key.light_energy = 0.55
	_frame(Vector3(2.0, 1.3, -2.15), Vector3(0.36, 0.86, 0.0), 38.0)


func _asks() -> void:
	_twin.face_towards(_walk.player.global_position)
	_look(_twin_face(), &"smile", 0.35)
	_frame(Vector3(1.05, 1.18, -1.25), Vector3(0.0, 0.95, 0.0), 32.0)


func _prompt() -> void:
	_asking = true
	_notice.ask("Promise")


func _answers() -> void:
	Game.dialogue.set_flag(FLAG)
	_hum(0.75)
	_walk.player.face_towards(_twin.global_position)
	_look(_hero_face(), &"smile", 0.8)
	_look(_twin_face(), &"smile", 0.9)
	_frame(Vector3(-0.2, 1.18, -1.3), Vector3(0.85, 0.95, 0.0), 32.0)


# Clem goes on ahead to the door, and the player follows as they like.
func _finish() -> void:
	for actor: CharacterModel in [_twin_face(), _hero_face()]:
		var face: FacePerformer = FacePerformer.of(actor)
		if face != null:
			face.release()
	if is_instance_valid(_previous):
		_previous.make_current()
	_camera.queue_free()
	_key.queue_free()
	_walk.hud.show()
	(_walk.player.get_node(^"Duellist") as Duellist).set_process(true)
	_walk.player.controls_enabled = true
	_walker.speed = 3.2
	_walker.follow_ground = true
	_walker.walk_via(_way_on())
	_playing = false


# What's left of the way to Nell's door from here.
func _way_on() -> PackedVector3Array:
	var way: Path3D = $"../NellsWay"
	var from: float = way.curve.get_closest_offset(way.to_local(global_position))
	var points: PackedVector3Array = []
	for i: int in way.curve.point_count - 1:
		var spot: Vector3 = way.curve.get_point_position(i)
		if way.curve.get_closest_offset(spot) > from + 1.0:
			points.append(way.to_global(spot))
	return points


func _say(section: StringName) -> void:
	_sequence.tween_callback(func() -> void:
		var shot: Tween = _sequence
		shot.pause()
		if _walk.conversation.begin(TALK, null, null, section):
			await _walk.conversation.ended
			await get_tree().process_frame
		if shot.is_valid():
			shot.play())


# [param eye] and [param target] are measured from Clem, facing the water.
func _frame(eye: Vector3, target: Vector3, fov: float) -> void:
	_camera.global_position = to_global(eye)
	_camera.look_at(to_global(target))
	_camera.fov = fov
	_key.global_position = to_global(eye.lerp(target, 0.35) + Vector3.UP * 0.4)


func _ground(at: Vector3) -> float:
	var height: float = GroundSnap.height_or_sea(GroundSnap.terrain_in(get_tree()), at.x, at.z)
	return maxf(height, global_position.y - 0.3)


func _twin_face() -> CharacterModel:
	return _clem


func _hero_face() -> CharacterModel:
	return _walk.player.get_node(^"Model/Character") as CharacterModel


func _look(actor: CharacterModel, mood: StringName, much: float) -> void:
	var face: FacePerformer = FacePerformer.of(actor)
	if face != null:
		face.set_mood(mood, much, 0.35)


func _hum(pitch: float) -> void:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = Hum.recording()
	sound.volume_db = -11.0
	sound.pitch_scale = pitch
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
