class_name DuelView
extends Node
## Keeps the view of a story duel clear (#902). Locked on, you stand to one side of the picture and
## what you're facing has the middle; the lantern keeps to your shoulder instead of hovering over
## its head; and the lock holds right across the ground the duel is fought on.

const MistVoice = preload("res://scripts/weather/mist_voice.gd")
## How far the lens moves over, more so when you're right up against it, and how far back it stands.
const SIDESTEP: float = 0.85
const CLOSE_SIDESTEP: float = 1.1
const BACK: float = 4.5
const CLOSE_BACK: float = 3.3
## The least it stands back, however near the edge of the ground you are.
const NEAREST: float = 3.0
## The fastest it swings round, in degrees a second: quicker than that and you lose your bearings.
const SWING: float = 160.0
## But once it has run past you, you want to see what it hits.
const CHASE_SWING: float = 260.0
const CHASE_BACK: float = 5.0
## How far it looks down: less than usual, so the trunks and boughs stay in the picture.
const TILT: float = -13.0
## How much louder than elsewhere being hit is, in decibels.
const OUCH: float = 8.0
## How near the lens may come to somebody before they're left out of the picture.
const ELBOW_ROOM: float = 1.6
## How far a stump is thinned when it would stand in front of you.
const THINNED: float = 0.9
## How long it takes to thin, or to come back.
const THIN_SECONDS: float = 0.3

## The music of the duel; its heat follows how much of the foe is left.
var music: DuelMusic = DuelMusic.new()

var _player: Player3D
var _foe: Stumpback
var _spirit: LanternSpirit
var _middle: Vector3
var _room: float
var _shoulder: Marker3D = Marker3D.new()
var _hidden: Array[CharacterModel] = []
var _thinned: Dictionary[Node3D, float] = {}
# What was on it before, for each paint made to thin a stump.
var _paints: Dictionary[ShaderMaterial, Material] = {}
var _lamp_side: float = -1.0
var _reach_was: Vector2
var _zoom_was: float
var _tilt_was: float


func _ready() -> void:
	add_child(_shoulder)
	add_child(music)
	set_process(false)


## Frames [param player] against [param foe], with the lens kept within [param room] metres of
## [param middle]: past that are the trees.
func start(player: Player3D, foe: Stumpback, middle: Vector3, room: float) -> void:
	_foe = foe
	_middle = middle
	_room = room
	if is_processing():
		music.strike_up()
		return
	_player = player
	var lock: LockOn = _player.get_node(^"LockOn") as LockOn
	_reach_was = Vector2(lock.reach, lock.release_distance)
	lock.reach = 16.0
	lock.release_distance = 24.0
	_zoom_was = _player.camera_rig.zoom
	_tilt_was = _player.camera_rig.lock_pitch_degrees
	_player.camera_rig.lock_pitch_degrees = TILT
	_player.camera_rig.lock_turn_limit = SWING
	_place()
	_spirit = _player.get_node_or_null(^"LanternSpirit") as LanternSpirit
	if _spirit != null:
		_spirit.hold_at(_shoulder)
	_guard_the_ears()
	_raise_the_hurt(OUCH)
	var duellist: Duellist = _player.get_node(^"Duellist") as Duellist
	if not duellist.strike_landed.is_connected(_struck):
		duellist.strike_landed.connect(_struck)
		duellist.beaten.connect(_beaten)
	music.strike_up()
	set_process(true)


## Gives the picture and the music back. [param at_once] when there's no time left to ease them.
func stop(at_once: bool = false) -> void:
	if not is_processing():
		return
	set_process(false)
	FoliageFade.clear_view()
	# The tune gets right out of the way of the last blow.
	music.leave_off(0.35, is_instance_valid(_foe) and _foe.phase == Stumpback.Phase.FALL)
	if is_instance_valid(_player):
		var lock: LockOn = _player.get_node(^"LockOn") as LockOn
		lock.reach = _reach_was.x
		lock.release_distance = _reach_was.y
		var lens: Camera3D = _player.camera_rig.camera
		if at_once:
			lens.h_offset = 0.0
		else:
			lens.create_tween().tween_property(lens, ^"h_offset", 0.0, 0.7) \
					.set_trans(Tween.TRANS_SINE)
		_player.camera_rig.zoom = _zoom_was
		_player.camera_rig.lock_pitch_degrees = _tilt_was
		_player.camera_rig.lock_turn_limit = 0.0
		_player.camera_rig.lock_held = false
		_player.camera_rig.lock_regain = 0.5
	_raise_the_hurt(-OUCH)
	_bring_back_the_hidden()
	_thin_the_stumps(Vector3.ZERO, INF)
	if not at_once and is_instance_valid(_foe) and _foe.phase == Stumpback.Phase.FALL:
		# It keeps out of the picture until its foe has gone.
		var aside: Tween = create_tween()
		aside.tween_method(func(_along: float) -> void: _place(get_process_delta_time(), 0.0),
				0.0, 1.0, 1.6)
		aside.tween_callback(_free_the_lantern)
	else:
		_free_the_lantern()


