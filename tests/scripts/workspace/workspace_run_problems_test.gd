extends GameTestSuite
## The running game's errors in plain words, and what counts as known noise.


func test_common_errors_are_said_plainly() -> void:
	var expected: Dictionary[String, String] = {
		"Cannot call method 'open' on a null value.":
				"Something the game needed wasn't there (it tried to use 'open' on nothing).",
		"Invalid access to property or key 'visible' on a base object of type 'Nil'.":
				"Something the game needed wasn't there (it tried to read 'visible' from nothing).",
		"Node not found: \"Marks/ByTheFire\" (relative to \"/root/Home\").":
				"A part of the scene is missing: Marks/ByTheFire.",
		"Failed loading resource: res://data/audio/sounds/bell.tres.":
				"A file couldn't be loaded: bell.tres.",
	}
	for said: String in expected:
		assert_str(WorkspaceRunProblems.plain(LinkMessages.problem(said, "script"))) \
				.is_equal(expected[said])


func test_the_workspaces_own_words_are_left_alone() -> void:
	var said: String = "There's no moment called 'x'."

	assert_str(WorkspaceRunProblems.plain(LinkMessages.problem(said))).is_equal(said)


func test_anything_else_is_the_first_line_cut_short() -> void:
	var long: String = "x".repeat(300) + "\nand more"

	var plain: String = WorkspaceRunProblems.plain(LinkMessages.problem(long, "error"))

	assert_int(plain.length()).is_equal(160)
	assert_str(plain).ends_with("…")
	assert_str(WorkspaceRunProblems.plain(LinkMessages.problem("Bad token", "shader"))) \
			.is_equal("A look didn't work (a shader): Bad token")


func test_where_it_happened() -> void:
	var problem: Dictionary = LinkMessages.problem("No.", "script", "res://scripts/a.gd", 12)

	assert_str(WorkspaceRunProblems.place(problem)).is_equal("a.gd, line 12")
	assert_bool(WorkspaceRunProblems.opens_a_script(problem)).is_true()
	assert_str(WorkspaceRunProblems.place(LinkMessages.problem("No."))).is_empty()
	var engine: Dictionary = LinkMessages.problem("No.", "error", "core/object.cpp", 3)
	assert_bool(WorkspaceRunProblems.opens_a_script(engine)).is_false()


func test_a_file_inside_godot_is_swapped_for_the_one_its_message_names() -> void:
	var moved: Dictionary = LinkMessages.problem("res://scenes/props/home/home_island.tscn:3 - "
			+ "ext_resource, invalid UID: uid://c3lu08hu8vbj6 - using text path instead: "
			+ "res://data/terrain/home_island/assets.tres", "warning", "resource_format_text.cpp", 501)

	assert_str(WorkspaceRunProblems.plain(moved)).is_equal(
			"The scene's id for assets.tres doesn't match it, so Godot found it by name. "
			+ "Nothing is broken.")
	assert_str(WorkspaceRunProblems.place(moved)).is_equal("home_island.tscn, line 3")
	# Loaded again by a script (Restart the moment), it is still the scene's.
	moved["file"] = "res://scripts/debug/debug_hub.gd"
	assert_str(WorkspaceRunProblems.place(moved)).is_equal("home_island.tscn, line 3")
	assert_bool(WorkspaceRunProblems.opens_a_script(moved)).is_false()
	assert_str(WorkspaceRunProblems.place(
			LinkMessages.problem("No.", "warning", "variant_utility.cpp", 1033))).is_empty()


func test_the_openings_known_messages_say_why_they_dont_matter() -> void:
	var camera: Dictionary = LinkMessages.problem("[Physics interpolation] Interpolated Camera3D "
			+ "triggered from outside physics process: \"/root/A\" (possibly benign).", "warning")

	assert_bool(WorkspaceRunProblems.is_noise(camera)).is_true()
	assert_str(WorkspaceRunProblems.why_noise(camera)).contains("possibly benign")
	assert_str(WorkspaceRunProblems.plain(camera)) \
			.is_equal("The camera “A” moved between two physics ticks.")
	assert_str(WorkspaceRunProblems.why_noise(LinkMessages.problem("It broke."))).is_empty()


func test_warnings_are_told_apart() -> void:
	assert_bool(WorkspaceRunProblems.is_warning(LinkMessages.problem("a", "warning"))).is_true()
	assert_bool(WorkspaceRunProblems.is_warning(LinkMessages.problem("a", "error"))).is_false()


func test_noise_is_matched_by_a_piece_of_its_text() -> void:
	var noise: Array[Dictionary] = [{"has": "outside physics process", "why": "harmless"}]
	var known: Dictionary = LinkMessages.problem(
			"Interpolated Camera3D triggered from outside physics process.", "warning")

	assert_bool(WorkspaceRunProblems.is_noise(known, noise)).is_true()
	assert_bool(WorkspaceRunProblems.is_noise(LinkMessages.problem("Other"), noise)).is_false()
