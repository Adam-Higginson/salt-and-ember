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

## Whether they've just been beaten, and the dark is closing before another try.
var is_down: bool:
	get:
		return _curtain != null and _falling

var _curtain: CanvasLayer
var _fade: Tween
var _falling: bool = false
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
	music.strike_up()
	set_process(true)


## Beaten: a moment on the ground, then dark, and [param restart] puts everyone back on their marks
## before it lifts.
func try_again(restart: Callable) -> void:
	if is_down:
		return
	_lift_curtain()
	_falling = true
	_player.controls_enabled = false
	_curtain = CanvasLayer.new()
	_curtain.layer = 90
	add_child(_curtain)
	var black: ColorRect = ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.modulate.a = 0.0
	_curtain.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade = create_tween()
	_fade.tween_interval(0.5)
	_fade.tween_property(black, "modulate:a", 1.0, 0.35)
	_fade.tween_callback(func() -> void:
		_falling = false
		_player.controls_enabled = true
		_refill()
		restart.call())
	_fade.tween_interval(0.12)
	_fade.tween_property(black, "modulate:a", 0.0, 0.4)
	_fade.tween_callback(_lift_curtain)


func _refill() -> void:
	(_player.get_node(^"Duellist") as Duellist).hearts.refill()


func _lift_curtain() -> void:
	if _falling and is_instance_valid(_player):
		_refill()
		_player.controls_enabled = true
	_falling = false
	if _fade != null:
		_fade.kill()
		_fade = null
	if is_instance_valid(_curtain):
		_curtain.queue_free()
	_curtain = null


func stop() -> void:
	_lift_curtain()
	if not is_processing():
		return
	set_process(false)
	FoliageFade.clear_view()
	music.leave_off()
	if is_instance_valid(_player):
		var lock: LockOn = _player.get_node(^"LockOn") as LockOn
		lock.reach = _reach_was.x
		lock.release_distance = _reach_was.y
		_player.camera_rig.camera.h_offset = 0.0
		_player.camera_rig.zoom = _zoom_was
		_player.camera_rig.lock_pitch_degrees = _tilt_was
		_player.camera_rig.lock_turn_limit = 0.0
		_player.camera_rig.lock_held = false
		_player.camera_rig.lock_regain = 0.5
	if is_instance_valid(_spirit):
		_spirit.let_go()


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	if is_instance_valid(_foe):
		var left: float = _foe.life / float(_foe.whole())
		music.wary = _foe.phase in [Stumpback.Phase.WIND, Stumpback.Phase.PAW]
		music.heat = 1.0 if left < 0.5 else (0.6 if left < 0.8 else 0.0)
		if _foe.phase == Stumpback.Phase.FALL:
			music.leave_off(0.35, true)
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