func _exit_tree() -> void:
	stop(true)
	_free_the_lantern()


# Unless something else has hold of it by now.
func _free_the_lantern() -> void:
	if is_instance_valid(_spirit) and _spirit.held == _shoulder \
			and not (is_processing() and is_inside_tree()):
		_spirit.let_go()


# Being hit has to be heard over a fight as loud as this one.
func _raise_the_hurt(by: float) -> void:
	if not is_instance_valid(_player):
		return
	var voice: AudioStreamPlayer = _player.get_node_or_null(^"DuelSounds/Hurt") as AudioStreamPlayer
	if voice != null:
		voice.volume_db += by


func _process(delta: float) -> void:
	if is_instance_valid(_foe):
		var left: float = _foe.life / float(_foe.whole())
		music.wary = _foe.phase in [Stumpback.Phase.WIND, Stumpback.Phase.PAW]
		music.heat = 1.0 if left < 0.5 else (0.6 if left < 0.8 else 0.0)
	_place(delta)
	var lens: Camera3D = _player.camera_rig.camera
	var gap: float = LockOn.flat_distance(_player.global_position, _foe.global_position) \
			if is_instance_valid(_foe) else 9.0
	# Close in for the blows, wide for the runs; and steady while either of you is flying past.
	var gone_by: bool = is_instance_valid(_foe) and _foe.has_gone_by()
	_player.camera_rig.zoom = _stand_back(CHASE_BACK if gone_by
			else lerpf(CLOSE_BACK, BACK, smoothstep(2.5, 4.0, gap)))
	_player.camera_rig.lock_held = not gone_by and (_player.is_dodging() \
			or (is_instance_valid(_foe) and _foe.phase == Stumpback.Phase.CHARGE))
	_player.camera_rig.lock_regain = 0.08 if gone_by else 0.5
	_player.camera_rig.lock_turn_limit = CHASE_SWING if gone_by else SWING
	var over: float = lerpf(CLOSE_SIDESTEP, SIDESTEP, smoothstep(1.5, 3.0, gap))
	# Quicker in than out, so it's never inside something for long.
	var room: float = _room_beside(lens, over)
	lens.h_offset = lerpf(lens.h_offset, room,
			1.0 - exp(-delta * (14.0 if room < lens.h_offset else 4.0)))
	# Leaves give way between the lens and the fight, and right in front of it.
	var feet: Vector3 = _player.global_position
	FoliageFade.set_view(lens.global_position, feet + Vector3.UP, feet.y, 2.4, 4.5)
	var eye: Vector3 = lens.global_position + lens.global_basis.x * lens.h_offset
	_step_aside(eye)
	_thin_the_stumps(eye, delta)


# How far the lens can step aside before it's in something: its own arm only looks behind you.
func _room_beside(lens: Camera3D, wanted: float) -> float:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.4
	var ask: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.transform = Transform3D(Basis.IDENTITY, lens.global_position)
	ask.motion = lens.global_basis.x * wanted
	ask.collision_mask = Stumpback.WALLS
	var people: Array[RID] = [_player.get_rid()]
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var someone: CollisionObject3D = node as CollisionObject3D
		if someone != null:
			people.append(someone.get_rid())
	ask.exclude = people
	return wanted * lens.get_world_3d().direct_space_state.cast_motion(ask)[0]


# Whoever is watching isn't drawn while the lens is backed right up against them.
func _step_aside(lens: Vector3) -> void:
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var animator: CrewAnimator = node.get_node_or_null(^"Animator") as CrewAnimator
		if animator == null or not is_instance_valid(animator.character):
			continue
		var body: CharacterModel = animator.character
		var gap: float = LockOn.flat_distance(lens, body.global_position)
		if body.visible and gap < ELBOW_ROOM:
			body.hide()
			_hidden.append(body)
		elif gap > ELBOW_ROOM + 0.3 and _hidden.has(body):
			body.show()
			_hidden.erase(body)


