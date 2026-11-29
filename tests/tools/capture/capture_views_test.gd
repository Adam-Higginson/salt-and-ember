extends GameTestSuite
## Tests for tools/capture/capture_views.gd and capture_toggle.gd: reading the
## capture tool's views from a scene and from JSON, and its toggles.


func _scene() -> Node3D:
	var root: Node3D = auto_free(Node3D.new())
	var deck: Node3D = Node3D.new()
	deck.name = "Deck"
	root.add_child(deck)
	var marker: Marker3D = Marker3D.new()
	marker.name = "HeroView"
	marker.position = Vector3(1, 2, 3)
	marker.set_meta("fov", 42.0)
	deck.add_child(marker)
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 75.0
	camera.far = 900.0
	root.add_child(camera)
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.name = "Lamp"
	root.add_child(lamp)
	return root


func test_views_come_from_markers_and_cameras_by_name() -> void:
	var root: Node3D = _scene()
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_nodes(
			root, ["HeroView", "Camera"], 60.0, errors)
	assert_array(errors).is_empty()
	assert_int(views.size()).is_equal(2)
	assert_str(views[0].view_name).is_equal("HeroView")
	assert_float(views[0].fov).is_equal(42.0)
	assert_float(views[1].fov).is_equal(75.0)
	assert_float(views[1].far).is_equal(900.0)


func test_a_marker_without_a_fov_uses_the_default() -> void:
	var root: Node3D = _scene()
	root.get_node("Deck/HeroView").remove_meta("fov")
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_nodes(root, ["HeroView"], 50.0, errors)
	assert_float(views[0].fov).is_equal(50.0)


func test_a_view_follows_its_marker_in_the_world() -> void:
	var root: Node3D = _scene()
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_nodes(root, ["HeroView"], 60.0, errors)
	add_child(root)
	root.position = Vector3(10, 0, 0)
	assert_vector(views[0].world_transform().origin).is_equal(Vector3(11, 2, 3))
	remove_child(root)


func test_a_node_path_works_as_well_as_a_name() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_nodes(
			_scene(), ["Deck/HeroView"], 60.0, errors)
	assert_array(errors).is_empty()
	assert_str(views[0].view_name).is_equal("HeroView")


func test_the_scene_view_uses_the_scene_camera() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_nodes(
			_scene(), ["scene"], 60.0, errors)
	assert_array(errors).is_empty()
	assert_bool(views[0].use_scene_camera).is_true()


func test_a_missing_view_is_an_error_that_lists_what_exists() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_nodes(
			_scene(), ["Nowhere", "HeroView"], 60.0, errors)
	assert_int(errors.size()).is_equal(1)
	assert_str(errors[0]).contains("Nowhere")
	assert_str(errors[0]).contains("HeroView")
	assert_str(errors[0]).contains("Camera")
	# The good one is still read.
	assert_int(views.size()).is_equal(1)


func test_a_node_that_is_not_a_camera_or_marker_is_an_error() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_nodes(_scene(), ["Lamp"], 60.0, errors)
	assert_int(errors.size()).is_equal(1)
	assert_array(views).is_empty()


func test_json_views_look_at_their_target() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_json(
			'[{"name": "a", "position": [0, 2, 10], "look_at": [0, 2, 0], "fov": 50}]',
			60.0, errors)
	assert_array(errors).is_empty()
	assert_int(views.size()).is_equal(1)
	assert_float(views[0].fov).is_equal(50.0)
	assert_vector(views[0].transform.origin).is_equal(Vector3(0, 2, 10))
	# A camera looks along -Z, so looking at -Z from +10 is no turn at all.
	assert_vector(-views[0].transform.basis.z).is_equal_approx(Vector3(0, 0, -1), Vector3.ONE * 0.001)


func test_json_can_be_an_object_with_a_views_list_and_a_transform() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_json(
			'{"views": [{"name": "t", "transform": [1,0,0, 0,1,0, 0,0,1, 4,5,6]}]}',
			60.0, errors)
	assert_array(errors).is_empty()
	assert_vector(views[0].transform.origin).is_equal(Vector3(4, 5, 6))
	assert_float(views[0].fov).is_equal(60.0)


