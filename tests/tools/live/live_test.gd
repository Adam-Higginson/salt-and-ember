extends GameTestSuite
## The live tools are run by hand, and the standards test doesn't reach them:
## a typing error in one would otherwise show only when someone ran it.


func test_every_live_tool_compiles() -> void:
	for file: String in DirAccess.get_files_at("res://tools/live"):
		if file.get_extension() != "gd":
			continue
		var script: GDScript = load("res://tools/live".path_join(file)) as GDScript

		assert_bool(script != null and script.can_instantiate()) \
				.override_failure_message("%s doesn't compile" % file).is_true()
