class_name Stumpback
extends Node3D
## The briarthorn. It fights by three promises, each made plainly before it's kept, and each
## leaving it open if you get out of the way (#902):
##
## - The [b]punch[/b]: its feet turn until it raises its fist, then the blow follows that line
##   and the fist sticks in the ground.
## - The [b]charge[/b], once it's hurt: it paws the turf and runs in a straight line. With a stump or
##   a stone behind you it rams that and sits down, stunned; with nothing there it skids and tires.
## - The [b]roots[/b], only by night: both fists go into the earth and roots come up where you stand.
##
## By day it holds off until it's faced, so there is time to learn to lock on. By night it is
## [member meaner]: quicker, and not every raised fist falls when it says it will.

signal retry_requested
signal felled
## A blow of its fist hit the ground.
signal impact
## It ran into something, at this place.
signal rammed(at: Vector3)
## It has begun to do this: for whoever is watching and wants to shout.
signal phase_changed(phase: Phase)

enum Phase { SLEEP, WATCH, HUNT, WIND, SWEEP, STUCK, RISE, FALL, SPRING, PAW, CHARGE, SKID, STUNNED,
		PLUNGE, ROOTED }
enum Attack { PUNCH, FEINT, CHARGE, ROOTS }

const Rig = preload("res://scripts/combat/stumpback_rig.gd")
const Roots = preload("res://scripts/combat/briar_roots.gd")
const REACH: float = 2.15
const VITALITY: int = 90
const NIGHT_VITALITY: int = 130
## What it takes before it tears its fist free, and before it gets up from a ram.
const PULL_FREE_DAMAGE: int = 20
const GET_UP_DAMAGE: int = 40
const LAST_STAND: int = 30
## How long a cut throws it about, in seconds.
const FLINCH: float = 0.36
const TURN_SPEED: float = deg_to_rad(245.0)
const TURN_ACCEL: float = TURN_SPEED / 0.1
const ARM: float = 1.68
## How long it waits to be faced, at least and at most, in seconds.
const SIZE_UP: float = 1.65
const PATIENCE: float = 6.0
## How far off it circles, and how much room it wants for a run.
const CIRCLE: float = 3.5
const RUN_UP: float = 4.4
const COMMIT: float = 0.36
## Half its width as it runs, near enough to catch you.
const SHOULDERS: float = 0.98
const WALLS: int = 1 | 8
const OPEN: Array[Phase] = [Phase.STUCK, Phase.SKID, Phase.STUNNED, Phase.ROOTED]
const HIT_CLIPS: Dictionary[Phase, StringName] = {
	Phase.STUCK: &"stuck_hit", Phase.SKID: &"tired_hit", Phase.STUNNED: &"dazed_hit",
	Phase.ROOTED: &"rooted_hit",
}

## The night's: more of it, quicker, and it has the roots.
var meaner: bool = false
## Where it fights, and how far from there it may go (0: anywhere).
var home: Vector3
var ring: float = 0.0
var phase: Phase = Phase.SLEEP
var life: int = VITALITY
var rig: Rig = Rig.new()
var elapsed: float = 0.0
var _direction: Vector3
var _turn_speed: float = 0.0
var _flinch: float = 0.0
var _life_at_opening: int
var _opening_seconds: float
var _next: Attack = Attack.PUNCH
var _count: int = 0
var _tell: float = 1.13
var _feinting: bool = false
var _side: float = 1.0
var _went: float = 0.0
var _run: float = 0.0
var _caught: bool = false
var _sent: int = 0
var _rise_clip: StringName = &"pull_free"
var _stamp: float = 0.0
var _roots: Array[Roots] = []
var _facing: Player3D


func _ready() -> void:
	add_child(rig)


func begin() -> void:
	life = NIGHT_VITALITY if meaner else VITALITY
	_turn_speed = 0.0
	_flinch = 0.0
	_count = 0
	_next = Attack.PUNCH
	_direction = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	_clear_roots()
	rig.dust.trail(false)
	rig.anger = 0.0
	add_to_group(LockOn.GROUP)
	_enter(Phase.WATCH)
	rig.act(&"stand", 0.0, 0.0, 0.0)
	rig.by_night(meaner)
	rig.hush()


## Whether a cut would count now.
func is_open() -> bool:
	return phase in OPEN


