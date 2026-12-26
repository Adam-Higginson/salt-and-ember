extends GdUnitTestSuite
## Loads every project script so CI fails if any of them breaks the GDScript
## warnings set as errors in project settings (e.g. an untyped variable). And
## reads every line, so a long line joined back up by mistake (its "\" and
## line break lost, leaving the next line's tabs in the middle) fails too.

## [code]addons/salt_ember[/code] is ours (the editor workspace); the rest of
## [code]addons/[/code] is third-party and isn't checked. tools/workspace holds
## EditorScripts, which nothing else compiles until someone runs one.
const SCRIPT_DIRS: Array[String] = [
	"res://scripts", "res://ui", "res://tests", "res://addons/salt_ember",
	"res://tools/workspace",
]


func test_all_project_scripts_compile() -> void:
	var paths: Array[String] = []
	for dir: String in SCRIPT_DIRS:
		_collect_scripts(dir, paths)
	assert_array(paths).is_not_empty()

	var broken: Array[String] = []
	for path: String in paths:
		var script: GDScript = load(path) as GDScript
		if script == null or not script.can_instantiate():
			broken.append(path)
	assert_array(broken).override_failure_message(
		"Scripts failed to compile (see the parse errors above): %s" % [broken]
	).is_empty()


func test_no_line_has_tabs_after_its_indent() -> void:
	var paths: Array[String] = []
	for dir: String in SCRIPT_DIRS:
		_collect_scripts(dir, paths)
	# Tabs, then something that isn't a tab, then a tab: a tab after the indent.
	var inside: RegEx = RegEx.create_from_string("^\\t*[^\\t]+\\t")

	var joined: Array[String] = []
	for path: String in paths:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			if inside.search(lines[i]) != null:
				joined.append("%s:%d" % [path, i + 1])
	assert_array(joined).override_failure_message(
		"Lines with tabs after their indent, a long line joined back up by mistake: %s" % [joined]
	).is_empty()


## Making a typed list out of something already freed is only an error in the
## editor, but it kills a release build without a word (#1063), before the loop can
## ask is_instance_valid. A loop that has to ask goes through Variants instead.
func test_no_typed_loop_asks_whether_its_nodes_are_freed() -> void:
	var paths: Array[String] = []
	for dir: String in SCRIPT_DIRS:
		_collect_scripts(dir, paths)
	var unsafe: Array[String] = []
	for path: String in paths:
		for line: int in _unsafe_loops(FileAccess.get_file_as_string(path)):
			unsafe.append("%s:%d" % [path, line])
	assert_array(unsafe).override_failure_message(
		"Loops that would crash a release build on a freed node. Write 'for thing: Variant in [...]': %s"
				% [unsafe]
	).is_empty()


func test_the_unsafe_loop_check_knows_one_when_it_sees_it() -> void:
	var asks: String = "\tfor made: %s in [_a, _b]:\n\t\tif is_instance_valid(made):\n\t\t\tmade.show()\n"
	assert_array(_unsafe_loops(asks % "Node")).contains_exactly([1])
	assert_array(_unsafe_loops(asks % "Variant")).is_empty()
	# Asking about something else, after the loop, is no matter.
	assert_array(_unsafe_loops("\tfor made: Node in [_a, _b]:\n\t\tmade.show()\n"
			+ "\tif is_instance_valid(made):\n\t\tpass\n")).is_empty()


# The lines (from 1) of the loops in [param source] over a list written out on the
# spot, typed, whose body asks whether what it was given is still there.
func _unsafe_loops(source: String) -> Array[int]:
	var loop: RegEx = RegEx.create_from_string("^(\\t*)for (\\w+): (?!Variant\\b)\\w+ in \\[")
	var lines: PackedStringArray = source.split("\n")
	var found: Array[int] = []
	for i: int in lines.size():
		var starts: RegExMatch = loop.search(lines[i])
		if starts == null:
			continue
		var asks: String = "is_instance_valid(%s)" % starts.get_string(2)
		var inside: String = starts.get_string(1) + "\t"
		for j: int in range(i + 1, lines.size()):
			if not lines[j].strip_edges().is_empty() and not lines[j].begins_with(inside):
				break
			if lines[j].contains(asks):
				found.append(i + 1)
				break
	return found


func _collect_scripts(dir: String, out: Array[String]) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		_collect_scripts(dir.path_join(sub), out)
