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

## The music of the duel; its heat follows how much of the foe is left.
var music: DuelMusic = DuelMusic.new()

var _player: Player3D
var _foe: Stumpback
var _spirit: LanternSpirit
var _middle: Vector3
var _room: float
var _shoulder: Marker3D = Marker3D.new()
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
	if is_instance_valid(_spirit):
		_spirit.let_go()


func _exit_tree() -> void:
	stop(true)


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
	lens.h_offset = lerpf(lens.h_offset, over, 1.0 - exp(-delta * 4.0))
	# Leaves give way between the lens and the fight, and right in front of it.
	var feet: Vector3 = _player.global_position
	FoliageFade.set_view(lens.global_position, feet + Vector3.UP, feet.y, 2.4, 4.5)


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
func _place(delta: float = 1.0) -> void:
	var lens: Basis = _player.camera_rig.camera.global_basis
	var across: Vector3 = Vector3(lens.x.x, 0, lens.x.z).normalized()
	var over: float = 1.0
	if is_instance_valid(_foe):
		over = (_foe.global_position - _player.global_position).dot(across)
	if absf(over) > 0.4:
		_lamp_side = move_toward(_lamp_side, -signf(over), delta * 7.0)
	_shoulder.global_position = _player.global_position + Vector3.UP * 1.25 \
			+ across * _lamp_side + across.cross(Vector3.UP) * -0.5
