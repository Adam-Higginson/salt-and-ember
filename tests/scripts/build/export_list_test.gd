extends GameTestSuite
## Tests for which files go into a build: ours, the pack files the game
## names by path, never the tests or tools.


func test_finds_pack_paths_named_in_a_scene() -> void:
	var text: String = "\n".join([
		"[ext_resource type=\"Script\" path=\"res://scripts/player.gd\" id=\"1\"]",
		"outfit = \"res://assets/third_party/quaternius/Outfits [Standard]/Male_Peasant.gltf\"",
		"files = PackedStringArray(\"res://assets/third_party/ual/A.glb\", "
				+ "\"res://assets/third_party/ual/B.glb\")",
	])

	assert_array(Array(ExportList.named_in(text))).contains_exactly([
		"res://assets/third_party/quaternius/Outfits [Standard]/Male_Peasant.gltf",
		"res://assets/third_party/ual/A.glb",
		"res://assets/third_party/ual/B.glb",
	])


func test_foley_source_layers_cannot_bypass_the_mix_list() -> void:
	var text: String = '"%sone.wav" "res://assets/third_party/audio/ship.wav"' % FoleyPreview.FOLDER

	assert_array(Array(ExportList.named_in(text))).contains_exactly([
		"res://assets/third_party/audio/ship.wav",
	])


func test_a_path_named_twice_is_listed_once() -> void:
	var text: String = "\"res://assets/third_party/a.ogg\" and again \"res://assets/third_party/a.ogg\""

	assert_array(Array(ExportList.named_in(text))).contains_exactly(["res://assets/third_party/a.ogg"])


func test_tests_tools_and_packs_are_left_out() -> void:
	assert_bool(ExportList.is_left_out("res://tests/game_test_suite.gd")).is_true()
	assert_bool(ExportList.is_left_out("res://tools/build/prepare_export.gd")).is_true()
	assert_bool(ExportList.is_left_out("res://addons/gdUnit4/plugin.cfg")).is_true()
	assert_bool(ExportList.is_left_out("res://assets/third_party/meshy/heron/heron.glb")).is_true()
	assert_bool(ExportList.is_left_out("res://scenes/prototype/sea.tscn")).is_false()
	# A folder that only starts the same isn't left out.
	assert_bool(ExportList.is_left_out("res://testsuite.gd")).is_false()


func test_dot_folders_like_the_nested_worktrees_are_left_out() -> void:
	# Godot ignores folders whose name starts with a ".", so nothing the game
	# loads is in one. On Windows they aren't marked hidden, so without this
	# the walk goes through every worktree inside the checkout (#569).
	assert_bool(ExportList.is_left_out("res://.claude/worktrees/x/scripts/a.gd")).is_true()
	assert_bool(ExportList.is_left_out("res://.godot")).is_true()
	assert_bool(ExportList.is_left_out("res://.godot/imported/a.png")).is_true()
	assert_bool(ExportList.is_left_out("res://.github/workflows/tests.yml")).is_true()
	# Deeper down too, not just at the top.
	assert_bool(ExportList.is_left_out("res://scripts/.hidden/a.gd")).is_true()
	assert_bool(ExportList.is_left_out("res://scripts/a.gd")).is_false()
	# A dot inside a name is not a dot-folder.
	assert_bool(ExportList.is_left_out("res://data/v1.2/a.tres")).is_false()
	assert_bool(ExportList.is_left_out("res://data/dishes/fish.stew.tres")).is_false()
	# The project root itself must still be walked, or the list comes back empty.
	assert_bool(ExportList.is_left_out("res://")).is_false()


func test_the_list_has_the_game_and_none_of_the_tests() -> void:
	var listed: PackedStringArray = ExportList.build()

	for id: String in FoleyPreview.MIXES:
		var mix_path: String = FoleyPreview.path_for(id)
		assert_bool(listed.has(mix_path)).is_equal(ResourceLoader.exists(mix_path))
	assert_bool(listed.has(str(ProjectSettings.get_setting("application/run/main_scene")))).is_true()
	assert_bool(listed.has("res://scripts/build/export_list.gd")).is_true()
	assert_bool(listed.has("res://ui/build_tag.tscn")).is_true()
	assert_bool(listed.has("res://addons/terrain_3d/terrain.gdextension")).is_true()
	# Gathered and asserted once, rather than an assertion per file: there can
	# be tens of thousands of files when the checkout has worktrees in it, and
	# gdUnit's bookkeeping for each assertion is what made this suite cost
	# eleven minutes there (#569).
	var should_not_be_there: PackedStringArray = []
	for path: String in listed:
		var inside: String = path.trim_prefix("res://")
		if inside.begins_with("tests/") or inside.begins_with("tools/") or inside.begins_with("."):
			should_not_be_there.append(path)
	assert_int(should_not_be_there.size()).override_failure_message(
			"%d files shouldn't be exported, such as %s"
					% [should_not_be_there.size(), ", ".join(should_not_be_there.slice(0, 3))]
			).is_equal(0)


func test_a_clip_selector_after_a_path_is_not_part_of_the_path() -> void:
	# CrewAnimator borrows "file.glb#Clip": the file is what the build needs.
	var text: String = "borrowed = {&\"Talk\": \"res://assets/third_party/m/anim.glb#Talk_with_Hands_Open\"}"

	assert_array(Array(ExportList.named_in(text))).contains_exactly(["res://assets/third_party/m/anim.glb"])


func test_the_editor_workspace_never_goes_into_a_build() -> void:
	assert_bool(ExportList.is_left_out("res://addons/salt_ember/plugin.gd")).is_true()
	var presets: ConfigFile = ConfigFile.new()
	assert_int(presets.load("res://export_presets.cfg")).is_equal(OK)
	for section: String in presets.get_sections():
		if section.ends_with(".options"):
			continue
		var left_out: String = presets.get_value(section, "exclude_filter")
		assert_str(left_out).contains("addons/salt_ember/*")


func test_the_workshop_never_goes_into_a_build() -> void:
	assert_bool(ExportList.is_left_out("res://scenes/workshop/workshop.tscn")).is_true()
	var presets: ConfigFile = ConfigFile.new()
	assert_int(presets.load("res://export_presets.cfg")).is_equal(OK)
	for section: String in presets.get_sections():
		if section.ends_with(".options"):
			continue
		var left_out: String = presets.get_value(section, "exclude_filter")
		assert_str(left_out).contains("scenes/workshop/*")
		assert_str(left_out).contains("data/dialogue/workshop.dlg")
