class_name CoveKeeper
extends Node
## Saves the voyage from wherever you stand on the cove's shore, and brings you back
## to that spot with what you carried (#903), so that losing to a crab doesn't cost
## the whole visit. [CoveArrival] makes one. [VoyageKeeper] asks it, as it asks
## [HomeKeeper] at home.
##
## The ship's own rooms can't be saved from yet (#879): aboard, there's only the
## bunk, which adds what you carry with [method add_here].

## Emitted when you've come somewhere worth an autosave, or before danger.
signal reached

## How far from the ship counts as ashore, in metres.
const ASHORE: float = 40.0
## Physics ticks given to land on the kept spot.
const SETTLE_TICKS: int = 12

## The save the next visit goes back to, or empty for none.
static var returning: Dictionary = {}

var ship: Ship
var player: Player3D
## Where you stand if the kept spot has gone.
var start: Node3D

var _was_ashore: bool = false
var _placing: bool = false
# Where each crab of the place is in it, to tell which have been beaten.
var _crabs: Array[NodePath] = []

@onready var _place: Node3D = get_parent().get_parent() as Node3D


## Puts the story of [member returning] back. Call it before the scene is ready.
static func prepare() -> void:
	Game.set_look(SaveGame.look_of(returning))
	Game.set_hero_name(SaveGame.name_of(returning))
	SaveGame.restore(returning, null, null, Game.dialogue, Game.pockets,
			Game.home_exploration, Game.crafts)


## The one in the place being played, or null.
static func find(tree: SceneTree) -> CoveKeeper:
	return tree.get_first_node_in_group(HomeKeeper.GROUP) as CoveKeeper


func _ready() -> void:
	add_to_group(HomeKeeper.GROUP)
	Kept.forget(_place)
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	_count_the_crabs.call_deferred()
	var save: Dictionary = returning
	returning = {}
	if not save.is_empty():
		# Once everyone here is ready, and before the first frame.
		_bring_back.call_deferred(save)


func _exit_tree() -> void:
	Kept.forget(_place)
	Game.dialogue.flag_changed.disconnect(_on_flag_changed)


func _physics_process(_delta: float) -> void:
	var ashore: bool = is_ashore()
	if ashore and not _was_ashore and not _placing:
		reached.emit()
	_was_ashore = ashore


## What to call the place in a save (see [constant SaveGame.WHERE]).
func where() -> StringName:
	return SaveGame.COVE


## Whether you're on the island and not aboard.
func is_ashore() -> bool:
	var from: Vector3 = player.global_position - ship.global_position
	return Vector2(from.x, from.z).length() > ASHORE


## Why you can't save here now, in words for the player, or "" if you can.
func why_not() -> String:
	if _placing or not is_ashore() or not HomeKeeper.is_settled(player):
		return HomeKeeper.NOT_NOW
	for node: Node in get_tree().get_nodes_in_group(Crab.GROUP):
		var crab: Crab = node as Crab
		if crab != null and crab.is_fighting():
			return HomeKeeper.NOT_NOW
	return ""


## Everything to save, as [method SaveGame.capture] does, with this place's own.
func capture() -> Dictionary:
	var spirit: LanternSpirit = player.get_node_or_null(^"LanternSpirit") as LanternSpirit
	return add_here(SaveGame.capture(null, spirit.warmth if spirit != null else 1.0,
			Game.dialogue, Game.look, Game.pockets, Game.home_exploration, Game.crafts,
			Game.hero_name))


## Adds where you stand, what you carry and what the props remember to
## [param data], and gives it back.
func add_here(data: Dictionary) -> Dictionary:
	var here: Dictionary = HomeKeeper.spot_of(player)
	here["props"] = Kept.capture(_place)
	here["loose"] = HomeKeeper.loose_in(_place)
	# Their meat is kept, so they are too: beaten, and not beside you when you wake.
	here["beaten"] = _beaten()
	data[HomeKeeper.HERE] = here
	return data


func _count_the_crabs() -> void:
	for node: Node in get_tree().get_nodes_in_group(Crab.GROUP):
		if _place.is_ancestor_of(node):
			_crabs.append(_place.get_path_to(node))


func _beaten() -> Array[String]:
	var beaten: Array[String] = []
	for path: NodePath in _crabs:
		var crab: Crab = _place.get_node_or_null(path) as Crab
		if crab == null or crab.is_dead():
			beaten.append(String(path))
	return beaten


func _clear_away(beaten: Array) -> void:
	for path: Variant in beaten:
		var crab: Crab = _place.get_node_or_null(NodePath(str(path))) as Crab
		if crab != null:
			crab.queue_free()


func _bring_back(save: Dictionary) -> void:
	var spirit: LanternSpirit = player.get_node_or_null(^"LanternSpirit") as LanternSpirit
	if spirit != null:
		spirit.warmth = str(save.get("warmth", 1.0)).to_float()
	var here: Dictionary = HomeKeeper.part_of(save, HomeKeeper.HERE)
	if here.is_empty():
		# Kept before the cove remembered any of this.
		HomeKeeper.rested = false
		return
	_placing = true
	player.controls_enabled = false
	HomeKeeper.give_back_to(player, here)
	Kept.restore(_place, HomeKeeper.part_of(here, "props"))
	HomeKeeper.lay_out(_place, here)
	if here.get("beaten") is Array:
		var beaten: Array = here["beaten"]
		_clear_away(beaten)
	HomeKeeper.stand(player, here)
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	if not HomeKeeper.has_landed(player, here) and start != null:
		Island.stand_at(player, start)
	elif spirit != null:
		spirit.snap_to_player()
	player.controls_enabled = true
	_was_ashore = is_ashore()
	_placing = false


# The pan is in the chest: not a thing to have to fetch twice.
func _on_flag_changed(flag: StringName, value: int) -> void:
	if value > 0 and flag == &"cove_opened_beach_chest":
		reached.emit()
