extends Node3D
## The harbour households take their places once control passes to the player.
## The same three people keep their speakers, quest targets and conversations.

const RADIUS: float = 0.34
const SPEED: float = 2.55
const RUN: float = 3.3
const SIDE: float = 0.59

var _playing: bool = false
var _open_for_trade: bool = false
var _direction: float = 1.0
var _rest: float = 0.8

@onready var _walk: HomeWalk = $"../Walk"
@onready var _stall: Node3D = $"../Promenade/Fishmonger"
@onready var _counter: ShopCounter = $"../Promenade/Fishmonger/Browse"
@onready var _sales: Interactable3D = $"../Promenade/Fishmonger/Browse/Reach"
@onready var _seller: Islander = $"../Islanders/Fisherman/Routine"
@onready var _tom: Crewmate = $"../Islanders/Fisherman"
@onready var _talk: Interactable3D = $"../Islanders/Fisherman/Reach"
@onready var _dot: Islander = $"../Islanders/Neighbours/Dot/Routine"
@onready var _otis: Islander = $"../Islanders/Neighbours/Otis/Routine"
@onready var _hoop: RigidBody3D = $Hoop


func _ready() -> void:
	_walk.came_ashore.connect(_open)
	set_physics_process(false)


func _open() -> void:
	if _open_for_trade:
		return
	_open_for_trade = true
	# Keep Tom within speaking distance of a customer against the front rail.
	_station(_seller, _stall.to_global(Vector3(0, 0.22, -0.62)), _stall.global_rotation.y + PI)
	_counter.keeper = _tom
	_station(_dot, to_global(Vector3(-RUN + 0.9, 0, -SIDE)), -PI / 2)
	_station(_otis, to_global(Vector3(-RUN, 0, SIDE)), -PI / 2)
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
	var active: bool = _dot.crewmate.is_present() and _otis.crewmate.is_present() \
			and not _dot.crewmate.directed and not _otis.crewmate.directed \
			and _dot.can_process() and _otis.can_process()
	_hoop.visible = active
	if not active:
		_hoop.freeze = true
		return
	var conversation: Conversation = Conversation.find(self)
	var talking: bool = conversation != null and conversation.is_active()
	if talking or _counter.is_open():
		if _playing:
			_dot.walker.stop()
			_otis.walker.stop()
			_playing = false
			_rest = 0.3
		_hoop.freeze = true
		return
	if _dot.walker.is_waiting or _otis.walker.is_waiting:
		_hoop.freeze = true
		return
	if not _playing:
		_rest -= delta
		if _rest <= 0.0:
			_send()
		return
	_hoop.freeze = false
	var left: float = RUN - _direction * _hoop.position.x
	if left > 0.015:
		# Accelerate the wheel at the push and slow it down at the catch.
		_hoop.sleeping = false
		var speed: float = _direction * minf(SPEED, sqrt(10.0 * left))
		var push: float = clampf((speed - _hoop.linear_velocity.x) * 12.0, -9.0, 9.0)
		_hoop.apply_central_force(Vector3.RIGHT * push * _hoop.mass)
		_hoop.apply_torque(Vector3.BACK * (-push * _hoop.mass * RADIUS))
	else:
		_hoop.freeze = true
		if not _dot.walker.is_walking and not _otis.walker.is_walking:
			_direction *= -1.0
			_playing = false
			_rest = 1.15


func _send() -> void:
	_playing = true
	_hoop.freeze = false
	_hoop.linear_velocity = Vector3.ZERO
	_hoop.angular_velocity = Vector3.ZERO
	_chase(_dot, -SIDE, _direction > 0)
	_chase(_otis, SIDE, _direction < 0)


func _chase(child: Islander, z: float, leads: bool) -> void:
	var finish: float = _direction * (RUN - (0.0 if leads else 0.9))
	child.walker.speed = SPEED if leads else SPEED * 0.82
	child.walker.walk_to_point(to_global(Vector3(finish, 0, z)), Vector3(0, 0, -z))


func _update_counter() -> void:
	var quest: bool = Game.dialogue.is_set(&"home_asked") \
			and not Game.dialogue.is_set(&"home_fish")
	_sales.enabled = not quest and _tom.is_present() and not _tom.directed
	if _tom.directed or not _tom.is_present():
		return
	# Talk over the pot at the left, buy at the trays. For the stew the
	# conversation takes priority so a player with no money can always finish.
	_talk.global_position = _stall.to_global(Vector3(0.0 if quest else -1.25, 0.85, 0.72))
	var player: Player3D = _walk.player
	if player.global_position.distance_squared_to(_tom.global_position) < 12.25:
		_tom.face_towards(player.global_position)
	else:
		_tom.rest()
