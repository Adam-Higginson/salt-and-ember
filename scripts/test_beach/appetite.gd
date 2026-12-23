class_name Appetite
extends Resource
## What food can distract a creature, and how (#873): one file for each kind of
## creature, to edit in the Inspector. With nothing in [member tempted_by], or
## no appetite at all, it can't be distracted by food.
##
## It only answers questions. The creature decides what being tempted looks
## like: a crab sits down to it, and a gull carries it off.

@export var tempted_by: Array[Temptation] = []
## How keen its nose is: 2 smells everything from twice as far.
@export_range(0.0, 5.0, 0.1) var nose: float = 1.0
## Whether food still works on it once it's fighting you.
@export var tempted_in_a_fight: bool = false
## How long food must have been out before it dares, in seconds.
@export var waits_seconds: float = 0.0
## It leaves food alone while you're this near it, in metres.
@export var shy_of_you: float = 0.0
## How long after a meal before it's hungry again, in seconds.
@export var full_seconds: float = 8.0
## How long being hit at a meal puts it off food, in seconds.
@export var put_off_seconds: float = 12.0


## What it makes of [param item], or null if it isn't tempted: that very food
## first, then its kind.
func taste_for(item: Item) -> Temptation:
	var by_kind: Temptation = null
	for temptation: Temptation in tempted_by:
		if temptation == null or not temptation.matches(item):
			continue
		if temptation.food != null:
			return temptation if temptation.pull > 0.0 else null
		if by_kind == null or temptation.pull > by_kind.pull:
			by_kind = temptation
	return by_kind if by_kind != null and by_kind.pull > 0.0 else null


## Food lying where a creature at [param from] can smell it that it doesn't like
## and hasn't turned down before, or null. [param turned_down] is the creature's
## own list, which this adds to, so it makes up its mind once for each.
func newly_refused(tree: SceneTree, from: Vector3, turned_down: Array[int]) -> Smell:
	for node: Node in tree.get_nodes_in_group(Smell.GROUP):
		var smell: Smell = node as Smell
		if smell == null or not smell.lying or smell.get_instance_id() in turned_down \
				or smell.flat_distance(from) > smell.strength * nose \
				or taste_for(smell.item.item) != null:
			continue
		turned_down.append(smell.get_instance_id())
		return smell
	return null


## How long [param item] keeps it busy, in seconds.
func seconds_for(item: Item) -> float:
	var taste: Temptation = taste_for(item)
	return taste.seconds if taste != null else 0.0


## Whether it would go for [param smell], with you at [param you].
func wants(smell: Smell, you: Vector3) -> bool:
	return not smell.claimed and smell.is_in_group(Smell.GROUP) \
			and smell.age >= waits_seconds and taste_for(smell.item.item) != null \
			and (shy_of_you <= 0.0 or smell.flat_distance(you) > shy_of_you)


## The food a creature at [param from] would go for, or null. [param also] can
## turn food down for reasons of the creature's own:
## [code]func(smell: Smell) -> bool[/code].
func best(tree: SceneTree, from: Vector3, you: Vector3, also: Callable = Callable()) -> Smell:
	return Smell.best_for(tree, from, nose, func(smell: Smell) -> float:
		if not wants(smell, you) or (also.is_valid() and not also.call(smell)):
			return 0.0
		return taste_for(smell.item.item).pull)
