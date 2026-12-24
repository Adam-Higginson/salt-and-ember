extends GameTestSuite
## Tests for Crafts (#743): XP for each craft, levels from its table, paying
## for quality rather than repetition, and the save. The rules are tested on
## a craft made here; the game's own crafts are only checked for the
## invariant every voyage relies on.

var _crafts: Crafts
# Each xp_gained as [craft, amount], and each levelled_up as [craft, level].
var _gains: Array[Array] = []
var _levels: Array[Array] = []


func before_test() -> void:
	_crafts = Crafts.new([_craft(&"whittling"), _craft(&"knotting")])
	_gains = []
	_levels = []
	_crafts.xp_gained.connect(func(craft: StringName, amount: int, _where: Vector3) -> void:
		_gains.append([craft, amount]))
	_crafts.levelled_up.connect(func(craft: StringName, level: int) -> void:
		_levels.append([craft, level]))


func after_test() -> void:
	SaveGame.erase()


# A craft with a table and sources of its own, so no test copies the game's
# draft numbers.
func _craft(id: StringName) -> Craft:
	var craft: Craft = Craft.new()
	craft.id = id
	craft.display_name = String(id).capitalize()
	craft.thresholds = [10, 30]
	craft.sources = {&"small": 4, &"big": 10, &"huge": 40}
	craft.worst_share = 0.5
	craft.repeat_share = 0.5
	return craft


func test_every_craft_starts_at_level_one() -> void:
	for id: StringName in _crafts.ids():
		assert_int(_crafts.level(id)).is_equal(1)
		assert_int(_crafts.xp(id)).is_equal(0)
		assert_float(_crafts.progress(id)).is_equal(0.0)


func test_reaching_a_threshold_levels_up_once() -> void:
	var threshold: int = _crafts.craft(&"whittling").thresholds[0]
	_crafts.grant(&"whittling", &"small")
	assert_int(_crafts.level(&"whittling")).is_equal(1)
	_crafts.grant(&"whittling", &"big")
	assert_int(_crafts.xp(&"whittling")).is_greater_equal(threshold)
	assert_int(_crafts.level(&"whittling")).is_equal(2)
	assert_array(_levels).is_equal([[&"whittling", 2]])
	_crafts.grant(&"whittling", &"small", 1.0)
	assert_array(_levels).is_equal([[&"whittling", 2]])


func test_a_gain_past_two_thresholds_sends_each_level() -> void:
	_crafts.grant(&"whittling", &"huge")
	assert_int(_crafts.level(&"whittling")).is_equal(3)
	assert_array(_levels).is_equal([[&"whittling", 2], [&"whittling", 3]])


func test_crafts_level_up_on_their_own() -> void:
	_crafts.grant(&"whittling", &"huge")
	assert_int(_crafts.level(&"knotting")).is_equal(1)
	assert_int(_crafts.xp(&"knotting")).is_equal(0)


func test_progress_runs_from_one_level_to_the_next() -> void:
	_crafts.grant(&"whittling", &"small")
	var part: float = _crafts.progress(&"whittling")
	assert_float(part).is_greater(0.0)
	assert_float(part).is_less(1.0)
	_crafts.grant(&"whittling", &"big")
	assert_int(_crafts.level(&"whittling")).is_equal(2)
	assert_float(_crafts.progress(&"whittling")).is_less(part)


func test_a_craft_at_its_top_level_is_full() -> void:
	_crafts.grant(&"whittling", &"huge")
	_crafts.grant(&"whittling", &"huge")
	assert_int(_crafts.level(&"whittling")).is_equal(_crafts.craft(&"whittling").top_level())
	assert_float(_crafts.progress(&"whittling")).is_equal(1.0)


func test_repeating_a_source_pays_less_each_time() -> void:
	var first: int = _crafts.grant(&"whittling", &"big")
	var second: int = _crafts.grant(&"whittling", &"big")
	var third: int = _crafts.grant(&"whittling", &"big")
	assert_int(second).is_less(first)
	assert_int(third).is_less(second)
	# A different source still pays in full.
	assert_int(_crafts.grant(&"whittling", &"small")).is_equal(
			_crafts.craft(&"whittling").sources[&"small"])


func test_a_source_repeated_enough_pays_nothing_and_says_nothing() -> void:
	for i: int in 12:
		_crafts.grant(&"knotting", &"small")
	var heard: int = _gains.size()
	assert_int(_crafts.grant(&"knotting", &"small")).is_equal(0)
	assert_int(_gains.size()).is_equal(heard)


func test_better_work_pays_more() -> void:
	var other: Crafts = Crafts.new([_craft(&"whittling")])
	var poor: int = _crafts.grant(&"whittling", &"big", 0.0)
	var fine: int = other.grant(&"whittling", &"big", 1.0)
	var middling: int = Crafts.new([_craft(&"whittling")]).grant(&"whittling", &"big", 0.5)
	assert_int(poor).is_greater(0)
	assert_int(middling).is_greater(poor)
	assert_int(fine).is_greater(middling)


func test_more_stars_are_better_food() -> void:
	var fewest: float = Crafts.share_of_stars(ItemInstance.MIN_QUALITY)
	var most: float = Crafts.share_of_stars(ItemInstance.MAX_QUALITY)
	assert_float(fewest).is_equal(0.0)
	assert_float(most).is_equal(1.0)
	assert_float(Crafts.share_of_stars(ItemInstance.MIN_QUALITY + 1)).is_between(fewest, most)


