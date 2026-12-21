class_name Stumpback
extends Node3D
## The briarling's feet turn until it raises its fist. From then on the strike
## follows that line, leaving its soft roots exposed where the fist lands.

signal retry_requested
signal felled
signal impact

enum Phase { SLEEP, WATCH, HUNT, WIND, SWEEP, STUCK, RISE, FALL }

const Rig = preload("res://scripts/combat/stumpback_rig.gd")
const REACH: float = 2.15
const VITALITY: int = 70
const PULL_FREE_DAMAGE: int = 20
const LAST_STAND: int = 30

var phase: Phase = Phase.SLEEP
var life: int = VITALITY
var rig: Rig = Rig.new()
var elapsed: float = 0.0
var _direction: Vector3
var _step: float = 0.0
var _flinch: float = 0.0
var _life_at_impact: int
var _opening_seconds: float


func _ready() -> void:
	add_child(rig)


func begin() -> void:
	life = VITALITY
	_flinch = 0.0
	add_to_group(LockOn.GROUP)
	_enter(Phase.WATCH)
	rig.pose(0.0)


func cut(damage: int) -> bool:
	if phase != Phase.STUCK:
		return false
	life = maxi(0, life - damage)
	_flinch = 0.24
	rig.sound(&"split")
	if life == 0:
		remove_from_group(LockOn.GROUP)
		_enter(Phase.FALL)
		felled.emit()
	elif _life_at_impact > LAST_STAND and _life_at_impact - life >= PULL_FREE_DAMAGE:
		# Tear free after a pair of light cuts. The last slam leaves the roots exposed.
		_enter(Phase.RISE)
	return true


func advance(delta: float, player: Player3D, fighter: Duellist, ground: Terrain3D) -> void:
	if not player.controls_enabled or phase in [Phase.FALL, Phase.SLEEP]:
		return
	elapsed += delta
	_flinch = maxf(0.0, _flinch - delta)
	var gap: float = LockOn.flat_distance(player.global_position, global_position)
	var lift: float = 0.0
	var slam: float = 0.0
	var stride: float = 0.0
	match phase:
		Phase.WATCH:
			if elapsed >= 1.65:
				_enter(Phase.HUNT)
		Phase.HUNT:
			_direction = Duellist.flat_direction(global_position, player.global_position)
			rotation.y = atan2(_direction.x, _direction.z)
			if gap > 1.68:
				_step += delta * 8.0
				stride = sin(_step)
				_move(delta * 1.85, ground)
			else:
				_enter(Phase.WIND)
				rig.sound(&"roots")
		Phase.WIND:
			var windup: float = 0.94 if life <= LAST_STAND else 1.13
			lift = smoothstep(0.0, windup * 0.76, elapsed)
			if elapsed >= windup:
				_enter(Phase.SWEEP)
				rig.sound(&"blow")
		Phase.SWEEP:
			slam = smoothstep(0.0, 0.24, elapsed)
			lift = 1.0 - slam
			_move(delta * 1.4, ground)
			if elapsed >= 0.24:
				_life_at_impact = life
				_opening_seconds = 1.65 if life <= LAST_STAND else 1.35
				_enter(Phase.STUCK)
				impact.emit()
				if Duellist.in_reach(global_position, _direction, player.global_position,
						REACH, 100.0) and absf(global_position.y - player.global_position.y) < 1.25:
					# A glancing counter is still possible, but not the full pair.
					_opening_seconds = 0.38
					fighter.receive_hit(2, global_position)
					return
		Phase.STUCK:
			slam = 1.0
			if elapsed >= _opening_seconds:
				_enter(Phase.RISE)
		Phase.RISE:
			var recovery: float = 0.52 if life <= LAST_STAND else 0.72
			slam = 1.0 - smoothstep(0.0, recovery, elapsed)
			if elapsed >= recovery:
				_enter(Phase.HUNT)
	rig.pose(elapsed, lift, slam, stride, sin(_flinch * PI / 0.24))


func _move(distance: float, ground: Terrain3D) -> void:
	global_position += _direction * distance
	if is_instance_valid(ground):
		global_position.y = GroundSnap.height_or_sea(ground, global_position.x, global_position.z)


func _enter(next: Phase) -> void:
	phase = next
	elapsed = 0.0