func cut(damage: int) -> bool:
	if not is_open():
		return false
	life = maxi(0, life - damage)
	_flinch = FLINCH
	rig.sound(&"crack", -6.5, randf_range(0.94, 1.06))
	if life == 0:
		remove_from_group(LockOn.GROUP)
		_clear_roots()
		rig.anger = 0.0
		_enter(Phase.FALL)
		rig.act(&"fall", 0.0, 0.0, 0.0)
		rig.hush()
		rig.sound(&"topple", -5.0)
		felled.emit()
		return true
	# Thrown back at the instant of contact, so the freeze holds it there.
	rig.act(HIT_CLIPS[phase], 0.0, 0.0, 0.0)
	var taken: int = _life_at_opening - life
	var stunned: bool = phase == Phase.STUNNED
	if taken >= (GET_UP_DAMAGE if stunned else PULL_FREE_DAMAGE) \
			and (stunned or _life_at_opening > LAST_STAND):
		# It has had enough after a pair of light cuts; a ram is worth a whole combo. Near the
		# end its fist stays stuck.
		_rise()
	return true


## Where a cut from [param from] meets it: the near side of the trunk.
func strike_point(from: Vector3) -> Vector3:
	return global_position + Vector3.UP * 0.59 \
			- Duellist.flat_direction(from, global_position) * 0.38


## Where the lock-on arrow hangs.
func lock_point() -> Vector3:
	return global_position + Vector3.UP * 1.75


## Dodge its fist and its run, and strike while it can't answer.
func lock_sign() -> LockOn.Sign:
	if is_open():
		return LockOn.Sign.STRIKE
	if phase in [Phase.WIND, Phase.SWEEP, Phase.CHARGE] \
			or (phase == Phase.PAW and elapsed > _tell - COMMIT):
		return LockOn.Sign.DODGE
	return LockOn.Sign.WATCH


func advance(delta: float, player: Player3D, fighter: Duellist, ground: Terrain3D) -> void:
	if not player.controls_enabled or phase in [Phase.FALL, Phase.SLEEP]:
		return
	_facing = player
	elapsed += delta
	_flinch = maxf(0.0, _flinch - delta)
	var gap: float = LockOn.flat_distance(player.global_position, global_position)
	var before: Phase = phase
	match phase:
		Phase.WATCH:
			_size_up(delta, gap, player, ground)
		Phase.HUNT:
			_hunt(delta, gap, player, ground)
		Phase.WIND:
			rig.anger = smoothstep(0.0, _tell, elapsed)
			# The clip lifts for a second; a quicker punch hurries it.
			var lifted: float = 36.0 / 30.0 if _feinting else 1.0
			rig.act(&"feint" if _feinting else &"punch", lifted * elapsed / _tell, delta)
			if elapsed >= _tell:
				_enter(Phase.SWEEP)
				rig.sound(&"punch", -4.0, randf_range(0.95, 1.05))
		Phase.SWEEP:
			_sweep(delta, player, fighter, ground)
		Phase.STUCK:
			_open(&"stuck", delta)
		Phase.RISE:
			_get_up(delta, player)
		Phase.SPRING:
			_go(-_direction, delta * 7.6 * (1.0 if elapsed > 0.13 and elapsed < 0.5 else 0.0), ground)
			rig.act(&"spring_back", elapsed, delta)
			if elapsed >= 0.62:
				rig.dust.thump(global_position, 0.3)
				_prepare()
		Phase.PAW:
			_paw(delta, player)
		Phase.CHARGE:
			_charge(delta, player, fighter, ground)
		Phase.SKID:
			var slowing: float = 1.0 - smoothstep(0.0, 0.45, elapsed)
			_go(_direction, delta * 5.0 * slowing, ground)
			if elapsed > 0.45:
				rig.dust.trail(false)
			if _flinch > 0.0 or elapsed > rig.length_of(&"skid"):
				_open(&"tired", delta)
			else:
				rig.act(&"skid", elapsed, delta, 0.06)
			if elapsed >= _opening_seconds:
				_rise()
		Phase.STUNNED:
			if elapsed < 0.2:
				_go(-_direction, delta * 3.0, ground)
			if elapsed >= 0.45 and elapsed - delta < 0.45:
				rig.hold(&"dazed", -5.0)
			if _flinch > 0.0 or elapsed > rig.length_of(&"ram"):
				_open(&"dazed", delta)
			else:
				rig.act(&"ram", elapsed, delta, 0.0)
		Phase.PLUNGE:
			_plunge(delta, player)
		Phase.ROOTED:
			_send_roots(player, fighter, ground)
			_open(&"rooted", delta)
	if phase == before and phase in [Phase.STUCK, Phase.RISE, Phase.SKID, Phase.STUNNED]:
		rig.anger = move_toward(rig.anger, 0.0, delta * 4.0)


