extends Node
## The twins spot the Returners and set off for Shrine Wood.
## Keep the old dash to Nell for standalone openings without the cottage chapter.

const Quay = preload("res://scripts/intro/quay_gathering.gd")
const Ambush = preload("res://scripts/intro/woodland_ambush.gd")
const WoodGate = preload("res://scripts/intro/wood_gate.gd")
const FlagshipView = preload("res://scripts/sea/flagship_view.gd")
const LampErrand = preload("res://scripts/intro/lamp_errand.gd")
const Lens = preload("res://scripts/intro/spyglass_lens.gd")
const HOLD_SECONDS: float = 0.55
## How far to your side Clem stands after the glass, and the middle of the grass
## there, from the telescope.
const BESIDE: float = 1.25
const AT_THE_GLASS: float = 3.0
const INLAND: Vector3 = Vector3(-1.5, 0.0, 1.5)
const MAX_ZOOM: float = 1.5
const RADIUS: float = 0.09
## Clem's pace to the wood, how long they take to get up to it from standing at the
## gate, how fast they turn to the path first, and the room they give you going by.
const WOOD_PACE: float = 4.2
const SET_OFF_SECONDS: float = 0.2
const TURN_TO_PATH: float = 360.0
const PASS_BY: float = 0.65
## How far off the flag the glass first looks, so there is something to find. The most a
## hand can stray is 0.44.
const OPENING: float = 0.4
# Whole paths: a published build only carries the pack files it finds named.
const OPENS: String = "res://assets/third_party/elevenlabs/quay/spyglass_open.ogg"
const SHUTS: String = "res://assets/third_party/elevenlabs/quay/spyglass_shut.ogg"
const SIGHTED: String = "res://assets/third_party/elevenlabs/quay/sighting.ogg"
const CLICK: AudioStream = preload("res://assets/audio/combat/beltHandle1.ogg")
## How much zoom there is between two clicks of the brass.
const CLICK_ZOOM: float = 0.1

var _camera: Camera3D
var _previous: Camera3D
var _hidden_hud: CanvasLayer
var _player: Player3D
var _flagship: FlagshipView
var _lens: Lens
var _offset: Vector2
var _zoom: float = 1.0
var _target_zoom: float = 1.0
var _steady: float
var _lens_layer: CanvasLayer
var _voice: AudioStreamPlayer
var _clicked: float = 1.0
## Clem is saying who they are, with the ship still in the glass.
var _telling: bool = false
var _leading: bool = false
var _waiting: PackedVector3Array
var _route: PackedVector3Array
var _crossing: bool = false
## Seconds since Clem set off through the gate, or -1 once they are at their pace.
var _setting_off: float = -1.0
## How fast Clem turns when not turning to the path.
var _turning: float = 0.0
## Clem has gone ahead to the gate while you buy a lamp, and doesn't wait.
var _alone: bool = false
var _racing: bool = false
var _speed: float
var _space: float
var _home: Transform3D
var _ambush: Ambush

@onready var _gate: WoodGate = get_node_or_null(^"../../ShrineWood/WoodGate") as WoodGate
@onready var _walk: HomeWalk = get_node_or_null(^"../../Walk") as HomeWalk
@onready var _glass: Find = get_node_or_null(
		^"../../SummitLookout/Spyglass") as Find
@onready var _waiting_mark: Marker3D = get_node_or_null(
		^"../../SummitLookout/Clem") as Marker3D
@onready var _ship: FarShip = get_node_or_null(^"../../FarWorld/Ships/ShipRight") as FarShip
@onready var _twin: Crewmate = $"../Twin"
@onready var _walker: GroundWalker = $"../Twin/Walker"
@onready var _animator: CrewAnimator = $"../Twin/Animator"


func _ready() -> void:
	set_physics_process(false)
	set_process(false)
	set_process_input(false)
	add_to_group(HomeKeeper.BUSY)
	if _glass == null or _ship == null:
		return
	_glass.inspect_first = _inspect
	_glass.not_yet = _too_soon
	Game.dialogue.restored.connect(_reset)
	Game.dialogue.flag_changed.connect(_story_changed)
	if _walk != null:
		if _gate != null:
			_ambush = Ambush.new()
			_ambush.name = "Ambush"
			add_child(_ambush)
		_walk.came_ashore.connect(_lead)
		if _walk.conversation != null:
			_walk.conversation.ended.connect(_left_cottage)
		Game.dialogue.restored.connect(_resume)


