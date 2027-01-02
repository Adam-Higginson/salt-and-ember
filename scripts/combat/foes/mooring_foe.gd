class_name MooringFoe
extends CharacterBody3D
## A small, optional opponent. The pack owns the encounter and the hero owns the cut.

signal defeated

const GROUP: StringName = &"mooring_foes"
const ATTACK_GAP: float = 1.4

var hero: Player3D
var home: Vector3
var life: int = 20
var dead: bool = false
var active: bool = false
var _cooldown: SceneTreeTimer
var _warning: AudioStreamPlayer3D


func _ready() -> void:
	home = global_position
	collision_layer = 0
	collision_mask = 1
	add_to_group(GROUP)
	add_to_group(LockOn.GROUP)


## Prints behind it and water on it, for the ones that walk. Called once the body is on.
func leave_traces(shape: GroundPrints.Shape, stride: float, tall: float) -> void:
	Traces.give(self, shape, stride, tall, 0.6)


func can_attack() -> bool:
	if dead or not active or not is_instance_valid(hero) or not hero.controls_enabled:
		return false
	if _cooldown and _cooldown.time_left > 0.0:
		return false
	var pause: SceneTreeTimer = get_tree().create_timer(ATTACK_GAP, false, true)
	for node: Node in get_parent().get_children():
		var other: MooringFoe = node as MooringFoe
		if other != null:
			other._cooldown = pause
	return true


## Which way to drift, and how hard from 0 to 1, so that two of a pack never share one body.
func elbow_room(reach: float) -> Vector3:
	var drift: Vector3 = Vector3.ZERO
	for node: Node in get_parent().get_children():
		var other: MooringFoe = node as MooringFoe
		if other == null or other == self or other.dead:
			continue
		var gap: Vector3 = (global_position - other.global_position).slide(Vector3.UP)
		if gap.length() >= reach:
			continue
		if gap.is_zero_approx():
			gap = Vector3.RIGHT * (0.01 if get_index() > other.get_index() else -0.01)
		drift += gap.normalized() * (1.0 - gap.length() / reach)
	return drift.limit_length(1.0)


func take_strike(_push: Vector3, _damage: int, _spin: bool) -> bool:
	return false


func retire() -> void:
	if dead:
		return
	dead = true
	end_warning()
	life = 0
	remove_from_group(GROUP)
	remove_from_group(LockOn.GROUP)
	defeated.emit()


func sound(cue: String) -> void:
	if cue in ["tuck", "roll", "inflate", "flutter", "dive", "scuttle"]:
		end_warning()
		_warning = MooringSounds.play(self, cue, true)
	else:
		MooringSounds.play(self, cue)


func end_warning() -> void:
	if not is_instance_valid(_warning):
		return
	var fade: Tween = _warning.create_tween()
	fade.tween_property(_warning, ^"volume_db", -60.0, 0.03)
	fade.tween_callback(_warning.queue_free)
	_warning = null
