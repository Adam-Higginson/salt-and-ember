extends Node
## One trip through the wood, from the scattering seeds to the stone.
## A restored unfinished trip picks up on the path, never halfway through a shot.

enum Beat { OFF, PATH, FILM, DUEL, AFTER }

const Film = preload("res://scripts/intro/briar_film.gd")

var beat: Beat = Beat.OFF
var enemy: Stumpback
var film: Film
var centre: Vector3
var _player: Player3D
var _fighter: Duellist
var _ground: Terrain3D
var _path: PackedVector3Array
var _speed: float
var _space: float
var _hud_visible: bool
var _pad: bool = false
var _previous: Camera3D
var _hushed: Array[Node] = []

@onready var _walk: HomeWalk = $"../../../Walk"
@onready var _wood: Node3D = $"../../../ShrineWood"
@onready var _twin: Crewmate = $"../../Twin"
@onready var _walker: GroundWalker = $"../../Twin/Walker"
@onready var _actor: CrewAnimator = $"../../Twin/Animator"


func _ready() -> void:
	var stone: Node3D = _wood.get_node(^"ShrineStone") as Node3D
	_engrave.call_deferred(stone)


func _engrave(stone: Node3D) -> void:
	# The island may have been closed before its first frame finished.
	if not is_instance_valid(stone) or not stone.is_inside_tree():
		return
	var marks: ShaderMaterial = ShaderMaterial.new()
	marks.shader = preload("res://scripts/intro/shrine_marks.gdshader")
	marks.set_shader_parameter(&"stone", stone.global_position)
	for child: Node in stone.get_children(true):
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_overlay = marks


func follow() -> void:
	if beat != Beat.OFF or Game.dialogue.is_set(&"home_notice"):
		return
	_player = _walk.player
	_fighter = _player.get_node(^"Duellist") as Duellist
	_ground = GroundSnap.terrain_in(get_tree())
	var way: Path3D = _wood.get_node(^"WayToTheShrine") as Path3D
	centre = way.to_global(way.curve.get_point_position(14)) + Vector3(-0.65, 0, -1.0)
	centre = at(0, 0)
	if Game.dialogue.is_set(&"home_briar_cleared"):
		_twin.global_position = at(-1.3, -2.6)
		_twin.reset_physics_interpolation()
		return
	_speed = _walker.speed
	_space = _walker.personal_space
	_walker.speed = 3.6
	_walker.personal_space = 0.0
	_path.clear()
	# The middle loop visits the hideout. Stay on the shrine path here.
	for index: int in [2, 3, 10, 11, 12, 13]:
		_path.append(way.to_global(way.curve.get_point_position(index)))
	var nearest: int = 0
	for i: int in _path.size():
		if _player.global_position.distance_to(_path[i]) < \
				_player.global_position.distance_to(_path[nearest]):
			nearest = i
	_path = _path.slice(nearest)
	if _twin.global_position.distance_to(_path[0]) > 8.0 or (
			_twin.global_position.distance_to(_player.global_position) > 7.0
			and _player.global_position.distance_to(_path[0]) < 6.0):
		_twin.global_position = _path[0]
		_twin.reset_physics_interpolation()
	beat = Beat.PATH
	for node: Node in _wood.find_children("*", "Node3D", true, false):
		if node is Driftseed:
			var seed: Driftseed = node as Driftseed
			if not seed.startled.is_connected(_scatter):
				seed.startled.connect(_scatter)


func _scatter() -> void:
	if beat != Beat.PATH or not _player.controls_enabled or Game.dialogue.is_set(&"home_driftseeds"):
		return
	_walk.conversation.begin(&"twin", _player, null, &"driftseeds")


func at(x: float, z: float) -> Vector3:
	var spot: Vector3 = centre + Vector3(x, 0, z)
	spot.y = GroundSnap.height_or_sea(_ground, spot.x, spot.z)
	return spot


func _physics_process(delta: float) -> void:
	match beat:
		Beat.PATH:
			_follow_path()
		Beat.FILM:
			if film.opening(delta):
				_begin_duel()
		Beat.DUEL:
			_duel(delta)
		Beat.AFTER:
			if film.afterwards(delta):
				_finish()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5:
		_pad = true
	elif event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton:
		_pad = event is InputEventJoypadButton
	if beat in [Beat.FILM, Beat.AFTER] and event.is_action_pressed(&"skip_cutscene"):
		get_viewport().set_input_as_handled()
		if beat == Beat.FILM:
			_begin_duel()
		else:
			_finish()


