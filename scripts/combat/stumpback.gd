class_name Stumpback
extends Node3D
## The briarthorn. It fights by three promises, each made plainly before it's kept, and each
## leaving it open if you get out of the way (#902):
##
## - The [b]punch[/b]: it follows you with its fist up until just before the blow, so walking round
##   it is no use. Then its eyes flash and the line is set: that's the moment to dodge, and the
##   fist sticks in the ground.
## - The [b]charge[/b], once it's hurt: it paws the turf and runs in a straight line. With a stump or
##   a stone behind you it rams that and sits down, stunned; with nothing there it skids and tires.
## - The [b]roots[/b], only by night: both fists go into the earth and roots come up where you stand.
##
## By day it holds off until it's faced, so there is time to learn to lock on. Keep out of its reach
## for long and it charges. By night it is [member meaner]: quicker, and not every raised fist
## falls when you expect it to.

signal retry_requested
signal felled
## A blow of its fist hit the ground.
signal impact
## It ran into something, at this place.
signal rammed(at: Vector3)
## It has begun to do this: for whoever is watching and wants to shout.
signal phase_changed(phase: Phase)
## Its attack is over, and it either [param caught] them or it didn't.
signal answered(attack: Attack, caught: bool)

enum Phase { SLEEP, WATCH, HUNT, WIND, SWEEP, STUCK, RISE, FALL, SPRING, PAW, CHARGE, SKID, STUNNED,
		PLUNGE, ROOTED }
enum Attack { PUNCH, FEINT, CHARGE, ROOTS }

const Rig = preload("res://scripts/combat/stumpback_rig.gd")
const Roots = preload("res://scripts/combat/briar_roots.gd")
## Where the fist comes down, ahead of its middle, and how near is under it.
const FIST_AHEAD: float = 1.0
const FIST_ROUND: float = 1.15
const VITALITY: int = 140
const NIGHT_VITALITY: int = 220
## What it takes before it tears its fist free, and before it gets up from a ram: a whole
## combo, and two of them.
const PULL_FREE_DAMAGE: int = 40
const GET_UP_DAMAGE: int = 80
const LAST_STAND: int = 40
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
## Its fist follows you this fast, until this long before it drops. The warning comes a little
## sooner than that.
const AIM_SPEED: float = deg_to_rad(125.0)
const FIST_COMMIT: float = 0.05
const FIST_WARNING: float = 0.25
const DROP: float = 0.2
## How fast it lunges forward as the fist comes down, in metres per second.
const SWEEP_SPEED: float = 4.0
## For each step of [member mercy]: how much sooner its eyes warn and its line is set, how much
## longer it paws the ground, and how much of an opening is added (#997).
const MERCY_WARNING: float = 0.08
const MERCY_PAW: float = 0.3
const MERCY_OPENING: float = 0.2
const MOST_MERCY: int = 2
## How much longer it's open when you got out of the way at the last moment, in seconds.
const JUST_IN_TIME: float = 0.4
## How long it will walk after you, and how far off you may keep, before it charges.
const CHASE: float = 3.0
const FAR: float = 5.0
const FAR_FOR: float = 1.5
## How far round it bends a charge to put you between it and something hard.
const BEND: float = deg_to_rad(11.0)
## What a charge can be brought to grief on.
const STUMPS: StringName = &"glade_stumps"
## Half its width as it runs, near enough to catch you.
const SHOULDERS: float = 0.98
## Nearer the line of its run than this and you are on it, with no side of your own.
const ON_LINE: float = 0.25
const WALLS: int = 1 | 8
## How hard its charge throws whoever it catches, in metres per second.
const THROW: float = 12.0
const OPEN: Array[Phase] = [Phase.STUCK, Phase.SKID, Phase.STUNNED, Phase.ROOTED]
const HIT_CLIPS: Dictionary[Phase, StringName] = {
	Phase.STUCK: &"stuck_hit", Phase.SKID: &"tired_hit", Phase.STUNNED: &"dazed_hit",
	Phase.ROOTED: &"rooted_hit",
}

