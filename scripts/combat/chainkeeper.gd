class_name Chainkeeper
extends CharacterBody3D
## Instance scenes/prototype/creatures/chainkeeper.tscn on a flat floor.
## Call begin(player) to engage. Listen for beaten to handle any reward.
## Commit at the flash, then hold a successful catch until the fist lands.

signal beaten(quality: float)
signal hook_landed(at: Vector3, slam: bool)
signal noise(cue: StringName, at: Vector3)

const Rig = preload("res://scripts/combat/chainkeeper_rig.gd")
const HEALTH: int = 260
const LAST_STAND: float = 5.0
const STOMP_RADIUS: float = 2.12
const BELLY_RADIUS: float = 2.48
const SMASH_RADIUS: float = 2.58
const SMASH_ARC: float = 68.0
const SMASH_OFFSET: float = 1.86
const SMASH_CONTACT: float = 1.60
const BODY_GAP: float = 1.39

const WINDUP: float = 32.0 / 30.0
const RELEASE: float = 0.25
const AIM_LOCK: float = WINDUP + RELEASE - 0.30
const SPIN_RADIUS: float = 2.84
const CHARGE_FLIGHT: float = 0.46
const CHARGE_CYCLE: float = 11.0 / 30.0
const SPIN_START: float = 18.0 / 30.0
const SPIN_END: float = 47.0 / 30.0
const PUNCH_CONTACT: float = 19.0 / 30.0
const FLIGHT: float = 0.47
const GRAVITY: float = 14.0
const OPEN: Color = Color(0.23, 0.102, 0.009)
const WARN: Color = Color(0.23, 0.18, 0.11)


const DRIVES: Dictionary[StringName, Vector3] = {
	&"punch": Vector3(12, 19, 0.70), &"smash": Vector3(36, 48, 0.82),
	&"sweep": Vector3(22, 35, 0.48), &"drag": Vector3(21, 34, 0.58),
	&"shove": Vector3(8, 16, 0.34), &"backhand": Vector3(12, 21, 0.42),
}

var rig: Rig = Rig.new()
var phase: StringName = &"idle"
var life: int = HEALTH
var furious: bool
var active: bool = false
var elapsed: float = 0.0
var first_cast: bool = true
## World-axis movement limits relative to the starting position on a flat floor.
@export var movement_area: Rect2 = Rect2(-1.45, -5.1, 4.65, 5.35)
@export var retry_offset: Vector3 = Vector3(1.4, 0.02, -4.83)
@export var water_depth: float = 0.45

var anchor: Vector3
var bank: Rect2
var water_level: float
var _initial_yaw: float
var _player: Player3D
var _fighter: Duellist
var _aim: Vector3
var _end: Vector3
var _start: Vector3
var _last_tip: Vector3
var _launch: Vector3
var _fired: bool
var _landed: bool
var _blows: int
var _close: int
var _wait: float
var _was_kept: bool
var _body: CollisionShape3D
var _post: Marker3D = Marker3D.new()
var _light: LanternSpirit
var _pitch: float
var _eye_height: float
var _pullback: float
var _turn_from: float
var _turn_by: float
var _retract: bool
var _casts: int
var _pursuit: int
var _steps: int
var _chips: int
var _chain: bool
var _follow: bool
var _lunged: float
var _retreating: float
var _circles_left: bool
var _turn_attack: bool
var _caught: bool
var _choice: int
var charge_airborne: bool
var _throw_direction: Vector3
var _charge_stride: float
var _blocked: bool
var _gave_room: bool
var _crowded: float
var _rear_hits: int
var _rear_window: float
var _rear_time: float
var _rear_repeat: bool
var _rear_follow: bool
var _return_tip: Vector3
var _returning_iron: bool
var _rear_speed: float = 1.0
var _escape_turn: bool
var _escape_distance: float
var _pressure: int
var _previous_fist: Vector3
var _previous_palm: Vector3
var _previous_chest: Vector3

func _ready() -> void:
	anchor = global_position
	_initial_yaw = rotation.y
	bank = Rect2(Vector2(anchor.x, anchor.z) + movement_area.position, movement_area.size)
	water_level = anchor.y - water_depth
	add_child(rig)
	# The rig, not itself: its mooring post isn't one of its feet.
	Traces.give(rig, GroundPrints.Shape.BOOT, 1.0, 2.6, 1.3)
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 1.0
	capsule.height = 2.65
	_body = CollisionShape3D.new()
	_body.shape = capsule
	_body.position.y = 1.325
	add_child(_body)
	add_child(_post)
	_post.top_level = true
	_post.global_position = anchor + Vector3(3.7, 1.52, -1.43)


func _physics_process(delta: float) -> void:
	if phase == &"defeated":
		queue_free()
	else:
		advance(delta)


func _exit_tree() -> void:
	if phase == &"collapse" and is_instance_valid(_player):
		_frame_fall(0.0, 0.0)
	if active and is_instance_valid(_player) and _player.is_inside_tree() and is_instance_valid(_fighter):
		_leave()
	if is_instance_valid(_light) and _light.held == _post:
		_light.let_go()


func light_bank(player: Player3D) -> void:
	if _light == null:
		_light = player.get_node(^"LanternSpirit") as LanternSpirit
		_light.hold_at(_post)


func begin(player: Player3D) -> void:
	if active or life == 0:
		return
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	if fighter.is_in_story_duel() or fighter.is_down:
		return
	_player = player
	light_bank(player)
	_pitch = player.camera_rig.lock_pitch_degrees
	_eye_height = player.camera_rig.height
	player.camera_rig.lock_pitch_degrees = -7.5
	_fighter = fighter
	_was_kept = _fighter.keeps_place
	_fighter.keeps_place = true
	_fighter.reset_woodland_duel(null, _retry)
	_fighter.chainkeeper = self
	active = true
	add_to_group(LockOn.GROUP)
	_enter(&"introduction")


func _leave() -> void:
	charge_airborne = false
	active = false
	_player.camera_rig.lock_pitch_degrees = _pitch
	_player.camera_rig.height = _eye_height
	_player.camera_rig.zoom -= _pullback
	_pullback = 0.0
	remove_from_group(LockOn.GROUP)
	_fighter.chainkeeper = null
	_fighter.keeps_place = _was_kept
	_fighter.reset_woodland_duel(null)


func _retry() -> void:
	_leave()
	rig.hold()
	_player.global_position = anchor + retry_offset
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_player.camera_rig.look_along(-retry_offset)
	global_position = anchor
	rotation.y = _initial_yaw
	life = HEALTH
	first_cast = true
	_blows = 0
	_close = 0
	_casts = 0
	_steps = 0
	_pursuit = 0
	_chips = 0
	_choice = 0
	_retreating = 0.0
	_gave_room = false
	_crowded = 0.0
	_pressure = 0
	_rear_hits = 0
	_rear_time = 0.0
	_rear_repeat = false
	_rear_follow = false
	_escape_turn = false
	_circles_left = false
	furious = false
	_chain = false
	_follow = false
	reset_physics_interpolation()
	_enter(&"idle")


