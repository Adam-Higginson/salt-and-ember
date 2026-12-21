extends Node3D
## The harbour households take their places as the opening film starts, or
## once control passes to the player when it doesn't play.
## The same three people keep their speakers, quest targets and conversations.

const RADIUS: float = 0.34
const SPEED: float = 2.55
const RUN: float = 3.3
const SIDE: float = 0.59
const CATCH_SIDE: float = 0.29
const CATCH_TIME: float = 0.68
const PASS_GAP: float = 1.08

# Direction of the incoming roll. Otis starts with the hoop at the west end.
var _direction: float = -1.0
var _holding: bool = true
var _elapsed: float = 0.0
var _following: bool = false
var _open_for_trade: bool = false
var _catcher: CharacterModel
var _hand: ArmReach
var _rest_curl: Vector2
var _rest_grip: Vector2
var _lean: HoopLean
var _paused: bool = false
var _parked: bool = false
var _hoop_start: Transform3D

@onready var _walk: HomeWalk = $"../Walk"
@onready var _stall: Node3D = $"../Promenade/Fishmonger"
@onready var _counter: ShopCounter = $"../Promenade/Fishmonger/Browse"
@onready var _sales: Interactable3D = $"../Promenade/Fishmonger/Browse/Reach"
@onready var _hud: Hud3D = $"../Hud3D"
@onready var _front: Node3D = $"../Promenade/Fishmonger/Stall"
@onready var _seller: Islander = $"../Islanders/Fisherman/Routine"
@onready var _tom: Crewmate = $"../Islanders/Fisherman"
@onready var _talk: Interactable3D = $"../Islanders/Fisherman/Reach"
@onready var _dot: Islander = $"../Islanders/Neighbours/Dot/Routine"
@onready var _otis: Islander = $"../Islanders/Neighbours/Otis/Routine"
@onready var _hoop: RigidBody3D = $Hoop
@onready var _left: Marker3D = Marker3D.new()
@onready var _dot_model: CharacterModel = $"../Islanders/Neighbours/Dot/Model/Character"
@onready var _otis_model: CharacterModel = $"../Islanders/Neighbours/Otis/Model/Character"


func _ready() -> void:
	add_child(_left)
	_hoop_start = _hoop.transform
	_walk.came_ashore.connect(_open)
	# The film's village shot finds the children already at their game.
	if _walk.conversation != null:
		_walk.conversation.started.connect(_on_talk_started)
	set_physics_process(false)


func _on_talk_started(tree_id: StringName) -> void:
	if tree_id != HomeWalk.OPENING_FILM:
		return
	if not _open_for_trade:
		_open()
		return
	# Played again (a jump to a shot, a replay): what went before may have put
	# Dot back at the beans (landing.gd), so start the game afresh.
	_restart_game.call_deferred()


func _restart_game() -> void:
	_release()
	_holding = true
	_elapsed = 0.0
	_direction = -1.0
	_following = false
	_hoop.transform = _hoop_start
	_hoop.linear_velocity = Vector3.ZERO
	_hoop.angular_velocity = Vector3.ZERO
	_station(_dot, to_global(Vector3(-RUN + PASS_GAP, 0, -SIDE)), -PI / 2)
	_station(_otis, to_global(Vector3(-RUN, 0, CATCH_SIDE)), 0.0)


func _open() -> void:
	if _open_for_trade:
		return
	_open_for_trade = true
	# Keep Tom within speaking distance of a customer against the front rail.
	if not _tom.directed:
		_station(_seller, _stall.to_global(Vector3(0, 0.22, -0.62)), _stall.global_rotation.y + PI)
	_counter.keeper = _tom
	_counter.prompt = _tom.prompt()
	_counter.display = ShopCounter.FishDisplay.new()
	_counter.add_child(_counter.display)
	_counter.display.setup(_front, _tom, _hud)
	if not _dot.crewmate.directed:
		_station(_dot, to_global(Vector3(-RUN + PASS_GAP, 0, -SIDE)), -PI / 2)
		_station(_otis, to_global(Vector3(-RUN, 0, CATCH_SIDE)), 0.0)
	_update_counter()
	set_physics_process(true)


