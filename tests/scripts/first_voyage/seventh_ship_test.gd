extends GameTestSuite

const SummitRun = preload("res://scripts/first_voyage/seventh_ship.gd")


func test_skipping_the_cards_leaves_the_glass_free_without_starting_the_errand() -> void:
	# Pin the island while the fixed-step runner races the background loader.
	var island: PackedScene = load(SummitRun.HOME) as PackedScene
	assert_object(island).is_not_null()
	var run: SummitRun = auto_free(SummitRun.new())
	var runner: GdUnitSceneRunner = scene_runner(run)
	assert_bool(run.looking).is_false()
	run.cards.skip()
	var opened: bool = await wait_for_signal(run.telescope_opened, 18.0)
	assert_bool(opened).is_true()
	if not opened:
		return
	var world: ReefWaters = null
	for child: Node in run.get_children():
		if child is ReefWaters:
			world = child as ReefWaters
			break
	hold_islanders_still(world)
	assert_bool(run.glass.is_current()).is_true()
	var brig: FarShip = world.get_node("FarWorld/Ships/ShipLeft") as FarShip
	assert_bool(run.glass.is_position_in_frustum(brig.global_position)).is_true()
	var before: float = run.glass.rotation.y
	Input.action_press(&"camera_right")
	await physics_ticks(runner, 6)
	Input.action_release(&"camera_right")
	assert_float(run.glass.rotation.y).is_less(before)
	assert_bool(Game.quests.is_started(&"home_errand")).is_false()
	assert_bool(Game.dialogue.is_set(&"find_twins_flag")).is_false()
