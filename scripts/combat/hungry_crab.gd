class_name HungryCrab
extends Crab
## A crab with a nose, eyes and ears (#873). It guards its post, looking from
## side to side. It turns to look at any noise, and goes to see what's making
## one that keeps on. Once it's had a good look at you, it fights.
##
## You can always get away: keep out of its sight, get well ahead of it or lead
## it too far from its post, and it gives up and goes home. A dial over it runs
## down while it's losing you, and while it eats.
##
## Only a calm crab can be tempted with food. Fighting, it takes no notice of
## any until you've lost it. Hit while it hasn't noticed you, or while it's
## eating, it takes one good blow and then rounds on you.
## The fight itself is the ordinary crab's.

enum Mood { CALM, WARY, FIGHTING }

## Its meal nearly gone, in seconds: the dial turns red and blinks.
const NEARLY_DONE: float = 3.0
const GROUP_NAME: StringName = &"hungry_crab"
const SOLID: int = 1 | IslandPiece.SOLID_LAYER
## Somebody riding a line is over its head, in metres.
const LOOKS_UP: float = 2.2
## How near it knows you're there whatever you do.
const TOUCH: float = 1.0
## Food higher than this over the ground it stands on is out of its reach.
const CLAW_REACH: float = 1.2
## Crouched in grass, you're only seen from this near.
const GRASS_SIGHT: float = 1.6
## How alarmed it must be to stop and stare, how alarmed any noise makes it,
## and how alarmed it must be to go and see.
const STARES_AT: float = 0.15
## How long it takes to turn its nose up at food it doesn't like.
const REFUSES_SECONDS: float = 2.4
const NOISE_ALARM: float = 0.5
const GOES_TO_SEE: float = 0.7
## The most a noise alone can alarm it: it won't fight what it hasn't seen.
const UNSEEN_ALARM: float = 0.95
# How fast its claws follow how wary it is, and how fast a shake of the head starts and stops,
# from nothing to all of it, per second.
const RAISE_RATE: float = 5.0
const SHAKE_RATE: float = 8.0

@export_group("Nose")
## What food distracts it. Empty for a crab that can't be.
@export var appetite: Appetite = preload("res://data/appetites/crab.tres")
@export var walk_speed: float = 3.4
## How fast it goes to look into a noise.
@export var search_speed: float = 2.4
@export_group("Eyes and ears")
@export var sight: float = 9.0
@export_range(10.0, 360.0) var sight_arc: float = 110.0
## How far it can see somebody crouching, as a share of its sight.
@export_range(0.0, 1.0) var crouched_sight: float = 0.6
## How well it sees and hears with its mind on food.
@export_range(0.0, 1.0) var distracted: float = 0.35
## How long it must see you, a good way off, before it fights.
@export var notice_seconds: float = 1.0
## How long out of its sight before it gives up a fight.
@export var lose_seconds: float = 3.0
## How far ahead of it you must get for it to give up, and how far from its
## post it will chase, in metres.
@export var give_up_range: float = 10.0
@export var leash: float = 17.0
@export var chase_speed: float = 2.9
## In a chase it only hears you this near, however much noise you make.
@export var chase_hearing: float = 4.0
## Going home after a chase, it only minds you if you come this near.
@export var homing_sight: float = 3.0
## How far it looks to each side on guard, in degrees, and how long it takes.
@export var look_degrees: float = 40.0
@export var look_seconds: float = 8.0

var mood: Mood = Mood.CALM
## How sure it is somebody's there, from 0 to 1.
var alarm: float = 0.0
## Whether something's hiding: set by whatever knows (the beach).
var sneaker: Sneaker = null

var _meal: Smell = null
var _following: bool = false
# What it can't leave alone but doesn't eat (see [member Smell.to_follow]).
var _toy: Smell = null
var _eaten: float = 0.0
## Food it has turned down, and how much longer it will make a show of it.
var _turned_down: Array[int] = []
var _refusing: float = 0.0
var _refused_at: Vector3 = Vector3.ZERO
## How long this meal takes.
var _meal_seconds: float = 1.0
var _full: float = 0.0
var _post: Vector3 = Vector3.ZERO
var _post_yaw: float = 0.0
var _look: float = 0.0
var _heed: Vector3 = Vector3.ZERO
var _heard: bool = false
var _unnoticed: float = 0.0
## Whether it has given up a chase and is on its way back.
var _homing: bool = false
var _meal_scale: Vector3 = Vector3.ONE
var _dial: SenseDial = SenseDial.new()
var _shout: float = 0.0
## How far its claws are up from being wary, and how much of a head shake it has, from 0 to 1.
var _raised: float = 0.0
var _shaking: float = 0.0
# How far through the shake it is, in radians: it finishes even when food cuts it short.
var _shake_turn: float = 0.0