# It prowls round you until you face it, or until it's tired of waiting.
func _size_up(delta: float, gap: float, player: Player3D, ground: Terrain3D) -> void:
	var off: float = _pivot(player.global_position, delta)
	if off < deg_to_rad(30.0) and elapsed > 0.5:
		var round_: Vector3 = Vector3(_direction.z, 0, -_direction.x) * _side
		var way: Vector3 = (round_ + _direction * clampf(gap - CIRCLE, -0.8, 0.8)).normalized()
		if not _go(way, delta * (1.35 if meaner else 1.1), ground):
			_side = -_side
		rig.act(&"circle", elapsed * (1.2 if meaner else 1.0), delta, 0.25)
		_tread(elapsed * (1.2 if meaner else 1.0) / (rig.length_of(&"circle") * 0.5), 0.0)
	else:
		rig.act(&"stand", elapsed, delta, 0.25)
	var faced: bool = player.lock_target == self
	if elapsed >= (0.9 if meaner else SIZE_UP) and (faced or meaner or elapsed >= PATIENCE):
		_enter(Phase.HUNT)


func _hunt(delta: float, gap: float, player: Player3D, ground: Terrain3D) -> void:
	var remaining: float = _pivot(player.global_position, delta)
	if _next in [Attack.CHARGE, Attack.ROOTS]:
		rig.act(&"stand", elapsed, delta, 0.15)
		if remaining < deg_to_rad(12.0):
			_turn_speed = 0.0
			if gap < RUN_UP and _clear_way(-_direction, 2.0):
				_enter(Phase.SPRING)
				rig.sound(&"paw", -8.0, 0.8)
			elif gap < 2.8:
				# Its back to something: no room for a run.
				_next = Attack.PUNCH
			else:
				_prepare()
		return
	var walking: bool = gap > ARM and remaining < deg_to_rad(25.0)
	if walking:
		# It breaks into a hurry when you keep your distance.
		var hurry: float = clampf((gap - 3.0) / 3.0, 0.0, 1.0)
		var pace: float = lerpf(2.2 if meaner else 1.9, 4.2 if meaner else 3.3, hurry)
		var way: Vector3 = _direction
		if not _go(way, delta * pace, ground):
			_go(Vector3(way.z, 0, -way.x) * _side, delta * pace, ground)
		_went += delta * pace
		rig.act(&"walk", _went / 1.5, delta, 0.15)
		_tread(_went / 0.75, 0.05)
	else:
		rig.act(&"stand", elapsed, delta, 0.15)
		if gap <= ARM and remaining < deg_to_rad(5.0):
			_turn_speed = 0.0
			_feinting = _next == Attack.FEINT
			_tell = _punch_seconds()
			_enter(Phase.WIND)
			# It climbs for as long as the fist does. A feint sounds like the real thing, then
			# goes quiet with the fist still up: that's what gives it away.
			rig.sound(&"lift", -3.0, 1.1 / (_tell / 1.45 if _feinting else _tell))


func _punch_seconds() -> float:
	var last: bool = life <= LAST_STAND
	if _feinting:
		return 1.2 if last else 1.32
	if meaner:
		return 0.78 if last else 0.9
	return 0.94 if last else 1.13


func _sweep(delta: float, player: Player3D, fighter: Duellist, ground: Terrain3D) -> void:
	var from: float = 36.0 / 30.0 if _feinting else 1.0
	rig.act(&"feint" if _feinting else &"punch", from + 0.133 * smoothstep(0.0, 0.2, elapsed), delta)
	_go(_direction, delta * 1.7, ground)
	if elapsed < 0.2:
		return
	_opening(1.65 if life <= LAST_STAND else 1.35)
	_enter(Phase.STUCK)
	rig.dust.thump(global_position + _direction * 0.8, 0.75)
	impact.emit()
	if Duellist.in_reach(global_position, _direction, player.global_position, REACH, 100.0) \
			and absf(global_position.y - player.global_position.y) < 1.25:
		if fighter.receive_hit(2, global_position) == Duellist.Hit.LANDED:
			# A glancing counter is still possible, but not the full pair.
			_opening_seconds = 0.38


