extends GameTestSuite
## Tests for the ship lost in the fog: what each part of the story allows, and
## that a voyage saved anywhere in it can be loaded and finished.

const SCENE: String = "res://scenes/prototype/ship/lost_ship.tscn"
## The story's own flags, in the order they come.
const STORY: Array[StringName] = [LostShip.ABOARD, &"ship_cabin_open", LostShip.KEY,
		&"ship_hatch_open", LostShip.LAID, LostShip.FURNACE, LostShip.SPENT, LostShip.FAMISHED,
		LostShip.FED, LostShip.SEEN, LostShip.ENOUGH, LostShip.LIT]


var _before: Dictionary


func before() -> void:
	_before = Game.dialogue.to_dict()


func after() -> void:
	Game.dialogue.restore(_before)


func before_test() -> void:
	_forget()


func after_test() -> void:
	LostShipKeeper.returning = {}
	_forget()


func test_each_part_of_the_story_allows_the_next_and_no_more() -> void:
	_reach(LostShip.KEY)
	var film: LostShip = await _aboard()

	# Before the furnace: no heat for the pan, the fog shut at the bow.
	assert_bool(film.hob.lit).is_false()
	assert_bool(film.furnace.enabled).is_true()
	assert_float(film.bow_fog.thickness).is_equal(1.0)
	assert_bool(film.relit.is_ready_to_light()).is_false()

	# Lit: it stays lit, and the stove is for cooking on. The fog's no thinner.
	_reach(LostShip.SPENT)
	assert_bool(film.hob.lit).is_true()
	assert_bool(film.furnace.enabled).is_false()
	assert_float(film.bow_fog.thickness).is_equal(1.0)
	assert_bool(film.relit.is_ready_to_light()).is_false()

	# Fed, he can hold it off; the lamp still waits until he believes he's enough.
	_reach(LostShip.FED)
	assert_float(film.bow_fog.thickness).is_equal(0.0)
	assert_bool(film.relit.is_ready_to_light()).is_false()
	_reach(LostShip.ENOUGH)
	assert_bool(film.relit.is_ready_to_light()).is_true()


func test_a_voyage_saved_partway_comes_back_as_it_was() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	var stood: Vector3 = Vector3(1.4, 1.05, 2.6)
	film.player.global_position = stood
	film.player.reset_motion()
	var saved: Dictionary = film.keeper.capture()
	assert_str(String(film.keeper.where())).is_equal(String(SaveGame.LOST_SHIP))
	film.get_parent().free()
	_forget()

	LostShipKeeper.returning = saved
	LostShipKeeper.prepare()
	film = await _aboard()

	assert_bool(Game.dialogue.is_set(LostShip.FAMISHED)).is_true()
	assert_bool(film.hob.lit).is_true()
	assert_vector(film.player.global_position).is_equal_approx(stood, Vector3.ONE * 0.4)
	for lock: Lock in film.locks:
		assert_bool(lock.is_open).is_equal(Game.dialogue.is_set(lock.opened_flag))
	# And it can still be finished.
	_reach(LostShip.ENOUGH)
	assert_bool(film.relit.is_ready_to_light()).is_true()


func test_a_voyage_saved_after_the_relighting_finds_her_alight() -> void:
	_reach(LostShip.LIT)
	var film: LostShip = await _aboard()

	assert_float(film.relit.spread).is_equal_approx(1.0, 0.01)
	assert_float(film.captain.frost).is_equal(0.0)


func _aboard() -> LostShip:
	var world: Node = (load(SCENE) as PackedScene).instantiate()
	add_child(world)
	auto_free(world)
	for i: int in 6:
		await get_tree().physics_frame
	return world.get_node(^"Director") as LostShip


# Sets every flag of the story up to and including [param last].
func _reach(last: StringName) -> void:
	for flag: StringName in STORY:
		if not Game.dialogue.is_set(flag):
			Game.dialogue.set_flag(flag)
		if flag == last:
			return


func _forget() -> void:
	Game.dialogue.reset()
