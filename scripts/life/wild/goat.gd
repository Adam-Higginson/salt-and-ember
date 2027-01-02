class_name Goat
extends WalkingAnimal
## A cliff goat (#1239): she was here first. She grazes about the places she is given, leans on
## anybody who leans on her, and lies down where you wanted to walk. Only what is in her
## [member appetite] changes her mind, and then she'll stand for anything.
##
## Put markers under a node and give her that as her [member pasture]. Where she sleeps, and when
## she lies in the way, is for whoever keeps her ([method graze], [method lie_across],
## [method sleep_at]).

## She has eaten something she likes.
signal fed
## She is about to get up, so anybody on her back had better not be.
signal rising
## Asked to move, she has looked toward [member longs_for] instead.
signal longed

enum Mood { GRAZING, GOING_TO_LIE, LYING, GETTING_UP, GOING_TO_EAT, EATING, WAITING, HELD, ASLEEP }

## How near you are when you are pushing her, in metres, and for how long before she minds.
const TOUCH: float = 0.75
const MINDS_AFTER: float = 0.25
## How long between one objection and the next, in seconds.
const OBJECTS: float = 5.5
## How often she rocks away from you and back in between, in seconds.
const ROCKS: float = 1.2
## How long she looks toward what she would rather have, in seconds.
const LONGS: float = 2.4
## How long she'll lie in your way with you standing there, in seconds, and how near that is.
const PATIENCE: float = 15.0
const WAITING: float = 4.5
## How often she tries the air for something to eat, in seconds.
const SNIFFS: float = 0.6
## How long her head is down to something laid for her, in seconds.
const MOUTHFULS: float = 2.6

## Where she spends the day: the markers under this.
@export var pasture: Node3D = null
## How far from a mark she wanders, in metres.
@export var wanders: float = 2.0
## What she'll leave everything for. Without any she only looks up.
@export var appetite: Appetite = null
## How far in front of her feet her mouth comes down, in metres.
@export var reach: float = 0.78

var mood: Mood = Mood.GRAZING
## She has been looked after today, and moves over when she is asked.
var is_obliging: bool = false
## What she thinks about when she is asked for something, if anything.
var longs_for: Node3D = null

var _home: Transform3D
var _bed: Transform3D
var _after: Mood = Mood.LYING
var _pushed: float = 0.0
var _objected: float = 0.0
var _waited: float = 0.0
var _rocked: float = 0.0
var _longing: float = 0.0
var _sniffed: float = 0.0
var _meal: Smell = null

@onready var _bleat: WildVoice = $Bleat
@onready var _chew: WildVoice = $Chew
@onready var _solid: CollisionShape3D = get_node_or_null(^"Solid/Shape")


func _ready() -> void:
	super()
	_home = global_transform
	_be_solid(false)
	_next_thing()


## Goes back to her day, getting up first if she's down.
func graze() -> void:
	if mood in [Mood.LYING, Mood.ASLEEP]:
		_get_up(_back_to_it)
	elif mood != Mood.GRAZING and mood != Mood.GETTING_UP:
		_back_to_it()


## Is out at her pasture at once.
func graze_at_once() -> void:
	_be_solid(false)
	mood = Mood.GRAZING
	stand_at(Transform3D(Basis(Vector3.UP, _random.randf() * TAU), _somewhere()))
	_next_thing()


## Walks to [param place] and lies down, facing along it, until somebody has waited long enough
## or brought her something.
func lie_across(place: Transform3D) -> void:
	_go_and_lie(place, Mood.LYING)


## Walks to [param place] and lies down there for the night.
func go_to_bed(place: Transform3D) -> void:
	_go_and_lie(place, Mood.ASLEEP)


## Is lying at [param place] at once, [param for_the_night] or only in the way.
func lie_at(place: Transform3D, for_the_night: bool = false) -> void:
	mood = Mood.ASLEEP if for_the_night else Mood.LYING
	_bed = place
	_waited = 0.0
	stand_at(place, &"lie")


## Goes to [param place] and stands there, facing along it, as long as it takes.
func wait_at(place: Transform3D) -> void:
	mood = Mood.WAITING
	walk_via(PackedVector3Array([place.origin]), place.basis.z, pace * 1.5,
			func() -> void: act(&"stand", INF))


## Is waiting at [param place] at once.
func wait_at_once(place: Transform3D) -> void:
	_be_solid(false)
	mood = Mood.WAITING
	stand_at(place, &"stand")


## Stands still, doing [param clip] round and round, till [method graze].
func be_held(clip: StringName) -> void:
	mood = Mood.HELD
	act(clip, INF)


