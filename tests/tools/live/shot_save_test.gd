extends GameTestSuite
## Saving a camera change from a running film: what the game showed is what the
## file then says, and a file that has moved on is left alone.

const ShotSave := preload("res://tools/live/shot_save.gd")
const SCENE: String = """[gd_scene format=3]

[sub_resource type="Animation" id="a"]
tracks/0/type = "value"
tracks/0/imported = false
tracks/0/enabled = true
tracks/0/path = NodePath("Shots/Wide:position")
tracks/0/keys = {
"times": PackedFloat32Array(0, 10),
"transitions": PackedFloat32Array(1, 1),
"update": 0,
"values": [Vector3(0, 0, 0), Vector3(8, 0, 0)]
}

[sub_resource type="AnimationLibrary" id="l"]
_data = {&"push": SubResource("a")}

[node name="Root" type="Node3D"]

[node name="Shots" type="Node3D" parent="."]

[node name="Wide" type="Camera3D" parent="Shots" groups=["shots"]]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0)

[node name="Moves" type="AnimationPlayer" parent="." groups=["clips"]]
libraries/ = SubResource("l")
"""

var _path: String = ""


func before_test() -> void:
	_path = "user://shot_save_%d_%d.tscn" % [OS.get_process_id(), Time.get_ticks_usec()]
	_write(SCENE)


func after_test() -> void:
	DirAccess.remove_absolute(_path)


func test_a_saved_change_is_what_a_fresh_load_of_the_scene_shows() -> void:
	var answer: Dictionary = _change({"position": [8, 3, 0], "rotation": [0, 30, 0], "fov": 40})

	var failed: String = ShotSave.save(answer)

	var fresh: Node = _fresh()
	var shot: Camera3D = fresh.get_node(^"Shots/Wide") as Camera3D
	var player: AnimationPlayer = fresh.get_node(^"Moves") as AnimationPlayer
	var first: Vector3 = player.get_animation(&"push").track_get_key_value(0, 0)
	var last: Vector3 = player.get_animation(&"push").track_get_key_value(0, 1)
	var position: Vector3 = shot.position
	var turn: Vector3 = shot.rotation_degrees
	var fov: float = shot.fov
	fresh.free()
	assert_str(failed).is_empty()
	assert_vector(position).is_equal_approx(Vector3(8.0, 3.0, 0.0), Vector3.ONE * 0.001)
	assert_vector(turn).is_equal_approx(Vector3(0.0, 30.0, 0.0), Vector3.ONE * 0.001)
	assert_float(fov).is_equal_approx(40.0, 0.001)
	assert_vector(first).is_equal_approx(Vector3(0.0, 3.0, 0.0), Vector3.ONE * 0.001)
	assert_vector(last).is_equal_approx(Vector3(8.0, 3.0, 0.0), Vector3.ONE * 0.001)


func test_a_file_changed_since_the_game_read_it_is_left_alone() -> void:
	var answer: Dictionary = _change({"position": [8, 3, 0]})
	var edited: String = SCENE.replace("Vector3(8, 0, 0)]", "Vector3(9, 0, 0)]")
	_write(edited)

	var failed: String = ShotSave.save(answer)

	assert_str(failed).contains("restart first")
	assert_str(FileAccess.get_file_as_string(_path)).is_equal(edited)


func test_a_track_aimed_elsewhere_since_the_game_read_it_is_left_alone() -> void:
	var answer: Dictionary = _change({"position": [8, 3, 0]})
	var edited: String = SCENE.replace("Shots/Wide:position", "Shots/Other:position")
	_write(edited)

	var failed: String = ShotSave.save(answer)

	assert_str(failed).contains("restart first")
	assert_str(FileAccess.get_file_as_string(_path)).is_equal(edited)


func test_only_a_save_s_own_answer_is_taken() -> void:
	var earlier: Dictionary = _change({"fov": 40})
	var own: Dictionary = _change({"fov": 50, "save_id": 2})

	assert_bool(ShotSave.answers(earlier, 2)).is_false()
	assert_bool(ShotSave.answers(own, 2)).is_true()


func test_an_edit_made_elsewhere_in_the_file_survives_a_save() -> void:
	var answer: Dictionary = _change({"position": [8, 3, 0]})
	_write(SCENE.replace('[node name="Root" type="Node3D"]',
			'[node name="Root" type="Node3D"]\nmetadata/note = "mine"'))

	var failed: String = ShotSave.save(answer)

	assert_str(failed).is_empty()
	assert_str(FileAccess.get_file_as_string(_path)).contains('metadata/note = "mine"') \
			.contains("Vector3(8, 3, 0)]")


func test_a_write_the_scene_would_not_show_is_undone() -> void:
	# A line set twice keeps its last value, so patching the first changes nothing.
	var line: String = "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0)\n"
	var doubled: String = SCENE.replace(line, line + line)
	_write(doubled)
	var answer: Dictionary = _change({"position": [8, 3, 0]})

	var failed: String = ShotSave.save(answer)

	assert_str(failed).contains("loaded again")
	assert_str(FileAccess.get_file_as_string(_path)).is_equal(doubled)


# The game's side of it: the scene as it runs, its camera changed.
func _change(values: Dictionary) -> Dictionary:
	var scene: Node = auto_free((load(_path) as PackedScene).instantiate())
	var preview: LivePreview = LivePreview.new()
	scene.add_child(preview)
	scene_runner(scene)
	return preview.camera("wide", values)


func _fresh() -> Node:
	var packed: PackedScene = ResourceLoader.load(_path, "PackedScene",
			ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	return packed.instantiate()


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(text)