func holding_player() -> bool:
	return active and (phase == &"reel" or (_caught and not _fired))


# Stay on the Blender brace pose until the fist takes over with hit recoil.
func haul_time() -> float:
	if phase == &"reel":
		return elapsed
	if _caught and not _fired:
		return 0.70 + 0.10 * elapsed / PUNCH_CONTACT
	return -1.0


func lock_point() -> Vector3:
	return global_position + Vector3.UP * 1.85


func lock_sign() -> LockOn.Sign:
	if is_open():
		return LockOn.Sign.STRIKE
	if phase in [&"stomp", &"belly_slam"] and not _fired:
		return LockOn.Sign.CLEAR
	if phase == &"backswing" and not _fired:
		return LockOn.Sign.DODGE
	if phase == &"spin" and elapsed <= SPIN_END and not _fired:
		return LockOn.Sign.CLEAR
	if phase in [&"sweep", &"smash", &"brace", &"charge", &"drag"] and not _fired:
		return LockOn.Sign.DODGE
	return LockOn.Sign.WATCH


func is_open() -> bool:
	# He exposes himself when the hook sticks. A fist or sweep that
	# connects lets him recover his guard. Evade it to earn a quick cut.
	match phase:
		&"miss":
			return elapsed >= 0.32
		&"struggle", &"stunned":
			return true
		&"exhausted":
			return elapsed >= 0.28 and elapsed < 1.07
		&"belly_slam":
			return elapsed >= 1.52 and elapsed < 2.75
		&"knee", &"stomp":
			return _fired and not _landed and elapsed >= 0.81
		&"backhand":
			return not _follow and not _landed and elapsed >= 0.86
		&"punch":
			return not _chain and _fired and not _landed and elapsed >= 0.74
		&"sweep":
			return not _landed and elapsed >= 1.51
		&"smash":
			return _fired and elapsed >= 1.67 and elapsed < 2.34
	return false


# A cut into the unplated back always bites, even mid-swing. It doesn't
# cancel that swing or create a recovery opening at the front.
func takes_full_damage() -> bool:
	if not active:
		return false
	var towards: Vector3 = Duellist.flat_direction(global_position, _player.global_position)
	return is_open() or _behind(towards)


func _behind(direction: Vector3) -> bool:
	return global_basis.z.dot(direction) < -0.5


func cut(damage: int) -> bool:
	if not active or damage <= 0:
		return false
	if _behind(Duellist.flat_direction(global_position, _player.global_position)):
		_rear_hits += 1
		_rear_window = 1.8
	else:
		_rear_hits = 0
	var exposed: bool = takes_full_damage()
	if not exposed:
		# Glancing blows chip the plates but never cancel a committed attack.
		damage = floori(damage * 0.2)
		if damage == 0:
			return false
		_chips += 1
	life = maxi(0, life - damage)
	if life == 0:
		_retract = rig.is_extended()
		if _retract:
			_end = rig.tip()
		_leave()
		_body.set_deferred(&"disabled", true)
		_enter(&"collapse")
		beaten.emit(maxf(0.0, 1.0 - _blows * 0.15))
		return true
	# Commit the interrupt on the damage tick, before any more of the old
	# attack can run. A live backswing cannot be stun-locked by more cuts.
	if _rear_hits >= 2:
		if phase == &"backswing":
			_rear_follow = true
		else:
			_interrupt_from_behind()
		return true
	if is_open() and phase in [&"stunned", &"punch", &"backhand"]:
		rig.act(&"stagger" if damage >= 20 else &"flinch", 0.065)
	return true


func _enter(next: StringName) -> void:
	if phase == &"charge" or _rear_speed != 1.0:
		rig.moves.speed_scale = 1.0
		_rear_speed = 1.0
	_caught = next == &"punch" and phase == &"reel"
	phase = next
	elapsed = 0.0
	_fired = false
	_landed = false
	_lunged = 0.0
	_blocked = false
	var clip: StringName = &"last_stand" if next == &"collapse" else next
	if _caught:
		clip = &"uppercut"
	if next in [&"punch", &"backhand", &"knee", &"shove"]:
		_previous_fist = rig.contact(&"Shin.L" if next == &"knee" else &"Digit1.L")
		_previous_palm = rig.contact(&"Digit1.R")
		_previous_chest = _player.global_position + Vector3.UP * 0.90
	rig.act(clip, 0.04 if next in [&"cast", &"miss", &"backswing"] else 0.13)
	if next == &"idle":
		_wait = 0.06 if furious else 0.14
		_steps = 0
	elif next == &"backswing":
		_aim = -global_basis.z
		noise.emit(&"rear_rattle", global_position)
	elif next == &"escape":
		_aim = global_basis.z
		noise.emit(&"bark", global_position)
	elif next == &"windup":
		_casts += 1
		noise.emit(&"swing_links", global_position)
		_target_hook(0.0)
	elif next in [&"brace", &"charge", &"drag", &"spin", &"backhand", &"shove"]:
		_aim = global_basis.z
		_turn_from = rotation.y
		if next == &"brace":
			_aim = Duellist.flat_direction(global_position, _player.global_position)
			_turn_by = angle_difference(_turn_from, atan2(_aim.x, _aim.z))
		if next in [&"brace", &"backhand", &"shove"]:
			noise.emit(&"bark", global_position)
		elif next == &"drag":
			noise.emit(&"grind", global_position)
		elif next == &"spin":
			noise.emit(&"swing_links", global_position)
	elif next in [&"knee", &"stomp", &"belly_slam", &"retreat"]:
		_aim = global_basis.z
		match next:
			&"retreat":
				noise.emit(&"grind", global_position)
			&"knee":
				noise.emit(&"bark", global_position)
			_:
				# Lower, and with his links: this one is coming through the ground.
				noise.emit(&"ground_bark", global_position)
	elif next == &"rage":
		furious = true
		_close = 0
		noise.emit(&"fury", global_position)
	elif next == &"exhausted":
		noise.emit(&"pant", global_position)
	elif next in [&"walk", &"pursue"]:
		noise.emit(&"grind", global_position)
	elif next in [&"smash", &"sweep", &"punch"]:
		_aim = global_basis.z
		if next == &"smash":
			_end = to_global(Vector3(0, 0.11, SMASH_OFFSET))
			noise.emit(&"bellow", global_position)
		elif next == &"punch":
			_chain = furious or _choice % 3 == 2
			_choice += 1
			noise.emit(&"bark", global_position)
	elif next == &"reel":
		_fighter.snagged()
		_player.knock_back(Vector3.ZERO, 0.06)
		noise.emit(&"taut", _player.global_position)
		_start = _player.global_position
	elif next == &"collapse":
		(_player.get_node(^"HitStop") as HitStop).freeze(7)
		# Under the tune, which ends on this blow.
		noise.emit(&"felled", global_position)
	rig.cue(Color.BLACK)


