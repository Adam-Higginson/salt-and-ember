extends GameTestSuite
## What the workspace lists for directing a location: who is there, what they
## can perform, and its timelines. The models are made up here: the real art
## isn't in CI.

const WORKSHOP: String = "res://scenes/workshop/workshop.tscn"

## Unique to this run, because user:// is shared by every worktree and run.
static var _model: String = "user://catalog_model%s_%d.scn" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]

var _editor: SeFakeEditor
var _catalog: SeCatalog


func before() -> void:
	var figure: Node3D = Node3D.new()
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	figure.add_child(mesh)
	mesh.owner = figure
	var animator: AnimationPlayer = AnimationPlayer.new()
	figure.add_child(animator)
	animator.owner = figure
	var library: AnimationLibrary = AnimationLibrary.new()
	for clip: StringName in [&"Wave", &"Sitting_Idle", &"RESET"]:
		library.add_animation(clip, Animation.new())
	animator.add_animation_library(&"", library)
	var scene: PackedScene = PackedScene.new()
	scene.pack(figure)
	ResourceSaver.save(scene, _model)
	figure.free()


func after() -> void:
	DirAccess.remove_absolute(_model)


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_catalog = SeCatalog.new(_editor)


func test_who_is_in_a_location_that_isnt_open() -> void:
	var people: Array[WorkspaceThing] = SeCatalogDirect.of(_catalog).people(WORKSHOP)

	var ids: Array[String] = []
	var titles: Array[String] = []
	for person: WorkspaceThing in people:
		ids.append(person.id)
		titles.append(person.title)
		assert_str(person.node_path).is_not_empty()
	assert_array(ids).contains_exactly_in_any_order(["player", "lantern", "twin"])
	assert_array(titles).contains_exactly_in_any_order(["You", "The lantern", "Your twin"])


func test_who_is_in_the_open_scene_comes_from_its_tree() -> void:
	var root: Node3D = _open(_room())

	var people: Array[WorkspaceThing] = SeCatalogDirect.of(_catalog).people(root.scene_file_path)

	assert_array(people).has_size(1)
	assert_str(people[0].id).is_equal("heron")
	assert_str(people[0].node_path).is_equal("Visitor")
	assert_str(people[0].title).is_not_empty()


func test_the_open_scene_s_timelines_have_their_moves_lengths_and_loops() -> void:
	var root: Node3D = _open(_room())

	var players: Array[SeCatalogDirect.ClipPlayer] = SeCatalogDirect.of(_catalog) \
			.clip_players(root.scene_file_path)

	assert_array(players).has_size(1)
	assert_str(players[0].path).is_equal("Moves")
	var moves: Array[SeCatalogDirect.Move] = players[0].moves
	assert_array(moves).has_size(1)
	assert_str(String(moves[0].id)).is_equal("slow_look")
	assert_str(moves[0].title).is_equal("Slow look")
	assert_float(moves[0].length).is_equal(3.0)
	assert_bool(moves[0].loops).is_true()


func test_a_closed_location_s_moves_have_their_lengths() -> void:
	var moves: Array[SeCatalogDirect.Move] = SeCatalogDirect.of(_catalog).moves(WORKSHOP)

	assert_array(moves).is_not_empty()
	var swing: SeCatalogDirect.Move = moves[0]
	assert_str(String(swing.id)).is_equal("bell_swings")
	assert_str(swing.player_path).is_equal("Clips")
	assert_float(swing.length).is_equal_approx(1.8, 0.001)
	assert_bool(swing.loops).is_false()


func test_a_closed_location_s_shots_and_marks() -> void:
	var direct: SeCatalogDirect = SeCatalogDirect.of(_catalog)

	assert_array(direct.shots(WORKSHOP).map(
			func(thing: WorkspaceThing) -> String: return thing.id)) \
			.contains(["the_whole_room", "low_and_wide"])
	assert_array(direct.marks(WORKSHOP).map(
			func(thing: WorkspaceThing) -> String: return thing.id)) \
			.contains(["by_the_window", "workshop_start"])


func test_a_person_s_performances_are_what_they_can_be_previewed_doing() -> void:
	var root: Node3D = _open(_room())

	var found: Array[SeCatalogDirect.PersonPerformance] = SeCatalogDirect.of(_catalog) \
			.performances(root.scene_file_path, &"heron")

	assert_array(found.map(
			func(each: SeCatalogDirect.PersonPerformance) -> String: return String(each.id))) \
			.contains_exactly(["Sitting_Idle", "Wave"])
	assert_str(found[0].title).is_equal("Sitting idle")
	# Nothing is left behind in the scene.
	assert_int(root.get_node("Visitor").get_child_count()).is_equal(1)


func test_someone_with_no_art_has_no_performances() -> void:
	var found: Array[SeCatalogDirect.PersonPerformance] = SeCatalogDirect.of(_catalog) \
			.performances(WORKSHOP, &"nobody_at_all")

	assert_array(found).is_empty()