# Stamping, watching you, then still for a moment: that's the line it will take.
func _paw(delta: float, player: Player3D) -> void:
	rig.anger = smoothstep(0.0, _tell, elapsed)
	rig.act(&"paw", 36.0 / 30.0 * elapsed / _tell, delta, 0.12)
	if elapsed < _tell - COMMIT:
		_pivot(player.global_position, delta)
	var through: float = elapsed / _tell * 36.0
	for scrape: float in [14.0, 22.0]:
		if through >= scrape and through - delta / _tell * 36.0 < scrape:
			rig.dust.thump(global_position - _direction * 0.4, 0.35)
			rig.sound(&"paw", -4.0, randf_range(0.94, 1.06))
	if elapsed >= _tell:
		_enter(Phase.CHARGE)
		_went = 0.0
		_run = LockOn.flat_distance(global_position, player.global_position) + 2.6
		_caught = false
		rig.dust.trail(true)
		rig.sound(&"charge", -4.0, randf_range(0.96, 1.04))


func _charge(delta: float, player: Player3D, fighter: Duellist, ground: Terrain3D) -> void:
	var speed: float = lerpf(4.0, 11.0 if meaner else 9.6, smoothstep(0.0, 0.22, elapsed))
	rig.act(&"charge", _went / 3.4, delta, 0.05)
	_tread(_went / 1.7, 0.3)
	var wall: Dictionary = _wall(_direction, 0.55 + speed * delta)
	if not wall.is_empty():
		_ram(wall)
		return
	_go(_direction, speed * delta, ground, false)
	_went += speed * delta
	if not _caught and LockOn.flat_distance(global_position + _direction * 0.3,
			player.global_position) < SHOULDERS \
			and absf(global_position.y - player.global_position.y) < 1.25:
		_caught = true
		fighter.receive_hit(2, global_position, true)
	var out: bool = ring > 0.0 and LockOn.flat_distance(home, global_position) > ring \
			and _direction.dot(global_position - home) > 0.0
	# It pulls up a little past you, unless it has something to run into.
	var spent: bool = _went > _run and _clear_way(_direction, 3.4)
	if out or spent or _went > 14.0:
		_opening((1.35 if meaner else 1.9) if not _caught else 0.8)
		_enter(Phase.SKID)
		rig.sound(&"skid", -5.0, randf_range(0.96, 1.04))


func _ram(wall: Dictionary) -> void:
	var at: Vector3 = wall["position"]
	_opening(2.5 if meaner else 3.2)
	_enter(Phase.STUNNED)
	rig.dust.trail(false)
	rig.dust.crash(at, -_direction)
	rig.sound(&"ram", -2.0)
	rammed.emit(at)


func _plunge(delta: float, player: Player3D) -> void:
	var seconds: float = 0.95
	rig.anger = smoothstep(0.0, seconds, elapsed)
	rig.act(&"plunge", 0.8 * elapsed / seconds, delta)
	_pivot(player.global_position, delta)
	if elapsed >= seconds:
		_sent = 0
		_opening(3.6)
		_enter(Phase.ROOTED)
		rig.dust.thump(global_position + _direction * 0.7, 0.8)
		rig.sound(&"plunge", -3.0)
		impact.emit()


# Three times, wherever you've got to. Running in at it is the way out of them.
func _send_roots(player: Player3D, fighter: Duellist, ground: Terrain3D) -> void:
	if _sent >= 3 or elapsed < 0.15 + _sent * 0.78:
		return
	_sent += 1
	var spot: Vector3 = player.global_position
	if is_instance_valid(ground):
		spot.y = GroundSnap.height_or_sea(ground, spot.x, spot.z)
	var roots: Roots = Roots.new()
	add_child(roots)
	roots.speak(Rig.take_of(&"rumble"), Rig.take_of(&"burst"))
	roots.start(spot, 0.78, player, fighter)
	_roots.append(roots)


func _clear_roots() -> void:
	for roots: Roots in _roots:
		if is_instance_valid(roots):
			roots.queue_free()
	_roots.clear()


# Lying open: the clip it waits in, or the one for the cut it has just had.
func _open(clip: StringName, delta: float) -> void:
	if _flinch > 0.0:
		rig.act(HIT_CLIPS[phase], FLINCH - _flinch, delta, 0.0)
	else:
		rig.act(clip, elapsed, delta, 0.12)
	if elapsed >= _opening_seconds:
		_rise()


func _opening(seconds: float) -> void:
	_life_at_opening = life
	_opening_seconds = seconds


func _rise() -> void:
	_rise_clip = &"pull_free"
	if phase == Phase.STUNNED or phase == Phase.SKID:
		_rise_clip = &"get_up"
	elif phase == Phase.ROOTED:
		_rise_clip = &"uproot"
	_enter(Phase.RISE)
	rig.hush()
	var heavier: float = 0.85 if _rise_clip == &"get_up" else (0.75 if _rise_clip == &"uproot" else 1.0)
	rig.sound_here(&"wrench", -5.0, heavier)


