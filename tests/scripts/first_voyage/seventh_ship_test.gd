extends GameTestSuite

const SummitRun = preload("res://scripts/first_voyage/seventh_ship.gd")
const BeaconMatch = preload("res://scripts/first_voyage/beacon_match.gd")


func test_skipping_the_cards_leaves_the_glass_free_without_starting_the_errand() -> void:
	# Pin the island while the fixed-step runner races the background loader.
	var island: PackedScene = load(SummitRun.HOME) as PackedScene
	assert_object(island).is_not_null()
	var run: SummitRun = auto_free(SummitRun.new())
	var runner: GdUnitSceneRunner = scene_runner(run)
	assert_bool(run.looking).is_false()
	await _check_the_film_waits_for_the_island(run)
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
	assert_bool(world.can_process()).is_true()
	assert_bool(run.voyage.can_process()).is_true()
	assert_bool(get_tree().root.disable_3d).is_false()
	assert_bool(run.glass.is_current()).is_true()
	var brig: FarShip = world.get_node("FarWorld/Ships/ShipLeft") as FarShip
	assert_bool(run.glass.is_position_in_frustum(brig.global_position)).is_true()
	var before: float = run.glass.rotation.y
	Input.action_press(&"camera_right")
	await physics_ticks(runner, 6)
	Input.action_release(&"camera_right")
	assert_float(run.glass.rotation.y).is_less(before)
	# Lowering early must work without a sighting, and the clock belongs to the player.
	assert_bool(run.watch_state.found).is_false()
	assert_bool(run.voyage.days.clock.is_paused()).is_true()
	assert_bool(run.voyage.player.controls_enabled).is_false()
	run.voyage.book.prefix = "user://summit_departure_%d" % OS.get_process_id()
	run._lower()
	var talk: Conversation = run.departure.talk
	var started: bool = await wait_for_signal(talk.started, 6.0)
	assert_bool(started).is_true()
	if not started:
		return
	var chose: bool = false
	for step: int in 32:
		if not talk.is_active():
			break
		chose = chose or talk.choices_waiting() > 0
		talk.press()
		await physics_ticks(runner, 2)
	assert_bool(chose).is_true()
	assert_bool(talk.is_active()).is_false()
	for tick: int in 240:
		if run.voyage.player.controls_enabled:
			break
		await physics_ticks(runner, 1)
	assert_bool(run.voyage.player.controls_enabled).is_true()
	assert_bool(run.voyage.player.camera_rig.camera.is_current()).is_true()
	assert_bool(run.voyage.days.clock.is_paused()).is_true()
	assert_bool(run.voyage.days.pages.written.has(DayPages.OUTING)).is_true()
	assert_bool(run.voyage.player.toolbar.has_tool(Grapple.TOOL.id)).is_false()
	# A player diving straight down to the bay never visited the hut.
	assert_bool(run.voyage.outing.guiding).is_true()
	run.voyage._place(DayRowing.WEST_PIER)
	await physics_ticks(runner, 4)
	assert_bool(run.voyage.outing.guiding).is_false()
	assert_bool(run.voyage.days.pages.written.has(DayPages.HIDEOUT)).is_false()
	assert_bool(run.voyage._load_checkpoint()).is_true()
	assert_bool(run.voyage.outing.guiding).is_false()
	assert_bool(run.voyage.outing.visited_hut).is_false()
	run.voyage.days.clock.wait_until(VoyageClock.MORNING)
	assert_bool(run.voyage.days.clock.is_paused()).is_false()
	assert_bool(run.voyage.hull.is_discovered()).is_false()
	assert_bool(Game.quests.is_started(&"home_errand")).is_false()
	assert_bool(Game.dialogue.is_set(&"find_twins_flag")).is_false()


# Nothing may hold the film up once it has begun (#1216): the island is finished, and rests
# until the last picture needs it.
func _check_the_film_waits_for_the_island(run: SummitRun) -> void:
	assert_bool(run.cards.can_skip()).is_false()
	for frame: int in 3000:
		if run.cards.part != &"":
			break
		await get_tree().process_frame
	assert_str(String(run.cards.part)).is_equal("credit")
	assert_object(run.departure.get_parent()).is_not_null()
	assert_bool(run.voyage.world.can_process()).is_false()
	assert_bool(run.voyage.can_process()).is_false()
	assert_bool(get_tree().root.disable_3d).is_true()
	# However long a pause, it never goes back to the loading screen.
	run.cards.by_the_clock = false
	run.cards.advance(Overture.LONG_PAUSE + 1.0)
	assert_bool(run.cards.is_held).is_false()
	run.cards._show_part(&"legend")
	await get_tree().process_frame
	assert_bool(get_tree().root.disable_3d).is_true()
	run.cards._play_from(BeaconMatch.WAKE)
	for frame: int in 3:
		await get_tree().process_frame
	assert_bool(run.cards.can_skip()).is_true()
	assert_bool(run.voyage.world.can_process()).is_true()
	assert_bool(get_tree().root.disable_3d).is_false()