func _follow_path() -> void:
	var gap: float = LockOn.flat_distance(_player.global_position, _twin.global_position)
	if not _player.controls_enabled or gap > 7.0:
		if _walker.is_walking:
			_path = _walker.remaining()
			_walker.stop()
			_actor.release_pose()
			_twin.face_towards(_player.global_position)
		if not _player.controls_enabled:
			return
	elif not _walker.is_walking and not _path.is_empty():
		_walker.walk_via(_path)
		_path = PackedVector3Array()
		_actor.direct(&"Jog_Fwd", &"loop")
	elif not _walker.is_walking:
		_actor.release_pose()
	if _player.global_position.distance_to(centre) > 8.4 or not _player.is_on_floor():
		return
	_stop_walk()
	beat = Beat.FILM
	_previous = get_viewport().get_camera_3d()
	_hud_visible = _walk.hud.visible
	_walk.hud.hide()
	_player.controls_enabled = false
	_player.reset_motion()
	_twin.directed = true
	Chatter.hush_all(get_tree())
	for chatter: Node in get_tree().get_nodes_in_group(Chatter.GROUP):
		if chatter.is_processing():
			chatter.set_process(false)
			_hushed.append(chatter)
	_twin.head.clear_waiting()
	_twin.head.hush()
	enemy = Stumpback.new()
	add_child(enemy)
	enemy.global_position = centre
	enemy.rotation.y = PI
	enemy.retry_requested.connect(_retry)
	enemy.felled.connect(_win)
	film = Film.new()
	add_child(film)
	film.stage(enemy, _player, _twin, _actor.character, _wood, _ground,
			_walk.conversation)
	enemy.impact.connect(film.impact)


func _stop_walk() -> void:
	_walker.stop()
	_actor.release_pose()
	_walker.speed = _speed
	_walker.personal_space = _space


func _begin_duel() -> void:
	beat = Beat.DUEL
	film.hand_over()
	_previous.make_current()
	_walk.hud.visible = _hud_visible
	_player.controls_enabled = true
	_fighter.reset_woodland_duel(enemy)
	enemy.begin()
	var lock: LockOn = _player.get_node(^"LockOn") as LockOn
	if lock.mode == LockOn.Mode.HOLD and Input.is_action_pressed(&"lock_on"):
		lock.press()


func _retry() -> void:
	enemy.global_position = centre
	enemy.rotation.y = PI
	enemy.reset_physics_interpolation()
	_begin_duel()
	_twin.head.say("Again! I'll be all right.")


func _duel(delta: float) -> void:
	film.caption.visible = _player.controls_enabled
	if not _player.controls_enabled:
		_fighter.combo.cancel_charge()
		return
	var pos: Vector3 = _player.global_position
	# Keep the combatants on the open path. A backflip at its edge must
	# never reset damage or drop a held lock.
	var outward: Vector3 = Duellist.flat_direction(centre, pos)
	var radius: float = LockOn.flat_distance(centre, pos)
	if radius > 4.6:
		_player.global_position -= outward * (radius - 4.6)
	enemy.advance(delta, _player, _fighter, _ground)
	var gap: float = LockOn.flat_distance(_player.global_position, enemy.global_position)
	if gap < 1.05:
		var away: Vector3 = Duellist.flat_direction(enemy.global_position, _player.global_position)
		if away.is_zero_approx():
			away = enemy.global_basis.z
		_player.global_position += away * (1.05 - gap)
	var device: ActionPrompt.Device = ActionPrompt.Device.PAD if _pad \
			else ActionPrompt.Device.KEYBOARD_MOUSE
	var lock: String = "LT" if _pad else "Q"
	var dodge: String = ActionPrompt.button_name(&"interact", device) if _pad else "E / RMB"
	var cut: String = ActionPrompt.button_name(&"use_tool", device) if _pad else "F / LMB"
	match enemy.phase:
		Stumpback.Phase.WATCH, Stumpback.Phase.HUNT:
			film.words("Hold  %s  to face it" % lock if _player.lock_target == null
					else "Watch its fist…")
		Stumpback.Phase.WIND, Stumpback.Phase.SWEEP:
			film.words("Move sideways  +  %s   Dodge" % dodge)
		Stumpback.Phase.STUCK:
			film.words("Get close     %s   Cut" % cut)
		_:
			film.words("")


func _win() -> void:
	beat = Beat.AFTER
	_fighter.reset_woodland_duel(null)
	_player.reset_motion()
	_player.controls_enabled = false
	_walk.hud.hide()
	film.begin_afterwards()


func _finish() -> void:
	_twin.face_towards(_player.global_position)
	cancel()
	Game.dialogue.set_flag(&"home_briar_cleared")


func cancel() -> void:
	if beat == Beat.OFF:
		return
	var talk: Conversation = _walk.conversation
	if beat == Beat.PATH and talk.talking == &"twin" and talk.section() == &"driftseeds":
		talk.drop()
	_stop_walk()
	for chatter: Node in _hushed:
		if is_instance_valid(chatter):
			chatter.set_process(true)
	_hushed.clear()
	if is_instance_valid(film):
		film.clear()
		film.queue_free()
		film = null
		_fighter.reset_woodland_duel(null)
		_player.reset_motion()
		_player.controls_enabled = true
		_walk.hud.visible = _hud_visible
		if is_instance_valid(_previous):
			_previous.make_current()
		_twin.directed = false
	if is_instance_valid(enemy):
		if enemy.is_in_group(LockOn.GROUP):
			enemy.remove_from_group(LockOn.GROUP)
		enemy.queue_free()
		enemy = null
	beat = Beat.OFF