## Plays [param clip] once while she is held, and then [param then].
func show_held(clip: StringName, then: Callable = Callable()) -> void:
	act(clip, 0.0, then)


## Steps off a little way from [param from], saying so, and comes back.
func step_off(from: Vector3, then: Callable) -> void:
	var was: Transform3D = global_transform
	complain()
	var back: Callable = func() -> void:
		act(&"munch", 0.0, func() -> void:
			walk_via(PackedVector3Array([was.origin]), was.basis.z, pace * 1.6, then))
	var away: Vector3 = (global_position - from).slide(Vector3.UP).normalized() + was.basis.z
	walk_via(PackedVector3Array([was.origin + away.normalized() * 1.1]), Vector3.ZERO, pace * 2.0,
			back)


## Not yet a complaint.
func grumble() -> void:
	_bleat.call_out(0.0, 0.82)


func complain() -> void:
	_bleat.call_out(0.1)


func is_lying() -> bool:
	return mood in [Mood.LYING, Mood.ASLEEP]


## A noise only makes her look round, and so does somebody jumping about: running up against her
## is a small landing too, and she is not to be moved by that. It takes a blade, or something
## thrown.
func alarmed(kind: Commotion.Kind, at: Vector3, metres: float) -> void:
	var near: float = at.distance_to(global_position)
	if kind in [Commotion.Kind.HEARD, Commotion.Kind.LANDING]:
		if near <= metres and mood != Mood.ASLEEP:
			look_at_this(at + Vector3.UP)
		return
	super(kind, at, metres)


## Frightened. She goes, but not far, and she doesn't forgive the way you asked.
func startle(from: Vector3) -> void:
	if mood in [Mood.HELD, Mood.GETTING_UP]:
		return
	complain()
	_meal = null
	if is_lying():
		_get_up(_run_from.bind(from))
	else:
		_run_from(from)


func _run_from(from: Vector3) -> void:
	mood = Mood.GRAZING
	if not bolt(from, _random.randf_range(3.5, 6.0), _next_thing):
		act(&"stand", 1.0, _next_thing)


func _think(delta: float, at: Vector3, speed: float) -> void:
	super(delta, at, speed)
	_objected = maxf(_objected - delta, 0.0)
	_sniffed -= delta
	if _sniffed <= 0.0:
		_sniffed = SNIFFS
		_try_the_air(at)
	_be_solid(mood == Mood.LYING and (not _solid.disabled or _gap(at) > TOUCH) \
			if _solid != null else false)
	if mood == Mood.LYING and _gap(at) < WAITING:
		_waited += delta
		if _waited > PATIENCE:
			grumble()
			graze()
			return
	if mood == Mood.GRAZING and _bleat.is_due(delta):
		_bleat.call_out()


func _live(delta: float, at: Vector3, speed: float) -> void:
	super(delta, at, speed)
	_mind_being_pushed(delta, at)
	if mood == Mood.LYING:
		_longing = maxf(_longing - delta, 0.0)
		if _longing > 0.0 and longs_for != null:
			look_at_this(longs_for.global_position)
		else:
			look_at_this(at + Vector3.UP * 1.2, _gap(at) < WAITING)


# You're against her and still walking: she leans back, looks at you and says so.
func _mind_being_pushed(delta: float, at: Vector3) -> void:
	var you: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	var into: Vector3 = (global_position - at).slide(Vector3.UP).normalized()
	var is_pushing: bool = you != null and _gap(at) < TOUCH and absf(at.y - global_position.y) < 1.2 \
			and you.stick_direction().dot(into) > 0.35
	_pushed = _pushed + delta if is_pushing else 0.0
	_rocked = maxf(_rocked - delta, 0.0)
	if _pushed < MINDS_AFTER or is_hopping():
		return
	var is_left: bool = to_local(at).x > 0.0
	if _objected > 0.0:
		# She has said what she thinks. She still gives a little each time, and comes back.
		if mood == Mood.LYING and _rocked <= 0.0:
			_rocked = ROCKS
			act(&"rock" if is_left else &"rock_right", 0.0, func() -> void: act(&"lie", 60.0))
		return
	if mood == Mood.LYING:
		_objected = OBJECTS
		if is_obliging:
			graze()
			return
		_rocked = long(&"refuse")
		act(&"refuse" if is_left else &"refuse_right", 0.0, _look_for_better)
		_bleat.call_out(0.75, 0.9)
	elif mood == Mood.GRAZING:
		_objected = OBJECTS
		if is_obliging and can_walk_to(global_position + into * 1.4):
			walk_via(PackedVector3Array([global_position + into * 1.4]), Vector3.ZERO, pace * 1.8,
					_next_thing)
			return
		act(&"lean" if is_left else &"lean_right", 0.0, _next_thing)
		_bleat.call_out(1.0, 0.95)


