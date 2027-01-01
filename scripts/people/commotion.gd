class_name Commotion
extends RefCounted
## Something the player does that people would notice (#949): a swing of the
## knife, food flying through the air, or the player themself flying past.
##
## [b]Every new weapon, throwable or fast way to move announces itself here.[/b]
## Call [method swing], [method thrown], [method struck] or [method flying]; the
## [Onlooker] on each person decides what to do about it. Somebody added later
## needs nothing: every [Crewmate] has one.
##
## Nothing happens during a conversation or cutscene, or while anything is after
## the player. Of those who notice, only one speaks.

## What happened.
enum Kind {
	## The knife swung near somebody.
	KNIFE,
	## Something thrown that's about to go by.
	NEAR_MISS,
	## Something thrown that hit them.
	STRUCK,
	## The player flying past.
	FLY_PAST,
	## The player hanging or climbing somewhere over their head.
	ALOFT,
	## The player coming down hard beside them.
	LANDING,
	## A loud noise that isn't the player: a bell.
	HEARD,
	## The tower's bell. Only the wild is told, and it goes quiet: nothing that lives here runs.
	TOLLED,
}

## The group for something thrown or rolling that is too big to be food: people get out
## of its way, and say nothing about wasting it.
const HEAVY: StringName = &"heavy_things"
## The group for animals ([WildAnimal]) and the quiet of a place ([Hush]). Each has an
## [code]alarmed(kind: Commotion.Kind, at: Vector3, metres: float)[/code]. They are told of
## everything, in a fight or a conversation too: a hare doesn't wait for you to finish talking.
const WILD: StringName = &"wild_things"
## How far off an animal minds each kind, in metres.
const WILD_REACH: Dictionary[Kind, float] = {
	Kind.KNIFE: 9.0, Kind.NEAR_MISS: 7.0, Kind.STRUCK: 9.0, Kind.FLY_PAST: 14.0, Kind.LANDING: 9.0,
}


## The knife was swung at [param at] (the player's feet).
static func swing(tree: SceneTree, at: Vector3) -> void:
	_raise(tree, Kind.KNIFE, at, Vector3.ZERO, null)


## [param food] is in the air at [param at], going at [param velocity].
static func thrown(tree: SceneTree, at: Vector3, velocity: Vector3, food: Node3D) -> void:
	_raise(tree, Kind.NEAR_MISS, at, velocity, food)


## [param food] has hit [param who].
static func struck(who: Crewmate, food: Node3D) -> void:
	if who == null or not who.is_inside_tree():
		return
	_tell_the_wild(who.get_tree(), Kind.STRUCK, food.global_position)
	if _is_quiet(who.get_tree()):
		return
	var onlooker: Onlooker = Onlooker.of(who)
	if onlooker != null:
		onlooker.react(Kind.STRUCK, food, true)


## The player is flying at [param at], at [param velocity].
static func flying(tree: SceneTree, at: Vector3, velocity: Vector3) -> void:
	_raise(tree, Kind.FLY_PAST, at, velocity, null)


## The player is hanging on somewhere at [param at]. Call it now and then for as long as
## they are: whoever is looking goes on looking.
static func aloft(tree: SceneTree, at: Vector3) -> void:
	if _is_quiet(tree):
		return
	var spoken: bool = false
	for node: Node in tree.get_nodes_in_group(Onlooker.GROUP):
		var onlooker: Onlooker = node as Onlooker
		if onlooker != null and not onlooker.keep_watching(at) \
				and onlooker.notices(Kind.ALOFT, at, Vector3.ZERO, null):
			spoken = onlooker.react(Kind.ALOFT, null, not spoken) or spoken


## The player has landed at [param at], having come down at [param velocity].
static func landed(tree: SceneTree, at: Vector3, velocity: Vector3) -> void:
	_raise(tree, Kind.LANDING, at, velocity, null)


## [param thing] has made a noise that carries [param metres]. Nobody needs to see it.
static func heard(tree: SceneTree, thing: Node3D, metres: float) -> void:
	tree.call_group(WILD, &"alarmed", Kind.HEARD, thing.global_position, metres)
	if _is_quiet(tree):
		return
	for node: Node in tree.get_nodes_in_group(Onlooker.GROUP):
		var onlooker: Onlooker = node as Onlooker
		if onlooker != null and onlooker.distance_to(thing.global_position) <= metres \
				and onlooker.notices(Kind.HEARD, thing.global_position, Vector3.ZERO, thing):
			onlooker.react(Kind.HEARD, thing, false)


## The tower's bell at [param at] has struck, and carries [param metres].
static func tolled(tree: SceneTree, at: Vector3, metres: float) -> void:
	tree.call_group(WILD, &"alarmed", Kind.TOLLED, at, metres)


static func _tell_the_wild(tree: SceneTree, kind: Kind, at: Vector3) -> void:
	tree.call_group(WILD, &"alarmed", kind, at, WILD_REACH[kind])


# Tells everybody who'd notice, nearest first, and lets the nearest who can speak.
static func _raise(tree: SceneTree, kind: Kind, at: Vector3, velocity: Vector3,
		thing: Node3D) -> void:
	_tell_the_wild(tree, kind, at)
	if _is_quiet(tree):
		return
	var noticing: Array[Onlooker] = []
	for node: Node in tree.get_nodes_in_group(Onlooker.GROUP):
		var onlooker: Onlooker = node as Onlooker
		if onlooker != null and onlooker.notices(kind, at, velocity, thing):
			noticing.append(onlooker)
	if noticing.is_empty():
		return
	noticing.sort_custom(func(one: Onlooker, other: Onlooker) -> bool:
		return one.distance_to(at) < other.distance_to(at))
	var spoken: bool = false
	for onlooker: Onlooker in noticing:
		if onlooker.react(kind, thing, not spoken):
			spoken = true


# Whether now is no time for it: a conversation, a cutscene or a fight.
static func _is_quiet(tree: SceneTree) -> bool:
	var player: Node = tree.get_first_node_in_group(Player3D.GROUP)
	if player == null:
		return false
	var conversation: Conversation = Conversation.find(player)
	if conversation != null and conversation.is_active():
		return true
	var duellist: Duellist = player.get_node_or_null(^"Duellist") as Duellist
	return duellist != null and duellist.is_threatened()
