extends GameTestSuite
## The drag-in story entities (#326): the trigger zone, the speech-bubble spot,
## the activity spot, and the NPC schedule (rows, runner), plus the checks that
## catch a bad id, activity or name in a scene.

const SCRIPTS: PackedStringArray = [
	"res://scripts/story/story_trigger.gd", "res://scripts/story/speech_spot.gd",
	"res://scripts/story/activity_spot.gd", "res://scripts/story/schedule_row.gd",
]
const REGISTRY_TEXT: String = """
prefix home Home island.
prefix ship The ship.
flag home_fish The fish is caught.
flag home_stew The stew is made.
flag once.* A placed entity has gone off.
fact night It is night.
"""


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


# ---- trigger -----------------------------------------------------------------

func _trigger(id: StringName = &"t1") -> StoryTrigger:
	var trigger: StoryTrigger = auto_free(StoryTrigger.new())
	trigger.id = id
	trigger.done = &"home_fish"
	return trigger


func test_a_trigger_with_only_a_flag_sets_it_once_and_remembers_in_its_own_flag() -> void:
	var trigger: StoryTrigger = _trigger()
	trigger.done = &""
	assert_bool(trigger.is_ready_to_play()).is_false()
	trigger.done = &"home_fish"
	var fired: Array[StringName] = []
	trigger.fired.connect(func(_who: StoryTrigger, what: StringName) -> void:
		fired.append(what))

	assert_bool(trigger.play_for(null)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_fish")).is_true()
	assert_bool(Game.dialogue.is_set(&"once.t1")).is_true()
	assert_array(fired).is_equal([&"home_fish"])

	Game.dialogue.clear(&"home_fish")
	assert_bool(trigger.is_ready_to_play()).is_false()


func test_each_trigger_has_its_own_once_flag() -> void:
	var first: StoryTrigger = _trigger(&"a")
	var second: StoryTrigger = _trigger(&"b")
	first.done = &""
	second.done = &""
	first.requires = &""
	first.cutscene = &"heron"
	second.cutscene = &"heron"
	Game.dialogue.set_flag(&"once.a")

	assert_bool(first.has_fired()).is_true()
	assert_bool(second.has_fired()).is_false()


func test_a_repeating_trigger_goes_off_every_time_and_sets_no_once_flag() -> void:
	var trigger: StoryTrigger = _trigger()
	trigger.repeat = true

	assert_bool(trigger.play_for(null)).is_true()
	Game.dialogue.clear(&"home_fish")
	assert_bool(trigger.play_for(null)).is_true()
	assert_bool(Game.dialogue.is_set(&"once.t1")).is_false()


func test_a_trigger_waits_for_its_condition() -> void:
	var trigger: StoryTrigger = _trigger()
	trigger.requires = &"home_stew and not home_fish"
	assert_bool(trigger.is_ready_to_play()).is_false()
	Game.dialogue.set_flag(&"home_stew")
	assert_bool(trigger.is_ready_to_play()).is_true()
	Game.dialogue.set_flag(&"home_fish")
	assert_bool(trigger.is_ready_to_play()).is_false()


## A trigger that waits for somebody, with the player already standing in it.
func _waiting_trigger(company_at: Vector3) -> StoryTrigger:
	var trigger: StoryTrigger = _trigger()
	trigger.company = auto_free(Node3D.new())
	add_child(trigger.company)
	trigger.company.position = company_at
	add_child(trigger)
	var player: Player3D = auto_free(Player3D.new())
	trigger.body_entered.emit(player)
	return trigger


func test_a_trigger_waits_for_its_company_then_goes_off_under_the_waiting_player() -> void:
	var trigger: StoryTrigger = _waiting_trigger(Vector3(30.0, 0.0, 0.0))
	trigger._physics_process(0.1)
	assert_bool(Game.dialogue.is_set(&"home_fish")).is_false()

	trigger.company.position = Vector3(1.0, 0.0, 0.0)
	trigger._physics_process(0.1)
	assert_bool(Game.dialogue.is_set(&"home_fish")).is_true()


func test_a_trigger_whose_company_never_comes_goes_off_anyway() -> void:
	var trigger: StoryTrigger = _waiting_trigger(Vector3(30.0, 0.0, 0.0))
	trigger._physics_process(trigger.company_patience + 0.1)
	assert_bool(Game.dialogue.is_set(&"home_fish")).is_true()


func test_a_player_who_walks_off_isnt_waited_with() -> void:
	var trigger: StoryTrigger = _waiting_trigger(Vector3(30.0, 0.0, 0.0))
	trigger.body_exited.emit(trigger._waiting)
	assert_bool(trigger.is_physics_processing()).is_false()
	assert_bool(Game.dialogue.is_set(&"home_fish")).is_false()


# ---- speech spot ---------------------------------------------------------------

func _speech_world(spot: SpeechSpot) -> Speaker:
	var speaker: Speaker = auto_free(Speaker.new())
	speaker.who = &"twin"
	add_child(speaker)
	add_child(spot)
	return speaker


func test_a_speech_spot_says_its_line_through_the_speaker() -> void:
	var spot: SpeechSpot = auto_free(SpeechSpot.new())
	spot.id = &"s1"
	spot.who = &"twin"
	spot.line = "Mind the nets."
	var speaker: Speaker = _speech_world(spot)
	var heard: Array[String] = []
	spot.spoke.connect(func(_spot: SpeechSpot, _who: StringName, what: String) -> void:
		heard.append(what))

	assert_bool(spot.speak()).is_true()
	assert_str(speaker.saying).is_equal("Mind the nets.")
	assert_array(heard).is_equal(["Mind the nets."])


func test_a_speech_spot_with_nobody_to_speak_or_a_failed_condition_stays_quiet() -> void:
	var spot: SpeechSpot = auto_free(SpeechSpot.new())
	spot.who = &"gardener"
	spot.line = "Hello."
	var speaker: Speaker = _speech_world(spot)
	assert_bool(spot.speak()).is_false()

	spot.who = &"twin"
	spot.only_if = &"home_fish"
	assert_bool(spot.speak()).is_false()
	assert_str(speaker.saying).is_empty()
	Game.dialogue.set_flag(&"home_fish")
	assert_bool(spot.speak()).is_true()


func test_a_speech_spot_with_once_speaks_once_and_without_it_waits_its_cooldown() -> void:
	var once: SpeechSpot = auto_free(SpeechSpot.new())
	once.id = &"s2"
	once.who = &"twin"
	once.line = "Hi."
	once.once = true
	var speaker: Speaker = _speech_world(once)
	assert_bool(once.speak()).is_true()
	assert_bool(Game.dialogue.is_set(&"once.s2")).is_true()
	speaker.hush()
	assert_bool(once.is_ready_to_speak()).is_false()

	var again: SpeechSpot = auto_free(SpeechSpot.new())
	again.who = &"twin"
	again.line = "Hi."
	again.cooldown_seconds = 30.0
	add_child(again)
	assert_bool(again.speak()).is_true()
	speaker.hush()
	assert_bool(again.is_ready_to_speak()).is_false()


# ---- activity spots and schedules ----------------------------------------------

func test_an_activity_spot_holds_one_person_at_a_time() -> void:
	var spot: ActivitySpot = auto_free(ActivitySpot.new())
	var first: Node = auto_free(Node.new())
	var second: Node = auto_free(Node.new())

	assert_bool(spot.claim(first)).is_true()
	assert_bool(spot.claim(second)).is_false()
	assert_bool(spot.claim(first)).is_true()
	spot.release(second)
	assert_bool(spot.is_free()).is_false()
	spot.release(first)
	assert_bool(spot.is_free()).is_true()


func test_time_windows_follow_the_clock() -> void:
	assert_int(ScheduleRow.part_of(6 * 60)).is_equal(ScheduleRow.DayPart.MORNING)
	assert_int(ScheduleRow.part_of(12 * 60)).is_equal(ScheduleRow.DayPart.AFTERNOON)
	assert_int(ScheduleRow.part_of(18 * 60)).is_equal(ScheduleRow.DayPart.EVENING)
	assert_int(ScheduleRow.part_of(25 * 60)).is_equal(ScheduleRow.DayPart.NIGHT)


func _schedule() -> Array[Node]:
	var person: Node3D = auto_free(Node3D.new())
	var runner: ScheduleRunner = ScheduleRunner.new()
	person.add_child(runner)
	add_child(person)
	var found: Array[Node] = [runner]
	return found


func _row(runner: ScheduleRunner, when: StringName, activity: StringName) -> ScheduleRow:
	var row: ScheduleRow = ScheduleRow.new()
	row.when = when
	row.activity = activity
	runner.add_child(row)
	return row


func _spot(activity: StringName, at: Vector3 = Vector3.ZERO) -> ActivitySpot:
	var spot: ActivitySpot = auto_free(ActivitySpot.new())
	spot.activity = activity
	add_child(spot)
	spot.global_position = at
	return spot


func test_the_last_matching_row_wins() -> void:
	var runner: ScheduleRunner = _schedule()[0] as ScheduleRunner
	_row(runner, &"", &"sit")
	_row(runner, &"home_fish", &"mend")
	_row(runner, &"home_stew", &"eat")
	assert_str(runner.current_row().activity).is_equal("sit")

	Game.dialogue.set_flag(&"home_fish")
	assert_str(runner.current_row().activity).is_equal("mend")
	Game.dialogue.set_flag(&"home_stew")
	assert_str(runner.current_row().activity).is_equal("eat")


func test_the_runner_claims_the_nearest_free_spot_and_moves_on_when_flags_change() -> void:
	var runner: ScheduleRunner = _schedule()[0] as ScheduleRunner
	_row(runner, &"", &"sit")
	_row(runner, &"home_fish", &"mend")
	var near: ActivitySpot = _spot(&"sit", Vector3(1, 0, 0))
	var far: ActivitySpot = _spot(&"sit", Vector3(9, 0, 0))
	var nets: ActivitySpot = _spot(&"mend")
	var changes: Array[StringName] = []
	runner.activity_changed.connect(func(_who: Node, what: StringName, _at: ActivitySpot) -> void:
		changes.append(what))

	assert_bool(runner.refresh()).is_true()
	assert_object(runner.spot).is_same(near)
	assert_bool(far.is_free()).is_true()
	assert_bool(runner.refresh()).is_false()

	Game.dialogue.set_flag(&"home_fish")
	assert_bool(runner.refresh()).is_true()
	assert_object(runner.spot).is_same(nets)
	assert_bool(near.is_free()).is_true()
	assert_array(changes).is_equal([&"sit", &"mend"])


func test_a_runner_keeps_what_it_was_doing_when_every_spot_is_taken() -> void:
	var runner: ScheduleRunner = _schedule()[0] as ScheduleRunner
	_row(runner, &"", &"sit")
	_row(runner, &"home_fish", &"mend")
	_spot(&"sit")
	var nets: ActivitySpot = _spot(&"mend")
	var somebody: Node = auto_free(Node.new())
	nets.claim(somebody)
	runner.refresh()
	Game.dialogue.set_flag(&"home_fish")

	assert_bool(runner.refresh()).is_false()
	assert_str(runner.activity).is_equal("sit")
	nets.release(somebody)
	assert_bool(runner.refresh()).is_true()
	assert_str(runner.activity).is_equal("mend")


func test_the_npc_prefab_has_a_runner_ready_to_take_rows() -> void:
	var npc: Node = auto_free((load("res://scenes/story/npc.tscn") as PackedScene).instantiate())
	var runner: ScheduleRunner = npc.get_node("Schedule") as ScheduleRunner
	assert_object(runner).is_not_null()
	assert_object(runner.walker).is_not_null()
	assert_object(runner.crewmate).is_not_null()


# ---- ids and editor warnings --------------------------------------------------

func test_two_entities_with_one_id_warn_in_the_editor() -> void:
	var root: Node = auto_free(Node.new())
	var first: ActivitySpot = ActivitySpot.new()
	var second: ActivitySpot = ActivitySpot.new()
	first.id = &"same"
	second.id = &"same"
	first.activity = &"sit"
	root.add_child(first)
	root.add_child(second)
	first.owner = root
	second.owner = root

	assert_str(StoryEntityId.warnings_for(first, first.id)[0]).contains("also on")
	second.id = &"other"
	assert_array(Array(StoryEntityId.warnings_for(first, first.id))).is_empty()


func test_a_new_id_is_made_only_for_an_entity_in_the_edited_scene() -> void:
	assert_str(StoryEntityId.generate()).starts_with("e")
	# Outside the editor, an empty id stays empty.
	var spot: ActivitySpot = auto_free(ActivitySpot.new())
	assert_str(StoryEntityId.filled(spot, &"")).is_empty()
	assert_str(StoryEntityId.filled(spot, &"kept")).is_equal("kept")


func test_the_entities_warn_about_names_that_lead_nowhere() -> void:
	var spot: SpeechSpot = auto_free(SpeechSpot.new())
	assert_int(spot._get_configuration_warnings().size()).is_equal(2)
	spot.who = &"no_such_person"
	spot.file = &"no_such_file"
	spot.section = &"x"
	spot.only_if = &"home_fsh"
	assert_int(spot._get_configuration_warnings().size()).is_equal(3)

	var row: ScheduleRow = auto_free(ScheduleRow.new())
	row.when = &"home_fsh"
	assert_int(row._get_configuration_warnings().size()).is_equal(3)


# ---- the checker ---------------------------------------------------------------

func _check() -> StoryCheck:
	var check: StoryCheck = StoryCheck.new(StoryRegistry.parse(REGISTRY_TEXT))
	for path: String in SCRIPTS:
		check.check_script_text(path, FileAccess.get_file_as_string(path))
	return check


func _scene(nodes: String) -> String:
	return "[gd_scene format=3]\n" \
			+ "[ext_resource type=\"Script\" path=\"res://scripts/story/story_trigger.gd\" " \
			+ "id=\"1_t\"]\n" \
			+ "[ext_resource type=\"Script\" path=\"res://scripts/story/speech_spot.gd\" " \
			+ "id=\"2_s\"]\n" \
			+ "[ext_resource type=\"Script\" path=\"res://scripts/story/activity_spot.gd\" " \
			+ "id=\"3_a\"]\n" \
			+ "[ext_resource type=\"Script\" path=\"res://scripts/story/schedule_row.gd\" " \
			+ "id=\"4_r\"]\n" \
			+ "[node name=\"Room\" type=\"Node3D\"]\n" + nodes


func _errors_in(check: StoryCheck, category: StringName) -> int:
	var count: int = 0
	for problem: StoryCheck.Problem in check.problems:
		if problem.severity == StoryCheck.Severity.ERROR and problem.category == category:
			count += 1
	return count


func test_a_good_scene_of_entities_has_no_problems() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/room.tscn", _scene("""
[node name="T" type="Area3D" parent="."]
script = ExtResource("1_t")
id = &"e1"
done = &"home_fish"
requires = &"night and not home_stew"

[node name="Bench" type="Marker3D" parent="."]
script = ExtResource("3_a")
id = &"e2"
activity = &"sit"

[node name="Row" type="Node" parent="."]
script = ExtResource("4_r")
id = &"e3"
activity = &"sit"
when = &"home_fish"

[node name="Talk" type="Marker3D" parent="."]
script = ExtResource("2_s")
id = &"e4"
who = &"twin"
line = "Hi"
"""))
	check.check_usage()

	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))).override_failure_message(
			check.report()).is_empty()


func test_a_copied_entity_with_the_same_id_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/room.tscn", _scene("""
[node name="A" type="Marker3D" parent="."]
script = ExtResource("3_a")
id = &"e1"
activity = &"sit"

[node name="B" type="Marker3D" parent="."]
script = ExtResource("3_a")
id = &"e1"
activity = &"sit"
"""))

	assert_int(_errors_in(check, &"id")).is_equal(1)
	assert_str(check.report()).contains("the id 'e1' is also on A")


func test_an_entity_with_no_id_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/room.tscn", _scene("""
[node name="A" type="Marker3D" parent="."]
script = ExtResource("3_a")
activity = &"sit"
"""))

	assert_int(_errors_in(check, &"id")).is_equal(1)


func test_a_row_asking_for_an_activity_no_spot_has_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/room.tscn", _scene("""
[node name="Bench" type="Marker3D" parent="."]
script = ExtResource("3_a")
id = &"e1"
activity = &"sit"

[node name="Row" type="Node" parent="."]
script = ExtResource("4_r")
id = &"e2"
activity = &"mend_nests"
"""))
	check.check_usage()

	assert_int(_errors_in(check, &"activity")).is_equal(1)
	assert_str(check.report()).contains("mend_nests")


func test_an_unknown_person_or_a_misspelt_condition_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/room.tscn", _scene("""
[node name="Talk" type="Marker3D" parent="."]
script = ExtResource("2_s")
id = &"e1"
who = &"twinn"
line = "Hi"
only_if = &"home_fsh and night"

[node name="Bad" type="Marker3D" parent="."]
script = ExtResource("2_s")
id = &"e2"
who = &"twin"
line = "Hi"
only_if = &"night and and"
"""))

	assert_int(_errors_in(check, &"person")).is_equal(1)
	assert_int(_errors_in(check, &"flag")).is_equal(2)


# ---- review fixes ----------------------------------------------------------------

func test_a_guarded_remark_section_is_not_said_when_its_guard_fails() -> void:
	var spot: SpeechSpot = auto_free(SpeechSpot.new())
	spot.who = &"heron"
	spot.file = &"ambient"
	# Guarded by "night and ship_met_heron and not ship_overheard_new_cook".
	spot.section = &"about_the_new_cook"
	var speaker: Speaker = auto_free(Speaker.new())
	speaker.who = &"heron"
	add_child(speaker)
	add_child(spot)

	assert_bool(spot.speak()).is_false()
	assert_bool(Game.dialogue.is_set(&"ship_overheard_new_cook")).is_false()


func test_a_runner_stops_walking_when_its_schedule_clears() -> void:
	var person: Node3D = auto_free(Node3D.new())
	var walker: GroundWalker = GroundWalker.new()
	var runner: ScheduleRunner = ScheduleRunner.new()
	runner.walker = walker
	person.add_child(walker)
	person.add_child(runner)
	add_child(person)
	_row(runner, &"home_fish", &"sit")
	var bench: ActivitySpot = _spot(&"sit", Vector3(5, 0, 0))
	Game.dialogue.set_flag(&"home_fish")
	runner.refresh()
	assert_bool(walker.is_walking).is_true()

	Game.dialogue.clear(&"home_fish")
	assert_bool(runner.refresh()).is_true()
	assert_bool(walker.is_walking).is_false()
	assert_bool(bench.is_free()).is_true()


func test_a_remark_needing_somebody_who_is_not_there_is_not_said_or_used_up() -> void:
	var spot: SpeechSpot = auto_free(SpeechSpot.new())
	spot.id = &"s9"
	spot.who = &"heron"
	spot.file = &"ambient"
	spot.section = &"the_soup_question"
	spot.once = true
	var speaker: Speaker = auto_free(Speaker.new())
	speaker.who = &"heron"
	add_child(speaker)
	add_child(spot)

	assert_bool(spot.speak()).is_false()
	assert_bool(Game.dialogue.is_set(&"once.s9")).is_false()


func test_a_runner_gives_back_its_idle_when_it_leaves_an_animated_spot() -> void:
	var person: Node3D = auto_free(Node3D.new())
	var animator: CrewAnimator = auto_free(CrewAnimator.new())
	animator.idle_animation = &"Idle"
	var runner: ScheduleRunner = ScheduleRunner.new()
	runner.animator = animator
	person.add_child(runner)
	add_child(person)
	_row(runner, &"home_fish", &"mend")
	var nets: ActivitySpot = _spot(&"mend")
	nets.animation = &"Mend"
	Game.dialogue.set_flag(&"home_fish")
	runner.refresh()
	runner._on_arrived()
	assert_str(animator.idle_animation).is_equal("Mend")

	Game.dialogue.clear(&"home_fish")
	runner.refresh()
	assert_str(animator.idle_animation).is_equal("Idle")


func test_a_remark_waits_while_any_of_its_speakers_is_busy() -> void:
	var spot: SpeechSpot = auto_free(SpeechSpot.new())
	spot.id = &"s10"
	spot.who = &"heron"
	spot.file = &"ambient"
	spot.section = &"the_soup_question"
	spot.once = true
	var heron: Speaker = auto_free(Speaker.new())
	heron.who = &"heron"
	var lantern: Speaker = auto_free(Speaker.new())
	lantern.who = &"lantern"
	add_child(heron)
	add_child(lantern)
	add_child(spot)
	Game.dialogue.set_fact(&"night", func() -> int: return 1)
	lantern.say("Something else.")

	assert_bool(spot.speak()).is_false()
	assert_bool(Game.dialogue.is_set(&"once.s10")).is_false()
	# Free again, the same spot goes ahead: it was the busy speaker that held it.
	lantern.hush()
	assert_bool(spot.speak()).is_true()
	Game.dialogue.remove_fact(&"night")


func test_a_hidden_duplicate_of_a_person_does_not_take_the_line() -> void:
	var spot: SpeechSpot = auto_free(SpeechSpot.new())
	spot.id = &"s11"
	spot.who = &"twin"
	spot.line = "Over here."
	spot.once = true
	var porch: Speaker = auto_free(Speaker.new())
	porch.who = &"twin"
	var kitchen_twin: Node3D = auto_free(Node3D.new())
	var kitchen: Speaker = Speaker.new()
	kitchen.who = &"twin"
	kitchen_twin.add_child(kitchen)
	add_child(porch)
	# Added last, so it would win the lookup if it counted; then hidden as set_present does.
	add_child(kitchen_twin)
	kitchen_twin.visible = false
	kitchen_twin.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(spot)

	assert_bool(spot.speak()).is_true()
	assert_str(porch.saying).is_equal("Over here.")
	assert_str(kitchen.saying).is_empty()


func test_filling_an_id_that_has_nowhere_to_come_from_changes_nothing() -> void:
	var spot: ActivitySpot = auto_free(ActivitySpot.new())
	spot._fill_id()
	assert_str(spot.id).is_empty()