## The night's: more of it, quicker, and it has the roots.
var meaner: bool = false
## The young one in Woodland Bay knows only the punch. It won’t take your last half-heart.
var sapling: bool = false
## How much it goes easy on someone who has lost to it, from 0 to [constant MOST_MERCY]. Nothing
## changes for anyone who hasn't.
var mercy: int = 0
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
var _held: bool = false
var _side: float = 1.0
var _went: float = 0.0
var _run: float = 0.0
var _caught: bool = false
var _passed: bool = false
var _sent: int = 0
var _rise_clip: StringName = &"pull_free"
var _stamp: float = 0.0
var _roots: Array[Roots] = []
var _facing: Player3D
var _charges: int = 0
var _far_for: float = 0.0
var _bag: Array[Attack] = []
var _shove: Vector3
var _shoved: bool = false


func _ready() -> void:
	add_child(rig)
	Traces.give(self, GroundPrints.Shape.STUMP, 0.9, 2.4, 1.3)


func begin() -> void:
	life = whole()
	_charges = 0
	_far_for = 0.0
	_shove = Vector3.ZERO
	_bag.clear()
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


## How much there is of it to begin with.
func whole() -> int:
	if sapling:
		return 20
	return NIGHT_VITALITY if meaner else VITALITY


## Whether it is running and has gone by whoever it was running at.
func has_gone_by() -> bool:
	return phase == Phase.CHARGE and _passed


## Whether the run going on now has already caught whoever it was after.
func has_run_you_down() -> bool:
	return phase == Phase.CHARGE and _caught


## Whether a cut would count now.
func is_open() -> bool:
	return phase in OPEN


func cut(damage: int) -> bool:
	if not is_open():
		return false
	life = maxi(0, life - damage)
	_flinch = FLINCH
	if is_instance_valid(_facing):
		_shove = Duellist.flat_direction(_facing.global_position, global_position) \
				* (0.4 if damage >= 20 else 0.15)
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
		# It has had enough after a whole combo; a ram is worth two. Near the end its fist
		# stays stuck.
		_rise()
	return true


## Where a cut from [param from] meets it: the near side of the trunk.
func strike_point(from: Vector3) -> Vector3:
	return global_position + Vector3.UP * 0.59 \
			- Duellist.flat_direction(from, global_position) * 0.38


## Whether the fist it has up is only for show.
func is_feinting() -> bool:
	return _feinting and phase in [Phase.WIND, Phase.SWEEP]


## Which way gets [param them] out of the way of its run, as a flat direction, or nothing if it
## isn't running: from its fist, back is as good as any.
func side_step(them: Vector3) -> Vector3:
	# Its line is set a moment before it goes.
	if phase == Phase.CHARGE or (phase == Phase.PAW and elapsed >= _tell - _commit()):
		return _aside(_direction, them)
	if phase == Phase.PAW:
		return _aside(Duellist.flat_direction(global_position, them), them)
	return Vector3.ZERO


## Stops its raised fist turning after anybody until it has come down.
func hold_aim() -> void:
	_held = phase == Phase.WIND


## How far straight back from here [param them] must get for the fist to miss.
func room_needed(them: Vector3) -> float:
	var reach: float = FIST_AHEAD + SWEEP_SPEED * DROP + FIST_ROUND
	return maxf(0.5, reach - LockOn.flat_distance(global_position, them))


## Where the lock-on arrow hangs.
func lock_point() -> Vector3:
	return global_position + Vector3.UP * 1.75