# All contacts after the killing blow are scenery. Never run the cast hit test.
func _collapse(delta: float) -> void:
	var previous: float = elapsed - delta
	_frame_fall(smoothstep(0.0, 0.35, elapsed) * (1.0 - smoothstep(4.3, LAST_STAND, elapsed)), delta)
	if _retract:
		rig.stretch(_end, 1.0 - smoothstep(0.0, 0.4, elapsed))
		if elapsed >= 0.4:
			_retract = false
			rig.hold()
	if previous < 0.18 and elapsed >= 0.18:
		noise.emit(&"last_roar", global_position)
	if previous < 1.06 and elapsed >= 1.06:
		noise.emit(&"swing_links", global_position)
	if previous < 1.86 and elapsed >= 1.86:
		_start = rig.hand()
		_end = to_global(Vector3(-1.15, 0.14, 1.75))
		_end = _bank_limit(_end)
	if elapsed >= 1.86 and not _landed:
		var fall: float = clampf((elapsed - 1.86) / 0.6, 0.0, 1.0)
		var tip: Vector3 = _start.lerp(_end, fall)
		tip.y = lerpf(_start.y, _end.y, fall * fall)
		rig.stretch(tip, smoothstep(0.0, 0.32, fall), 0.24)
		if fall >= 1.0:
			_landed = true
			rig.land(Vector3.DOWN * 14.0)
			hook_landed.emit(_end, true)
	if previous < 2.3 and elapsed >= 2.3:
		noise.emit(&"knees", global_position)
	if elapsed >= 2.65:
		if previous < 2.65:
			noise.emit(&"release", global_position)
		rig.release(clampf((elapsed - 2.65) / 1.65, 0.0, 1.0),
				smoothstep(3.85, 4.18, elapsed), smoothstep(4.6, LAST_STAND, elapsed))
	if previous < 4.18 and elapsed >= 4.18:
		noise.emit(&"links_down", global_position)
		if _light.held == _post:
			_light.let_go()
	if elapsed >= LAST_STAND:
		_enter(&"defeated")


# Steps the view back so that all of him is in it as he goes down. Turning it stays the player's.
func _frame_fall(share: float, delta: float) -> void:
	var camera: CameraRig = _player.camera_rig
	var baseline: float = camera.zoom - _pullback
	camera.zoom = baseline * (1.0 + 0.4 * share)
	_pullback = camera.zoom - baseline
	camera.height = _eye_height + 0.43 * share
	camera.ease_towards(global_position - _player.global_position, share * delta)