func _left_cottage(tree_id: StringName) -> void:
	if tree_id == &"out_of_nells" and Game.dialogue.is_set(&"home_journal_shared") \
			and Game.quests.is_active(&"home_sail") and not _racing and not _leading:
		_meet_at_lookout()


func _meet_at_lookout() -> void:
	_home = ($"../Spots/CottageDoor" as Node3D).global_transform
	_walker.stop()
	_twin.directed = false
	_twin.set_present(true)
	_twin.global_transform = _home
	if Game.dialogue.is_set(&"home_notice"):
		return
	if Game.dialogue.is_set(&"find_twins_flag"):
		_twin.global_position = Quay.TWIN
		_twin.face_towards(Quay.FRONT)
		_twin.reset_physics_interpolation()
		if _ambush != null and not Game.dialogue.is_set(&"home_quay_heard"):
			_ambush.resume_address()
		return
	if Game.dialogue.is_set(&"home_wood_trip") and _gate != null:
		_player = _walk.player
		_twin.global_position = _inside() if Game.pockets.wood_unlocked() else _outside()
		_twin.face_towards(_gate.global_position)
		if not Game.dialogue.is_set(&"home_wood_entered"):
			_begin_wood(true)
		else:
			_ambush.follow()
	elif not Game.dialogue.is_set(&"find_hideout_spyglass"):
		_twin.global_position = _waiting_spot()
		_twin.face_towards(_glass.global_position)
	_twin.reset_physics_interpolation()


func _resume() -> void:
	pick_up_after_supper.call_deferred()
	_lead.call_deferred()


# Supper used to end with nowhere to go, and a save can be made before Clem has
# said where to meet (#838). Either way the ships are still coming.
static func pick_up_after_supper() -> void:
	var story: DialogueState = Game.dialogue
	if story.is_set(&"home_supper_served") and story.is_set(&"home_island_map") \
			and story.is_set(&"home_journal_shared") and not story.is_set(&"find_hideout_spyglass") \
			and not story.is_set(&"home_bedtime") and not Game.quests.is_started(&"home_sail"):
		Game.quests.start(&"home_sail")


# Use the path marks in the landscape, so moving a bend moves both walks.
func _trail() -> PackedVector3Array:
	var points: PackedVector3Array = []
	var path: Path3D = $"../../Island/Lines/Paths/JettyToSummit"
	for i: int in range(1, path.curve.point_count):
		points.append(path.to_global(path.curve.get_point_position(i)))
	points.append(_waiting_spot())
	return points


## Whether Clem is racing you home, which can't be picked up halfway.
func is_busy() -> bool:
	return _racing


