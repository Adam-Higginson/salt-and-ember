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

var phase: Phase = Phase.SLEEP
var life: int = VITALITY
var rig: Rig = Rig.new()
var elapsed: float = 0.0
var _direction: Vector3
var _step: float = 0.0
var _flinch: float = 0.0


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
			lift = smoothstep(0.0, 0.86, elapsed)
			if elapsed >= 1.13:
				_enter(Phase.SWEEP)
				rig.sound(&"blow")
		Phase.SWEEP:
			slam = smoothstep(0.0, 0.24, elapsed)
			lift = 1.0 - slam
			_move(delta * 1.4, ground)
			if elapsed >= 0.24:
				_enter(Phase.STUCK)
				impact.emit()
				if Duellist.in_reach(global_position, _direction, player.global_position,
						REACH, 100.0) and absf(global_position.y - player.global_position.y) < 1.25:
					elapsed = 1.42
					fighter.receive_hit(2, global_position)
					return
		Phase.STUCK:
			slam = 1.0
			if elapsed >= 2.1:
				_enter(Phase.RISE)
		Phase.RISE:
			slam = 1.0 - smoothstep(0.0, 0.68, elapsed)
			if elapsed >= 0.8:
				_enter(Phase.HUNT)
	rig.pose(elapsed, lift, slam, stride, sin(_flinch * PI / 0.24))


func _move(distance: float, ground: Terrain3D) -> void:
	global_position += _direction * distance
	if is_instance_valid(ground):
		global_position.y = GroundSnap.height_or_sea(ground, global_position.x, global_position.z)


func _enter(next: Phase) -> void:
	phase = next
	elapsed = 0.0