func _station(routine: Islander, at: Vector3, yaw: float) -> void:
	routine.set_physics_process(false)
	routine.walker.stop()
	routine.walker.follow_ground = false
	routine.crewmate.global_position = at
	routine.crewmate.global_rotation.y = yaw
	routine.crewmate.rest()
	routine.crewmate.reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_update_counter()
	var gathered: bool = Game.dialogue.is_set(&"find_twins_flag") \
			and not Game.dialogue.is_set(&"home_notice")
	if gathered:
		if not _parked:
			_release()
			_hoop.freeze = true
			_hoop.visible = true
			_hoop.global_transform = Transform3D(Basis.IDENTITY, Vector3(27.18, 1.68, 7.54))
			_hoop.reset_physics_interpolation()
			_parked = true
		return
	if _parked:
		_parked = false
		_station(_seller, _stall.to_global(Vector3(0, 0.22, -0.62)), _stall.global_rotation.y + PI)
		_holding = true
		_elapsed = 0.0
		_direction = -1.0
		_following = false
		_hoop.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-RUN, 0.342, 0))
		_hoop.linear_velocity = Vector3.ZERO
		_hoop.angular_velocity = Vector3.ZERO
		_station(_dot, to_global(Vector3(-RUN + PASS_GAP, 0, -SIDE)), -PI / 2)
		_station(_otis, to_global(Vector3(-RUN, 0, CATCH_SIDE)), 0.0)
	var active: bool = _dot.crewmate.is_present() and _otis.crewmate.is_present() \
			and not _dot.crewmate.directed and not _otis.crewmate.directed \
			and _dot.can_process() and _otis.can_process()
	_hoop.visible = active
	var conversation: Conversation = Conversation.find(self)
	# The game goes on behind the opening film: its village shot looks at it.
	var talking: bool = conversation != null and conversation.is_active() \
			and conversation.talking != HomeWalk.OPENING_FILM
	if not active or talking:
		if not _paused:
			_paused = true
			for child: CharacterModel in [_dot_model, _otis_model]:
				if child.watch == _left:
					child.head_turn = 0.0
					child.watch = null
			_release()
			_dot.walker.stop()
			_otis.walker.stop()
			_hoop.freeze = true
		return
	# Watch the contact point. Watching a physics body directly aims at adult head height.
	var side: float = clampf(_hoop.position.x, -1.0, 1.0)
	var offset: float = clampf((RUN - absf(_hoop.position.x) - 0.08) * 0.58, 0.0, 0.11)
	var palm: float = lerpf(0.015, -0.004, (side + 1.0) * 0.5)
	_left.position = _hoop.position + Vector3(side * (0.085 + offset), RADIUS - 0.035, palm)
	for child: CharacterModel in [_dot_model, _otis_model]:
		child.watch = _left
		var attention: float = 0.29 if child == _catcher else 0.64
		child.head_turn = move_toward(child.head_turn, attention, delta * 2.5)
	if _dot.walker.is_waiting or _otis.walker.is_waiting:
		_hoop.freeze = true
		return
	if _hoop.freeze:
		_hoop.freeze = false
	if _paused:
		_paused = false
		if not _holding:
			_chase(_receiver(), true)
			if _following:
				_chase(_sender(), false)

	if _holding:
		_return_pass(delta)
		return

	var left: float = RUN - _direction * _hoop.position.x
	if not _following:
		var distance: float = RUN + _direction * _hoop.position.x
		_pose(1.0 - smoothstep(0.12, 0.52, distance), 1.0)
		if distance > 0.52:
			_release()
			_chase(_sender(), false)
			_following = true
	var ready: bool = not _receiver().walker.is_walking
	if ready and left < 0.84:
		_pose(1.0 - smoothstep(0.18, 0.84, left))
	if ready and left <= 0.12:
		_holding = true
		_elapsed = 0.0
	# Brake as the child reaches out, leaving a little momentum in the rim.
	_roll(_direction * minf(SPEED, sqrt(5.0 * maxf(left, 0.0))))


func _return_pass(delta: float) -> void:
	_elapsed += delta
	var through: float = minf(_elapsed / CATCH_TIME, 1.0)
	# Give under the catch, draw the hoop back a little, then push through.
	var aim: float = RUN - 0.035 + 0.115 * sin(through * PI)
	var gap: float = _direction * aim - _hoop.position.x
	_roll(gap * 10.0 - _direction * smoothstep(0.64, 1.0, through) * 1.25)
	_pose(1.0, through)
	if through >= 1.0:
		_direction *= -1.0
		_holding = false
		_following = false
		_chase(_receiver(), true)


func _roll(speed: float) -> void:
	_hoop.sleeping = false
	var push: float = clampf((speed - _hoop.linear_velocity.x) * 12.0, -9.0, 9.0)
	_hoop.apply_central_force(Vector3.RIGHT * push * _hoop.mass)
	_hoop.apply_torque(Vector3.BACK * (-push * _hoop.mass * RADIUS))


func _receiver() -> Islander:
	return _dot if _direction > 0.0 else _otis


func _sender() -> Islander:
	return _otis if _direction > 0.0 else _dot


