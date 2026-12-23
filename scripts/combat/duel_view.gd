class_name DuelView
extends Node
## Keeps the view of a story duel clear (#902). Locked on, you stand to one side of the picture and
## what you're facing has the middle; the lantern keeps to your shoulder instead of hovering over
## its head; and the lock holds right across the ground the duel is fought on.

const MistVoice = preload("res://scripts/weather/mist_voice.gd")
## How far the lens moves over, more so when you're right up against it, and how far back it stands.
const SIDESTEP: float = 0.85
const CLOSE_SIDESTEP: float = 1.1
const BACK: float = 4.7
## The least it stands back, however near the edge of the ground you are.
const NEAREST: float = 3.0
## How far it looks down: less than usual, so the trunks and boughs stay in the picture.
const TILT: float = -13.0

## The music of the duel; its heat follows how much of the foe is left.
var music: DuelMusic = DuelMusic.new()

var _player: Player3D
var _foe: Stumpback
var _spirit: LanternSpirit
var _middle: Vector3
var _room: float
var _shoulder: Marker3D = Marker3D.new()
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
		return
	_player = player
	var lock: LockOn = _player.get_node(^"LockOn") as LockOn
	_reach_was = Vector2(lock.reach, lock.release_distance)
	lock.reach = 16.0
	lock.release_distance = 24.0
	_zoom_was = _player.camera_rig.zoom
	_tilt_was = _player.camera_rig.lock_pitch_degrees
	_player.camera_rig.lock_pitch_degrees = TILT
	_place()
	_spirit = _player.get_node_or_null(^"LanternSpirit") as LanternSpirit
	if _spirit != null:
		_spirit.hold_at(_shoulder)
	_guard_the_ears()
	var duellist: Duellist = _player.get_node(^"Duellist") as Duellist
	if not duellist.strike_landed.is_connected(_struck):
		duellist.strike_landed.connect(_struck)
	music.strike_up()
	set_process(true)


func stop() -> void:
	if not is_processing():
		return
	set_process(false)
	music.leave_off()
	if is_instance_valid(_player):
		var lock: LockOn = _player.get_node(^"LockOn") as LockOn
		lock.reach = _reach_was.x
		lock.release_distance = _reach_was.y
		_player.camera_rig.camera.h_offset = 0.0
		_player.camera_rig.zoom = _zoom_was
		_player.camera_rig.lock_pitch_degrees = _tilt_was
	if is_instance_valid(_spirit):
		_spirit.let_go()


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	if is_instance_valid(_foe):
		var whole: float = Stumpback.NIGHT_VITALITY if _foe.meaner else Stumpback.VITALITY
		var left: float = _foe.life / whole
		music.wary = _foe.phase in [Stumpback.Phase.WIND, Stumpback.Phase.PAW]
		music.heat = 1.0 if left < 0.5 else (0.6 if left < 0.8 else 0.0)
		if _foe.phase == Stumpback.Phase.FALL:
			music.leave_off(0.35, true)
	_place()
	_player.camera_rig.zoom = _stand_back()
	var lens: Camera3D = _player.camera_rig.camera
	var gap: float = LockOn.flat_distance(_player.global_position, _foe.global_position) \
			if is_instance_valid(_foe) else 9.0
	var over: float = lerpf(CLOSE_SIDESTEP, SIDESTEP, smoothstep(1.5, 3.0, gap))
	lens.h_offset = lerpf(lens.h_offset, over, 1.0 - exp(-delta * 4.0))


# How far behind you the lens may be before it leaves the ground.
func _stand_back() -> float:
	var back: Vector3 = _player.camera_rig.camera.global_basis.z
	back.y = 0.0
	back = back.normalized()
	var from: Vector3 = _player.global_position - _middle
	from.y = 0.0
	var along: float = from.dot(back)
	var out: float = _room * _room - from.length_squared() + along * along
	return clampf(sqrt(maxf(out, 0.0)) - along, NEAREST, BACK)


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


func _place() -> void:
	var facing: Vector3 = _player.facing
	_shoulder.global_position = _player.global_position + Vector3.UP * 1.4 \
			- facing.cross(Vector3.UP) * 0.9 - facing * 0.2
