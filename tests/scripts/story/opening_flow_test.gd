extends GameTestSuite
## Tests for the opening's flow manager (#232): where a game boots to, the
## order the beats play in, that each beat's hooks are called, and that a beat
## that isn't built yet is skipped cleanly.

const STUB: GDScript = preload("res://tests/scripts/story/flow_stub.gd")

var _log: Array[String] = []
var _flow: OpeningFlow = null
var _previous_low: int


func before_test() -> void:
	_previous_low = Game.dialogue.value(LanternSpirit.LOW_FLAG)
	_log = []
	_flow = OpeningFlow.new()
	auto_free(_flow)
	_flow.auto_begin = false
	add_child(_flow)


func after_test() -> void:
	# The rescue dims the shared lantern. Later home scenes need their own starting state.
	Game.dialogue.set_flag(LanternSpirit.LOW_FLAG, _previous_low)
	if FileAccess.file_exists(SaveGame.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))


# --- Booting ---------------------------------------------------------------------------

func test_a_new_game_boots_into_the_opening_and_a_saved_voyage_to_the_nameboard() -> void:
	assert_int(OpeningFlow.route(false)).is_equal(OpeningFlow.Route.OPENING)
	assert_int(OpeningFlow.route(true)).is_equal(OpeningFlow.Route.NAMEBOARD)
	assert_str(OpeningFlow.scene_for(OpeningFlow.Route.OPENING)).is_equal(OpeningFlow.FLOW_SCENE)
	assert_str(OpeningFlow.scene_for(OpeningFlow.Route.NAMEBOARD)) \
			.is_equal(OpeningFlow.NAMEBOARD_SCENE)
	assert_bool(ResourceLoader.exists(OpeningFlow.FLOW_SCENE)).is_true()
	assert_bool(ResourceLoader.exists(OpeningFlow.NAMEBOARD_SCENE)).is_true()


func test_the_boot_scene_goes_to_the_opening_when_there_is_no_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	var went: Array[String] = []
	var boot: Boot = _boot(went)
	boot.go()
	assert_array(went).is_equal([OpeningFlow.FLOW_SCENE])


func test_the_boot_scene_goes_to_the_nameboard_when_a_voyage_is_saved() -> void:
	var file: FileAccess = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": SaveGame.VERSION}))
	file.close()
	var went: Array[String] = []
	var boot: Boot = _boot(went)
	boot.go()
	assert_array(went).is_equal([OpeningFlow.NAMEBOARD_SCENE])


func test_an_old_format_save_counts_as_no_save() -> void:
	var file: FileAccess = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": SaveGame.VERSION - 1}))
	file.close()
	assert_str(Boot.destination()).is_equal(OpeningFlow.FLOW_SCENE)


func test_the_boot_scene_is_bare() -> void:
	var boot: Boot = (load("res://scenes/boot.tscn") as PackedScene).instantiate() as Boot
	assert_object(boot).is_not_null()
	assert_int(boot.get_child_count()).is_equal(0)
	boot.free()



# --- The beats -------------------------------------------------------------------------

func test_the_beats_play_in_order() -> void:
	_flow.beats = [_beat(&"a"), _beat(&"b"), _beat(&"c")]
	_flow.begin()
	assert_bool(await wait_for_signal(_flow.finished)).is_true()
	assert_array(_flow.played).is_equal([&"a", &"b", &"c"])
	assert_array(_log).is_equal(["prepare a", "start a", "prepare b", "start b",
			"prepare c", "start c"])


func test_each_beat_is_prepared_before_it_is_in_the_tree_and_started_after() -> void:
	var seen: Dictionary[String, bool] = {}
	var beat: FlowBeat = _beat(&"a")
	beat.prepare = func(root: Node) -> void: seen["in_tree_at_prepare"] = root.is_inside_tree()
	beat.start = func(root: Node) -> void:
		seen["in_tree_at_start"] = root.is_inside_tree()
		root.emit_signal.call_deferred(&"done")
	_flow.beats = [beat]
	_flow.begin()
	await wait_for_signal(_flow.finished)
	assert_bool(seen["in_tree_at_prepare"]).is_false()
	assert_bool(seen["in_tree_at_start"]).is_true()


func test_a_beat_that_is_not_built_is_skipped_cleanly() -> void:
	var skipped_ids: Array[StringName] = []
	_flow.beat_skipped.connect(func(id: StringName) -> void: skipped_ids.append(id))
	_flow.beats = [_beat(&"a"), FlowBeat.make(&"sweep", ""), _beat(&"c")]
	_flow.begin()
	assert_bool(await wait_for_signal(_flow.finished)).is_true()
	assert_array(_flow.played).is_equal([&"a", &"c"])
	assert_array(_flow.skipped).is_equal([&"sweep"])
	assert_array(skipped_ids).is_equal([&"sweep"])


