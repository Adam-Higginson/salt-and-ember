class_name ThiefGull
extends Gull
## A gull that steals food left lying about (#873). It waits a moment first, so
## food you've only just thrown is safe, and stays off if you're standing by it.

## What it will steal, how long it waits first, how shy it is of you, and how
## long it carries it about. Empty for a gull that steals nothing.
var appetite: Appetite = preload("res://data/test_beach/gull_appetite.tres")
var prize: ItemInstance = null

var _target: Smell = null
var _model: Node3D = null
var _carried: float = 0.0


func step(delta: float, boat: Vector3, wind: WindModel) -> void:
	if prize != null:
		_carried += delta
		if _carried > appetite.seconds_for(prize.item):
			prize = null
			_model.queue_free()
	elif appetite != null and _target == null and state in [State.PERCHED, State.CIRCLING]:
		_target = appetite.best(get_tree(), global_position, boat, func(smell: Smell) -> bool:
			return smell.lying)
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
	return smell.lying and appetite.wants(smell, boat)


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
