class_name ThiefGull
extends Gull
## A gull that steals food left lying about (#873). It waits a moment first, so
## food you've only just thrown is safe, and stays off if you're standing by it.

## How long one with no [member appetite] of its own takes over what it is given, in seconds.
const EATS: float = 9.0
## Where that is on a gull with no head of its own, without the art.
const IN_BEAK: Vector3 = Vector3(0.0, 0.335, -0.37)
## How big the food is drawn there. It grows to [constant Smell.SHOWN] where it lies.
const CARRIED: float = 1.1

## How big it shows what it holds.
var holds_at: float = CARRIED

## What it will steal, how long it waits first, how shy it is of you, and how
## long it carries it about. Empty for a gull that steals nothing.
var appetite: Appetite = preload("res://data/appetites/gull.tres")
var prize: ItemInstance = null

var _target: Smell = null
var _model: Node3D = null
var _carried: float = 0.0


func _move(delta: float, boat: Vector3, wind: WindModel) -> void:
	if state == State.LANDING and perch == null and not is_instance_valid(_target):
		# What it was coming down for has been picked up. Freed, it passes for null below.
		_target = null
		_take_off(boat)
		return
	if prize != null:
		_carried += delta
		if _carried > (appetite.seconds_for(prize.item) if appetite != null else EATS):
			let_go()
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
	hold(_target.take())
	_target = null
	_take_off(boat)


## Has [param food] in its beak, to eat as it flies.
func hold(food: ItemInstance) -> void:
	if prize != null:
		let_go()
	prize = food
	_carried = 0.0
	_model = Smell.show_food(prize)
	_model.scale = Vector3.ONE * holds_at
	if _art != null:
		_art.carry(_model)
		return
	_model.position = IN_BEAK
	_model.rotation.y = PI * 0.5
	add_child(_model)


## Has nothing in its beak any more: it is eaten, dropped or stolen. Returns what it was.
func let_go() -> ItemInstance:
	var was: ItemInstance = prize
	prize = null
	if _model != null:
		_model.queue_free()
		_model = null
	return was
