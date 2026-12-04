extends GameTestSuite
## Tests for the workshop (#349), the small place for trying the editor
## workspace: its moment starts, and its conversation finds everything it
## names and plays to the end.

const SCENE: String = "res://scenes/workshop/workshop.tscn"


func after_test() -> void:
	Game.dialogue.reset()


func test_its_moment_starts_its_conversation_which_plays_to_the_end() -> void:
	var runner: GdUnitSceneRunner = scene_runner(SCENE)
	await physics_ticks(runner, 10)
	var talk: Conversation = runner.scene().get_node("Story/Conversation") as Conversation
	assert_bool(talk.is_active()).is_true()

	talk.skip()
	await physics_ticks(runner, 30)

	assert_bool(talk.is_active()).is_false()
	assert_bool(Game.dialogue.is_set(&"home_workshop_met")).is_true()
	var twin: Node3D = runner.scene().get_node("Twin") as Node3D
	var mark: Node3D = runner.scene().get_node("Marks/ByTheWindow") as Node3D
	var apart: Vector3 = twin.global_position - mark.global_position
	assert_float(Vector2(apart.x, apart.z).length()).is_less(0.6)


func test_it_names_itself_for_the_workspace() -> void:
	var places: WorkspaceSceneIndex = WorkspaceSceneIndex.parse(FileAccess.get_file_as_string(SCENE))

	assert_str(places.location_name).is_equal("Workshop")
	assert_int(places.marks.size()).is_equal(4)
	assert_int(places.shots.size()).is_equal(4)
	assert_array(places.moves.keys()).contains_exactly(["bell_swings"])
