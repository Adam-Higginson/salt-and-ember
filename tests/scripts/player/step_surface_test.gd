extends GameTestSuite
## What the ground underfoot is taken for, which decides its footsteps and its prints.

const Surface = preload("res://scripts/player/step_surface.gd")


## The twins' beach sounded like earth, and took no prints, because Sand was painted into the
## palette without being added here (#1210).
func test_every_texture_in_the_home_palette_is_known_underfoot() -> void:
	var names: PackedStringArray = []
	for line: String in FileAccess.get_file_as_string(Surface.HOME_PALETTE).split("\n"):
		if line.begins_with("name = "):
			names.append(line.trim_prefix("name = ").strip_edges().trim_prefix("\"").trim_suffix("\""))

	assert_int(names.size()).is_equal(Surface.HOME.size())
	for i: int in names.size():
		assert_str(str(Surface.HOME[i])).override_failure_message(
				"%s is ground texture %d, but StepSurface.HOME says %s" % [names[i], i,
				Surface.HOME[i]]).is_equal(str(Surface.painted(names[i])))