func _lead() -> void:
	# A voyage loaded inside Nell's: Clem is in there too, and comes out after you.
	if _leading or (_walk != null and HomeKeeper.is_inside(
			get_node_or_null(^"../../NellsCottage") as Node3D, _walk.player)):
		return
	if Game.dialogue.is_set(&"home_journal_shared") and Game.quests.is_active(&"home_sail"):
		_meet_at_lookout()
		return
	if _walk.view_talk == HomeWalk.VIEW_TALK or _walk.view_talk == &"home_sails":
		return
	if _walk.player == null or _walk.phase != HomeWalk.Phase.ASHORE or _walk.is_holding() \
			or not Game.dialogue.is_set(&"home_first_watch") \
			or Game.dialogue.is_set(&"find_hideout_spyglass") \
			or not Game.quests.is_active(&"home_sail"):
		return
	var path: PackedVector3Array = _trail()
	if path.is_empty():
		return
	_player = _walk.player
	_home = ($"../Spots/CottageDoor" as Node3D).global_transform
	_speed = _walker.speed
	_space = _walker.personal_space
	_walker.stop()
	_animator.release_pose()
	_twin.directed = false
	_twin.set_present(true)
	# A skip can leave the sibling at any of the film's marks. On load,
	# pick up from the closest bend to the player.
	var nearest: int = 0
	for i: int in path.size():
		if path[i].distance_to(_player.global_position) < \
				path[nearest].distance_to(_player.global_position):
			nearest = i
	if nearest > 0 or _twin.global_position.distance_to(path[0]) > 2.0:
		_twin.global_position = path[nearest]
		_twin.reset_physics_interpolation()
	_route = path
	_leading = true
	_walker.speed = 3.8
	_walker.personal_space = 0.0
	_walker.walk_via(path.slice(nearest))
	_animator.direct(&"Jog_Fwd", &"loop")
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _setting_off >= 0.0:
		_setting_off += delta
		_walker.speed = WOOD_PACE * clampf(_setting_off / SET_OFF_SECONDS, 0.15, 1.0)
		if _setting_off >= SET_OFF_SECONDS:
			_setting_off = -1.0
	var to_wood: bool = Game.dialogue.is_set(&"home_wood_trip")
	if to_wood:
		if _at_gate():
			return
	elif Game.dialogue.is_set(&"find_hideout_spyglass"):
		_stop_leading()
		_twin.global_transform = _home
		return
	var gap: float = _player.global_position.distance_to(_twin.global_position)
	var ahead: bool = gap >= 4.5 and (_player_ahead() or (to_wood and (
			Game.pockets.wood_unlocked() or _player.global_position.distance_to(_outside()) < 5.0)))
	var behind: bool = gap > 7.0 and not ahead and not _alone
	# Alone, only somebody stopping Clem to talk holds the walk up.
	var busy: bool = not _player.controls_enabled and (not _alone or gap < 4.5)
	if _walker.is_walking and (behind or busy):
		_waiting = _walker.remaining()
		_walker.stop()
		_animator.release_pose()
		_twin.face_towards(_player.global_position)
	elif not _waiting.is_empty() and (gap < 4.5 or ahead or _alone) and not busy:
		_walker.walk_via(_waiting)
		_waiting.clear()
		_animator.direct(&"Jog_Fwd", &"loop")
	elif not to_wood and not _walker.is_walking and _waiting.is_empty():
		_animator.release_pose()
		_twin.face_towards(_glass.global_position)
		set_physics_process(false)


# The walker flattens heights as it follows terrain. Use the original bends
# so someone on the stairs below a switchback cannot pull the guide uphill.
func _player_ahead() -> bool:
	var left: int = _walker.remaining().size() if _walker.is_walking else _waiting.size()
	var start: Vector3 = _twin.global_position
	for i: int in range(_route.size() - left, _route.size()):
		var end: Vector3 = _route[i]
		if not start.is_equal_approx(end):
			var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(
					_player.global_position, start, end)
			if nearest.distance_to(_player.global_position) < 3.5:
				return true
		start = end
	return false


func _waiting_spot() -> Vector3:
	return _waiting_mark.global_position


# Where Clem stands to tell you what's in the glass: at your shoulder, clear of
# the telescope, on the side away from the drop. The waiting mark is behind the
# glass from where most people stand, so only a voice was left of Clem.
func _beside_the_player() -> Vector3:
	# Only to somebody stood at the glass: from anywhere else, the mark.
	if _player.global_position.distance_to(_glass.global_position) > AT_THE_GLASS:
		return _waiting_spot()
	var from_glass: Vector3 = (_player.global_position - _glass.global_position) \
			.slide(Vector3.UP).normalized()
	var side: Vector3 = from_glass.cross(Vector3.UP) * BESIDE
	var inland: Vector3 = (_glass.get_parent() as Node3D).to_global(INLAND)
	var one: Vector3 = _player.global_position + side
	var other: Vector3 = _player.global_position - side
	return one if one.distance_to(inland) < other.distance_to(inland) else other


func _stop_leading() -> void:
	_leading = false
	_alone = false
	_setting_off = -1.0
	_give_back_turn()
	if _gate != null:
		_gate.keeper = null
	set_physics_process(false)
	_waiting.clear()
	_walker.stop()
	_animator.release_pose()
	_walker.speed = _speed
	_walker.personal_space = _space


func _exit_tree() -> void:
	_restore_hud()
	if is_instance_valid(_flagship):
		_flagship.free()
	if _camera != null and is_instance_valid(_player):
		_player.controls_enabled = true


# Nothing is offered while there's nothing yet to see.
func _too_soon() -> bool:
	return Game.dialogue.is_set(&"home_first_watch") \
			and (not Game.dialogue.is_set(&"home_island_map") \
			or not Game.quests.is_started(&"home_sail")) \
			and not Game.dialogue.is_set(&"home_notice")