func _bring_back_the_hidden() -> void:
	for body: CharacterModel in _hidden:
		if is_instance_valid(body):
			body.show()
	_hidden.clear()


# A stump between the lens and you is seen through. At once, and all of them solid again, with an
# endless [param delta].
func _thin_the_stumps(eye: Vector3, delta: float) -> void:
	for node: Node in get_tree().get_nodes_in_group(Stumpback.STUMPS):
		var stump: Node3D = node as Node3D
		if stump == null:
			continue
		var wanted: float = 0.0
		if is_finite(delta):
			var from: Vector2 = Vector2(eye.x, eye.z)
			var to: Vector2 = Vector2(_player.global_position.x, _player.global_position.z)
			var at: Vector2 = Vector2(stump.global_position.x, stump.global_position.z)
			var beside: float = at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to))
			# One you're only standing by isn't in front of you.
			if beside < 1.5 and at.distance_to(from) < to.distance_to(from) - 0.3:
				wanted = THINNED
		var was: float = _thinned.get(stump, 0.0)
		if is_equal_approx(was, wanted):
			continue
		var now: float = move_toward(was, wanted, delta * THINNED / THIN_SECONDS) if is_finite(delta) else wanted
		_thinned[stump] = now
		for mesh: Node in stump.find_children("*", "MeshInstance3D", true, false):
			_thin(mesh as MeshInstance3D, now)


# Its paint is shared with others like it, so it has its own while it's thin.
func _thin(body: MeshInstance3D, amount: float) -> void:
	for surface: int in body.mesh.get_surface_count() if body.mesh != null else 0:
		var own: ShaderMaterial = body.get_surface_override_material(surface) as ShaderMaterial
		if own == null or not _paints.has(own):
			var usual: ShaderMaterial = body.get_active_material(surface) as ShaderMaterial
			if usual == null or amount == 0.0:
				continue
			own = usual.duplicate() as ShaderMaterial
			_paints[own] = body.get_surface_override_material(surface)
			body.set_surface_override_material(surface, own)
		if amount == 0.0:
			body.set_surface_override_material(surface, _paints[own])
			_paints.erase(own)
		else:
			own.set_shader_parameter(&"thinned", amount)


# How far behind you the lens may be before it leaves the ground.
func _stand_back(wanted: float) -> float:
	var back: Vector3 = _player.camera_rig.camera.global_basis.z
	back.y = 0.0
	back = back.normalized()
	var from: Vector3 = _player.global_position - _middle
	from.y = 0.0
	var along: float = from.dot(back)
	var out: float = _room * _room - from.length_squared() + along * along
	return clampf(sqrt(maxf(out, 0.0)) - along, NEAREST, wanted)


# The theme goes down with you. Starting again starts it from the top.
func _beaten() -> void:
	if is_processing():
		music.fall_silent()


func _struck(_foe_cut: Node3D, _killed: bool, _cut: KnifeCut) -> void:
	music.step_back()


# So many blows can land on one frame that together they'd distort: the storm has a limiter for
# that, and by day nothing does.
func _guard_the_ears() -> void:
	var bus: int = AudioServer.get_bus_index(&"Master")
	for index: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, index) is AudioEffectHardLimiter:
			return
	MistVoice.limit_peaks(self)


# The lantern keeps to the side of you in the picture that your foe isn't on, nearer the lens.
# [param sure] is how far over the foe must be before the lantern changes sides.
func _place(delta: float = 1.0, sure: float = 0.4) -> void:
	var lens: Basis = _player.camera_rig.camera.global_basis
	var across: Vector3 = Vector3(lens.x.x, 0, lens.x.z).normalized()
	var over: float = 1.0
	if is_instance_valid(_foe):
		over = (_foe.global_position - _player.global_position).dot(across)
	if absf(over) > sure:
		_lamp_side = move_toward(_lamp_side, -signf(over), delta * 7.0)
	_shoulder.global_position = _player.global_position + Vector3.UP * 1.25 \
			+ across * _lamp_side + across.cross(Vector3.UP) * -0.5