## Dodge its fist and its run, and strike while it can't answer. It says so when it's time to,
## not when it starts: too soon and it only turns after you.
func lock_sign() -> LockOn.Sign:
	if is_open():
		# Too short to use from flat on your back.
		return LockOn.Sign.WATCH if phase == Phase.SKID and _caught else LockOn.Sign.STRIKE
	if phase == Phase.SWEEP or (phase == Phase.CHARGE and not _caught) \
			or (phase == Phase.WIND and elapsed > _tell - _warning()) \
			or (phase == Phase.PAW and elapsed > _tell - _commit()):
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
	if _shove.length() > 0.005:
		var give: Vector3 = _shove * minf(1.0, delta * 16.0)
		_go(give.normalized(), give.length(), ground)
		_shove -= give
	match phase:
		Phase.WATCH:
			_size_up(delta, gap, player, ground)
		Phase.HUNT:
			_hunt(delta, gap, player, ground)
		Phase.WIND:
			_aim_fist(delta, player)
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
			_go(_spring_way(player), delta * 7.6 * (1.0 if elapsed > 0.13 and elapsed < 0.5 else 0.0),
					ground)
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
				# Its back to something: no room for a run. It walks at you instead, and
				# gives that time before it thinks of running again.
				_next = Attack.PUNCH
				elapsed = 0.0
			else:
				_prepare()
		return
	_far_for = _far_for + delta if gap > FAR else 0.0
	if not sapling and ((elapsed > CHASE and gap > ARM + 0.4) or _far_for > FAR_FOR):
		# You won't let it near, so it comes the quick way.
		_far_for = 0.0
		_next = Attack.CHARGE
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


# The fist goes up and follows you. Its eyes flash just before the line is set.
func _aim_fist(delta: float, player: Player3D) -> void:
	var left: float = _tell - elapsed
	rig.anger = 1.0 if left < _warning() else 0.45 * smoothstep(0.0, _tell, elapsed)
	if left < _warning() and left + delta >= _warning():
		rig.flash()
		rig.sound(&"eyes", -12.0, 1.35)
	if left > FIST_COMMIT + MERCY_WARNING * mercy and not _held:
		_pivot(player.global_position, delta, AIM_SPEED)


func _sweep(delta: float, player: Player3D, fighter: Duellist, ground: Terrain3D) -> void:
	var from: float = 36.0 / 30.0 if _feinting else 1.0
	rig.act(&"feint" if _feinting else &"punch", from + 0.133 * smoothstep(0.0, 0.2, elapsed), delta)
	_go(_direction, delta * SWEEP_SPEED, ground)
	if elapsed < DROP:
		return
	_opening(1.65 if life <= LAST_STAND else 1.35)
	_enter(Phase.STUCK)
	rig.dust.thump(global_position + _direction * 0.8, 0.75)
	impact.emit()
	var fist: Vector3 = global_position + _direction * FIST_AHEAD
	var caught: bool = LockOn.flat_distance(fist, player.global_position) < FIST_ROUND \
			and absf(global_position.y - player.global_position.y) < 1.25 \
			and (not sapling or fighter.hearts.halves > 1) \
			and fighter.receive_hit(2 if meaner else 1, global_position, true) == Duellist.Hit.LANDED
	if caught:
		# A glancing counter is still possible, but not the whole combo.
		_opening_seconds = 0.38
	elif fighter.slip_past():
		_opening_seconds += JUST_IN_TIME
	answered.emit(Attack.PUNCH, caught)


# Stamping, watching you, then still for a moment: that's the line it will take.
func _paw(delta: float, player: Player3D) -> void:
	rig.anger = smoothstep(0.0, _tell, elapsed)
	rig.act(&"paw", 36.0 / 30.0 * elapsed / _tell, delta, 0.12)
	if elapsed < _tell - _commit():
		_pivot(_line_through(player.global_position), delta)
	elif elapsed - delta < _tell - _commit():
		rig.flash()
		rig.sound(&"eyes", -12.0, 1.35)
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
		_passed = false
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
		_caught = fighter.receive_hit(2, global_position, true,
				_off_its_line(player.global_position)) == Duellist.Hit.LANDED
		if _caught:
			rig.sound(&"slam", -3.0, randf_range(0.96, 1.04))
			rig.dust.thump(player.global_position, 0.7)
		# That blow may have ended the fight, and begun it again.
		if phase != Phase.CHARGE:
			return
	if not _passed \
			and _direction.dot(player.global_position - global_position) < 0.0:
		_passed = true
		if not _caught and LockOn.flat_distance(global_position, player.global_position) < 2.6:
			fighter.slip_past()
	var out: bool = ring > 0.0 and LockOn.flat_distance(home, global_position) > ring \
			and _direction.dot(global_position - home) > 0.0
	# It pulls up a little past you, unless it has something to run into.
	var spent: bool = _went > _run and _clear_way(_direction, 3.4)
	if out or spent or _went > 14.0:
		_opening((1.35 if meaner else 1.9) if not _caught else 0.4)
		_enter(Phase.SKID)
		answered.emit(Attack.CHARGE, _caught)
		rig.sound(&"skid", -5.0, randf_range(0.96, 1.04))


