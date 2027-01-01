extends GameTestSuite
## Shadows too small to see are left out (#1215), and come back in time to be seen.

var _shadows: SmallShadows
var _camera: Camera3D


func before_test() -> void:
	_shadows = SmallShadows.new()
	add_child(_shadows)
	_shadows.set_process(false)
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.make_current()


func after_test() -> void:
	_shadows.free()
	_camera.free()
	GameSettings.restore_defaults()


func _box(across: float, far: float) -> MeshInstance3D:
	var shape: MeshInstance3D = MeshInstance3D.new()
	auto_free(shape)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3.ONE * across / sqrt(3.0)
	shape.mesh = mesh
	shape.position = Vector3(0.0, 0.0, -far)
	add_child(shape)
	_shadows.meet(shape)
	return shape


func _go_round() -> void:
	for frame: int in SmallShadows.ROUND + 2:
		_shadows._process(0.016)


func test_only_what_looks_small_loses_its_shadow_and_its_own_setting_stands() -> void:
	var reach: float = SmallShadows.reach_of(_camera)
	var small: MeshInstance3D = _box(0.5, 0.5 * reach * 1.3)
	var near: MeshInstance3D = _box(0.5, 0.5 * reach * 0.8)
	var large: MeshInstance3D = _box(5.0, 0.5 * reach * 1.3)
	var pebble: MeshInstance3D = _box(0.01, SmallShadows.ALWAYS * 0.8)
	_go_round()
	assert_bool(_shadows.leaves_out(small)).is_true()
	assert_bool(_shadows.leaves_out(near)).is_false()
	assert_bool(_shadows.leaves_out(large)).is_false()
	assert_bool(_shadows.leaves_out(pebble)).is_false()
	assert_int(small.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func test_a_cut_or_a_telescope_brings_shadows_back_at_once() -> void:
	var far: float = 0.5 * SmallShadows.reach_of(_camera) * 1.5
	var small: MeshInstance3D = _box(0.5, far)
	_go_round()
	assert_bool(_shadows.leaves_out(small)).is_true()
	_camera.fov *= 0.25
	_shadows._process(0.016)
	assert_bool(_shadows.leaves_out(small)).is_false()
	_camera.fov *= 4.0
	_go_round()
	assert_bool(_shadows.leaves_out(small)).is_true()
	_camera.position.z = -far * 0.7
	_shadows._process(0.016)
	assert_bool(_shadows.leaves_out(small)).is_false()


func test_something_carried_along_keeps_its_shadow() -> void:
	var held: MeshInstance3D = _box(0.1, 2.0)
	_go_round()
	_camera.position.z = -200.0
	held.position.z = -202.0
	_shadows._process(0.016)
	assert_bool(_shadows.leaves_out(held)).is_false()


func test_something_flying_up_to_a_still_camera_gets_its_shadow_back() -> void:
	var gull: MeshInstance3D = _box(0.5, SmallShadows.reach_of(_camera))
	# Far more than are measured in one round.
	for i: int in SmallShadows.MEASURED * SmallShadows.ROUND * 2:
		_shadows.meet(_box(0.5, 400.0))
	# One to take them all in, and one to look at them.
	_go_round()
	_go_round()
	assert_bool(_shadows.leaves_out(gull)).is_true()
	gull.position.z = -SmallShadows.ALWAYS * 0.5
	_go_round()
	assert_bool(_shadows.leaves_out(gull)).is_false()


func test_a_second_view_of_the_same_world_keeps_the_shadows_it_shows() -> void:
	var far: float = SmallShadows.reach_of(_camera) * 2.0
	var shape: MeshInstance3D = _box(0.5, far)
	var view: SubViewport = SubViewport.new()
	auto_free(view)
	var eye: Camera3D = Camera3D.new()
	view.add_child(eye)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	eye.global_position = shape.position + Vector3.BACK * 3.0
	_shadows.meet(view)
	_go_round()
	assert_bool(_shadows.leaves_out(shape)).is_true()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_go_round()
	assert_bool(_shadows.leaves_out(shape)).is_true()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_shadows._process(0.016)
	assert_bool(_shadows.leaves_out(shape)).is_false()
	view.own_world_3d = true
	_go_round()
	assert_bool(_shadows.leaves_out(shape)).is_true()


func test_a_shape_that_only_casts_a_shadow_is_left_alone_and_a_freed_one_forgotten() -> void:
	var far: float = SmallShadows.reach_of(_camera) * 2.0
	var shell: MeshInstance3D = _box(0.5, far)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var gone: MeshInstance3D = MeshInstance3D.new()
	add_child(gone)
	_shadows.meet(gone)
	_go_round()
	assert_bool(_shadows.leaves_out(shell)).is_false()
	gone.free()
	_go_round()
	assert_int(_shadows._ids.size()).is_equal(1)