func _chase(child: Islander, leads: bool) -> void:
	var finish: float = _direction * (RUN if leads else RUN - PASS_GAP)
	var side: float = -1.0 if child == _dot else 1.0
	var z: float = side * (CATCH_SIDE if leads else SIDE)
	child.walker.speed = SPEED * (1.15 if leads else 0.97)
	child.walker.walk_to_point(to_global(Vector3(finish, 0, z)), Vector3(0, 0, -side))


func _pose(weight: float, through: float = 0.0) -> void:
	if _catcher == null:
		_catcher = _dot_model if _hoop.position.x > 0.0 else _otis_model
		_catcher.grip_left = _left
		_rest_grip = Vector2(_catcher.grip_lift, _catcher.finger_grip)
		_catcher.grip_lift = 0.045 if _catcher == _dot_model else 0.029
		var rig: Skeleton3D = _catcher.skeleton
		if rig != null:
			_hand = rig.get_node_or_null(^"HoldUp_L") as ArmReach
			if _hand != null:
				_rest_curl = Vector2(_hand.finger_curl, _hand.thumb_curl)
				_hand.finger_curl = 1.13 if _catcher == _dot_model else 0.86
				_hand.thumb_curl = 0.38
			_lean = HoopLean.new()
			_lean.name = "HoopLean"
			_lean.bone = rig.find_bone(_catcher.bone_name("spine_01"))
			_lean.arm = rig.find_bone(_catcher.bone_name("upperarm_r"))
			_lean.elbow = rig.find_bone(_catcher.bone_name("lowerarm_r"))
			rig.add_child(_lean)
			rig.move_child(_lean, 0)
	var side: float = 1.0 if _catcher == _dot_model else -1.0
	# Clear the brass on approach and release. Only close around the seated rim.
	_left.position.y += 0.06 * sin(weight * PI)
	_catcher.finger_grip = smoothstep(0.68, 1.0, weight)
	_catcher.grip = weight
	if is_instance_valid(_lean):
		var across: float = clampf((_hoop.position.x - side * RUN) * 1.8, -0.62, 0.62)
		_lean.forward = global_basis * Vector3(across, 0, side)
		_lean.angle = sqrt(weight) * (0.39 + 0.18 * sin(through * PI))


func _release() -> void:
	if _catcher == null:
		return
	_catcher.grip = 0.0
	_catcher.grip_left = null
	_catcher.grip_lift = _rest_grip.x
	_catcher.finger_grip = _rest_grip.y
	if is_instance_valid(_hand):
		_hand.finger_curl = _rest_curl.x
		_hand.thumb_curl = _rest_curl.y
	_hand = null
	_catcher = null
	if is_instance_valid(_lean):
		_lean.angle = 0.0
		_lean.queue_free()
		_lean = null


func _update_counter() -> void:
	var quest: bool = Game.dialogue.is_set(&"home_asked") \
			and not Game.dialogue.is_set(&"home_fish")
	_sales.enabled = not quest and _tom.is_present() and not _tom.directed
	if _tom.directed or not _tom.is_present():
		return
	# The stew handover goes straight to dialogue even with an empty purse.
	var after_speech: bool = Game.dialogue.is_set(&"home_bedtime") and not quest
	_talk.enabled = quest or after_speech
	# Leave the centre of the counter free for trading.
	var side: float = 1.12 if after_speech else 0.0
	_talk.global_position = _stall.to_global(Vector3(side, 0.85, 0.72))
	var player: Player3D = _walk.player
	if player.global_position.distance_squared_to(_tom.global_position) < 12.25:
		_tom.face_towards(player.global_position)
	else:
		_tom.rest()


# Work on the animated spine before the hands are solved. The feet keep
# the walker's last planted pose and the upper body follows the rolling rim.
class HoopLean extends SkeletonModifier3D:
	var bone: int
	var arm: int
	var elbow: int
	var forward: Vector3
	var angle: float

	func _process_modification() -> void:
		if angle <= 0.0 or bone < 0:
			return
		var rig: Skeleton3D = get_skeleton()
		var axis: Vector3 = Vector3.UP.cross(forward).normalized()
		_rotate(rig, bone, axis, angle)
		# Let the free arm trail behind and out for balance.
		_rotate(rig, arm, axis, angle * 0.42)
		_rotate(rig, arm, forward, -angle * 0.74)
		_rotate(rig, elbow, axis, -angle * 1.25)

	func _rotate(rig: Skeleton3D, index: int, axis: Vector3, amount: float) -> void:
		if index < 0:
			return
		var pose: Transform3D = rig.get_bone_global_pose(index)
		var local: Vector3 = rig.global_basis.inverse() * axis
		pose.basis = Basis(local.normalized(), amount) * pose.basis
		rig.set_bone_global_pose(index, pose)