func _input(event: InputEvent) -> void:
	# Marked first, so the same press doesn't open the inventory once you can
	# move again.
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_back"):
		_close()
	elif event.is_action_pressed(&"interact"):
		_offset = Vector2.ZERO
	elif event.is_action_pressed(&"zoom_in"):
		_zoom_by(0.1)
	elif event.is_action_pressed(&"zoom_out"):
		_zoom_by(-0.1)
	elif event is InputEventMouseMotion:
		_shift((event as InputEventMouseMotion).relative * 0.0015)


func _zoom_by(amount: float) -> void:
	_target_zoom = clampf(_target_zoom + amount, 1.0, MAX_ZOOM)
	if absf(_target_zoom - _clicked) >= CLICK_ZOOM * 0.99:
		_clicked = _target_zoom
		_sound(CLICK, -17.0, 1.5 + 0.5 * (_target_zoom - 1.0))


func _process(delta: float) -> void:
	for pad: int in Input.get_connected_joypads():
		var pressure: float = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) \
				- Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT)
		if absf(pressure) > 0.12:
			_zoom_by(pressure * delta * 0.65)
	_zoom = lerpf(_zoom, _target_zoom, 1.0 - exp(-11.0 * delta))
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FlagshipView.BASE_FOV * 0.5)) / _zoom))
	var move: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# The D-pad, which doesn't walk.
	if move.is_zero_approx():
		move = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	_shift(move * delta * 0.42)
	_aim()
	_steady = _steady + delta if _offset.length() * _zoom <= RADIUS else 0.0
	_lens.focus = _steady / HOLD_SECONDS
	if _steady >= HOLD_SECONDS:
		_confirm()


func _inspect(player: Player3D) -> bool:
	if _too_soon():
		return true
	if not Game.dialogue.is_set(&"home_first_watch") or Game.dialogue.is_set(&"home_notice"):
		return false
	if _camera != null:
		return true
	_previous = get_viewport().get_camera_3d()
	if _previous == null or not _ship.has_node(^"Body/Pennant"):
		return false
	_player = player
	# Screen-reading glass would refract the toolbar along with the sea.
	if _walk != null and _walk.hud != null and _walk.hud.visible:
		_hidden_hud = _walk.hud
		_hidden_hud.hide()
	player.controls_enabled = false
	_camera = Camera3D.new()
	_zoom = 1.0
	_target_zoom = 1.0
	_camera.fov = FlagshipView.BASE_FOV
	add_child(_camera)
	_flagship = FlagshipView.new()
	_ship.add_child(_flagship)
	_flagship.build(_ship)
	var straight: Vector2 = _flagship.aim(_camera, Vector2.ZERO, true)
	_offset = (Vector2.LEFT if straight.is_zero_approx() else straight.normalized()) * OPENING
	_clicked = 1.0
	_recorded(OPENS, 1.0)
	_steady = 0.0
	_aim()
	_camera.make_current()
	_lens_layer = CanvasLayer.new()
	_lens_layer.layer = 35
	_camera.add_child(_lens_layer)
	_lens = Lens.new()
	_lens_layer.add_child(_lens)
	set_process_input(true)
	set_process(true)
	return true