func test_the_last_beat_is_not_waited_on() -> void:
	var last: FlowBeat = _beat(&"last")
	last.waits = false
	last.start = func(_root: Node) -> void: _log.append("start last")
	_flow.beats = [last]
	_flow.begin()
	assert_bool(await wait_for_signal(_flow.finished)).is_true()
	assert_array(_log).contains(["start last"])


func test_the_default_beats_are_in_the_opening_order_all_built() -> void:
	var ids: Array[StringName] = []
	var built: Array[StringName] = []
	for beat: FlowBeat in OpeningFlow.default_beats():
		ids.append(beat.id)
		if beat.is_built():
			built.append(beat.id)
	assert_array(ids).is_equal([&"home_waters", &"sweep", &"grave", &"rescue"])
	# Every beat is built: home waters, the break, the Grave, then the ship finds you.
	assert_array(built).is_equal(ids)


func test_the_flow_scene_has_a_fade_for_the_hand_overs() -> void:
	var flow: OpeningFlow = (load(OpeningFlow.FLOW_SCENE) as PackedScene).instantiate() \
			as OpeningFlow
	assert_object(flow.fade).is_not_null()
	flow.free()


func test_the_flows_prepared_beats_hide_their_ending_labels() -> void:
	var beats: Array[FlowBeat] = OpeningFlow.default_beats()
	var waters: HomeWaters = beats[0].scene.instantiate() as HomeWaters
	auto_free(waters)
	var water_label: Control = waters.ending
	beats[0].prepare.call(waters)
	add_child(waters)
	assert_object(waters.ending).is_null()
	assert_bool(water_label.visible).is_false()
	var grave: IntoTheGrave = beats[2].scene.instantiate() as IntoTheGrave
	auto_free(grave)
	var label: Control = grave.ending
	beats[2].prepare.call(grave)
	add_child(grave)
	assert_object(grave.ending).is_null()
	assert_bool(label.visible).is_false()
	var sweep: TheBreak = beats[1].scene.instantiate() as TheBreak
	auto_free(sweep)
	var sweep_label: Control = sweep.ending
	beats[1].prepare.call(sweep)
	add_child(sweep)
	assert_object(sweep.ending).is_null()
	assert_bool(sweep.begin_on_start).is_false()
	assert_bool(sweep_label.visible).is_false()


func test_the_break_is_a_beat_between_the_buoy_and_the_grave() -> void:
	var beats: Array[FlowBeat] = OpeningFlow.default_beats()
	assert_str(String(beats[1].id)).is_equal("sweep")
	assert_bool(beats[1].is_built()).is_true()
	assert_str(String(beats[1].done_signal)).is_equal("finished")
	assert_bool(beats[1].leave_white).is_true()


func test_the_last_scene_stays_in_the_tree_when_the_flow_finishes() -> void:
	var last: FlowBeat = _beat(&"last")
	last.waits = false
	_flow.beats = [last]
	_flow.begin()
	await wait_for_signal(_flow.finished)
	assert_bool(_flow.scene.is_inside_tree()).is_true()
	assert_object(_flow.scene.get_parent()).is_same(_flow)


# A beat that logs its hooks and says it's done as soon as it's started.
func test_the_rescue_beat_plays_the_ship_finding_you_and_the_nameboard_stays_out() -> void:
	var rescue: FlowBeat = null
	for beat: FlowBeat in OpeningFlow.default_beats():
		if beat.id == &"rescue":
			rescue = beat
	assert_object(rescue).is_not_null()
	var sea: Node = rescue.scene.instantiate()
	rescue.prepare.call(sea)
	auto_free(sea)
	var runner: GdUnitSceneRunner = scene_runner(sea)
	await physics_ticks(runner, 3)
	var finds_you: ShipFindsYou = sea.get_node(^"ShipFindsYou") as ShipFindsYou
	assert_int(finds_you.beat).is_equal(ShipFindsYou.Beat.WAITING)
	rescue.start.call(sea)
	await physics_ticks(runner, 3)
	# The rescue is on: she surfaces, and the nameboard's opening isn't also driving.
	assert_int(finds_you.beat).is_equal(ShipFindsYou.Beat.SURFACE)
	assert_bool((sea.get_node(^"Opening") as Opening).is_playing).is_false()


func _beat(id: StringName) -> FlowBeat:
	var root: Node = Node.new()
	root.set_script(STUB)
	var packed: PackedScene = PackedScene.new()
	packed.pack(root)
	root.free()
	var beat: FlowBeat = FlowBeat.new()
	beat.id = id
	beat.scene = packed
	beat.done_signal = &"done"
	beat.prepare = func(_root: Node) -> void: _log.append("prepare %s" % id)
	beat.start = func(started: Node) -> void:
		_log.append("start %s" % id)
		started.emit_signal.call_deferred(&"done")
	return beat


func _boot(went: Array[String]) -> Boot:
	var boot: Boot = Boot.new()
	auto_free(boot)
	boot.go_on_start = false
	boot.changer = func(path: String) -> void: went.append(path)
	add_child(boot)
	return boot
