extends GameTestSuite
## Tests for the opening's flow manager (#232): where a game boots to, the
## order the beats play in, that each beat's hooks are called, and that a beat
## that isn't built yet is skipped cleanly.

const STUB: GDScript = preload("res://tests/scripts/story/flow_stub.gd")
const Ambush = preload("res://scripts/intro/woodland_ambush.gd")

var _log: Array[String] = []
var _flow: OpeningFlow = null
var _previous_low: int
var _look: PlayerLook.Body
var _flags: Dictionary
var _pockets: Dictionary


func before_test() -> void:
	_look = Game.look
	_flags = Game.dialogue.to_dict()
	_pockets = Game.pockets.to_dict()
	_previous_low = Game.dialogue.value(LanternSpirit.LOW_FLAG)
	_log = []
	_flow = OpeningFlow.new()
	auto_free(_flow)
	_flow.auto_begin = false
	add_child(_flow)


func after_test() -> void:
	BuildWatch.always = false
	FrameSettle.most_seconds = 0.0
	get_tree().paused = false
	Game.set_look(_look)
	Game.dialogue.restore(_flags)
	Game.pockets.restore(_pockets)
	# The rescue dims the shared lantern. Later home scenes need their own starting state.
	Game.dialogue.set_flag(LanternSpirit.LOW_FLAG, _previous_low)
	use_test_saves()
	erase_test_save()


# --- Booting ---------------------------------------------------------------------------

func test_continue_enters_the_ship_after_its_old_menu() -> void:
	var resume: FlowBeat = OpeningFlow.continue_beat()
	var ship: Node = resume.scene.instantiate()
	auto_free(ship)
	resume.prepare.call(ship)
	assert_str(String((ship.get_node(^"Opening") as Opening).start_section)).is_equal("carry_on")
	assert_bool(resume.waits).is_false()


func test_the_boot_scene_goes_to_the_opening_when_there_is_no_save() -> void:
	var went: Array[String] = []
	var boot: Boot = _boot(went)
	boot.go()
	assert_array(went).is_equal([OpeningFlow.FLOW_SCENE])


func test_the_boot_scene_still_offers_the_island_opening_when_a_voyage_is_saved() -> void:
	var file: FileAccess = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": SaveGame.VERSION}))
	file.close()
	var went: Array[String] = []
	var boot: Boot = _boot(went)
	boot.go()
	assert_array(went).is_equal([OpeningFlow.FLOW_SCENE])
	assert_bool(Boot.has_saved_voyage()).is_true()


func test_an_old_format_save_counts_as_no_save() -> void:
	var file: FileAccess = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": SaveGame.VERSION - 1}))
	file.close()
	assert_bool(Boot.has_saved_voyage()).is_false()