func advance(delta: float) -> void:
	if not active and phase != &"collapse":
		if phase in [&"idle", &"defeated"] and not rig.moves.is_playing():
			rig.act(phase)
		return
	if active and (_fighter.is_down or not _player.controls_enabled):
		return
	if charge_airborne:
		if not _player.is_on_floor():
			if _caught:
				elapsed += delta
				_recover_hook()
			elif phase == &"backswing":
				# Let the chain finish travelling while the victim is in flight.
				elapsed += delta * _rear_speed
				_blind_swing()
			return
		charge_airborne = false
		# A low landing stops the slide.
		var landing: Vector3 = _player.global_position
		if landing.y > water_level:
			var skid: Vector3 = Vector3.ZERO if _player.is_on_wall() else _throw_direction * 3.3
			_player.knock_back(skid, 0.50)
			noise.emit(&"body_land", landing)
		else:
			_player.knock_back(Vector3.ZERO, 0.50)
		_wait = 0.67
	elapsed += delta * _rear_speed
	if phase == &"collapse":
		_collapse(delta)
		return
	var feet: Vector3 = _player.global_position
	# Frame the raised hook at close range. Only follow it during lock-on.
	var lift: float = 0.0
	if phase == &"smash" and _player.camera_rig.look_target == self:
		lift = smoothstep(0.15, 0.93, elapsed) * (1.0 - smoothstep(1.31, 1.97, elapsed))
	var roar: float = 0.0
	if phase == &"rage" and _player.camera_rig.look_target == self:
		roar = smoothstep(0.0, 0.39, elapsed) * (1.0 - smoothstep(0.85, 1.85, elapsed))
	if roar > 0.0 or _pullback > 0.0:
		var camera: CameraRig = _player.camera_rig
		var baseline: float = camera.zoom - _pullback
		camera.zoom = baseline * (1.0 + 0.24 * roar)
		_pullback = camera.zoom - baseline
	lift += roar
	_player.camera_rig.height = _eye_height + 0.43 * lift
	_player.camera_rig.lock_pitch_degrees = -7.5 + 4.0 * lift
	var gap: float = global_position.distance_to(feet)
	var behind: bool = global_basis.z.dot(feet - global_position) < 0.0
	# A long knife cut can reach beyond the stomp. Count the actual hits,
	# independent of the radius used for lingering at his heels.
	var rear: bool = _behind(Duellist.flat_direction(global_position, feet))
	_rear_window = maxf(0.0, _rear_window - delta)
	if not rear or _rear_window <= 0.0:
		_rear_hits = 0
	if not rear or gap > STOMP_RADIUS:
		_rear_time = 0.0
	elif phase not in [&"miss", &"struggle", &"recovery", &"stunned", &"parried"]:
		_rear_time += delta
	if gap < 1.88 and not behind and not holding_player() and phase != &"introduction":
		_crowded += delta
	elif behind or gap > 2.12 or holding_player():
		_crowded = 0.0
	if _player.travel.dot(Duellist.flat_direction(global_position, feet)) > 1.25:
		_retreating = 1.3
	else:
		_retreating = maxf(0.0, _retreating - delta)
	if phase in [&"turn", &"turn_left", &"wheel", &"wheel_left", &"quarter", &"quarter_left"]:
		var duration: float = rig.moves.get_animation(phase).length
		rotation.y = _turn_from + _turn_by * smoothstep(0.0, duration, elapsed)
		if elapsed >= duration:
			if _escape_turn:
				_escape_turn = false
				_enter(&"windup")
			elif _turn_attack:
				_enter(&"backhand")
			else:
				_enter(&"idle")
				_wait = 0.0
		return
	var warning: bool = (phase == &"windup" and elapsed >= AIM_LOCK) or (
			phase == &"cast" and elapsed < RELEASE) or (phase == &"punch" and elapsed < 0.54) or (
			phase == &"smash" and elapsed > 1.0 and not _fired) or (
			phase == &"sweep" and elapsed > 0.62 and elapsed < 1.0)
	warning = warning or (phase in [&"backswing", &"backhand", &"shove", &"brace"] and not _fired) or (
			phase == &"drag" and elapsed < 0.88) or (
			phase == &"spin" and elapsed < SPIN_START)
	rig.cue(OPEN if is_open() else (WARN if warning else Color.BLACK))
	if DRIVES.has(phase):
		var drive: Vector3 = DRIVES[phase]
		var desired: float = drive.z * smoothstep(drive.x, drive.y, elapsed * 30.0)
		var moved: Vector3 = _step(_aim * (desired - _lunged))
		_lunged = desired
		if phase == &"smash":
			_end += moved
		if elapsed >= drive.y / 30.0 and elapsed - delta < drive.y / 30.0:
			_foot(1.0)
	match phase:
		&"introduction":
			if elapsed <= 0.86:
				_track_shoulder(feet, delta)
			if elapsed >= 0.86 and not _fired:
				_fired = true
				noise.emit(&"challenge", global_position)
			if elapsed >= rig.moves.get_animation(phase).length:
				_enter(&"idle")
				_wait = 0.0
		&"idle":
			if not rig.moves.is_playing():
				rig.act(&"idle")
			if elapsed >= _wait:
				_decide(gap)
		&"walk", &"pursue", &"sidestep", &"sidestep_left":
			_track(delta, gap)
		&"brace", &"charge":
			_rush(delta)
		&"drag", &"spin":
			_iron(delta)
		&"backswing":
			_blind_swing()
		&"escape":
			_escape()
		&"knee":
			_contact_blow(0.34, 0.58)
			if phase == &"knee" and elapsed >= 1.07:
				_enter(&"idle")
		&"stomp", &"belly_slam":
			_ground_blow()
		&"retreat":
			var travel: float = -0.82 * smoothstep(0.10, 0.60, elapsed)
			_step(_aim * (travel - _lunged))
			_lunged = travel
			var share: float = smoothstep(0.0, 0.19, elapsed) * (1.0 - smoothstep(0.66, 0.93, elapsed))
			rig.stretch(to_global(Vector3(-1.12, 0.09, 1.12)), share, 0.22)
			if elapsed >= 0.93:
				rig.hold()
				_enter(&"windup")
		&"shove", &"backhand":
			_cuff(delta)
		&"rage":
			if not _fired and elapsed >= 0.97:
				_fired = true
				hook_landed.emit(global_position + global_basis.z * 1.1, true)
			if elapsed >= 1.96:
				_enter(&"idle")
				_wait = 0.0
		&"exhausted":
			rig.stretch(_end, 1.0 - smoothstep(0.93, 1.65, elapsed), 0.25)
			if elapsed >= 1.73:
				rig.hold()
				_enter(&"idle")
		&"windup":
			# Flash at commitment. Neither target nor launch changes after it.
			if elapsed < AIM_LOCK:
				_target_hook(delta)
			_spin(elapsed)
			if elapsed >= WINDUP:
				_enter(&"cast")
		&"cast":
			_throw()
		&"miss":
			# The hook stays buried. Spare links run on before he takes up the load.
			var spill: float = smoothstep(0.0, 0.13, elapsed)
			rig.stretch(_end, 1.0, spill * (0.98 - 0.48 * smoothstep(0.22, 0.55, elapsed)))
			if elapsed >= 0.56:
				_enter(&"struggle")
		&"struggle":
			var effort: float = fmod(elapsed, 0.8)
			var slack: float = 0.5 * (1.0 - smoothstep(0.0, 0.26, effort)
					+ smoothstep(0.59, 0.80, effort))
			rig.stretch(_end, 1.0, slack)
			if effort >= 0.26 and effort - delta < 0.26:
				noise.emit(&"taut", rig.hand())
			if elapsed >= 0.8:
				_enter(&"recovery")
		&"recovery":
			rig.stretch(_end, 1.0 - smoothstep(0.15, 0.48, elapsed))
			if elapsed >= 0.8:
				rig.hold()
				_enter(&"idle")
		&"reel":
			var target: Vector3 = global_position + _aim * 1.55
			# The catch checks his shoulder before the first yank. Plant, pull again.
			var haul: float = 0.49 * smoothstep(0.075, 0.33, elapsed)
			haul += 0.51 * smoothstep(0.37, 0.68, elapsed)
			var to: Vector3 = _start.lerp(target, haul)
			# Lift a low catch clear of the bank lip using the player's
			# collision body. Release the lift as the second pull settles.
			if _start.y < anchor.y - 0.2 and elapsed < 0.56:
				var height: float = anchor.y + 0.18
				_player.velocity.y = clampf((height - feet.y) * 14.0, 0.0, 10.0)
			var speed: float = maxf(10.0, _start.distance_to(target) * 3.1)
			var pull: Vector3 = (to - feet).slide(Vector3.UP).limit_length(delta * speed)
			_player.knock_back(pull / maxf(delta, 0.00001), 0.05)
			if elapsed >= 0.31 and elapsed - delta < 0.31 or elapsed >= 0.65 and elapsed - delta < 0.65:
				noise.emit(&"skid", feet)
			if elapsed >= 0.37 and elapsed - delta < 0.37:
				noise.emit(&"taut", feet)
			var caught: Vector3 = feet + Vector3.UP * 0.83
			rig.stretch(_last_tip.lerp(caught, smoothstep(0.0, 0.08, elapsed)))
			if elapsed >= 0.70:
				_end = caught
				if not _within_grip(feet):
					_player.knock_back(Vector3.ZERO, 0.0)
					_enter(&"recovery")
				else:
					_player.knock_back(Vector3.ZERO, PUNCH_CONTACT)
					_enter(&"punch")
		&"punch":
			if _caught:
				if not _fired:
					_player.knock_back(Vector3.ZERO, 0.06)
					_end = feet + Vector3.UP * 0.83
				_recover_hook()
			if elapsed >= 0.4 and elapsed - delta < 0.4:
				noise.emit(&"fist", global_position)
			if _caught:
				if not _fired and elapsed >= PUNCH_CONTACT:
					_fired = true
					_player.knock_back(Vector3.ZERO, 0.0)
					if _within_grip(feet):
						_launch_hit(_aim * 5.1, &"uppercut_hit")
				if elapsed >= 1.47:
					_enter(&"retreat" if _landed else &"idle")
				return
			_contact_blow(0.55, 0.77)
			if phase != &"punch":
				return
			if _chain and elapsed >= 0.91:
				if furious and (_off_bank() or gap > 3.3):
					_enter(&"windup")
				else:
					_follow = furious
					_face_for_cuff()
			elif elapsed >= 43.0 / 30.0:
				_enter(&"idle")
		&"smash":
			_smash()
		&"sweep":
			_sweep(delta)
		&"parried":
			rig.stretch(_end, 1.0 - smoothstep(0.0, 0.35, elapsed))
			if elapsed >= 0.8:
				rig.hold()
				_enter(&"stunned")
		&"stunned":
			if elapsed >= 1.0:
				_enter(&"idle")


func _target_hook(delta: float) -> void:
	# Lead ordinary movement. A dodge is a brief impulse, not a running speed.
	var feet: Vector3 = _player.global_position
	var lead: Vector3 = Vector3.ZERO
	if not _player.is_dodging():
		lead = _player.travel.slide(Vector3.UP) * (FLIGHT + WINDUP + RELEASE - elapsed)
	_end = feet + lead.limit_length(3.6)
	_end.y = clampf(feet.y + 0.11, water_level, anchor.y + 0.11)
	_aim = Duellist.flat_direction(global_position, _end)
	_track_shoulder(_end, delta)


