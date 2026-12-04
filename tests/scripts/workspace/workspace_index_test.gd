extends GameTestSuite
## What the workspace reads out of scene and conversation files as text, and
## the plain words it gives them.

const SCENE: String = """[gd_scene format=3]

[sub_resource type="Animation" id="Animation_look"]
resource_name = "slow_look"

[sub_resource type="AnimationLibrary" id="AnimationLibrary_own"]
_data = {
&"RESET": SubResource("Animation_look"),
&"slow_look": SubResource("Animation_look")
}

[node name="Room" type="Node3D"]
metadata/location_name = "The workshop"

[node name="Marks" type="Node3D" parent="."]

[node name="ByTheDoor" type="Marker3D" parent="Marks" groups=["marks"]]

[node name="OverYourShoulder" type="Marker3D" parent="." groups=["shots"]]

[node name="Clips" type="AnimationPlayer" parent="." groups=["clips"]]
libraries = {
&"": SubResource("AnimationLibrary_own")
}
"""


func test_a_scene_s_name_marks_shots_and_moves() -> void:
	var index: WorkspaceSceneIndex = WorkspaceSceneIndex.parse(SCENE)

	assert_str(index.location_name).is_equal("The workshop")
	assert_str(index.marks[0].title).is_equal("By the door")
	assert_str(index.marks[0].node_path).is_equal("Marks/ByTheDoor")
	assert_str(index.shots[0].title).is_equal("Over your shoulder")
	assert_array(Array(index.moves.keys())).contains_exactly(["slow_look"])
	assert_str(index.moves["slow_look"]).is_equal("Clips")


func test_a_conversation_s_sections() -> void:
	var text: String = "~ start\ntwin: Hello.\n# ~ a note\n\t~ the_stew\n~ start\n"

	assert_array(Array(WorkspaceDialogueIndex.section_names(text))) \
			.contains_exactly(["start", "the_stew"])


func test_ids_become_plain_words() -> void:
	assert_str(WorkspaceNames.words("OverYourShoulder")).is_equal("Over your shoulder")
	assert_str(WorkspaceNames.words("home_waters")).is_equal("Home waters")


func test_people_are_named_as_the_player_knows_them() -> void:
	assert_str(WorkspaceNames.person(&"twin")).is_equal("Your twin")
	assert_str(WorkspaceNames.person(&"lantern")).is_equal("The lantern")
	assert_str(WorkspaceNames.person(&"bo", "Bo")).is_equal("Bo")


func test_a_node_becomes_the_workspace_thing_it_is() -> void:
	var root: Node3D = auto_free(Node3D.new())
	var mark: Marker3D = Marker3D.new()
	mark.name = "Door"
	mark.add_to_group(WorkspaceThing.MARKS_GROUP)
	root.add_child(mark)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Clips"
	player.add_to_group(WorkspaceThing.CLIPS_GROUP)
	root.add_child(player)
	var other: Node3D = Node3D.new()
	other.name = "Crate"
	root.add_child(other)

	assert_str(String(WorkspaceThing.from_node(mark, root).kind)).is_equal("mark")
	assert_str(String(WorkspaceThing.from_node(player, root).kind)).is_equal("timeline")
	assert_str(String(WorkspaceThing.from_node(other, root).kind)).is_equal("part")
	assert_str(WorkspaceThing.from_node(root, root).node_path).is_equal(".")
