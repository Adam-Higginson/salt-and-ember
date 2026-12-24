extends GameTestSuite
## Tests for the water between the Grave and the lost ship (#939): it can be skipped, it's
## kept as you come up and as you reach her, and either save can be carried on to the deck.

const SCENE: String = "res://scenes/prototype/ship/lost_ship.tscn"

var _flags: Dictionary


func before_test() -> void:
	_flags = Game.dialogue.to_dict()
	Game.dialogue.reset()


func after_test() -> void:
	Input.action_release(Conversation.SKIP_ACTION)
	Input.action_release(&"interact")
	Game.dialogue.restore(_flags)


func test_it_can_be_skipped_to_her_side_and_leaves_you_at_the_ladder() -> void:
	var film: LostShip = await _begin()
	var adrift: Adrift = film.adrift
	var berth: Vector3 = film.clinging_at.global_position
	assert_bool(Game.dialogue.is_set(LostShip.ADRIFT)).is_true()
	assert_str(str(film.keeper.capture()["doing"])).is_equal("Adrift")
	assert_bool(film.boat.global_position.distance_to(berth) > 20.0).is_true()

	await _stop_talking(film)
	await _until(func() -> bool: return adrift.is_kicking())
	# Nothing the player's body does by itself pulls you off the boat.
	assert_bool(film.player.is_physics_processing()).is_false()
	assert_bool(film.player.controls_enabled).is_false()
	assert_float(film.boat.global_basis.y.y).is_less(0.0)
	Input.action_press(Conversation.SKIP_ACTION)
	await _until(func() -> bool: return not adrift.is_kicking())
	# Still held, it doesn't skip what comes next as well.
	var talk: Conversation = Conversation.find(film)
	await _until(func() -> bool: return talk.is_active())
	await _ticks(90)
	assert_bool(talk.is_active() and not talk.is_skipping()).is_true()
	Input.action_release(Conversation.SKIP_ACTION)
	await _ticks(3)
	Input.action_press(Conversation.SKIP_ACTION)
	await _until(func() -> bool: return Game.dialogue.is_set(LostShip.FOUND))
	Input.action_release(Conversation.SKIP_ACTION)
	# Nothing of the lightning is left to come: the fog stays as the ship has it.
	var fog: float = film.sounds.storm.thickness
	await _ticks(200)
	assert_float(film.sounds.storm.thickness).is_equal_approx(fog, 0.001)

	assert_int(adrift.beat).is_equal(Adrift.Beat.FOUND)
	for part: Node3D in adrift.her:
		assert_bool(part.visible).override_failure_message("%s is still hidden" % part.name) \
				.is_true()
	assert_float(film.boat.global_position.distance_to(berth)).is_less(3.0)
	assert_float(film.player.global_position.distance_to(berth)).is_less(3.0)
	assert_bool(film.sounds.storm.holds_off).is_false()
	await _climbs(film)


func test_a_voyage_saved_at_her_side_goes_on_from_the_ladder() -> void:
	Game.dialogue.set_flag(LostShip.ADRIFT)
	Game.dialogue.set_flag(LostShip.FOUND)
	var film: LostShip = await _begin()
	assert_int(film.adrift.beat).is_equal(Adrift.Beat.WAITING)
	await _stop_talking(film)
	await _climbs(film)


func _climbs(film: LostShip) -> void:
	await _until(func() -> bool: return film.prompt.is_prompting)
	Input.action_press(&"interact")
	await _until(func() -> bool: return film.climb.is_climbing())
	Input.action_release(&"interact")
	assert_bool(film.climb.is_climbing()).is_true()


func _begin() -> LostShip:
	var world: Node = (load(SCENE) as PackedScene).instantiate()
	add_child(world)
	auto_free(world)
	await _ticks(6)
	return world.get_node(^"Director") as LostShip


func _stop_talking(film: LostShip) -> void:
	var talk: Conversation = Conversation.find(film)
	await _until(func() -> bool: return talk.is_active())
	talk.stop()


func _until(done: Callable, most: int = 900) -> void:
	for tick: int in most:
		if done.call():
			return
		await get_tree().physics_frame
	fail("It never happened")


func _ticks(count: int) -> void:
	for tick: int in count:
		await get_tree().physics_frame