func test_title_starts_first_voyage_and_continues_in_the_same_slot() -> void:
	const Watch = preload("res://scripts/first_voyage/lantern_watch.gd")
	erase_test_save()
	Game.new_game()
	var title: HomeTitle = await _open_the_title()
	(title.voyage_menu.find_child("NewGame", true, false) as Button).pressed.emit()
	await wait_for_signal(title.choice.visibility_changed, 8.0)
	title.choice.choose(PlayerLook.Body.GIRL)
	await _until(func() -> bool: return _flow.current == &"first_voyage")
	var film := _flow.scene as Watch
	assert_object(film).is_not_null()
	if film == null:
		return
	assert_str(String(SaveGame.where_of(SaveGame.read()))).is_equal(String(SaveGame.FIRST_VOYAGE))
	assert_bool(film.resume_walk).is_false()
	# It has a loading screen of its own, so the flow's is out of its way.
	assert_object(_flow._loading).is_null()
	film.cards.skip()
	await _until(func() -> bool: return film.looking)
	var run := film.voyage as Watch.Morning
	hold_islanders_still(run.world)
	film._lower()
	await _until(func() -> bool: return run.shoal.glass.current)
	assert_bool(film._lens.visible).is_false()
	assert_bool(run.shoal.lantern.visible).is_true()
	assert_bool(run.shoal.lantern.freeze).is_false()
	# Even skipping the breaker and the balcony leaves the same physical
	# lantern to collect. The repair lesson belongs to inspecting the hull.
	var skip := InputEventAction.new()
	skip.action = &"skip_cutscene"
	skip.pressed = true
	film._input(skip)
	await _until(func() -> bool:
		if film.departure.talk.choices_waiting() > 0:
			film.departure.talk.press()
		elif film.departure.talk.is_cutscene():
			film.departure.talk.skip()
		return run._ready_to_play)
	assert_bool(run._ready_to_play).is_true()
	assert_bool(run.days.pages.written.has(DayPages.ROCKS)).is_true()
	assert_bool(run.days.pages.written.has(DayPages.CHART)).is_false()
	assert_bool(run.days.pages.written.has(DayPages.REPAIRS)).is_false()
	assert_int(run.stage).is_equal(run.Stage.BEACH)
	assert_bool(run.shoal.lantern.freeze).is_true()
	assert_bool(run.shoal.lantern.visible).is_true()
	assert_bool(run.player.camera_rig.camera.current).is_true()
	# Wait for the player to set off. Saving on the stair keeps the lead.
	assert_bool(run.clem.is_visible_in_tree()).is_true()
	assert_bool(run._walker.is_walking).is_false()
	var den := run.world.get_node(^"TwinsDen") as Node3D
	run._place(den.to_global(run.Hut.Den.Nest.ARRIVE))
	for tick: int in 6:
		await get_tree().physics_frame
	assert_bool(run._walker.is_leading).is_true()
	var slot: int = VoyageSlots.current
	var pause := run._hud.pause_screen()
	assert_bool(pause._keeper.save(VoyageSlots.Kind.MANUAL, 1)).is_true()
	var saved := SaveGame.read()
	var stamped: bool = saved.get("island") == 1
	assert_bool(stamped).is_true()
	assert_int(SaveGame.look_of(saved)).is_equal(PlayerLook.Body.GIRL)
	var changed: Array[String] = []
	pause.changer = func(path: String) -> void: changed.append(path)
	pause._leaving_to_title = true
	pause._leave()
	assert_array(changed).contains_exactly([OpeningFlow.FLOW_SCENE])
	_flow.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_flow = OpeningFlow.new()
	auto_free(_flow)
	_flow.auto_begin = false
	add_child(_flow)
	title = await _open_the_title()
	BuildWatch.always = true
	(title.voyage_menu.find_child("Continue", true, false) as Button).pressed.emit()
	await _until(func() -> bool: return _flow.current == &"first_voyage")
	film = _flow.scene as Watch
	assert_object(film).is_not_null()
	if film == null:
		return
	await _until(func() -> bool: return film.voyage._ready_to_play)
	BuildWatch.always = false
	assert_bool(get_tree().root.disable_3d).is_false()
	assert_bool(get_tree().root.gui_disable_input).is_false()
	run = film.voyage as Watch.Morning
	hold_islanders_still(run.world)
	assert_bool(film.resume_walk).is_true()
	assert_bool(film.looking).is_false()
	assert_bool(run.days.pages.written.has(DayPages.ROCKS)).is_true()
	assert_bool(run.hung).is_true()
	assert_bool(run.shoal.lantern.visible).is_true()
	assert_int(run.stage).is_equal(run.Stage.BEACH)
	assert_bool(run.player.controls_enabled).is_true()
	assert_int(VoyageSlots.current).is_equal(slot)
	assert_int(Game.look).is_equal(PlayerLook.Body.GIRL)
	assert_float((run.world.get_node(^"SoundBed") as SoundBed).hush).is_zero()
	assert_bool(run._walker.is_leading).is_true()
	# Stop at the crossing, then ask for the bridge instead of jumping.
	run._walker.stop()
	run._leg = run.Leg.WOOD
	run._stop = 1
	run._rejoin(run._outbound[run._bank_end])
	run._place(run._outbound[run._bank_end - 1])
	run._lead_down(0.0)
	assert_bool(run._can_pass()).is_true()
	assert_bool(run.clem in run.player.get_collision_exceptions()).is_false()
	run._use()
	assert_bool(run.clem in run.player.get_collision_exceptions()).is_true()
	assert_bool(run._walker.is_walking).is_true()
	# Skipping the stream must still let the player discover the leak.
	run._place(DayRowing.WEST_PIER)
	for tick: int in 6:
		await get_tree().physics_frame
	assert_bool(run._within_den(run.player.global_position)).is_false()
	await _until(func() -> bool: return run._inspection != null)
	assert_bool(run._inspection.words.is_cutscene()).is_true()
	assert_bool(run.hull.is_discovered()).is_false()
	assert_bool(run.player.controls_enabled).is_false()
	await _until(func() -> bool:
		if run._inspection != null:
			var film_words := run._inspection.words
			if film_words.choices_waiting() > 0:
				film_words.press()
			else:
				film_words.skip()
		return run.hull.is_discovered())
	assert_bool(run.player.controls_enabled).is_true()
	assert_bool(run.player.camera_rig.camera.current).is_true()
	assert_bool(run.clem.visible and run.player.visible).is_true()
	assert_bool(run.days.pages.written.has(DayPages.REPAIRS)).is_true()
	# Even skipping the film identifies every fault. No further inspection
	# should be needed to fit parts brought back to the jetty.
	assert_object(run.notes.checklist).is_not_null()
	for fault: int in run.hull.repairs.PARTS.size():
		assert_bool((run.hull.repairs.seen & (1 << fault)) != 0).is_true()
	var pier := run.clem.global_position
	assert_float(pier.distance_to(run.player.global_position)).is_less(3.0)
	# The first interaction belongs to the twin the player is facing.
	var to_clem := (pier - run.player.global_position).slide(Vector3.UP).normalized()
	assert_float(run.player.facing.dot(to_clem)).is_greater(.95)
	assert_bool(run._beside_clem()).is_true()
	run._place(run._outbound[0])
	for tick: int in 24:
		await get_tree().physics_frame
	assert_bool(run._walker.is_walking).is_false()
	assert_float(run.clem.global_position.distance_to(pier)).is_less(0.2)
	_flow.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func test_legacy_new_game_takes_an_empty_slot_and_reaches_the_island_film() -> void:
	_flow.legacy_opening = true
	var old: Dictionary = SaveGame.capture(null, 0.5, null, PlayerLook.Body.GIRL)
	assert_bool(SaveGame.write(old)).is_true()
	# Left by whoever played before in this sitting (#997).
	ControlLessons.showings[ControlLessons.Lesson.MAP] = ControlLessons.MOST_SHOWINGS
	Ambush.losses = 2
	var title: HomeTitle = await _open_the_title()
	assert_dict(ControlLessons.showings).is_empty()
	assert_int(Ambush.losses).is_equal(0)
	assert_bool(title.voyage_menu.has_save).is_true()
	var light: EveningLight = _flow.scene.get_node(^"EveningLight") as EveningLight
	assert_int(light.target).is_equal(EveningLight.LAST_LIGHT)
	(title.voyage_menu.find_child("NewGame", true, false) as Button).pressed.emit()
	await wait_for_signal(title.choice.visibility_changed, 8.0)
	assert_bool(title.choice.is_open()).is_true()
	# Nothing is kept until there is somebody to keep it for.
	assert_int(VoyageSlots.first_empty()).is_equal(2)
	title.choice.choose(PlayerLook.Body.BOY)
	await _until(func() -> bool: return _flow.overture != null)
	_flow.overture.by_the_clock = false
	assert_int(VoyageSlots.current).is_equal(2)
	assert_str(String(_flow.overture.part)).is_equal("credit")
	# The island is made behind the legend, and waits for it to end.
	await _until(func() -> bool: return _flow.current == &"home_waters")
	var home: HomeWaters = _flow.scene as HomeWaters
	assert_str(String(_flow.overture.part)).is_equal("legend")
	assert_float((home.get_node(^"SoundBed") as SoundBed).hush).is_equal(1.0)
	# A key pressed at the pictures is no answer to the title hidden behind them.
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_G
	key.pressed = true
	get_viewport().push_input(key)
	assert_int(home.title.phase).is_equal(HomeTitle.Phase.HELD)
	assert_bool(home.walk.conversation.is_active()).is_false()
	# Ready in time, so the loading painting mustn't show once the pictures go.
	await _until(func() -> bool: return not _flow._loading.visible)
	_flow.overture.skip()
	assert_bool(_flow._loading.visible).is_false()
	assert_bool(await wait_for_signal(home.title.started, 10.0)).is_true()
	assert_object(_flow.overture).is_null()
	assert_bool(home.walk.conversation.is_active()).is_true()
	# The film goes on from after what's been seen.
	assert_str(String(home.walk.conversation.section())).is_equal("island_wide")
	assert_bool(Game.dialogue.is_set(&"home_beacon_lit")).is_true()
	await get_tree().process_frame
	await get_tree().process_frame
	light = home.get_node(^"EveningLight") as EveningLight
	assert_int(light.target).is_equal(light.dusk_step())
	# The sea comes back, though the legend that hushed it has gone.
	var bed: SoundBed = home.get_node(^"SoundBed") as SoundBed
	await _until(func() -> bool: return bed.hush == 0.0)
	assert_int(VoyageSlots.summary(1).look).is_equal(PlayerLook.Body.GIRL)
	assert_str(String(VoyageSlots.summary(2).where)).is_equal("home")
	assert_int(VoyageSlots.summary(2).look).is_equal(PlayerLook.Body.BOY)
	home.walk.conversation.stop()