func _track_shoulder(feet: Vector3, delta: float) -> void:
	var offset: Vector3 = feet - global_position
	if offset.slide(Vector3.UP).length_squared() > 0.01:
		rotation.y = rotate_toward(rotation.y, atan2(offset.x, offset.z), 4.5 * delta)


# The heavy end orbits the throwing shoulder. Let the wrist move inside
# that arc rather than adding its fast changes of direction to the hook.
func _orbit(angle: float) -> Vector3:
	return to_global(Vector3(-2.24 - 0.14 * cos(angle) + 0.40 * sin(angle),
			2.07 + 1.77 * cos(angle), 0.32 + 1.70 * sin(angle)))


func _velocity(start: Vector3) -> Vector3:
	return (_end - start) / FLIGHT + Vector3.UP * (0.5 * GRAVITY * FLIGHT)


func _spin(time: float) -> void:
	var out: float = smoothstep(0.30, 0.82, time)
	if out <= 0.0:
		return
	var u: float = clampf((time - 0.5) / (WINDUP + RELEASE - 0.5), 0.0, 1.0)
	var sweep: float = 3.0 * PI + 0.39
	var angle: float = PI + sweep * (0.73 * u + 0.27 * u * u)
	_last_tip = _orbit(angle)
	# Match tangents at release, even on a deliberately short practice cast.
	var left: float = WINDUP + RELEASE - time
	if left < RELEASE:
		var release: Vector3 = _orbit(PI + sweep)
		var rate: float = sweep * 1.27 / (WINDUP + RELEASE - 0.5)
		var tangent: Vector3 = (release - _orbit(PI + sweep - 0.01)) * (rate / 0.01)
		_last_tip += (tangent - _velocity(release)) * left * (1.0 - smoothstep(0.0, RELEASE, left))
	rig.stretch(_last_tip, out, 0.035 * (1.0 - u))


func _throw() -> void:
	if elapsed < RELEASE:
		_spin(WINDUP + elapsed)
		return
	if not _fired:
		_fired = true
		_spin(WINDUP + RELEASE)
		_start = _last_tip
		first_cast = false
		_launch = _velocity(_start)
		Commotion.thrown(get_tree(), _start, _launch, rig.hook)
		noise.emit(&"cast_whip", _start)
	var t: float = clampf(elapsed - RELEASE, 0.0, FLIGHT)
	var tip: Vector3 = _start + _launch * t + Vector3.DOWN * (0.5 * GRAVITY * t * t)
	rig.stretch(tip, 1.0, 0.16 * sin(PI * t / FLIGHT))
	var feet: Vector3 = _player.global_position
	var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(
			feet, Vector3(_last_tip.x, feet.y, _last_tip.z), Vector3(tip.x, feet.y, tip.z))
	_last_tip = tip
	if tip.y < feet.y + 1.58 and feet.distance_to(nearest) < 0.69:
		if _fighter.parry.is_active() and _fighter.has_pan():
			_fighter.receive_hit(1, global_position)
			_end = tip
			_enter(&"parried")
			return
		if not _fighter.is_invulnerable() and not _fighter.is_slipping():
			_aim = Duellist.flat_direction(global_position, feet)
			_enter(&"reel")
			return
	if t >= FLIGHT:
		rig.land(_launch + Vector3.DOWN * GRAVITY * FLIGHT)
		hook_landed.emit(_end, false)
		_enter(&"miss")