func test_a_json_transform_is_read_as_rows_of_the_rotation_matrix() -> void:
	var errors: PackedStringArray = []
	# A quarter turn about Y: the camera's -Z ends up pointing along -X.
	var views: Array[CaptureView] = CaptureViews.from_json(
			'[{"name": "t", "transform": [0,0,1, 0,1,0, -1,0,0, 1,2,3]}]', 60.0, errors)
	assert_array(errors).is_empty()
	assert_vector(-views[0].transform.basis.z).is_equal_approx(
			Vector3(-1, 0, 0), Vector3.ONE * 0.001)
	assert_vector(views[0].transform.origin).is_equal(Vector3(1, 2, 3))


func test_looking_straight_down_still_works() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_json(
			'[{"name": "down", "position": [0, 10, 0], "look_at": [0, 0, 0]}]', 60.0, errors)
	assert_array(errors).is_empty()
	assert_vector(-views[0].transform.basis.z).is_equal_approx(Vector3.DOWN, Vector3.ONE * 0.001)


func test_bad_json_entries_are_errors_and_the_rest_are_kept() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_json(
			'[{"position": [0,0,0], "look_at": [0,0,1]},'
			+ '{"name": "no_target", "position": [0,0,0]},'
			+ '{"name": "same", "position": [1,1,1], "look_at": [1,1,1]},'
			+ '{"name": "short", "transform": [1, 2]},'
			+ '"text",'
			+ '{"name": "ok", "position": [0,0,0], "look_at": [0,0,1]}]', 60.0, errors)
	assert_int(errors.size()).is_equal(5)
	assert_int(views.size()).is_equal(1)
	assert_str(views[0].view_name).is_equal("ok")


func test_json_that_is_not_a_list_is_an_error() -> void:
	var errors: PackedStringArray = []
	assert_array(CaptureViews.from_json("not json", 60.0, errors)).is_empty()
	assert_array(CaptureViews.from_json('{"a": 1}', 60.0, errors)).is_empty()
	assert_int(errors.size()).is_equal(2)


func test_a_missing_views_file_is_an_error() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_file(
			"res://tests/fixtures/no_such_views.json", 60.0, errors)
	assert_array(views).is_empty()
	assert_int(errors.size()).is_equal(1)


func test_the_example_views_file_reads_cleanly() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_file(
			"res://tools/capture/example_views.json", 60.0, errors)
	assert_array(errors).is_empty()
	assert_int(views.size()).is_equal(2)


func test_views_that_would_share_a_file_name_are_refused() -> void:
	var errors: PackedStringArray = []
	var views: Array[CaptureView] = CaptureViews.from_json(
			'[{"name": "Wide Shot", "position": [0,0,0], "look_at": [0,0,1]},'
			+ '{"name": "wide-shot", "position": [0,0,0], "look_at": [0,0,1]}]', 60.0, errors)
	assert_str(CaptureViews.duplicate_error(views)).is_not_empty()
	views.pop_back()
	assert_str(CaptureViews.duplicate_error(views)).is_empty()


func test_toggles_find_a_node_with_a_bool_property() -> void:
	var root: Node3D = _scene()
	var errors: PackedStringArray = []
	var toggles: Array[CaptureToggle] = CaptureToggle.resolve(root, [
			{"path": "Lamp", "property": "visible"}], errors)
	assert_array(errors).is_empty()
	toggles[0].apply(false)
	assert_bool((root.get_node("Lamp") as Node3D).visible).is_false()
	toggles[0].apply(true)
	assert_bool((root.get_node("Lamp") as Node3D).visible).is_true()
	assert_str(toggles[0].describe()).is_equal("Lamp:visible")


func test_toggles_report_a_missing_node_or_a_property_that_is_not_a_bool() -> void:
	var errors: PackedStringArray = []
	var toggles: Array[CaptureToggle] = CaptureToggle.resolve(_scene(), [
			{"path": "Ghost", "property": "visible"},
			{"path": "Lamp", "property": "light_energy"},
			{"path": "Lamp", "property": "nonsense"}], errors)
	assert_array(toggles).is_empty()
	assert_int(errors.size()).is_equal(3)