func test_continue_from_the_title_restores_the_saved_look() -> void:
	var old: Dictionary = SaveGame.capture(null, 0.5, null, PlayerLook.Body.GIRL)
	assert_bool(SaveGame.write(old)).is_true()
	Game.set_look(PlayerLook.Body.BOY)
	var title: HomeTitle = await _open_the_title()
	var resume: Button = title.voyage_menu.find_child("Continue", true, false) as Button
	assert_bool(resume.has_focus()).is_true()
	resume.pressed.emit()
	await _until(func() -> bool: return _flow.is_finished)
	assert_array(_flow.played).is_equal([&"title", &"continue"])
	var opening: Opening = _flow.scene.get_node(^"Opening") as Opening
	opening.title_seconds = 0.01
	assert_bool(await wait_for_signal(opening.finished, 12.0)).is_true()
	assert_int(Game.look).is_equal(PlayerLook.Body.GIRL)


func test_a_voyage_only_just_named_continues_from_the_first_film() -> void:
	VoyageSlots.use(3)
	Game.set_look(PlayerLook.Body.GIRL)
	Game.set_hero_name("Ola")
	VoyageSlots.begin(3)
	Game.new_game()
	Game.set_look(PlayerLook.Body.BOY)
	VoyageSlots.use(1)
	var title: HomeTitle = await _open_the_title()
	await _until(func() -> bool: return _flow._rest_read)
	# Still being read as it's answered: it must be taken in, or it's held for good.
	var art: SceneArt = SceneArt.new()
	art.start(["res://tests/fixtures/box_model.tscn"])
	_flow._art = art
	(title.voyage_menu.find_child("Continue", true, false) as Button).pressed.emit()
	await _until(func() -> bool: return _flow.current == &"home_waters")
	assert_float(art.progress()).is_equal(1.0)
	assert_array(_flow.played).is_equal([&"title", &"home_waters"])
	assert_int(VoyageSlots.current).is_equal(3)
	assert_str(Game.hero_name).is_equal("Ola")
	assert_int(Game.look).is_equal(PlayerLook.Body.GIRL)
	var home: HomeWaters = _flow.scene as HomeWaters
	await _until(func() -> bool: return home.walk.conversation.is_active())
	assert_bool(home.walk.conversation.is_active()).is_true()
	assert_bool(home.title.choice.is_open()).is_false()
	home.walk.conversation.stop()
	Game.set_hero_name("")


