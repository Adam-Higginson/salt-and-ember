class_name HungryCrab
extends Crab
## A crab that would sooner eat than fight (#873). It guards its post, but goes
## to any food it can smell and, while it's eating, leaves its back open: for
## one good hit, or a clear run at what it's guarding. Hit, it rounds on you
## and won't fall for food again for a while. The fight itself is the
## ordinary crab's.

## How keen its nose is (see [method Smell.best_for]).
@export var nose: float = 1.0
@export var walk_speed: float = 3.4
@export var eat_seconds: float = 5.0
## How long after a meal before it's hungry again, and after being hit at one.
@export var full_seconds: float = 8.0
@export var wary_seconds: float = 12.0

var _meal: Smell = null
var _eaten: float = 0.0
var _full: float = 0.0
var _post: Vector3 = Vector3.ZERO


func _ready() -> void:
	super()
	_post = global_position


func is_eating() -> bool:
	return is_instance_valid(_meal)


## A cut while it's eating is a critical, and spoils its dinner.
func take_strike(push: Vector3 = Vector3.ZERO, damage_done: int = 1,
		flips_lunging: bool = false) -> bool:
	var caught: bool = is_eating()
	var counted: bool = super(push, damage_done * (CRITICAL_FACTOR if caught else 1), flips_lunging)
	if caught and counted:
		last_hit_critical = true
		_stop_eating(wary_seconds)
		cycle.rouse()
	return counted


func _fight(delta: float) -> void:
	_full = maxf(0.0, _full - delta)
	if _meal != null:
		_eat(delta)
		return
	if not _is_mid_blow():
		var food: Smell = null
		if _full <= 0.0:
			food = Smell.best_for(get_tree(), global_position, nose)
		if food != null:
			cycle.disengage()
			# Food out of reach overhead is followed, not eaten.
			if not _walk_to(food.global_position, 0.8) and food.global_position.y < 1.2:
				_meal = food
				_meal.claimed = true
				_eaten = 0.0
				cycle.tire()
			return
		if not _player_is_near():
			cycle.disengage()
			_walk_to(_post, 0.4)
			return
	super(delta)


func _eat(delta: float) -> void:
	if not is_instance_valid(_meal) or not _meal.is_in_group(Smell.GROUP):
		# Somebody picked it up from under its claws.
		_stop_eating(0.0)
		return
	_eaten += delta
	# It worries at it, so you can see it's busy.
	(_meal.get_parent() as Node3D).rotation.z = sin(_eaten * 14.0) * 0.5
	cycle.tire()
	if _eaten >= eat_seconds:
		_meal.take()
		_stop_eating(full_seconds)
		cycle.disengage()


func _stop_eating(full_for: float) -> void:
	if is_instance_valid(_meal):
		_meal.claimed = false
	_meal = null
	_full = full_for


func _is_mid_blow() -> bool:
	return cycle.is_committed() or cycle.state in [CrabCycle.State.ATTACK,
			CrabCycle.State.OPENING, CrabCycle.State.STAGGERED, CrabCycle.State.FLIPPED]


func _player_is_near() -> bool:
	var duellist: Duellist = _find_duellist()
	return duellist != null and (duellist.position() - global_position) \
			.slide(Vector3.UP).length() <= notice_range


# Returns whether it still has further to go.
func _walk_to(goal: Vector3, close: float) -> bool:
	var away: Vector3 = (goal - global_position).slide(Vector3.UP)
	if away.length() <= close:
		return false
	var step: Vector3 = away.normalized() * walk_speed
	rotation.y = atan2(-away.x, -away.z)
	velocity.x = step.x
	velocity.z = step.z
	return true
