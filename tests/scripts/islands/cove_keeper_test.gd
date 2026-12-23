extends GameTestSuite
## Saving on the cove's shore (#903): only ashore and out of a fight, and going back
## puts you on the same spot with what you carried.

const COVE: String = "res://scenes/prototype/islands/cove.tscn"
const TOMATO: Item = preload("res://data/items/tomato.tres")


func before_test() -> void:
	Game.new_game()


func after_test() -> void:
	CoveKeeper.returning = {}
	HomeKeeper.rested = false
	Game.new_game()


func test_ashore_you_can_save_and_come_back_to_the_spot() -> void:
	var runner: GdUnitSceneRunner = scene_runner(COVE)
	await physics_ticks(runner, 30)
	var player: Player3D = runner.find_child("Player") as Player3D
	var keeper: CoveKeeper = CoveKeeper.find(get_tree())
	assert_object(keeper).is_not_null()
	# Aboard, there's only the bunk.
	assert_str(keeper.why_not()).is_not_empty()

	Island.stand_at(player, runner.find_child("StepOut") as Node3D)
	player.toolbar.add(ItemInstance.new(TOMATO))
	duellist_of(player).hearts.hurt(5)
	await physics_ticks(runner, 40)
	assert_str(keeper.why_not()).is_empty()
	var spot: Vector3 = player.global_position
	# As it comes back from the file.
	var save: Dictionary = JSON.parse_string(JSON.stringify(keeper.capture()))

	# Beside a crab that has seen you, you can't.
	var crab: Crab = runner.find_child("NearCrab") as Crab
	player.global_position = crab.global_position + Vector3(-2.2, 0.1, 0)
	await physics_ticks(runner, 10)
	assert_bool(crab.is_fighting()).is_true()
	assert_str(String(duellist_of(player).foe())).is_equal("crab")
	assert_str(keeper.why_not()).is_not_empty()

	# A beaten crab stays beaten, or its meat could be had again and again.
	duellist_of(player).hearts.refill()
	for tick: int in 900:
		if crab.cycle.is_open():
			break
		await physics_ticks(runner, 1)
	assert_bool(crab.take_strike(Vector3.ZERO, 1000)).is_true()
	await physics_ticks(runner, 5)
	assert_bool(crab.is_dead()).is_true()
	var kept: Dictionary = save["here"]
	var after: Dictionary = keeper.capture()["here"]
	kept["beaten"] = after["beaten"]

	CoveKeeper.returning = save
	HomeKeeper.rested = true
	var again: GdUnitSceneRunner = scene_runner(COVE)
	await physics_ticks(again, CoveKeeper.SETTLE_TICKS + 8)
	var back: Player3D = again.find_child("Player") as Player3D
	assert_float(back.global_position.distance_to(spot)).is_less(0.3)
	assert_bool(back.controls_enabled).is_true()
	assert_bool(back.toolbar.has_item(TOMATO.id)).is_true()
	assert_int(duellist_of(back).hearts.halves).is_equal(duellist_of(back).hearts.max_halves)
	assert_object(again.find_child("NearCrab")).is_null()
	assert_object(again.find_child("FarCrab")).is_not_null()
	assert_dict(CoveKeeper.returning).is_empty()
	assert_bool(HomeKeeper.rested).is_false()


func test_a_cove_save_opens_the_cove_itself() -> void:
	Game.dialogue.set_flag(&"cove_arrived")
	var save: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue)
	Game.new_game()
	var beat: FlowBeat = OpeningFlow.cove_beat(save)
	assert_str(beat.scene.resource_path).is_equal(Opening.ISLAND_SCENE)
	beat.prepare.call(null)
	# Before the scene is ready, so its props see the story.
	assert_bool(Game.dialogue.is_set(&"cove_arrived")).is_true()
	assert_dict(CoveKeeper.returning).is_equal(save)