func test_leaving_during_the_overture_lets_the_next_place_be_seen() -> void:
	var place: Node = auto_free(Node3D.new())
	BuildWatch.always = true
	_flow._behind = BuildWatch.new(get_tree().root, func(_share: float, _delta: float) -> void: pass)
	_flow._behind.watch(place)
	BuildWatch.always = false
	_flow._behind.built()
	assert_bool(get_tree().root.disable_3d).is_true()
	remove_child(_flow)
	assert_bool(get_tree().root.disable_3d).is_false()
	assert_bool(get_tree().root.gui_disable_input).is_false()
	add_child(_flow)


func test_the_sea_comes_back_though_the_legend_had_no_sounds_to_bring_back() -> void:
	var place: Node = auto_free(Node3D.new())
	var bed: SoundBed = SoundBed.new()
	bed.name = "SoundBed"
	place.add_child(bed)
	bed.hush = 1.0
	add_child(place)
	_flow._bring_the_sea_back(place)
	await _until(func() -> bool: return bed.hush == 0.0)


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


func test_the_art_read_ahead_is_held_until_the_scene_has_it_and_then_let_go() -> void:
	_flow._panel = auto_free(VoyageLoading.new())
	add_child(_flow._panel)
	ThirdPartyModel.reads_at_once = false
	await _flow._read_art(load("res://tests/fixtures/art_outer.tscn") as PackedScene)
	ThirdPartyModel.reads_at_once = true
	assert_object(_flow._art).is_not_null()
	assert_bool(_flow._art.is_done()).is_true()
	_flow._panel = null
	_flow.beats = [_beat(&"a")]
	_flow.begin()
	assert_bool(await wait_for_signal(_flow.finished)).is_true()
	assert_object(_flow._art).is_null()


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


