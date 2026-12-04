extends GameTestSuite
## Flag lines the workspace adds to the registry and takes out again.

const REGISTRY: String = """# The registry.
prefix home Home island.
prefix ship The ship.

# ---- Home ------------------------------------------------------------------
flag home_fish The fish is caught.

# ---- Workshop ---------------------------------------------------------------
flag home_workshop_met Met in the workshop.

# ---- Ship -------------------------------------------------------------------
flag ship_stew The stew is made.

# ---- Families the game builds as it goes ------------------------------------
flag talked.* Talked to someone.
fact night It is night.
"""

var _path: String


func before_test() -> void:
	_path = "user://registry_%s_%d.txt" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(REGISTRY)
	file.close()


func after_test() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func test_a_flag_goes_after_the_last_of_its_own_heading() -> void:
	var made: String = WorkspaceRegistry.with_flag(REGISTRY, "home_herbs", "Herbs picked.")
	assert_str(made).contains("flag home_fish The fish is caught.\nflag home_herbs Herbs picked.\n")


func test_a_workshop_flag_goes_under_the_workshop_heading() -> void:
	var made: String = WorkspaceRegistry.with_flag(REGISTRY, "home_workshop_oil", "Oil found.")
	assert_str(made).contains(
			"flag home_workshop_met Met in the workshop.\nflag home_workshop_oil Oil found.\n")


func test_a_flag_with_no_neighbour_goes_before_the_families() -> void:
	var made: String = WorkspaceRegistry.with_flag(REGISTRY, "cove_oar", "The oar.")
	assert_str(made).contains("flag cove_oar The oar.\n\n# ---- Families")


func test_the_note_is_one_line_and_never_empty() -> void:
	var made: String = WorkspaceRegistry.with_flag(REGISTRY, "ship_a", "One\nand two.")
	assert_str(made).contains("flag ship_a One and two.\n")
	assert_str(WorkspaceRegistry.with_flag(REGISTRY, "ship_b", "")) \
			.contains("flag ship_b Made by the workspace.")


func test_adding_then_removing_leaves_the_file_as_it_was() -> void:
	var made: String = WorkspaceRegistry.with_flag(REGISTRY, "home_herbs", "Herbs.")
	assert_str(WorkspaceRegistry.without_flag(made, "home_herbs")).is_equal(REGISTRY)


func test_the_file_gets_the_line_and_only_once() -> void:
	var registry: WorkspaceRegistry = WorkspaceRegistry.new(_path)
	assert_int(registry.add(&"ship_bell", "Rung.")).is_equal(OK)
	assert_int(registry.add(&"ship_bell", "Rung.")).is_equal(OK)
	assert_bool(registry.read().knows_flag(&"ship_bell")).is_true()
	assert_array(registry.read().errors).is_empty()
	assert_int(registry.remove(&"ship_bell")).is_equal(OK)
	assert_str(FileAccess.get_file_as_string(_path)).is_equal(REGISTRY)


func test_the_real_registry_takes_a_flag_and_stays_clean() -> void:
	var real: String = FileAccess.get_file_as_string(StoryRegistry.PATH)
	for flag: String in ["home_a_new_one", "home_workshop_a_new_one", "ship_a_new_one",
			"cove_a_new_one"]:
		var made: String = WorkspaceRegistry.with_flag(real, flag, "New.")
		var registry: StoryRegistry = StoryRegistry.parse(made)
		assert_array(registry.errors).is_empty()
		assert_bool(registry.knows_flag(StringName(flag))).is_true()
		assert_str(WorkspaceRegistry.without_flag(made, flag)).is_equal(real)
