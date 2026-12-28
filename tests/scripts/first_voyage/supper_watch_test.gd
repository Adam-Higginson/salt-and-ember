extends GameTestSuite

const IslandRun = preload("res://scripts/first_voyage/island.gd")
const OakOpening = preload("res://scripts/first_voyage/supper_watch.gd")


func test_leaving_early_returns_control_at_the_oak_without_the_boat_errand() -> void:
	var island: PackedScene = load(OakOpening.HOME) as PackedScene
	assert_object(island).is_not_null()
	var run: OakOpening = auto_free(OakOpening.new())
	var runner: GdUnitSceneRunner = scene_runner(run)
	run.cards.skip()
	var opened: bool = await wait_for_signal(run.telescope_opened, 18.0)
	assert_bool(opened).is_true()
	if not opened:
		return
	var walk: IslandRun = run.voyage
	hold_islanders_still(walk.world)
	walk.book.prefix = "user://supper_watch_%d" % OS.get_process_id()
	assert_bool(run.glass.global_position.is_equal_approx(walk.hut.lookout_eye())).is_true()
	assert_bool(run.watch_state.found).is_false()
	assert_bool(walk.days.pages.written.has(DayPages.SUPPER)).is_false()
	run._lower()
	var talk: Conversation = run.departure.talk
	var started: bool = await wait_for_signal(talk.started, 6.0)
	assert_bool(started).is_true()
	if not started:
		return
	var chose: bool = false
	var called: bool = false
	for step: int in 270:
		if not talk.is_active():
			break
		chose = chose or talk.choices_waiting() > 0
		called = called or talk.shown_speaker() == &"nell"
		talk.press()
		await physics_ticks(runner, 2)
	assert_bool(talk.is_active()).is_false()
	assert_bool(chose).is_true()
	assert_bool(called).is_true()
	await physics_ticks(runner, 65)
	assert_bool(walk.player.controls_enabled).is_true()
	assert_bool(walk.player.camera_rig.camera.is_current()).is_true()
	assert_bool(walk.player.is_on_floor()).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.SUPPER)).is_true()
	var rail: Vector3 = walk.clem.global_position
	assert_bool(walk._load_checkpoint()).is_true()
	await physics_ticks(runner, 5)
	assert_bool(walk.clem.global_position.distance_to(rail) < 0.5).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.SUPPER)).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.OUTING)).is_false()
	assert_bool(walk.outing.active).is_false()
	assert_bool(walk.player.toolbar.has_tool(Grapple.TOOL.id)).is_false()