# A pull stopped by stone is not a successful grab. Never punch through it.
func _within_grip(feet: Vector3) -> bool:
	if global_position.distance_to(feet) > 2.12 or absf(feet.y - global_position.y) > 0.75:
		return false
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 1.2, feet + Vector3.UP * 0.83,
			collision_mask, [get_rid(), _player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _in_arc(direction: Vector3, reach: float, arc: float) -> bool:
	var feet: Vector3 = _player.global_position
	return absf(feet.y - global_position.y) < 0.9 and Duellist.in_reach(
			global_position, direction, feet, reach, arc)


func _strike(heavy: bool, throw_velocity: Vector3 = Vector3.ZERO) -> void:
	var result: Duellist.Hit = _fighter.receive_hit(1, global_position, heavy, throw_velocity)
	if result == Duellist.Hit.LANDED:
		_landed = true
		_blows += 1
	elif result == Duellist.Hit.PARRIED_PERFECTLY:
		_enter(&"stunned")


func _sweep(delta: float) -> void:
	if elapsed >= 0.24 and elapsed - delta < 0.24:
		noise.emit(&"sweep", global_position)
	# The iron travels once from right to left. Its centre trails the tip.
	var turn: float = smoothstep(0.79, 1.51, elapsed)
	var angle: float = lerpf(-1.39, 1.39, turn)
	var direction: Vector3 = _aim.rotated(Vector3.UP, angle)
	var share: float = smoothstep(0.24, 0.86, elapsed) * (1.0 - smoothstep(1.52, 1.97, elapsed))
	var tip: Vector3 = global_position + direction * 2.54 + Vector3.UP * (0.95 - 0.22 * sin(turn * PI))
	rig.stretch(tip, share, 0.12 * absf(cos(PI * turn)))
	if not _fired and absf(angle) <= 1.1 and _sweep_touches():
		_fired = true
		_strike(true)
	if elapsed >= 2.37:
		_enter(&"idle")


# Project the wrist and the hook onto the bank. Checking the radius from
# the keeper instead would hit while the actual chain still trails behind.
func _sweep_touches(spin: bool = false) -> bool:
	if not _in_arc(_aim, SPIN_RADIUS if spin else 2.54, 360.0 if spin else 120.0):
		return false
	var feet: Vector3 = _player.global_position
	var wrist: Vector3 = rig.hand()
	var iron: Vector3 = rig.hook.global_position
	wrist.y = feet.y
	iron.y = feet.y
	var closest: Vector3 = Geometry3D.get_closest_point_to_segment(feet, wrist, iron)
	if feet.distance_to(closest) <= 0.44:
		return true
	var elbow: Vector3 = rig.elbow()
	elbow.y = feet.y
	return feet.distance_to(Geometry3D.get_closest_point_to_segment(feet, elbow, wrist)) <= 0.49


func smash_warning() -> float:
	if not active or phase != &"smash" or _fired:
		return 0.0
	return clampf(elapsed / SMASH_CONTACT, 0.0, 1.0)


# Preview the remaining lunge against the bank, scenery and the same
# personal space as _step. A player moving into the way can still block it.
func smash_landing() -> Vector3:
	var remaining: float = DRIVES[&"smash"].z - _lunged
	if remaining <= 0.0:
		return _end
	var forward: Vector3 = _bank_limit(global_position + _aim * remaining) - global_position
	var distance: float = forward.length()
	if distance < 0.001:
		return _end
	var delta_to_player: Vector3 = _player.global_position - global_position
	var along: float = delta_to_player.dot(forward / distance)
	var side_squared: float = maxf(0.0, delta_to_player.length_squared() - along * along)
	if along > 0.0 and side_squared < BODY_GAP * BODY_GAP:
		var stop_at: float = along - sqrt(BODY_GAP * BODY_GAP - side_squared)
		forward = forward.limit_length(maxf(0.0, stop_at))
	if forward.is_zero_approx():
		return _end
	var hit: KinematicCollision3D = move_and_collide(forward, true, 0.001)
	return _end + (forward if hit == null else hit.get_travel())


func _smash() -> void:
	# Lock the landing on the bank when the shoulders rise. A sidestep
	# leaves him kneeling over the buried iron for a full second.
	var drop: float = clampf((elapsed - 1.29) / 0.31, 0.0, 1.0)
	var tip: Vector3 = _end + Vector3.UP * (3.74 * (1.0 - drop * drop))
	tip -= _aim * (1.62 * (1.0 - sin(drop * PI * 0.5)))
	tip -= global_basis.x * (1.38 * (1.0 - smoothstep(0.12, 0.93, drop)))
	var share: float = smoothstep(0.44, 1.19, elapsed) * (1.0 - smoothstep(2.38, 2.75, elapsed))
	rig.stretch(tip, share, 0.32 * smoothstep(1.60, 1.81, elapsed))
	if not _fired and elapsed >= SMASH_CONTACT:
		_fired = true
		rig.land(Vector3.DOWN * 14.0)
		hook_landed.emit(_end, true)
		if _in_arc(_aim, SMASH_RADIUS, SMASH_ARC):
			_strike(true)
	if elapsed >= 3.07:
		_enter(&"idle")


func _off_bank() -> bool:
	var feet: Vector3 = _player.global_position
	# A flanker can step outside the movement rectangle and still be
	# within arm's reach. Only a drop in elevation requires a hook.
	return feet.y < water_level + 0.1


func _decide(gap: float) -> void:
	if life <= HEALTH / 2 and not furious:
		_enter(&"rage")
		return
	var to_player: Vector3 = Duellist.flat_direction(global_position, _player.global_position)
	var angle: float = angle_difference(rotation.y, atan2(to_player.x, to_player.z))
	# The bank bounds his boots, never his attention or the chain.
	if first_cast or _off_bank() or gap > 6.0:
		_enter(&"windup")
		return
	if gap <= STOMP_RADIUS and _behind(to_player) and _rear_time >= (0.70 if furious else 1.05):
		_answer_rear()
		return
	if gap < 2.4 and absf(angle) > 1.8:
		_follow = false
		_gave_room = false
		_face_for_cuff()
		return
	# Don't pin the player at the shore. Yield a stride if both
	# lateral landings would take them outside the dry part of the bank.
	if not _gave_room and gap < 2.15 and _cornered(to_player):
		_gave_room = true
		_enter(&"walk")
		rig.moves.play_backwards(&"walk", 0.12)
		return
	_gave_room = false
	# Respect the first sweep after a missed opening cast. Start punishing
	# a planted guard once he has fought his way back into close range.
	if gap < 1.88 and _crowded >= 0.72 and (_close > 0 or gap < 1.5) and not _cornered(to_player):
		_crowded = 0.0
		_follow = false
		if absf(angle) > 0.55:
			_face_for_cuff()
		else:
			var answers: Array[StringName] = [&"knee", &"shove", &"stomp", &"belly_slam"]
			_enter(answers[_pressure % answers.size()])
			_pressure += 1
		return
	if absf(angle) > deg_to_rad(15.5):
		_pivot(angle, false)
	elif gap > 3.3 and (_retreating > 0.0 or (_casts > 1 and _pursuit % 3 == 2)):
		_pursuit += 1
		_enter(&"brace")
	elif gap > 2.55 and _steps == 0:
		_steps = 1
		_enter(&"pursue" if furious or gap > 5.4 else &"walk")
	elif gap > 2.55:
		_pursuit += 1
		_enter(&"windup")
	elif _chips >= 2:
		_chips = 0
		_enter(&"shove")
	elif _steps == 0 and (_close % 3 == 2 or furious):
		_steps = 1
		_circles_left = not _circles_left
		_enter(&"sidestep_left" if _circles_left else &"sidestep")
	else:
		var sequence: Array[StringName] = [&"sweep", &"smash", &"punch", &"drag"]
		if furious:
			sequence = [&"spin", &"punch", &"drag", &"sweep", &"smash"]
		var move: StringName = sequence[_close % sequence.size()]
		_close += 1
		# A clear-the-area warning must leave a safe backflip landing.
		if move == &"spin" and not _room_to_flip(to_player):
			move = &"smash"
		_enter(move)


func _interrupt_from_behind() -> void:
	_rear_follow = _rear_repeat
	_rear_repeat = true
	_rear_hits = 0
	_rear_time = 0.0
	_escape_turn = false
	_turn_attack = false
	_follow = false
	_chain = false
	_returning_iron = rig.is_extended()
	if _returning_iron:
		_return_tip = rig.tip()
	_enter(&"backswing")
	# The same Blender anticipation lasts 350 ms or 250 ms when enraged.
	_rear_speed = 1.4 if furious else 1.0
	rig.moves.speed_scale = _rear_speed


func _answer_rear(escape: bool = false) -> void:
	var attack: StringName = &"stomp"
	if escape:
		var forward: Vector3 = global_basis.z
		# Shorten straight ahead instead of sliding along a diagonal boundary.
		for distance: float in [2.7, 2.1, 1.45]:
			var travel: Vector3 = forward * distance
			var landing: Vector3 = global_position + travel
			if _bank_limit(landing).is_equal_approx(landing) and not test_move(global_transform, travel):
				_escape_distance = distance
				attack = &"escape"
				break
	_rear_repeat = false
	_rear_follow = false
	_rear_hits = 0
	_rear_time = 0.0
	_follow = false
	_enter(attack)
	_rear_speed = 1.22 if furious else 1.0
	rig.moves.speed_scale = _rear_speed


func _blind_swing() -> void:
	# The loose iron travels from his right hip across his back. Use the
	# same moving elbow, hand and chain segments as the forward sweep.
	if _returning_iron:
		if elapsed < 0.16:
			rig.stretch(_return_tip, 1.0 - smoothstep(0.0, 0.16, elapsed))
			return
		_returning_iron = false
		rig.hold()
	var arc: float = smoothstep(0.35, 0.69, elapsed)
	var direction: Vector3 = _aim.rotated(Vector3.UP, lerpf(1.47, -1.28, arc))
	var tip: Vector3 = global_position + direction * 2.54 + Vector3.UP * (0.94 - 0.24 * sin(PI * arc))
	var share: float = smoothstep(0.16, 0.36, elapsed) * (1.0 - smoothstep(0.70, 1.11, elapsed))
	rig.stretch(tip, share, 0.12)
	if elapsed >= 0.35 and elapsed < 0.70 and not _fired and _sweep_touches():
		_fired = true
		# The arc rotates toward decreasing yaw. Throw along the tangent
		# at the player, with an outward component to clear the keeper.
		var radial: Vector3 = Duellist.flat_direction(global_position, _player.global_position)
		var sweep: Vector3 = radial.cross(Vector3.UP) + radial * 0.32
		_launch_hit(sweep.normalized() * 7.4, &"chain_hit")
	if not charge_airborne and elapsed >= rig.moves.get_animation(&"backswing").length:
		rig.hold()
		if _rear_follow:
			_answer_rear(true)
		else:
			var launched: bool = _landed
			_enter(&"idle")
			if launched:
				_wait = 0.55


func _escape() -> void:
	# Blender supplies lift and compression. Sweep the collision body along
	# the bank so a late obstruction can shorten the jump.
	var distance: float = _escape_distance * clampf((elapsed * 30.0 - 13.0) / 16.0, 0.0, 1.0)
	_step(_aim * (distance - _lunged))
	_lunged = distance
	if elapsed >= 29.0 / 30.0 and not _fired:
		_fired = true
		noise.emit(&"knees", global_position)
	if elapsed >= 40.0 / 30.0:
		var towards: Vector3 = Duellist.flat_direction(global_position, _player.global_position)
		var turn: float = angle_difference(rotation.y, atan2(towards.x, towards.z))
		if absf(turn) < deg_to_rad(25.0):
			_enter(&"windup")
		else:
			_escape_turn = true
			_pivot(turn, false)


func _room_to_flip(direction: Vector3) -> bool:
	var landing: Vector3 = _player.global_position + direction * 2.5
	return bank.grow(0.34).has_point(Vector2(landing.x, landing.z)) and (
			not _player.test_move(_player.global_transform, direction * 2.5))


func _bank_limit(dest: Vector3) -> Vector3:
	return Vector3(clampf(dest.x, bank.position.x, bank.end.x), dest.y,
			clampf(dest.z, bank.position.y, bank.end.y))


# Resolve the capsule against the scenery and keep enough room for the
# child's collision body. A committed lunge can run past a sidestep.
func _step(offset: Vector3) -> Vector3:
	if offset.is_zero_approx():
		return Vector3.ZERO
	var start: Vector3 = global_position
	var dest: Vector3 = _bank_limit(start + offset)
	var feet: Vector3 = _player.global_position
	if dest.distance_to(feet) < BODY_GAP and dest.distance_to(feet) < start.distance_to(feet):
		# A walking shoulder can displace a planted guard. Never pull the
		# player back into range during a dodge or overwrite a hit reaction.
		if phase in [&"walk", &"pursue"] and not _player.is_dodging() \
				and not _player.is_stumbling() and not _cornered(Duellist.flat_direction(start, feet)):
			_player.knock_back(Duellist.flat_direction(start, feet) * 2.4, 0.0)
		return Vector3.ZERO
	if dest.distance_to(start + offset) > 0.0001:
		_blocked = true
	if not start.is_equal_approx(dest):
		var contact: KinematicCollision3D = move_and_collide(dest - start, false, 0.001)
		if contact != null and contact.get_collider() != _player:
			_blocked = true
	return global_position - start


func _foot(side: float) -> void:
	noise.emit(&"stomp", to_global(Vector3(side * 0.44, 0.07, 0.21)))


func _pace(delta: float, cycle: float) -> void:
	var half: float = cycle * 0.5
	if floori(elapsed / half) > floori((elapsed - delta) / half):
		_foot(1.0 if floori(elapsed / half) % 2 == 1 else -1.0)


func _cornered(direction: Vector3) -> bool:
	var at: Vector3 = _player.global_position
	var right: Vector3 = direction.cross(Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var landing: Vector3 = at + right * side * 2.0
		if bank.grow(0.3).has_point(Vector2(landing.x, landing.z)):
			return false
	return true


func _track(delta: float, gap: float) -> void:
	var sidling: bool = phase in [&"sidestep", &"sidestep_left"]
	var cycle: float = rig.moves.get_animation(phase).length
	var dt: float = minf(delta, cycle - elapsed + delta)
	var dir: Vector3 = Duellist.flat_direction(global_position, _player.global_position)
	rotation.y = rotate_toward(rotation.y, atan2(dir.x, dir.z), 4.0 * dt)
	var stride: Vector3 = global_basis.z * (1.0 if phase == &"pursue" else 0.84)
	if _gave_room:
		stride = -stride
	elif sidling:
		stride = global_basis.x * (0.56 if phase == &"sidestep" else -0.56)
	elif gap < 1.35:
		stride = Vector3.ZERO
	_step(stride * dt / cycle)
	_pace(delta, cycle)
	var share: float = smoothstep(0.0, 0.2, elapsed) * (1.0 - smoothstep(cycle - 0.26, cycle, elapsed))
	rig.stretch(to_global(Vector3(-1.28, 0.11, -0.92)), share, 0.18)
	if elapsed >= cycle:
		rig.hold()
		_steps = 1
		_decide(global_position.distance_to(_player.global_position))


func _rush(delta: float) -> void:
	if phase == &"brace":
		rotation.y = _turn_from + _turn_by * smoothstep(0.0, 0.42, elapsed)
		if elapsed >= 0.62:
			_charge_stride = 0.0
			_enter(&"charge")
			noise.emit(&"skid", global_position)
		return
	# Match the moving capsule to the Blender stride as the shoulder accelerates.
	var rate: float = lerpf(0.82, 1.48, smoothstep(0.0, 0.55, elapsed))
	rig.moves.speed_scale = rate
	var stride: float = delta * rate / CHARGE_CYCLE
	var foot: int = floori(_charge_stride * 2.0)
	_charge_stride += stride
	if floori(_charge_stride * 2.0) > foot:
		_foot(-1.0 if foot % 2 == 1 else 1.0)
	_step(_aim * stride * 1.44)
	if not _fired and _in_arc(_aim, 1.56, 98.0):
		_fired = true
		_launch_hit(_aim * 6.6, &"shoulder")
	if _blocked or elapsed >= 1.48 or _landed:
		_end = global_position + _aim * 0.78 + Vector3.UP * 0.12
		if _blocked and not _landed:
			hook_landed.emit(_end, true)
		_enter(&"idle" if _landed else &"exhausted")
	elif not rig.moves.is_playing():
		rig.moves.play(&"charge", 0.0)


func _recover_hook() -> void:
	if rig.is_extended():
		rig.stretch(_end, 1.0 - smoothstep(PUNCH_CONTACT, PUNCH_CONTACT + 0.24, elapsed))


func _launch_hit(push: Vector3, cue: StringName) -> void:
	_strike(true, push)
	if not _landed or _fighter.is_down:
		return
	_throw_direction = push.normalized()
	_player.face_towards(_player.global_position - _throw_direction)
	_player.launch(Vector3.UP * absf(_player.get_gravity().y) * CHARGE_FLIGHT * 0.5)
	# Compensate for the decay of a combat impulse during free flight.
	var impulse: Vector3 = push + _throw_direction * (0.5 * _player.knockback_fade * CHARGE_FLIGHT)
	_player.knock_back(impulse, CHARGE_FLIGHT + 0.50)
	charge_airborne = true
	noise.emit(cue, _player.global_position)


func _ground_blow() -> void:
	var slam: bool = phase == &"belly_slam"
	var contact: float = (43.0 if slam else 23.0) / 30.0
	if not _fired and elapsed >= contact:
		_fired = true
		hook_landed.emit(global_position + _aim * (1.05 if slam else 0.42), true)
		if _in_arc(_aim, BELLY_RADIUS if slam else STOMP_RADIUS, 360.0):
			_strike(true)
			if _landed and not _fighter.is_down:
				_player.knock_back(_fighter.hurt_direction * 9.3, _fighter.stumble_seconds)
	if elapsed >= (3.1 if slam else 1.5):
		_enter(&"idle")


# Sweep relative to the moving chest so a fast hand cannot skip past it.
func _contact_blow(start: float, end: float) -> void:
	if _fired:
		return
	var knee: bool = phase == &"knee"
	var fist: Vector3 = rig.contact(&"Shin.L" if knee else &"Digit1.L")
	var palm: Vector3 = rig.contact(&"Digit1.R")
	var chest: Vector3 = _player.global_position + Vector3.UP * 0.90
	var closest: Vector3 = Geometry3D.get_closest_point_to_segment(
			Vector3.ZERO, _previous_fist - _previous_chest, fist - chest)
	if phase == &"shove":
		var other: Vector3 = Geometry3D.get_closest_point_to_segment(
				Vector3.ZERO, _previous_palm - _previous_chest, palm - chest)
		if other.length_squared() < closest.length_squared():
			closest = other
	_previous_fist = fist
	_previous_palm = palm
	_previous_chest = chest
	if elapsed < start:
		return
	if elapsed > end:
		_fired = true
		return
	# The loaded fist passes the flank as the hips turn. Only the
	# forward part of a cross can connect, even on a swept frame.
	if phase == &"punch" and (chest - global_position).dot(_aim) <= 0.0:
		return
	if closest.length() > (0.66 if knee else 0.53) or not _within_grip(_player.global_position):
		return
	_fired = true
	_strike(false)
	if not _landed:
		return
	noise.emit(&"knuckles", chest + closest)
	if _fighter.is_down:
		return
	var direction: Vector3 = _fighter.hurt_direction
	var speed: float = 7.5
	if phase == &"backhand":
		direction = (direction + global_basis.x * 1.15).normalized()
		speed = 9.1
	elif phase == &"shove":
		speed = 11.0
	elif knee:
		speed = 8.7
	_player.knock_back(direction * speed, _fighter.stumble_seconds)


func _face_for_cuff() -> void:
	# Choose a Blender pivot once. No target correction after the
	# first step, even if the player crosses back under the elbow.
	var dir: Vector3 = Duellist.flat_direction(global_position, _player.global_position)
	var change: float = angle_difference(rotation.y, atan2(dir.x, dir.z))
	if absf(change) < deg_to_rad(45.0):
		_enter(&"backhand")
		return
	_pivot(change, true)


func _pivot(change: float, attack: bool) -> void:
	_turn_attack = attack
	_turn_from = rotation.y
	if not attack and absf(change) < deg_to_rad(60.0):
		_turn_by = signf(change) * deg_to_rad(30.0)
		_enter(&"turn" if change > 0.0 else &"turn_left")
		return
	var large: bool = absf(change) >= deg_to_rad(120.0)
	_turn_by = signf(change) * deg_to_rad(150.0 if large else 90.0)
	if large:
		_enter(&"wheel" if change > 0.0 else &"wheel_left")
	else:
		_enter(&"quarter" if change > 0.0 else &"quarter_left")


func _cuff(delta: float) -> void:
	var cuff: bool = phase == &"backhand"
	var contact: float = 0.67 if cuff else 0.53
	if elapsed >= contact - 0.2 and elapsed - delta < contact - 0.2:
		noise.emit(&"fist", global_position)
	_contact_blow(0.47 if cuff else 0.39, 0.81 if cuff else 0.64)
	if phase == &"stunned":
		return
	if cuff and _follow and elapsed >= 0.91:
		_follow = false
		if _off_bank() or global_position.distance_to(_player.global_position) > 3.3:
			_enter(&"windup")
		else:
			_enter(&"smash")
	elif elapsed >= (1.53 if cuff else 1.17):
		_enter(&"idle")


func warning_radius() -> float:
	if phase == &"stomp":
		return STOMP_RADIUS
	if phase == &"belly_slam":
		return BELLY_RADIUS
	return SPIN_RADIUS


func spin_warning() -> float:
	if active and phase in [&"stomp", &"belly_slam"] and not _fired:
		return minf(1.0, elapsed / (0.76 if phase == &"stomp" else 1.43))
	if not active or phase != &"spin" or elapsed > SPIN_END or _fired:
		return 0.0
	return minf(1.0, elapsed / SPIN_START)


func _iron(delta: float) -> void:
	var spin: bool = phase == &"spin"
	var end_time: float = 66.0 / 30.0 if spin else 2.26
	var share: float = smoothstep(0.0, 0.38, elapsed)
	var tip: Vector3
	if spin:
		if elapsed < 0.50:
			_track_shoulder(_player.global_position, delta)
			_turn_from = rotation.y
			_aim = global_basis.z
		var advance_by: float = 0.30 * smoothstep(0.10, 0.50, elapsed)
		_step(_aim * (advance_by - _lunged))
		_lunged = advance_by
		var arc: float = smoothstep(SPIN_START, SPIN_END, elapsed)
		rotation.y = _turn_from + TAU * arc
		tip = global_position + global_basis.z.rotated(Vector3.UP, -1.12) * SPIN_RADIUS
		tip.y += 0.17 + 0.85 * sin(PI * arc)
		if elapsed >= 0.41 and elapsed - delta < 0.41:
			noise.emit(&"sweep", global_position)
	else:
		var lift: float = smoothstep(0.91, 1.38, elapsed)
		var draw: float = smoothstep(0.12, 1.21, elapsed)
		tip = to_global(Vector3(-1.32 + draw * 1.62, 0.12 + lift * 3.25, -0.94 + 3.28 * draw))
		if elapsed < 0.92 and floori(10 * elapsed) > floori(10 * (elapsed - delta)):
			noise.emit(&"sparks", tip)
		if elapsed >= 0.9 and elapsed - delta < 0.9:
			noise.emit(&"cast_whip", global_position)
		tip.y -= 3.25 * smoothstep(1.48, 2.15, elapsed)
	rig.stretch(tip, share, 0.08)
	var active_arc: bool = (elapsed >= SPIN_START and elapsed <= SPIN_END) if spin else (
			elapsed >= 0.88 and elapsed <= 1.23)
	if active_arc and not _fired and _sweep_touches(spin):
		_fired = true
		_strike(true)
	if elapsed >= end_time:
		_end = tip
		_enter(&"exhausted")