func test_the_sea_is_heard_through_the_dark_and_then_let_go() -> void:
	_flow.fade = auto_free((load("res://ui/screen_fade.tscn") as PackedScene).instantiate())
	add_child(_flow.fade)
	_flow.fade.fade_seconds = 0.05
	var heard: Array[float] = []
	var next: FlowBeat = _beat(&"b")
	next.sea_across = true
	next.prepare = func(_root: Node) -> void:
		for sea: Node in _flow.find_children("*", "SeaAcross", true, false):
			heard.append((sea as SeaAcross).level)
	_flow.beats = [_beat(&"a"), next]
	_flow.begin()
	assert_bool(await wait_for_signal(_flow.finished)).is_true()
	assert_array(heard).is_equal([1.0])
	await get_tree().create_timer(0.3).timeout
	assert_array(_flow.find_children("*", "SeaAcross", true, false)).is_empty()


func test_a_hand_over_waits_while_the_game_is_paused() -> void:
	var held: FlowBeat = _beat(&"a")
	held.start = func(_root: Node) -> void: pass
	_flow.beats = [held, _beat(&"b")]
	_flow.begin()
	await get_tree().process_frame
	await get_tree().process_frame
	var first: Node = _flow.scene
	get_tree().paused = true
	first.emit_signal(&"done")
	for i: int in 5:
		await get_tree().process_frame
	assert_object(_flow.scene).is_same(first)
	get_tree().paused = false
	assert_bool(await wait_for_signal(_flow.finished)).is_true()
	assert_array(_flow.played).is_equal([&"a", &"b"])


func test_a_beat_starts_once_its_scene_runs_smoothly_and_hears_it_finish_meanwhile() -> void:
	FrameSettle.most_seconds = 3.0
	var frames: Array[int] = [0]
	var count: Callable = func() -> void: frames[0] += 1
	get_tree().process_frame.connect(count)
	var started_at: Array[int] = []
	var beat: FlowBeat = _beat(&"a")
	beat.prepare = func(_root: Node) -> void: frames[0] = 0
	beat.start = func(_root: Node) -> void: started_at.append(frames[0])
	_flow.beats = [beat]
	_flow.begin()
	await get_tree().process_frame
	await get_tree().process_frame
	# Still under the cover: the beat hasn't started, but it can already end.
	assert_array(started_at).is_empty()
	_flow.scene.emit_signal(&"done")
	var ended: bool = await wait_for_signal(_flow.finished, 6.0)
	get_tree().process_frame.disconnect(count)
	assert_bool(ended).is_true()
	assert_int(started_at[0]).is_greater_equal(FrameSettle.QUICK_FRAMES)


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
	assert_array(ids).is_equal([&"home_waters", &"sweep", &"grave", &"lost_ship",
			&"to_be_continued"])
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
	beats[2].prepare.call(grave)
	add_child(grave)
	assert_bool(grave.begin_on_start).is_false()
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
	assert_str(String(beats[0].done_signal)).is_equal("reached_buoy")
	assert_bool(beats[1].leave_white).is_false()