# Third-party recordings: silent on a clone without the art.
# On a voice of its own, so the clicks of the zoom don't cut it short.
func _recorded(path: String, level: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.stream = load(path) as AudioStream
	voice.volume_db = level
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


func _sound(stream: AudioStream, level: float, pitch: float = 1.0) -> void:
	if _voice == null:
		_voice = AudioStreamPlayer.new()
		_voice.max_polyphony = 3
		add_child(_voice)
	_voice.stream = stream
	_voice.volume_db = level
	_voice.pitch_scale = pitch
	_voice.play()


func _shift(amount: Vector2) -> void:
	_offset = (_offset + amount / _zoom).limit_length(0.44)


func _aim() -> void:
	_flagship.aim(_camera, _offset)


func _restore_hud() -> void:
	if is_instance_valid(_hidden_hud):
		_hidden_hud.show()
	_hidden_hud = null


func _close() -> void:
	_restore_hud()
	if is_instance_valid(_flagship):
		_flagship.free()
	set_process(false)
	set_process_input(false)
	if is_instance_valid(_previous):
		_previous.make_current()
	_camera.queue_free()
	_camera = null
	_recorded(SHUTS, -8.0)
	# Clem may still be talking, and then the conversation has the controls.
	_player.controls_enabled = not _telling
	_telling = false


# The glass stays up for Clem's first line, and comes down when it's read.
func _confirm() -> void:
	_telling = true
	set_process(false)
	set_process_input(false)
	_steady = 0.0
	_lens.hide_hint()
	_recorded(SIGHTED, -7.0)
	if _hidden_hud != null:
		# The banner is drawn on the HUD, so the glass goes beneath it.
		_lens_layer.layer = _hidden_hud.layer - 1
		_restore_hud()
	if _leading:
		_stop_leading()
	elif not Game.dialogue.is_set(&"home_journal_shared"):
		_home = _twin.global_transform
	_twin.global_position = _beside_the_player()
	_twin.reset_physics_interpolation()
	_twin.face_towards(_player.global_position)
	if Game.dialogue.is_set(&"home_journal_shared") and _gate != null:
		Game.dialogue.set_flag(&"home_lamp_errand")
		Game.dialogue.set_flag(&"home_wood_trip")
		_glass.complete(_player, &"to_the_wood")
	else:
		_glass.complete(_player, &"pennant")
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.is_active():
		conversation.ended.connect(_start_race, CONNECT_ONE_SHOT)
		conversation.advanced.connect(_lower_glass, CONNECT_ONE_SHOT)
		conversation.ended.connect(_lower_glass, CONNECT_ONE_SHOT)
	else:
		_telling = false
		_close()
		_start_race(&"look")


func _lower_glass(_talk: StringName = &"") -> void:
	var conversation: Conversation = Conversation.find(self)
	for happened: Signal in [conversation.advanced, conversation.ended]:
		if happened.is_connected(_lower_glass):
			happened.disconnect(_lower_glass)
	if _camera != null:
		var telling: bool = conversation.is_active()
		_telling = telling
		_close()
		if telling:
			_look_at_clem()


# Robin turns from the glass to whoever is talking, and so do we.
func _look_at_clem() -> void:
	var towards: Vector3 = _twin.global_position - _player.global_position
	_player.turn_towards(_twin.global_position, 0.45)
	_player.camera_rig.look_along(towards.rotated(Vector3.UP, 0.5))


func _outside() -> Vector3:
	return _gate.to_global(Vector3(0.25, 0.2, -1.75))


func _inside() -> Vector3:
	return _gate.to_global(Vector3(2.1, 0.2, 2.6))


func _wood_route() -> PackedVector3Array:
	var route: PackedVector3Array = _trail()
	route.reverse()
	var bridge: IslandPath = $"../../Island/Lines/Paths/ToRunnerBridge"
	var field: IslandPath = $"../../Island/Lines/Paths/ToRunnerField"
	var cottage: IslandPath = $"../../Island/Lines/Paths/ToCottage5"
	var approach: PackedVector3Array = cottage.world_points()
	# Leave the summit stairs at the bend nearest the field path.
	var bend: int = 0
	for i: int in route.size():
		if route[i].distance_to(approach[0]) < route[bend].distance_to(approach[0]):
			bend = i
	route.resize(bend)
	route.append_array(approach)
	route.append_array(bridge.world_points().slice(1))
	route.append(($"../../Island/RunnerBridge" as Node3D).global_position)
	var beans: PackedVector3Array = field.world_points()
	route.append_array(beans.slice(0, beans.size() - 1))
	route.append(_outside())
	return route


func _begin_wood(restoring: bool) -> void:
	_leading = true
	_speed = _walker.speed
	_space = _walker.personal_space
	_walker.speed = WOOD_PACE
	_walker.personal_space = 0.0
	_route = _wood_route()
	_crossing = restoring and Game.pockets.wood_unlocked()
	_alone = not restoring and not LampErrand.has_lamp(Game.dialogue)
	if not restoring:
		_twin.rest()
		_walker.walk_via(_route)
		_animator.direct(&"Jog_Fwd", &"loop")
	set_physics_process(true)


func _at_gate() -> bool:
	if _walker.is_walking or not _waiting.is_empty():
		return false
	_alone = false
	# Clem is busy with your lamp: their pose and facing are the lighting's (#995).
	if _gate.is_lighting():
		return true
	_animator.release_pose()
	_gate.keeper = null if Game.pockets.wood_unlocked() else _twin
	if _crossing or not Game.pockets.wood_unlocked():
		_twin.face_towards(_player.global_position)
	if not _crossing:
		if Game.pockets.wood_unlocked():
			_set_off()
		return true
	elif _gate.to_local(_player.global_position).z > 0.3 \
			and _player.global_position.distance_to(_inside()) < 5.0:
		_stop_leading()
		Game.dialogue.set_flag(&"home_wood_entered")
		_ambush.follow()
	return true


# Turns to the path while the gate swings, and sets off once it has and they face it.
func _set_off() -> void:
	var way: PackedVector3Array = _way_through()
	var ahead: Vector3 = (way[0] - _twin.global_position).slide(Vector3.UP).normalized()
	if is_zero_approx(_turning):
		_turning = _twin.turn_speed
		_twin.turn_speed = TURN_TO_PATH
	_twin.face_towards(way[0])
	var shown: Vector3 = -(_twin.get_node(^"Model") as Node3D).global_basis.z
	if not _gate.is_clear() or shown.slide(Vector3.UP).angle_to(ahead) > 0.1:
		return
	# The walker turns the whole of them: hand it the turn, or the two fight and they
	# set off backwards.
	var parent: Node3D = _twin.get_parent() as Node3D
	var local: Vector3 = parent.global_basis.inverse() * ahead
	_twin.rotation.y = atan2(-local.x, -local.z)
	_twin.facing = 0.0
	_twin.snap_turn()
	_twin.reset_physics_interpolation()
	_give_back_turn()
	_crossing = true
	_route = way
	_setting_off = 0.0
	_walker.speed = WOOD_PACE * 0.15
	_walker.walk_via(_route)
	_animator.direct(&"Jog_Fwd", &"loop")


func _give_back_turn() -> void:
	if not is_zero_approx(_turning):
		_twin.turn_speed = _turning
		_turning = 0.0


# Through the gate and into the wood, going round you where you stand in the way.
func _way_through() -> PackedVector3Array:
	var opening: Vector3 = _gate.to_global(Vector3(1.25, 0.0, 0.0))
	var way: PackedVector3Array = PackedVector3Array([opening, _inside()])
	var here: Vector3 = _twin.global_position
	var ahead: Vector3 = (opening - here).slide(Vector3.UP)
	var them: Vector3 = (_player.global_position - here).slide(Vector3.UP)
	var forward: Vector3 = ahead.normalized()
	var off: Vector3 = forward * clampf(them.dot(forward), 0.0, ahead.length()) - them
	if off.length() >= PASS_BY - 0.05:
		return way
	var aside: Vector3 = off.slide(forward)
	aside = aside.normalized() if aside.length() > 0.05 else forward.cross(Vector3.UP)
	for side: Vector3 in [aside, -aside]:
		var by: Vector3 = here + them + side * PASS_BY + forward * 0.2
		if _walker.is_way_clear(by):
			way.insert(0, by)
			break
	return way


func _story_changed(flag: StringName, value: int) -> void:
	if flag == &"home_notice" and value > 0 and Game.dialogue.is_set(&"home_wood_entered"):
		_twin.global_transform = _home
		_twin.reset_physics_interpolation()


func _start_race(_talk: StringName) -> void:
	if Game.dialogue.is_set(&"home_wood_trip"):
		_begin_wood(false)
		return
	_twin.rest()
	_speed = _walker.speed
	_space = _walker.personal_space
	_walker.speed = 4.2
	_walker.personal_space = 0.0
	_racing = true
	var route: PackedVector3Array = _trail()
	route.reverse()
	route.append(Vector3(39, 1.6, 17.8))
	route.append(_home.origin)
	_walker.walk_ended.connect(_finish, CONNECT_ONE_SHOT)
	_walker.walk_via(route, -_home.basis.z)
	_animator.direct(&"Jog_Fwd", &"loop")


func _finish() -> void:
	_racing = false
	_walker.speed = _speed
	_walker.personal_space = _space
	_animator.release_pose()
	if _twin.global_position.distance_to(_player.global_position) < 9.0 and not Game.dialogue.is_set(&"home_notice"):
		_twin.head.say("You took the short way!")


func _reset() -> void:
	if _ambush != null:
		_ambush.cancel()
	if _leading:
		_stop_leading()
		_twin.global_transform = _home
	var conversation: Conversation = Conversation.find(self)
	if _camera != null:
		if _telling and conversation != null:
			_lower_glass()
		else:
			_close()
	if conversation != null and conversation.ended.is_connected(_start_race):
		conversation.ended.disconnect(_start_race)
		_twin.global_transform = _home
	if _racing:
		_walker.stop()
		_twin.global_transform = _home
