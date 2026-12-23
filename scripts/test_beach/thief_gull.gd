class_name ThiefGull
extends Gull
## A gull that steals food left lying about (#873). It waits a moment first, so
## food you've only just thrown is safe, and stays off if you're standing by it.

const NOSE: float = 2.0
const WAIT: float = 5.0
const SHY: float = 2.6
const CARRY_SECONDS: float = 12.0

var prize: ItemInstance = null

var _target: Smell = null
var _model: Node3D = null
var _carried: float = 0.0


func step(delta: float, boat: Vector3, wind: WindModel) -> void:
	if prize != null:
		_carried += delta
		if _carried > CARRY_SECONDS:
			prize = null
			_model.queue_free()
	elif _target == null and state in [State.PERCHED, State.CIRCLING]:
		_target = Smell.best_for(get_tree(), global_position, NOSE, func(smell: Smell) -> bool:
			return _is_fair_game(smell, boat))
	if _target == null:
		super(delta, boat, wind)
		return
	if not is_instance_valid(_target) or not _is_fair_game(_target, boat):
		_target = null
		_take_off(boat)
		return
	_swoop(delta, boat)
	_pose(delta, wind)


func _is_fair_game(smell: Smell, boat: Vector3) -> bool:
	return smell.lying and not smell.claimed and smell.age >= WAIT \
			and smell.is_in_group(Smell.GROUP) and smell.flat_distance(boat) > SHY


func _swoop(delta: float, boat: Vector3) -> void:
	state = State.LANDING
	_state_time += delta
	_age += delta
	var to: Vector3 = _target.global_position + Vector3.UP * 0.25 - global_position
	if to.length() > 0.45:
		velocity = velocity.lerp(to.normalized() * FLY_SPEED, 1.0 - exp(-4.0 * delta))
		global_position += velocity * delta
		return
	prize = _target.take()
	_target = null
	_carried = 0.0
	_model = Smell.show_food(prize)
	_model.position = Vector3(0.0, -0.15, -0.3)
	add_child(_model)
	_take_off(boat)