func _ready() -> void:
	super()
	add_to_group(GROUP_NAME)
	add_to_group(Sneaker.EARS)
	_post = global_position
	_post_yaw = rotation.y
	_heed = _post
	_dial.position.y = 2.2
	_dial.hearing = can_hear
	_dial.called = "the crab"
	add_child(_dial)


## Its guard is up while it eats, and down while it chases you from afar.
func is_after_you() -> bool:
	return mood == Mood.FIGHTING and not is_dead()


func is_eating() -> bool:
	return is_instance_valid(_meal)


func is_distracted() -> bool:
	return is_eating() or _following


## How much of its meal is left, from 1 to 0.
func meal_left() -> float:
	return clampf(1.0 - _eaten / _meal_seconds, 0.0, 1.0) if is_eating() else 0.0


## How near it is to giving up a fight, from 1 (it has just lost sight of you)
## to 0. 1 while it can see you.
func chase_left() -> float:
	return clampf(1.0 - _unnoticed / lose_seconds, 0.0, 1.0)


## Back to its post with nothing on its mind, as if it had never seen you.
func go_home() -> void:
	_stop_eating(0.0)
	cycle.reset()
	mood = Mood.CALM
	alarm = 0.0
	_heard = false
	_unnoticed = 0.0
	_homing = false
	_heed = _post
	velocity = Vector3.ZERO
	global_position = _post
	rotation.y = _post_yaw
	reset_physics_interpolation()


## It forgets you and wanders back to its post, wherever it had got to.
func leave_be() -> void:
	if mood == Mood.CALM and alarm <= 0.0:
		return
	cycle.reset()
	mood = Mood.CALM
	alarm = 0.0
	_heard = false
	_unnoticed = 0.0
	_homing = true


## It has made up its mind about [param food] already, and won't look round at it.
func ignore(food: Smell) -> void:
	_turned_down.append(food.get_instance_id())


## Whether a noise at [param at] carrying [param metres] reaches it.
func can_hear(at: Vector3, metres: float) -> bool:
	var keen: float = distracted if is_distracted() else 1.0
	return not is_dead() and _flat(at).length() <= metres * keen


## Part of [constant Sneaker.EARS].
func hear(at: Vector3, metres: float) -> void:
	if can_hear(at, metres):
		_heard = true
		_heed = at


## Whether it can see [param who] from here.
func sees(who: Player3D) -> bool:
	var away: Vector3 = _flat(who.global_position)
	var distance: float = away.length()
	if absf(who.global_position.y - global_position.y) > LOOKS_UP:
		return false
	if distance <= TOUCH:
		return true
	var crouched: bool = sneaker != null and sneaker.is_sneaking()
	var far: float = sight * (crouched_sight if crouched else 1.0)
	if crouched and TallGrass.covers(get_tree(), who.global_position):
		far = GRASS_SIGHT
	if is_distracted():
		far *= distracted
	if _homing:
		far = minf(far, homing_sight)
	if distance > far or rad_to_deg((-global_basis.z).angle_to(away)) > sight_arc * 0.5:
		return false
	return _clear_path(who, crouched)


