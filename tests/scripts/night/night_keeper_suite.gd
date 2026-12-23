class_name NightKeeperSuite
extends HomeKeeperSuite
## What the suites that save partway through the storm night share (#880): opening
## the island on a point of the night, going back to a save of it through a real
## file, and playing on.

const Night = preload("res://scripts/night/night.gd")
const Checkpoint = preload("res://scripts/night/night_checkpoint.gd")
const Encounters = preload("res://scripts/night/night_encounters.gd")
const Kitchen = preload("res://scripts/night/night_kitchen.gd")

## The night's steps out of doors, each with all that comes before it.
const RESCUED: Array[StringName] = [&"home_twins_asleep", &"home_night_path",
		&"home_night_song", &"home_lantern_awake", &"home_night_rescue"]
const UNDERSTOOD: Array[StringName] = [&"home_twins_asleep", &"home_night_path",
		&"home_night_song", &"home_lantern_awake", &"home_night_rescue", &"home_night_beacon"]
const DOOR_CLEAR: Array[StringName] = [&"home_twins_asleep", &"home_night_path",
		&"home_night_song", &"home_lantern_awake", &"home_night_rescue", &"home_night_beacon",
		&"home_night_door"]


func after_test() -> void:
	super()
	Checkpoint.continuing = false
	Checkpoint.going_back = {}


## Opens the night with [param flags] on top of the evening's, on the spot told by
## [param mark] and standing at [param at], or where that part begins if there's
## no mark.
func open_night(flags: Array[StringName], mark: Dictionary = {}, at: Vector3 = Vector3.ZERO,
		carrying: Array[String] = []) -> void:
	Game.new_game()
	Game.pockets.restore({"wood_unlocked": true})
	Game.quests.quietly(func() -> void:
		for flag: StringName in Checkpoint.BED + flags:
			Game.dialogue.set_flag(flag))
	var data: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue, Game.look, Game.pockets,
			Game.home_exploration, Game.crafts, "Ola")
	if not mark.is_empty():
		var bag: Toolbar = Toolbar.new()
		for id: String in carrying:
			bag.add(ItemInstance.from_dict({"id": id, "quality": 1}))
		data[HomeKeeper.HERE] = {"at": [at.x, at.y, at.z], "facing": [0, 0, 1],
				"toolbar": bag.to_dict(), Checkpoint.NIGHT_MARK: mark}
	await _open_from(data)


## Saves as the player would, forgets everything, and goes back to that save.
func save_the_night_and_return() -> void:
	assert_str(keeper().why_not()).is_empty()
	assert_str(String(keeper().where())).is_equal("night")
	await _open_from(keeper().capture())


## Goes back to the newest save there is, as Continue does.
func go_back_to_the_newest() -> void:
	await _open_from(SaveGame.read(VoyageSlots.newest_file(1)))


## Plays on, reading whatever is said, until [param done] or [param seconds] of
## play are up. Returns whether it was done.
func play_until(done: Callable, seconds: float) -> bool:
	var talk: Conversation = Conversation.find(_world)
	for i: int in ceili(seconds * 60.0):
		if done.call():
			return true
		if i % 6 == 0 and talk.is_active():
			talk.press()
		await get_tree().physics_frame
	return false


func in_control() -> bool:
	return player().controls_enabled and not Conversation.find(_world).is_active()


func night() -> Night:
	return _world.get_node(^"Night") as Night


## Stands the player on the ground at [param at].
func stand_at(at: Vector3) -> void:
	player().global_position = at + Vector3.UP * 0.2
	await _stand_on_the_ground()
	await ticks(12)


## Saves where the player stands and goes back: the same part, the same spot, Clem
## beside them and the controls back.
func saves_here(part: Night.Part) -> void:
	var at: Vector3 = player().global_position
	var clem: Vector3 = twin().global_position
	assert_int(night().part).is_equal(part)
	await save_the_night_and_return()
	assert_int(night().part).is_equal(part)
	assert_float(player().global_position.distance_to(at)).is_less(0.3)
	if clem.distance_to(at) < 10.0:
		assert_float(twin().global_position.distance_to(clem)).is_less(2.0)
	assert_bool(twin().is_present()).is_true()
	assert_bool(player().controls_enabled).is_true()
	assert_str(keeper().why_not()).is_empty()


## What the last save says of where in the night it was made.
func newest_mark() -> Dictionary:
	return Checkpoint.mark_of(SaveGame.read(VoyageSlots.newest_file(1)))


## Opens the night in the house at the start of [param beat].
func open_house(beat: StringName, carrying: Array[String] = [], hid_in: int = -1) -> void:
	await open_night([&"home_twins_asleep"], {"stage": "house", "beat": beat, "hid_in": hid_in},
			Vector3.ZERO, carrying)


func can_save() -> bool:
	return keeper().why_not().is_empty()


func asking() -> Interactable3D:
	return night().cottage.house_night.stage.asking


func house() -> Node3D:
	return _world.get_node(^"NellsCottage") as Node3D


func _open_from(data: Dictionary) -> void:
	assert_bool(VoyageSlots.keep(VoyageSlots.Kind.QUICK, data, SaveGame.NIGHT)).is_true()
	_leave()
	Game.new_game()
	assert_bool(Checkpoint.is_latest()).is_true()
	Checkpoint.continuing = true
	VoyageSlots.being_played = true
	await _open(Callable())
	await _settle()