func test_a_gain_says_how_much_and_where() -> void:
	var where: Array[Vector3] = []
	_crafts.xp_gained.connect(func(_craft_id: StringName, _amount: int, at: Vector3) -> void:
		where.append(at))
	var amount: int = _crafts.grant(&"knotting", &"big", 1.0, Vector3(1, 2, 3))
	assert_array(_gains).is_equal([[&"knotting", amount]])
	assert_array(where).is_equal([Vector3(1, 2, 3)])


func test_saving_and_loading_keeps_xp_and_repeats() -> void:
	_crafts.grant(&"whittling", &"big")
	_crafts.grant(&"knotting", &"small")
	var saved: Dictionary = _crafts.to_dict()
	var loaded: Crafts = Crafts.new([_craft(&"whittling"), _craft(&"knotting")])
	SaveGame.write(SaveGame.capture(null, 1.0, null, PlayerLook.Body.BOY, null, null, _crafts))
	SaveGame.restore(SaveGame.read(), null, null, null, null, null, loaded)
	assert_dict(loaded.to_dict()).is_equal(saved)
	assert_int(loaded.level(&"whittling")).is_equal(_crafts.level(&"whittling"))
	# The repeats came back too: a second big job still pays less.
	var other_first: int = Crafts.new([_craft(&"whittling")]).grant(&"whittling", &"big")
	assert_int(loaded.grant(&"whittling", &"big")).is_less(other_first)


func test_loading_replays_no_level_up() -> void:
	_crafts.grant(&"whittling", &"huge")
	var saved: Dictionary = _crafts.to_dict()
	var restored: Array[bool] = []
	_crafts.restored.connect(func() -> void: restored.append(true))
	_levels.clear()
	_gains.clear()
	_crafts.restore(saved)
	assert_array(_levels).is_empty()
	assert_array(_gains).is_empty()
	assert_array(restored).has_size(1)
	assert_int(_crafts.level(&"whittling")).is_equal(3)


func test_a_save_without_crafts_starts_every_craft_at_level_one() -> void:
	_crafts.grant(&"whittling", &"huge")
	SaveGame.write({"version": SaveGame.VERSION, "flags": {"home_clean_kitchen": 1}})
	SaveGame.restore(SaveGame.read(), null, null, null, null, null, _crafts)
	for id: StringName in _crafts.ids():
		assert_int(_crafts.level(id)).is_equal(1)
		assert_int(_crafts.times_paid(id, &"big")).is_equal(0)


func test_a_new_game_puts_the_crafts_back() -> void:
	var source: StringName = Game.crafts.craft(Crafts.COMBAT).home_path[0]
	Game.crafts.grant(Crafts.COMBAT, source)
	Game.new_game()
	for id: StringName in Game.crafts.ids():
		assert_int(Game.crafts.xp(id)).is_equal(0)
		assert_int(Game.crafts.level(id)).is_equal(1)


# --- The game's own crafts ----------------------------------------------------

func test_the_game_has_cleaning_combat_and_cooking() -> void:
	var game: Crafts = Crafts.new()
	assert_array(game.ids()).contains_exactly([Crafts.CLEANING, Crafts.COMBAT, Crafts.COOKING])
	for id: StringName in game.ids():
		var craft: Craft = game.craft(id)
		assert_str(craft.display_name).is_not_empty()
		for i: int in range(1, craft.thresholds.size()):
			assert_int(craft.thresholds[i]).is_greater(craft.thresholds[i - 1])


func test_the_work_home_offers_first_reaches_level_two_in_every_craft() -> void:
	# Done as poorly as the game allows: every repeat pays less, so each
	# source counts once, at the worst quality.
	var game: Crafts = Crafts.new()
	for id: StringName in game.ids():
		var craft: Craft = game.craft(id)
		assert_array(craft.home_path).is_not_empty()
		for source: StringName in craft.home_path:
			assert_bool(craft.sources.has(source)).override_failure_message(
					"%s's home path names %s, which it doesn't pay for" % [id, source]).is_true()
			game.grant(id, source, 0.0)
		assert_int(game.level(id)).override_failure_message(
				"The home island leaves %s at level %d" % [id, game.level(id)]).is_greater_equal(2)


func test_the_home_islands_xp_comes_from_the_work_the_game_pays_for() -> void:
	# The sources the opening's scripts pay in are the ones the data knows,
	# and the required ones are on the home path.
	var game: Crafts = Crafts.new()
	var cleaning: Craft = game.craft(Crafts.CLEANING)
	var cottage: GDScript = load("res://scripts/intro/cottage_cleaning.gd") as GDScript
	var surfaces: Dictionary = cottage.get_script_constant_map()
	for group: String in ["WINDOWS", "FLOORS"]:
		var ids: Dictionary = surfaces[group]
		for id: Variant in ids:
			assert_bool(cleaning.sources.has(StringName(str(id)))).is_true()
	assert_bool(cleaning.sources.has(StringName(str(surfaces["BUCKET"])))).is_true()
	var ambush: GDScript = load("res://scripts/intro/woodland_ambush.gd") as GDScript
	var stump: StringName = ambush.get_script_constant_map()["XP_SOURCE"]
	assert_bool(game.craft(Crafts.COMBAT).home_path.has(stump)).is_true()
	var supper: GDScript = load("res://scripts/intro/family_supper.gd") as GDScript
	var meal: Dictionary = supper.get_script_constant_map()
	for key: String in ["FILLET_XP", "STEW_XP"]:
		var source: StringName = meal[key]
		assert_bool(game.craft(Crafts.COOKING).home_path.has(source)).is_true()
	for first: StringName in [&"home_clean_kitchen", &"home_clean_door"]:
		assert_bool(cleaning.home_path.has(first)).is_true()
