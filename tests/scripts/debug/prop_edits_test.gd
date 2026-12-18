extends GameTestSuite
## Props moved in a running scene and saved into their files (#602).

const ShotSave := preload("res://tools/live/shot_save.gd")

var _crate_file: String
var _yard_file: String
var _yard: Node3D
var _edits: PropEdits


# A yard holding two of the same stall, each with a crate in it.
func _build(plain_stall: bool = false) -> void:
	var unique: String = "%s_%d" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_crate_file = "user://prop_stall_%s.tscn" % unique
	_yard_file = "user://prop_yard_%s.tscn" % unique
	var stall: Node = Node.new() if plain_stall else Node3D.new()
	stall.name = "Stall"
	var crate: MeshInstance3D = MeshInstance3D.new()
	crate.name = "Crate"
	crate.mesh = BoxMesh.new()
	crate.position = Vector3(1, 0, 0)
	stall.add_child(crate)
	_pack(stall, _crate_file)
	var yard: Node3D = Node3D.new()
	yard.name = "Yard"
	var packed: PackedScene = ResourceLoader.load(_crate_file, "PackedScene",
			ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	for at: float in [0.0, 10.0]:
		var copy: Node = packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		copy.name = "Left" if at == 0.0 else "Right"
		if copy is Node3D:
			(copy as Node3D).position.x = at
		yard.add_child(copy)
	_pack(yard, _yard_file)
	_yard = (ResourceLoader.load(_yard_file, "PackedScene",
			ResourceLoader.CACHE_MODE_REPLACE) as PackedScene).instantiate() as Node3D
	auto_free(_yard)
	add_child(_yard)
	_edits = PropEdits.new()


func _pack(root: Node, path: String) -> void:
	for child: Node in root.get_children():
		child.owner = root
	var packed: PackedScene = PackedScene.new()
	assert_int(packed.pack(root)).is_equal(OK)
	assert_int(ResourceSaver.save(packed, path)).is_equal(OK)
	root.free()


func after_test() -> void:
	for path: String in [_crate_file, _yard_file]:
		DirAccess.remove_absolute(path)


func _crate(stall: String) -> Node3D:
	return _yard.get_node("%s/Crate" % stall) as Node3D


func test_a_move_shows_in_every_copy_and_writes_nothing() -> void:
	_build()
	var before: String = FileAccess.get_file_as_string(_crate_file)

	var answer: Dictionary = _edits.move(_yard, {"node": "Left/Crate", "by": [0, 0, 2]})

	assert_int(answer["places"]).is_equal(2)
	assert_vector(_crate("Left").position).is_equal(Vector3(1, 0, 2))
	assert_vector(_crate("Right").position).is_equal(Vector3(1, 0, 2))
	assert_array(_edits.edited()).contains_exactly(["Left/Crate"])
	assert_str(FileAccess.get_file_as_string(_crate_file)).is_equal(before)


func test_reset_puts_it_back_where_its_file_has_it() -> void:
	_build()
	_edits.move(_yard, {"node": "Left", "by": [3, 0, 0], "turn": 40, "scale": 2})

	var answer: Dictionary = _edits.move(_yard, {"node": "Left", "reset": true})

	assert_vector((_yard.get_node("Left") as Node3D).position).is_equal(Vector3.ZERO)
	assert_bool(answer["edited"]).is_false()
	assert_array(_edits.edited()).is_empty()


func test_a_saved_move_is_what_the_file_loads() -> void:
	_build()
	var answer: Dictionary = _edits.move(_yard, {"node": "Right/Crate", "by": [0, 1, 0]})

	assert_str(ShotSave.save_prop(answer)).is_empty()

	var loaded: Node = auto_free((ResourceLoader.load(_crate_file, "PackedScene",
			ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate())
	assert_vector((loaded.get_node("Crate") as Node3D).position).is_equal(Vector3(1, 1, 0))


func test_a_file_changed_since_the_game_read_it_is_left_alone() -> void:
	_build()
	var answer: Dictionary = _edits.move(_yard, {"node": "Left/Crate", "by": [0, 1, 0]})
	answer["was"] = var_to_str(Transform3D(Basis(), Vector3(5, 5, 5)))
	var before: String = FileAccess.get_file_as_string(_crate_file)

	assert_str(ShotSave.save_prop(answer)).contains("restart")

	assert_str(FileAccess.get_file_as_string(_crate_file)).is_equal(before)


func test_what_no_file_places_is_refused() -> void:
	_build()
	var made: Node3D = Node3D.new()
	made.name = "Made"
	_yard.add_child(made)

	assert_dict(_edits.move(_yard, {"node": "Made", "by": [1, 0, 0]})).contains_keys(["error"])
	assert_dict(_edits.move(_yard, {"node": "Nothing"})).contains_keys(["error"])


func test_what_something_else_has_put_somewhere_is_left_to_it() -> void:
	_build()
	_crate("Right").position = Vector3(4, 0, 0)

	assert_dict(_edits.move(_yard, {"node": "Right/Crate", "by": [1, 0, 0]})) \
			.contains_keys(["error"])
	var answer: Dictionary = _edits.move(_yard, {"node": "Left/Crate", "by": [1, 0, 0]})

	assert_int(answer["places"]).is_equal(1)
	assert_vector(_crate("Right").position).is_equal(Vector3(4, 0, 0))
	# And asking by way of that copy still says no, now the other has been moved.
	assert_dict(_edits.move(_yard, {"node": "Right/Crate", "by": [1, 0, 0]})) \
			.contains_keys(["error"])
	assert_vector(_crate("Left").position).is_equal(Vector3(2, 0, 0))


func test_what_a_clip_moves_is_refused_even_at_rest() -> void:
	_build()
	var clip: Animation = Animation.new()
	var track: int = clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, ^"Left/Crate:position")
	clip.track_insert_key(track, 0.0, Vector3(1, 0, 0))
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"carry", clip)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.add_animation_library(&"", library)
	_yard.add_child(player)

	var answer: Dictionary = _edits.move(_yard, {"node": "Left/Crate", "by": [1, 0, 0]})

	assert_str(str(answer.get("error", ""))).contains("carry")


func test_a_copy_a_clip_moves_stops_the_others_being_moved() -> void:
	_build()
	var clip: Animation = Animation.new()
	var track: int = clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, ^"Right/Crate:position")
	clip.track_insert_key(track, 0.0, Vector3(1, 0, 0))
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"carry", clip)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.add_animation_library(&"", library)
	_yard.add_child(player)

	var answer: Dictionary = _edits.move(_yard, {"node": "Left/Crate", "by": [1, 0, 0]})

	assert_str(str(answer.get("error", ""))).contains("carry")
	assert_vector(_crate("Left").position).is_equal(Vector3(1, 0, 0))