func _clear_path(who: Player3D, crouched: bool) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 0.8,
			who.global_position + Vector3.UP * (0.6 if crouched else 1.1), SOLID)
	query.exclude = [get_rid(), who.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## A blow it didn't see coming is a critical, and starts a fight.
func take_strike(push: Vector3 = Vector3.ZERO, damage_done: int = 1,
		flips_lunging: bool = false) -> bool:
	if is_dead() or mood == Mood.FIGHTING:
		if is_eating():
			_stop_eating(appetite.put_off_seconds)
		return super(push, damage_done, flips_lunging)
	var caught: bool = is_eating() or mood == Mood.CALM
	if caught:
		cycle.tire()
	var counted: bool = super(push, damage_done * (CRITICAL_FACTOR if caught else 1), flips_lunging)
	if counted:
		last_hit_critical = true
	_start_fight()
	_full = appetite.put_off_seconds if appetite != null else 0.0
	if counted:
		cycle.rouse()
	return counted


func _fight(delta: float) -> void:
	_full = maxf(0.0, _full - delta)
	_shout = maxf(0.0, _shout - delta)
	_refusing = maxf(0.0, _refusing - delta)
	var duellist: Duellist = _find_duellist()
	if duellist == null:
		cycle.disengage()
		return
	var who: Player3D = duellist.get_parent() as Player3D
	var seen: bool = sees(who)
	var heard: bool = _heard
	_heard = false
	if seen:
		_heed = who.global_position
	if mood == Mood.FIGHTING:
		var near: bool = _flat(who.global_position).length() <= chase_hearing
		_press_fight(delta, who, seen, heard and near)
	else:
		_keep_watch(delta, who, seen, heard)


func _press_fight(delta: float, who: Player3D, seen: bool, heard: bool) -> void:
	_unnoticed = 0.0 if seen or heard else _unnoticed + delta
	if is_eating():
		_eat(delta)
		return
	if _is_mid_blow():
		_finish_blow(delta)
		return
	var distance: float = _flat(who.global_position).length()
	if _unnoticed >= lose_seconds or distance > give_up_range \
			or global_position.distance_to(_post) > leash:
		cycle.disengage()
		mood = Mood.CALM
		alarm = 0.0
		_homing = true
		return
	if appetite != null and appetite.tempted_in_a_fight and _go_to_food(who):
		return
	_approach(delta, distance, seen)


func _finish_blow(delta: float) -> void:
	super._fight(delta)


func _approach(delta: float, distance: float, _seen: bool) -> void:
	if _unnoticed > 0.6 or distance > notice_range * 0.75:
		# After you, or off to where it last noticed you.
		cycle.disengage()
		if not _walk_to(_heed, 0.5, chase_speed):
			# Nobody here: it casts about.
			rotation.y += 2.2 * delta
		return
	super._fight(delta)


func _keep_watch(delta: float, who: Player3D, seen: bool, heard: bool) -> void:
	var near: float = 1.0 - clampf(_flat(who.global_position).length() / sight, 0.0, 1.0)
	heard = heard and not _homing
	if seen:
		alarm += delta * lerpf(1.0, 3.5, near) / notice_seconds
	elif heard:
		alarm = maxf(alarm, NOISE_ALARM)
		alarm = maxf(alarm, minf(UNSEEN_ALARM, alarm + delta * 0.6))
	else:
		alarm = maxf(0.0, alarm - delta * 0.35)
	if alarm >= 1.0:
		_start_fight()
		return
	if is_eating():
		_eat(delta)
		return
	if alarm > STARES_AT and not (_following and not seen):
		mood = Mood.WARY
		_following = false
		cycle.disengage()
		if seen or alarm < GOES_TO_SEE or not _walk_to(_heed, 1.4, search_speed):
			_turn_to(_heed, delta)
		return
	mood = Mood.CALM
	if _go_to_food(who):
		_refusing = 0.0
		return
	cycle.disengage()
	if _turn_down_food(delta):
		return
	_watch_post(delta)


func _watch_post(delta: float) -> void:
	if not _walk_to(_post, 0.4):
		_homing = false
		_look += delta
		var aside: float = deg_to_rad(look_degrees) * sin(_look * TAU / look_seconds)
		rotation.y = rotate_toward(rotation.y, _post_yaw + aside, 2.5 * delta)


# A guard on a confined patrol may ignore bait it could never reach.
func _reachable_food(_food: Smell) -> bool:
	return true


# Returns whether there's any it wants.
func _go_to_food(who: Player3D) -> bool:
	var food: Smell = null
	if _full <= 0.0 and appetite != null:
		food = appetite.best(get_tree(), global_position, who.global_position, _reachable_food)
	_following = food != null
	_toy = food if food != null and food.to_follow else null
	if food == null:
		return false
	cycle.disengage()
	# Food out of reach overhead is followed, not eaten.
	if not _walk_to(food.global_position, 0.8) and not food.to_follow \
			and food.global_position.y - global_position.y < CLAW_REACH:
		_meal = food
		_meal.claimed = true
		_eaten = 0.0
		_meal_seconds = appetite.seconds_for(food.item.item)
		_meal_scale = (_meal.get_parent() as Node3D).scale
		cycle.tire()
	return true


# Looks at food it doesn't like and shakes its head, so you know it has noticed.
# Returns whether it's busy doing that.
func _turn_down_food(delta: float) -> bool:
	if _refusing <= 0.0 and appetite != null:
		var food: Smell = appetite.newly_refused(get_tree(), global_position, _turned_down)
		if food != null:
			_refusing = REFUSES_SECONDS
			_refused_at = food.global_position
	if _refusing <= 0.0:
		return false
	_turn_to(_refused_at, delta)
	return true


func _eat(delta: float) -> void:
	if not _meal.is_in_group(Smell.GROUP):
		# Somebody picked it up from under its claws.
		_stop_eating(0.0)
		cycle.disengage()
		return
	_eaten += delta
	# It worries at it, so you can see it's busy.
	var food: Node3D = _meal.get_parent() as Node3D
	food.rotation.z = sin(_eaten * 14.0) * 0.5
	food.scale = _meal_scale * lerpf(0.35, 1.0, meal_left())
	cycle.tire()
	if _eaten >= _meal_seconds:
		_meal.take()
		_stop_eating(appetite.full_seconds)
		cycle.disengage()


func _stop_eating(full_for: float) -> void:
	if is_instance_valid(_meal):
		_meal.claimed = false
		(_meal.get_parent() as Node3D).scale = _meal_scale
	_meal = null
	_following = false
	_full = maxf(_full, full_for)


func _start_fight() -> void:
	_stop_eating(0.0)
	mood = Mood.FIGHTING
	alarm = 1.0
	_unnoticed = 0.0
	_homing = false
	_shout = 1.2
	if not cycle.is_open():
		return
	cycle.disengage()


func _is_mid_blow() -> bool:
	return cycle.is_committed() or cycle.state in [CrabCycle.State.ATTACK,
			CrabCycle.State.OPENING, CrabCycle.State.STAGGERED, CrabCycle.State.FLIPPED]


func _flat(to: Vector3) -> Vector3:
	return (to - global_position).slide(Vector3.UP)


func _turn_to(what: Vector3, delta: float) -> void:
	var away: Vector3 = _flat(what)
	if away.length() > 0.05:
		rotation.y = rotate_toward(rotation.y, atan2(-away.x, -away.z), 5.0 * delta)


# Returns whether it still has further to go.
func _walk_to(goal: Vector3, close: float, pace: float = walk_speed) -> bool:
	var away: Vector3 = _flat(goal)
	if away.length() <= close:
		return false
	var step: Vector3 = away.normalized() * pace
	rotation.y = atan2(-away.x, -away.z)
	velocity.x = step.x
	velocity.z = step.z
	return true


func _act_out(delta: float) -> void:
	super(delta)
	# Claws up while it's wary, the surer it is. They come down as it calms, or go straight on
	# into its rearing up.
	var wary: bool = mood == Mood.WARY and not is_dead()
	_raised = move_toward(_raised, alarm if wary else 0.0, RAISE_RATE * delta)
	if _raised > 0.0:
		_claws = maxf(_claws, _raised)
		_claw_left.position.y = maxf(_claw_left.position.y, 0.45 + 0.5 * _raised)
		_claw_right.position.y = maxf(_claw_right.position.y, 0.45 + 0.5 * _raised)
		_model.rotation.x += 0.3 * _raised
	var refusing: bool = _refusing > 0.0 and mood == Mood.CALM and not is_dead()
	_shaking = move_toward(_shaking, 1.0 if refusing else 0.0, SHAKE_RATE * delta)
	_shake_turn = _shake_turn + 15.0 * delta if _shaking > 0.0 else 0.0
	_model.rotation.y = sin(_shake_turn) * 0.32 * _shaking
	_show_dial()


func _show_dial() -> void:
	_dial.chase = chase_left() if mood == Mood.FIGHTING and not is_dead() else 0.0
	if is_dead():
		_dial.hide()
	elif is_eating():
		_dial.tell(SenseDial.Sign.MEAL, meal_left(), meal_left() * _meal_seconds < NEARLY_DONE)
	elif _following and is_instance_valid(_toy) and mood == Mood.CALM:
		_dial.tell(SenseDial.Sign.MEAL, _toy.left, _toy.left < 0.2)
	elif mood == Mood.FIGHTING and _unnoticed > 0.2:
		_dial.tell(SenseDial.Sign.LOSING, chase_left())
	elif _shout > 0.0 and mood == Mood.FIGHTING:
		_dial.tell(SenseDial.Sign.ALERT, 1.0)
	elif _refusing > 0.0 and mood == Mood.CALM:
		_dial.tell(SenseDial.Sign.REFUSES, 0.0)
	elif mood != Mood.FIGHTING and alarm > STARES_AT:
		_dial.tell(SenseDial.Sign.UNSURE, alarm)
	else:
		_dial.hide()


func _on_duellist_defeated() -> void:
	super()
	_stop_eating(0.0)
	mood = Mood.CALM
	alarm = 0.0
	_unnoticed = 0.0
	_homing = false