# Back down to it, with a look at what would change her mind.
func _look_for_better() -> void:
	act(&"lie", 60.0)
	if longs_for == null:
		return
	_longing = LONGS
	_chew.call_out(0.3)
	longed.emit()


# One thing after another, and nearly all of it is grass.
func _next_thing() -> void:
	if mood != Mood.GRAZING:
		return
	look_at_this(Vector3.ZERO, false)
	var pick: float = _random.randf()
	if pick < 0.28:
		_wander()
	elif pick < 0.72:
		act(&"graze", long(&"graze") * _random.randi_range(1, 2), _next_thing)
	elif pick < 0.88:
		act(&"munch", long(&"munch") * _random.randi_range(1, 3), _next_thing)
		_chew.call_out(0.1)
	else:
		act(&"stand", _random.randf_range(2.0, 6.0), _next_thing)


func _wander() -> void:
	for again: int in 5:
		var to: Vector3 = _somewhere()
		if can_walk_to(to):
			walk_via(PackedVector3Array([to]), Vector3.ZERO, pace, _next_thing)
			return
	act(&"stand", 2.0, _next_thing)


func _somewhere() -> Vector3:
	var middle: Vector3 = _home.origin
	if pasture != null and pasture.get_child_count() > 0:
		middle = (pasture.get_child(_random.randi() % pasture.get_child_count()) as Node3D) \
				.global_position
	var to: Vector3 = middle + Vector3.BACK.rotated(Vector3.UP, _random.randf() * TAU) \
			* _random.randf() * wanders
	to.y = Footing.under(self, to)
	return to


func _back_to_it() -> void:
	_be_solid(false)
	mood = Mood.GRAZING
	_next_thing()


func _go_and_lie(place: Transform3D, as_what: Mood) -> void:
	if mood in [Mood.HELD, Mood.GETTING_UP]:
		return
	_after = as_what
	_bed = place
	if is_lying():
		_get_up(_walk_to_bed)
	else:
		_walk_to_bed()


func _walk_to_bed() -> void:
	mood = Mood.GOING_TO_LIE
	walk_via(PackedVector3Array([_bed.origin]), _bed.basis.z, pace * 1.3, func() -> void:
		act(&"settle", 0.0, func() -> void:
			mood = _after
			_waited = 0.0
			act(&"lie", INF)))


func _get_up(then: Callable) -> void:
	mood = Mood.GETTING_UP
	_be_solid(false)
	rising.emit()
	act(&"rise", 0.0, then)


# Something she likes, lying where she can smell it.
func _try_the_air(you: Vector3) -> void:
	if appetite == null or not (mood in [Mood.GRAZING, Mood.LYING]) or is_hopping():
		return
	var found: Smell = appetite.best(get_tree(), global_position, you,
			func(smell: Smell) -> bool: return smell.lying and can_walk_to(smell.global_position))
	if found == null:
		return
	_meal = found
	if mood == Mood.LYING:
		_get_up(_go_and_eat)
	else:
		_go_and_eat()


func _go_and_eat() -> void:
	if not _is_still_there():
		_back_to_it()
		return
	mood = Mood.GOING_TO_EAT
	_bleat.call_out(0.0, 1.06)
	var food: Vector3 = _meal.global_position
	var from: Vector3 = (global_position - food).slide(Vector3.UP)
	from = from.normalized() if from.length() > 0.05 else -basis.z
	walk_via(PackedVector3Array([food + from * reach]), -from, hurry_pace * 0.75, _eat)


func _eat() -> void:
	if not _is_still_there():
		_back_to_it()
		return
	mood = Mood.EATING
	act(&"graze", MOUTHFULS, func() -> void:
		if not _is_still_there():
			_back_to_it()
			return
		_meal.claimed = true
		_meal.take()
		_meal = null
		_chew.call_out()
		act(&"munch", 0.0, func() -> void:
			is_obliging = true
			_back_to_it()
			fed.emit()))


func _is_still_there() -> bool:
	return is_instance_valid(_meal) and _meal.is_inside_tree() and _meal.is_in_group(Smell.GROUP)


# How far you are from her side rather than her middle: she's long.
func _gap(at: Vector3) -> float:
	var off: Vector3 = to_local(at)
	off.z = signf(off.z) * maxf(absf(off.z) - length * 0.4, 0.0)
	return Vector2(off.x, off.z).length()


func _be_solid(is_in_the_way: bool) -> void:
	if _solid != null and _solid.disabled == is_in_the_way:
		_solid.set_deferred(&"disabled", not is_in_the_way)