func test_a_camera_is_left_to_the_camera_command() -> void:
	_build()
	var eye: Camera3D = Camera3D.new()
	eye.name = "Eye"
	_yard.add_child(eye)
	eye.owner = _yard

	assert_dict(_edits.move(_yard, {"node": "Eye", "by": [1, 0, 0]})).contains_keys(["error"])


func test_copies_are_found_under_a_root_that_is_nowhere() -> void:
	_build(true)

	var answer: Dictionary = _edits.move(_yard, {"node": "Left/Crate", "by": [0, 0, 2]})

	assert_int(answer["places"]).is_equal(2)
	assert_vector(_crate("Right").position).is_equal(Vector3(1, 0, 2))


func test_a_node_with_no_line_of_its_own_is_still_known_to_have_been_moved() -> void:
	_build()
	(_yard.get_node("Left") as Node3D).position = Vector3(2, 0, 0)

	assert_dict(_edits.move(_yard, {"node": "Left", "by": [1, 0, 0]})).contains_keys(["error"])


func test_a_placement_written_another_way_since_is_not_overwritten() -> void:
	_build()
	var answer: Dictionary = _edits.move(_yard, {"node": "Left/Crate", "by": [0, 1, 0]})
	var edited: PackedStringArray = FileAccess.get_file_as_string(_crate_file).split("\n")
	for i: int in edited.size():
		if edited[i].begins_with("transform = "):
			edited[i] = "position = Vector3(3, 0, 0)"
	var file: FileAccess = FileAccess.open(_crate_file, FileAccess.WRITE)
	file.store_string("\n".join(edited))
	file.close()

	assert_str(ShotSave.save_prop(answer)).contains("restart")

	assert_str(FileAccess.get_file_as_string(_crate_file)).contains("Vector3(3, 0, 0)")


func test_a_spot_in_the_picture_names_what_is_there() -> void:
	_build()
	var eye: Camera3D = Camera3D.new()
	eye.position = Vector3(1, 0, 6)
	_yard.add_child(eye)
	eye.make_current()

	var hits: Array[Dictionary] = _edits.at(_yard, eye, Vector2(0.5, 0.5))

	assert_int(hits.size()).is_equal(1)
	assert_str(hits[0]["node"]).is_equal("Left")
	assert_array(hits[0]["or"]).contains_exactly(["Left/Crate"])


func test_another_viewport_is_not_in_the_picture() -> void:
	_build()
	var eye: Camera3D = Camera3D.new()
	eye.position = Vector3(1, 0, 6)
	_yard.add_child(eye)
	eye.make_current()
	var apart: SubViewport = SubViewport.new()
	apart.own_world_3d = true
	_yard.add_child(apart)
	var other: Node3D = _yard.get_node("Left") as Node3D
	_yard.remove_child(other)
	apart.add_child(other)

	assert_array(_edits.at(_yard, eye, Vector2(0.5, 0.5))).is_empty()
