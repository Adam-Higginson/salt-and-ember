extends GameTestSuite
## The editor plugin calls this model. In the editor, a script without @tool has no static
## variables and its objects can't be called, while tests outside the editor still pass. So
## everything the model runs must be a tool script.

const FOLDER: String = "res://scripts/workspace/dlg"
# What the model calls that isn't its own. (Static functions that only use constants, such
# as LanternFace.knows, work without.)
const CALLED: Array[String] = [
	"res://scripts/dialogue/dialogue_script.gd",
	"res://scripts/dialogue/dialogue_condition.gd",
	"res://scripts/dialogue/dialogue_library.gd",
	"res://scripts/dialogue/remark.gd",
	"res://scripts/cutscene/cue_list.gd",
	"res://scripts/data/dialogue_tree.gd",
	"res://scripts/data/dialogue_step.gd",
]


func test_everything_the_model_runs_is_a_tool_script() -> void:
	var paths: Array[String] = CALLED.duplicate()
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.ends_with(".gd"):
			paths.append(FOLDER.path_join(file))
	assert_int(paths.size()).is_greater_equal(CALLED.size() + 5)

	for path: String in paths:
		var script: GDScript = load(path) as GDScript

		assert_bool(script.is_tool()).override_failure_message("%s isn't @tool" % path).is_true()