func _get_up(delta: float, player: Player3D) -> void:
	var recovery: float = 0.52 if life <= LAST_STAND or meaner else 0.72
	if _flinch > 0.0:
		# The last cut of the opening still throws it before it stirs.
		elapsed = 0.0
		var hit: StringName = {&"get_up": &"dazed_hit", &"uproot": &"rooted_hit"} \
				.get(_rise_clip, &"stuck_hit")
		rig.act(hit, FLINCH - _flinch, delta, 0.0)
		return
	rig.act(_rise_clip, rig.length_of(_rise_clip) * elapsed / recovery, delta, 0.08)
	if elapsed > recovery * 0.55:
		_pivot(player.global_position, delta)
	if elapsed >= recovery:
		_count += 1
		_choose()
		_enter(Phase.HUNT)


# Unhurt, it only punches: that's the lesson until you've answered it. Then it learns.
func _choose() -> void:
	if meaner:
		_next = [Attack.CHARGE, Attack.FEINT, Attack.ROOTS, Attack.PUNCH][(_count - 1) % 4]
	elif life == VITALITY:
		_next = Attack.PUNCH
	else:
		_next = Attack.PUNCH if _next == Attack.CHARGE else Attack.CHARGE


func _prepare() -> void:
	if _next == Attack.ROOTS:
		_enter(Phase.PLUNGE)
		rig.sound(&"lift", -3.0, 1.1 / 0.95)
		return
	_tell = 1.0 if meaner else (1.2 if life <= LAST_STAND else 1.45)
	_enter(Phase.PAW)
	rig.sound(&"eyes", -9.0, 0.8)


# Accelerate out of the planted pose and brake over the last few degrees.
# Only recovery and pursuit may change the line used for movement and damage.
func _pivot(target: Vector3, delta: float) -> float:
	var aim: Vector3 = Duellist.flat_direction(global_position, target)
	var yaw: float = rotation.y if aim.is_zero_approx() else atan2(aim.x, aim.z)
	var angle: float = angle_difference(rotation.y, yaw)
	var limit: float = minf(TURN_SPEED, sqrt(2.0 * TURN_ACCEL * absf(angle)))
	_turn_speed = move_toward(_turn_speed, signf(angle) * limit, TURN_ACCEL * delta)
	var turn: float = _turn_speed * delta
	if absf(turn) >= absf(angle) and turn * angle >= 0.0:
		turn = angle
		_turn_speed = 0.0
	rotation.y += turn
	_direction = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	return absf(angle - turn)


# A footfall each time the ground it has covered passes another whole stride.
func _tread(strides: float, weight: float) -> void:
	if floorf(strides) == floorf(_stamp):
		return
	_stamp = strides
	rig.dust.thump(global_position, weight)
	if phase == Phase.CHARGE:
		rig.sound(&"gallop", -5.0, randf_range(0.95, 1.05))
	else:
		rig.sound_here(&"step", -12.0 if phase == Phase.HUNT else -16.0, randf_range(0.93, 1.07))


# Moves it over the ground, not through anything or off its own patch. Says whether it could.
func _go(way: Vector3, distance: float, ground: Terrain3D, careful: bool = true) -> bool:
	if distance <= 0.0:
		return true
	if careful:
		if not _wall(way, 0.6 + distance).is_empty():
			return false
		var out: Vector3 = global_position - home
		if ring > 0.0 and Vector2(out.x, out.z).length() > ring and way.dot(out) > 0.0:
			return false
	global_position += way * distance
	if is_instance_valid(ground):
		global_position.y = GroundSnap.height_or_sea(ground, global_position.x, global_position.z)
	return true


func _clear_way(way: Vector3, distance: float) -> bool:
	return _wall(way, distance).is_empty()


# What's in the way, [param distance] past its middle: a stump, a stone, a tree. A slope isn't.
func _wall(way: Vector3, distance: float) -> Dictionary:
	if not is_inside_tree():
		return {}
	var from: Vector3 = global_position + Vector3.UP * 0.62
	var across: Vector3 = Vector3(way.z, 0, -way.x) * 0.36
	for side: Vector3 in [Vector3.ZERO, across, -across]:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				from + side, from + side + way * distance, WALLS)
		if is_instance_valid(_facing):
			ray.exclude = [_facing.get_rid()]
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if absf(normal.y) < 0.6:
			return hit
	return {}


func _enter(next: Phase) -> void:
	phase = next
	elapsed = 0.0
	phase_changed.emit(next)
