extends GameTestSuite
## The story check's findings in plain words, and where each takes you. The
## findings come from the real check run on made-up mistakes, so a change to
## its wording that the plain words miss fails here.

const REGISTRY_TEXT: String = """
prefix home Home island.
flag home_fish The fish is caught.
entry talk.gone A section code starts.
"""

const SCENE_TEXT: String = """
[gd_scene format=3]

[sub_resource type="Animation" id="Animation_a"]

[sub_resource type="AnimationLibrary" id="AnimationLibrary_a"]
_data = {
&"wakes": SubResource("Animation_a")
}

[node name="Root" type="Node3D"]

[node name="Marks" type="Node3D" parent="."]

[node name="Doorway" type="Marker3D" parent="Marks" groups=["marks"]]

[node name="StoveNook" type="Marker3D" parent="." groups=["shots"]]

[node name="Clips" type="AnimationPlayer" parent="." groups=["clips"]]
libraries/ = SubResource("AnimationLibrary_a")
"""


func test_a_misspelt_move_is_said_with_its_line_and_section() -> void:
	var talk: String = "~ start\nheron: Hm.\n~ later\n@play wakez\nheron: Hm.\n"

	var said: ProblemWords.Said = _said(talk)

	assert_str(said.sentence).is_equal("A move called “wakez” is played, but no location "
			+ "has it. Did you mean “wakes”?")
	assert_str(said.where).is_equal("Talk conversation › Later, line 4")
	assert_int(said.target).is_equal(ProblemWords.Target.CONVERSATION)
	assert_str(String(said.conversation)).is_equal("talk")
	assert_str(String(said.section)).is_equal("later")
	assert_int(said.line).is_equal(4)


func test_a_misspelt_shot() -> void:
	var said: ProblemWords.Said = _said("~ start\n@shot stove_nok\nheron: Hm.\n")

	assert_str(said.sentence).starts_with("The camera goes to a shot called “stove_nok”")
	assert_str(said.sentence).ends_with("Did you mean “stove_nook”?")


func test_a_misspelt_mark() -> void:
	var said: ProblemWords.Said = _said("~ start\n@go lantern doorwy\nheron: Hm.\n")

	assert_str(said.sentence).contains("is sent to a mark called “doorwy”")


func test_a_flag_that_is_not_listed() -> void:
	var said: ProblemWords.Said = _said("~ start\nset home_fsh\nheron: Hm.\n")

	assert_str(said.sentence).is_equal("The story flag “home_fsh” isn't in the story's list. "
			+ "Did you mean “home_fish”?")


func test_a_line_the_reader_cannot_read_keeps_its_line() -> void:
	var said: ProblemWords.Said = _said("~ start\n-> nowhere\n")

	assert_int(said.line).is_greater(0)
	assert_str(said.sentence).not_contains("line ")


func test_a_flag_nothing_checks() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start\nset home_fish\nheron: Hm.\n")
	check.check_usage()

	var said: ProblemWords.Said = _first(check, &"unused", "")

	assert_str(said.sentence).is_equal("The flag “home_fish” is set, but nothing checks it.")


func test_a_section_that_has_gone() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start\nheron: Hm.\n")
	check.check_entries()

	var said: ProblemWords.Said = _first(check, &"section", "")

	assert_str(said.sentence).is_equal("The Talk conversation has no section called “gone”.")
	assert_int(said.target).is_equal(ProblemWords.Target.TEXT_FILE)


func test_a_moment_that_starts_you_nowhere() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.title = "Try"
	preset.scene = "res://scenes/workshop/workshop.tscn"
	preset.spawn = &"NoSuchPlace"
	var check: StoryCheck = _check()
	check.check_beat(preset, "res://data/beats/workshop.tres")

	var said: ProblemWords.Said = _first(check, &"moment", "")

	assert_str(said.sentence).is_equal(
			"It starts you at “NoSuchPlace”, which isn't in the location.")
	assert_str(said.where).starts_with("Moment: ")
	assert_int(said.target).is_equal(ProblemWords.Target.RESOURCE)


func test_a_problem_on_a_node_opens_its_location_with_it_selected() -> void:
	var finding: StoryReport.Finding = StoryReport.Finding.new()
	finding.category = "cutscene"
	finding.place = "res://scenes/x.tscn, node Doorway (cutscene)"
	finding.message = "there's no data/dialogue/gone.dlg"

	var said: ProblemWords.Said = ProblemWords.describe(finding,
			func(_path: String) -> String: return SCENE_TEXT)

	assert_int(said.target).is_equal(ProblemWords.Target.SCENE)
	assert_str(said.path).is_equal("res://scenes/x.tscn")
	assert_str(said.node).is_equal("Marks/Doorway")
	assert_str(said.sentence).is_equal("There's no conversation called “gone”.")
	assert_str(said.where).not_contains("res://")


func test_something_it_has_no_words_for_is_still_a_sentence() -> void:
	var finding: StoryReport.Finding = StoryReport.Finding.new()
	finding.category = "new_kind"
	finding.place = "somewhere"
	finding.message = "line 3: something odd"

	var said: ProblemWords.Said = ProblemWords.describe(finding)

	assert_str(said.sentence).is_equal("Something odd.")
	assert_int(said.target).is_equal(ProblemWords.Target.NONE)


# What the workspace says about the first mistake in the conversation [param talk].
func _said(talk: String) -> ProblemWords.Said:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", SCENE_TEXT)
	check.check_dialogue_text(&"talk", talk)
	return _first(check, &"", talk)


func _first(check: StoryCheck, category: StringName, talk: String) -> ProblemWords.Said:
	for problem: StoryCheck.Problem in check.problems:
		if category == &"" or problem.category == category:
			var line: String = StoryReport.line_for("error", String(problem.category),
					problem.place, problem.message)
			return ProblemWords.describe(StoryReport.read(line).items[0],
					func(_path: String) -> String: return talk)
	fail("The check found nothing: %s" % check.report())
	return ProblemWords.Said.new()


func _check() -> StoryCheck:
	return StoryCheck.new(StoryRegistry.parse(REGISTRY_TEXT))
