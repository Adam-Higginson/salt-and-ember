class_name LostShipKeeper
extends Node
## Saves and brings back a voyage aboard the lost ship, wherever you stand: the
## story in its flags ([LostShip] stands everything as they say), what you carry,
## and what's in the pot ([Kept]). See the save-system skill.

## Something worth saving has just happened.
signal reached

## What the save being gone back to says, for the ship to use as it opens.
static var returning: Dictionary = {}
## The parts of the story a save is made after.
const WORTH_KEEPING: Array[StringName] = [LostShip.ABOARD, LostShip.KEY, LostShip.SPENT,
		LostShip.FED, LostShip.SEEN, LostShip.LIT]

@export var film: LostShip
@export var climb: LadderClimb

var _here: Dictionary = {}


## Puts the story of [member returning] back. Call it before the scene is ready.
static func prepare() -> void:
	Game.set_look(SaveGame.look_of(returning))
	Game.set_hero_name(SaveGame.name_of(returning))
	SaveGame.restore(returning, null, null, Game.dialogue, Game.pockets, Game.home_exploration,
			Game.crafts)


func _ready() -> void:
	add_to_group(HomeKeeper.GROUP)
	Kept.forget(film.ship)
	if not returning.is_empty():
		_here = HomeKeeper.part_of(returning, HomeKeeper.HERE)
		returning = {}
	Game.dialogue.flag_changed.connect(_on_flag_changed)


func _exit_tree() -> void:
	Kept.forget(film.ship)
	Game.dialogue.flag_changed.disconnect(_on_flag_changed)


## Gives back what was in your hands and the pot, and stands you where you were.
## Returns whether there was a save to do it from.
func bring_back() -> bool:
	if _here.is_empty():
		return false
	var player: Player3D = film.player
	player.toolbar.restore(HomeKeeper.part_of(_here, "toolbar"))
	player.give_missing_tools()
	Kept.restore(film.ship, HomeKeeper.part_of(_here, "props"))
	HomeKeeper.stand(player, _here)
	_here = {}
	return true


func where() -> StringName:
	return SaveGame.LOST_SHIP


func why_not() -> String:
	var free: bool = film.running and not film.paying and not climb.is_climbing() \
			and Game.dialogue.is_set(LostShip.ABOARD) and HomeKeeper.is_settled(film.player)
	return "" if free else HomeKeeper.NOT_NOW


func capture() -> Dictionary:
	var player: Player3D = film.player
	var data: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue, Game.look, Game.pockets,
			Game.home_exploration, Game.crafts, Game.hero_name)
	var at: Vector3 = player.global_position
	var facing: Vector3 = player.facing
	data[HomeKeeper.HERE] = {
		"at": [at.x, at.y, at.z],
		"facing": [facing.x, facing.y, facing.z],
		"yaw": player.camera_rig.yaw,
		"pitch": player.camera_rig.pitch,
		"toolbar": player.toolbar.to_dict(),
		"props": Kept.capture(film.ship),
	}
	var found: bool = Game.dialogue.is_set(LostShip.FOUND) or Game.dialogue.is_set(LostShip.ABOARD)
	data["doing"] = "A ship in the fog" if found else "Adrift"
	return data


## Saves the voyage itself, where the player can't: in the water, before there's a deck
## to stand on. Going back to it begins that part again.
func keep_now() -> void:
	if VoyageSlots.being_played \
			and VoyageSlots.keep(VoyageSlots.Kind.AUTO, capture(), SaveGame.LOST_SHIP):
		get_tree().call_group(VoyageKeeper.GROUP, &"kept_by_the_story")


func _on_flag_changed(flag: StringName, value: int) -> void:
	if value != 0 and flag in WORTH_KEEPING and film.running:
		reached.emit()