func _ram(wall: Dictionary) -> void:
	var at: Vector3 = wall["position"]
	_opening((2.5 if meaner else 3.2) if not _caught else 1.2)
	_enter(Phase.STUNNED)
	answered.emit(Attack.CHARGE, _caught)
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
	_opening_seconds = seconds * (1.0 + MERCY_OPENING * mercy)


# How long before the fist drops its eyes flash, and before it runs its line is set.
func _warning() -> float:
	return FIST_WARNING + MERCY_WARNING * mercy


func _commit() -> float:
	return COMMIT + MERCY_WARNING * mercy


func _rise() -> void:
	_rise_clip = &"pull_free"
	if phase == Phase.STUNNED or phase == Phase.SKID:
		_rise_clip = &"get_up"
	elif phase == Phase.ROOTED:
		_rise_clip = &"uproot"
		# Tear it loose and what it was still sending dies in the ground.
		for roots: Roots in _roots:
			if is_instance_valid(roots):
				roots.call_off()
	_enter(Phase.RISE)
	_shoved = false
	rig.dust.trail(false)
	rig.hush()


func _get_up(delta: float, player: Player3D) -> void:
	var recovery: float = 0.52 if life <= LAST_STAND or meaner else 0.72
	if _flinch > 0.0:
		# The last cut of the opening still throws it before it stirs.
		elapsed = 0.0
		var hit: StringName = {&"get_up": &"dazed_hit", &"uproot": &"rooted_hit"} \
				.get(_rise_clip, &"stuck_hit")
		rig.act(hit, FLINCH - _flinch, delta, 0.0)
		return
	if not _shoved:
		# Up it comes, and you're too close: back you go.
		_shoved = true
		rig.sound_here(&"wrench", -5.0, 0.85 if _rise_clip == &"get_up"
				else (0.75 if _rise_clip == &"uproot" else 1.0))
		if LockOn.flat_distance(global_position, player.global_position) < 2.3 \
				and not player.is_dodging():
			player.lunge(Duellist.flat_direction(global_position, player.global_position) * 7.5)
			rig.dust.thump(global_position + _direction * 0.5, 0.5)
	rig.act(_rise_clip, rig.length_of(_rise_clip) * elapsed / recovery, delta, 0.08)
	if elapsed > recovery * 0.55:
		_pivot(player.global_position, delta)
	if elapsed >= recovery:
		_count += 1
		_choose()
		_enter(Phase.HUNT)


# Unhurt, it only punches: that's the lesson until you've answered it. Then it learns.
func _choose() -> void:
	if sapling:
		_next = Attack.PUNCH
	elif meaner:
		_next = _draw()
	elif life == VITALITY:
		_next = Attack.PUNCH
	else:
		_next = Attack.PUNCH if _next == Attack.CHARGE else Attack.CHARGE


# Everything it knows in the same order once, so you meet it all; then shuffled, never the same
# thing twice running.
func _draw() -> Attack:
	if _bag.is_empty():
		_bag = [Attack.CHARGE, Attack.FEINT, Attack.ROOTS, Attack.PUNCH]
		if _count > 4:
			_bag.shuffle()
			if _bag[0] == _next:
				_bag.reverse()
	var drawn: Attack = _bag[0]
	_bag.remove_at(0)
	return drawn