func test_what_a_containing_scene_changes_about_someone_is_kept() -> void:
	# As the islanders: their model and borrowed clips are chosen where they're put.
	var suffix: String = "%s_%d" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	var own: String = "user://catalog_person%s.tscn" % suffix
	var islanders: String = "user://catalog_islanders%s.tscn" % suffix
	var place: String = "user://catalog_place%s.tscn" % suffix
	_write(own, """[gd_scene format=3]

[node name="Someone" type="Node3D"]

[node name="Meshy" type="Node3D" parent="."]
""")
	_write(islanders, """[gd_scene format=3]

[ext_resource type="PackedScene" path="%s" id="1"]
[ext_resource type="Resource" path="res://data/people/heron.tres" id="2"]

[node name="Islanders" type="Node3D"]

[node name="Visitor" parent="." instance=ExtResource("1")]
person = ExtResource("2")

[node name="Meshy" parent="Visitor" index="0"]
editor_description = "chosen where they're put"

[editable path="Visitor"]
""" % own)
	_write(place, """[gd_scene format=3]

[ext_resource type="PackedScene" path="%s" id="1"]

[node name="Place" type="Node3D"]

[node name="Islanders" parent="." instance=ExtResource("1")]
""" % islanders)

	var people: Array[ScenePeople.Found] = ScenePeople.of(place)

	assert_array(people).has_size(1)
	assert_str(people[0].path).is_equal("Islanders/Visitor")
	assert_str(people[0].scene).is_equal(own)
	var changes: Array[ScenePeople.Change] = ScenePeople.changes_to(people[0])
	var meshy: Array = changes.filter(func(change: ScenePeople.Change) -> bool:
			return change.property == &"editor_description")
	assert_array(meshy).has_size(1)
	var change: ScenePeople.Change = meshy[0]
	assert_str(String(change.node)).is_equal("Meshy")
	assert_str(str(change.value)).is_equal("chosen where they're put")
	for file: String in [own, islanders, place]:
		DirAccess.remove_absolute(file)


func test_someone_only_placed_needs_no_scene_loaded() -> void:
	for person: ScenePeople.Found in ScenePeople.of(WORKSHOP):
		if person.id == &"twin":
			assert_array(person.within).is_empty()


func test_a_typed_title_wins_over_the_node_s_name() -> void:
	var root: Node3D = _open(Node3D.new())
	var shot: Camera3D = Camera3D.new()
	shot.name = "LowAndWide"
	shot.set_meta(&"title", "Low, and wide!")
	shot.add_to_group(&"shots")
	root.add_child(shot)

	var shots: Array[WorkspaceThing] = SeCatalogDirect.of(_catalog).shots(root.scene_file_path)

	assert_str(shots[0].title).is_equal("Low, and wide!")
	assert_str(shots[0].id).is_equal("low_and_wide")


func test_the_lantern_is_known_by_its_script() -> void:
	var lantern: Node3D = auto_free(Node3D.new())
	lantern.set_script(load("res://scripts/companion/lantern_spirit.gd"))

	var thing: WorkspaceThing = WorkspaceThing.from_node(lantern, lantern)

	assert_str(thing.id).is_equal("lantern")


func test_a_typed_title_is_read_from_a_scene_s_text() -> void:
	var index: WorkspaceSceneIndex = WorkspaceSceneIndex.parse("""[gd_scene format=3]

[node name="Room" type="Node3D"]

[node name="LowAndWide" type="Camera3D" parent="." groups=["shots"]]
metadata/title = "Low, and wide!"
""")

	assert_str(index.shots[0].title).is_equal("Low, and wide!")


func test_performances_are_named_as_you_d_say_them() -> void:
	assert_str(WorkspaceNames.performance(&"Sitting_Enter")).is_equal("Sitting down")
	assert_str(WorkspaceNames.performance(&"Sitting_Exit")).is_equal("Standing up")
	assert_str(WorkspaceNames.performance(&"borrowed/Hold_Up")).is_equal("Hold up")


# A little room with someone in it and one timeline, made here.
func _room() -> Node3D:
	var room: Node3D = Node3D.new()
	var visitor: Node3D = Node3D.new()
	visitor.name = "Visitor"
	# Someone, without a crewmate's behaviour: a script with just a person.
	var someone: GDScript = GDScript.new()
	someone.source_code = "extends Node3D
var person: Resource
"
	someone.reload()
	visitor.set_script(someone)
	visitor.set(&"person", load("res://data/people/heron.tres"))
	room.add_child(visitor)
	var figure: ThirdPartyModel = ThirdPartyModel.new()
	figure.name = "Meshy"
	figure.path = _model
	visitor.add_child(figure)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Moves"
	player.add_to_group(&"clips")
	room.add_child(player)
	var library: AnimationLibrary = AnimationLibrary.new()
	var look: Animation = Animation.new()
	look.length = 3.0
	look.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(&"slow_look", look)
	library.add_animation(&"RESET", Animation.new())
	player.add_animation_library(&"", library)
	return room


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


# Puts [param root] in the tree as the open scene.
func _open(root: Node3D) -> Node3D:
	auto_free(root)
	add_child(root)
	root.scene_file_path = "res://scenes/open_room.tscn"
	_editor.root = root
	_editor.root_path = root.scene_file_path
	return root
