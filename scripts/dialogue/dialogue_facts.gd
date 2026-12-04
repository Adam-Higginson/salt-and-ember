class_name DialogueFacts
extends Node
## Tells conversations what the world is like right now, so a script can
## write [code]? night[/code] or [code]? raining and sailing[/code]. Each is
## a fact in [code]Game.dialogue[/code] (see [DialogueState]), there while
## this node is in the scene.
##
## [codeblock]
## night, morning   which it is (1 or 0)
## day              which day at sea, from 1
## raining          whether it's raining hard enough to notice
## sailing          whether the ship is under way
## heron_at_post    whether that crewmate is at their usual spot for the
##                  time of day (the captain by his stove at night), and not
##                  off somewhere (on deck for a drink): one for each of the
##                  crew, by their id (#176)
## holds.herbs      whether the player has that item on the toolbar, one for
##                  each file in data/items (#354)
## [/codeblock]
##
## A fact changing sets no flag, so when the toolbar changes this asks the
## quest book to look again: a stage waiting for an item is done as you get it.

## How hard it must rain (0 to 1) to count as raining.
const RAINING_FROM: float = 0.3
## How near their usual spot someone must be to count as at it, in metres.
const AT_POST_WITHIN: float = 1.5
## Where the items are: every file is one [code]holds.<id>[/code] fact.
const ITEMS: String = "res://data/items"

## The ship, for [code]sailing[/code].
@export var ship: Ship
## The weather, for [code]raining[/code].
@export var weather: Weather

var _names: Array[StringName] = [&"night", &"morning", &"day", &"raining", &"sailing"]


func _ready() -> void:
	var state: DialogueState = Game.dialogue
	state.set_fact(&"night", func() -> int: return 0 if _is_morning() else 1)
	state.set_fact(&"morning", func() -> int: return 1 if _is_morning() else 0)
	state.set_fact(&"day", func() -> int: return _time().day if _time() != null else 1)
	state.set_fact(&"raining", func() -> int:
		return 1 if is_instance_valid(weather) and weather.intensity >= RAINING_FROM else 0)
	state.set_fact(&"sailing", func() -> int:
		return 1 if is_instance_valid(ship) and ship.is_sailing else 0)
	for person: Person in Catalog.load_default().crew:
		var fact: StringName = StringName("%s_at_post" % person.id)
		var id: StringName = person.id
		state.set_fact(fact, func() -> int: return 1 if is_at_post(id) else 0)
		_names.append(fact)
	for id: StringName in item_ids():
		var fact: StringName = StringName("holds.%s" % id)
		state.set_fact(fact, func() -> int: return 1 if is_holding(id) else 0)
		_names.append(fact)
	# The player may not be ready yet, or may come in later.
	_watch_players.call_deferred()


func _exit_tree() -> void:
	for fact: StringName in _names:
		Game.dialogue.remove_fact(fact)
	if get_tree().node_added.is_connected(_watch_player):
		get_tree().node_added.disconnect(_watch_player)


## Every item's id, from the files in [constant ITEMS].
static func item_ids() -> Array[StringName]:
	var found: Array[StringName] = []
	for file: String in DirAccess.get_files_at(ITEMS):
		# An exported game lists resources with a .remap ending.
		var name_of_file: String = file.trim_suffix(".remap")
		if name_of_file.ends_with(".tres"):
			found.append(StringName(name_of_file.get_basename()))
	return found


## Whether the player has the item [param id] on the toolbar. False if there's
## no player.
func is_holding(id: StringName) -> bool:
	if not is_inside_tree():
		return false
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	return player != null and player.toolbar.has_item(id)


## Whether the crewmate whose person is [param id] is within
## [constant AT_POST_WITHIN] of where they belong at this time of day (their
## [CrewStation]'s post). False if there's no such crewmate or station.
func is_at_post(id: StringName) -> bool:
	if not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate == null or crewmate.person == null or crewmate.person.id != id:
			continue
		for child: Node in crewmate.get_children():
			var station: CrewStation = child as CrewStation
			if station != null and station.post() != null:
				var gap: Vector3 = station.post().global_position - crewmate.global_position
				gap.y = 0.0
				return gap.length() <= AT_POST_WITHIN
	return false


func _watch_players() -> void:
	if not is_inside_tree():
		return
	for player: Node in get_tree().get_nodes_in_group(Player3D.GROUP):
		_watch_player(player)
	if not get_tree().node_added.is_connected(_watch_player):
		get_tree().node_added.connect(_watch_player)


func _watch_player(node: Node) -> void:
	var player: Player3D = node as Player3D
	if player == null:
		return
	if not player.is_node_ready():
		await player.ready
	if is_inside_tree() and not player.toolbar.changed.is_connected(_on_toolbar_changed):
		player.toolbar.changed.connect(_on_toolbar_changed)
		# What they hold already was put there before anyone was listening.
		_on_toolbar_changed()


func _on_toolbar_changed() -> void:
	if Game.quests != null:
		Game.quests.recheck()


func _is_morning() -> bool:
	var time: TimeOfDay = _time()
	return time != null and time.is_morning()


func _time() -> TimeOfDay:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(&"time_of_day") as TimeOfDay