func _prepare() -> void:
	if _next == Attack.ROOTS:
		_enter(Phase.PLUNGE)
		rig.sound(&"lift", -3.0, 1.1 / 0.95)
		return
	_tell = 1.0 if meaner else (1.2 if life <= LAST_STAND else 1.45)
	if _charges == 0 and not meaner:
		# The first time there's a while to see what it's up to, and to find a stump.
		_tell = 2.6
	_tell += MERCY_PAW * mercy
	_charges += 1
	_enter(Phase.PAW)
	rig.sound(&"eyes", -9.0, 0.8)


# Back, and round to the far side of you from the nearest stump, so there's one behind you.
func _spring_way(player: Player3D) -> Vector3:
	var stump: Vector3 = _stump_near(player.global_position)
	if not stump.is_finite():
		return -_direction
	var spot: Vector3 = player.global_position \
			+ Duellist.flat_direction(stump, player.global_position) * RUN_UP
	var angle: float = (-_direction).signed_angle_to(
			Duellist.flat_direction(global_position, spot), Vector3.UP)
	return (-_direction).rotated(Vector3.UP, clampf(angle, -deg_to_rad(55.0), deg_to_rad(55.0)))


# Where to aim a charge at someone standing at [param target]: at them, or as far round towards
# a stump behind them as still meets them.
func _line_through(target: Vector3) -> Vector3:
	var gap: float = LockOn.flat_distance(global_position, target)
	var stump: Vector3 = _stump_near(target)
	if gap < 1.0 or not stump.is_finite():
		return target
	var straight: Vector3 = Duellist.flat_direction(global_position, target)
	var angle: float = straight.signed_angle_to(
			Duellist.flat_direction(global_position, stump), Vector3.UP)
	if LockOn.flat_distance(global_position, stump) < gap or absf(angle) > deg_to_rad(35.0):
		return target
	var most: float = minf(BEND, 0.55 / gap)
	return global_position + straight.rotated(Vector3.UP, clampf(angle, -most, most)) * gap


func _stump_near(place: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	if not is_inside_tree():
		return best
	for node: Node in get_tree().get_nodes_in_group(STUMPS):
		var at: Vector3 = (node as Node3D).global_position
		if not best.is_finite() or LockOn.flat_distance(at, place) < LockOn.flat_distance(best, place):
			best = at
	return best


# Accelerate out of the planted pose and brake over the last few degrees.
# Only recovery and pursuit may change the line used for movement and damage.
func _pivot(target: Vector3, delta: float, fastest: float = TURN_SPEED) -> float:
	var aim: Vector3 = Duellist.flat_direction(global_position, target)
	var yaw: float = rotation.y if aim.is_zero_approx() else atan2(aim.x, aim.z)
	var angle: float = angle_difference(rotation.y, yaw)
	var limit: float = minf(fastest, sqrt(2.0 * TURN_ACCEL * absf(angle)))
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


# Which way it throws whoever it runs down: on ahead and well off to one side, so it goes by them
# instead of shoving them along.
func _off_its_line(them: Vector3) -> Vector3:
	return (_direction * 0.62 + _aside(_direction, them) * 0.78) * THROW


# Off to the side of its line that [param them] is already on. Dead ahead, the one with the room.
func _aside(line: Vector3, them: Vector3) -> Vector3:
	var across: Vector3 = Vector3(line.z, 0, -line.x)
	var side: float = (them - global_position).dot(across)
	if absf(side) < ON_LINE:
		side = (home - global_position).dot(across)
	return across if side >= 0.0 else -across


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
		ray.exclude = _people()
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if absf(normal.y) < 0.6:
			return hit
	return {}


# Nobody is something to run into: not whoever it is fighting, nor whoever is watching.
func _people() -> Array[RID]:
	var bodies: Array[RID] = []
	if is_instance_valid(_facing):
		bodies.append(_facing.get_rid())
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var someone: CollisionObject3D = node as CollisionObject3D
		if someone != null:
			bodies.append(someone.get_rid())
	return bodies


func _enter(next: Phase) -> void:
	phase = next
	elapsed = 0.0
	_held = _held and next == Phase.SWEEP
	phase_changed.emit(next)