func test_the_last_scene_stays_in_the_tree_when_the_flow_finishes() -> void:
	var last: FlowBeat = _beat(&"last")
	last.waits = false
	_flow.beats = [last]
	_flow.begin()
	await wait_for_signal(_flow.finished)
	assert_bool(_flow.scene.is_inside_tree()).is_true()
	assert_object(_flow.scene.get_parent()).is_same(_flow)


func test_the_ship_waits_for_the_flow_and_then_the_story_stops() -> void:
	var beats: Array[FlowBeat] = OpeningFlow.default_beats().slice(3)
	var root: Node = beats[0].scene.instantiate()
	auto_free(root)
	beats[0].prepare.call(root)
	assert_bool((root.get_node(beats[0].done_on) as LostShip).begin_on_start).is_false()
	assert_bool(root.get_node(beats[0].done_on).has_signal(beats[0].done_signal)).is_true()
	assert_bool(beats[1].waits).is_false()


func test_a_voyage_finished_with_the_ship_goes_on_to_where_the_story_stops() -> void:
	var beats: Array[FlowBeat] = OpeningFlow.lost_ship_beats(true)
	assert_array(beats).has_size(1)
	assert_str(str(beats[0].id)).is_equal("to_be_continued")


# A beat that logs its hooks and says it's done as soon as it's started.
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


func test_scenes_asked_for_together_come_back_in_order() -> void:
	var paths: Array[String] = ["res://tests/fixtures/art_outer.tscn",
			"res://tests/fixtures/art_inner.tscn"]
	var scenes: Array[PackedScene] = await _flow._load_scenes(paths)
	assert_int(scenes.size()).is_equal(2)
	assert_str(scenes[0].resource_path).is_equal(paths[0])
	assert_str(scenes[1].resource_path).is_equal(paths[1])
	assert_array(_flow._pending).is_empty()


func test_leaving_while_scenes_are_being_read_waits_for_them() -> void:
	var paths: Array[String] = ["res://tests/fixtures/art_outer.tscn",
			"res://tests/fixtures/art_inner.tscn"]
	_flow._load_scenes(paths)
	assert_array(_flow._pending).is_not_empty()
	_flow.get_parent().remove_child(_flow)
	assert_array(_flow._pending).is_empty()
	for path: String in paths:
		# Nobody is still waiting to collect it.
		assert_int(ResourceLoader.load_threaded_get_status(path)).is_equal(
				ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)
	add_child(_flow)


func test_the_journal_is_read_once_the_first_scene_is_up_and_kept() -> void:
	ThirdPartyModel.reads_at_once = false
	_flow.beats = [_beat(&"a")]
	_flow.begin()
	assert_bool(await wait_for_signal(_flow.finished)).is_true()
	ThirdPartyModel.reads_at_once = true
	assert_object(_flow._journal).is_not_null()
	_flow._journal.finish()
	assert_array(_flow._journal._held).is_not_empty()


# Opens the game as a player does, and gives back its title.
func _open_the_title() -> HomeTitle:
	_flow.begin()
	await _until(func() -> bool: return _flow.current == &"title")
	return (_flow.scene as TitleWaters).title


func _until(so: Callable) -> void:
	# By the clock: files are read on other threads, however fast the frames go by.
	var latest: int = Time.get_ticks_msec() + 60000
	while not so.call() and Time.get_ticks_msec() < latest:
		# Or thousands of empty frames go by while they are, and the test times out.
		OS.delay_msec(4)
		await get_tree().physics_frame
	assert_bool(so.call()).override_failure_message("waited a minute for it").is_true()
