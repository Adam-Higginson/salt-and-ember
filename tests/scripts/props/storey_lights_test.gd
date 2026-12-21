extends GameTestSuite
## Tests for StoreyLights: the lights of the floor the eye is not on are put out,
## and come back exactly as they were on the stairs, outside or when hidden.

var _house: Node3D
var _lights: StoreyLights
var _upstairs: OmniLight3D
var _downstairs: SpotLight3D
var _camera: Camera3D


func before_test() -> void:
	_house = Node3D.new()
	auto_free(_house)
	_lights = StoreyLights.new()
	_lights.settle_frames = 2
	_upstairs = OmniLight3D.new()
	_upstairs.position = Vector3(1.0, 5.0, 0.0)
	_downstairs = SpotLight3D.new()
	_downstairs.position = Vector3(1.0, 2.0, 0.0)
	# A light with its own fade, which must come back unchanged.
	_downstairs.distance_fade_enabled = true
	_downstairs.distance_fade_begin = 12.0
	_downstairs.distance_fade_length = 3.0
	_downstairs.distance_fade_shadow = 9.0
	_lights.upstairs_only = [_upstairs]
	_lights.downstairs_only = [_downstairs]
	_camera = Camera3D.new()
	_house.add_child(_upstairs)
	_house.add_child(_downstairs)
	_house.add_child(_lights)
	_house.add_child(_camera)
	add_child(_house)
	_camera.make_current()


# --- Where the eye is ---------------------------------------------------------

func test_each_floor_away_from_the_stairs_is_its_own_storey() -> void:
	assert_int(_lights.storey_at(Vector3(2.0, 1.5, 0.0))).is_equal(StoreyLights.Storey.DOWNSTAIRS)
	assert_int(_lights.storey_at(Vector3(2.0, 5.0, 0.0))).is_equal(StoreyLights.Storey.UPSTAIRS)


func test_the_stairwell_the_floor_between_and_outside_keep_everything_lit() -> void:
	var stairs: Vector3 = _lights.stairwell.get_center()
	var between: Vector3 = Vector3(2.0, _lights.floor_height, 0.0)
	var outside: Vector3 = _lights.house_bounds.end + Vector3.ONE
	for point: Vector3 in [stairs, between, outside]:
		assert_int(_lights.storey_at(point)).is_equal(StoreyLights.Storey.ALL_LIT)


func test_the_upper_floor_blocks_the_view_except_over_the_stairwell() -> void:
	var kitchen: Vector3 = Vector3(2.0, 1.5, 0.0)
	var above_kitchen: Vector3 = Vector3(2.0, 6.0, 0.0)
	assert_int(_lights.storey_seen(kitchen, above_kitchen)).is_equal(StoreyLights.Storey.DOWNSTAIRS)
	# Beside the stairwell, looking up through its opening at the landing.
	var beside_stairs: Vector3 = Vector3(_lights.stairwell.end.x + 0.5, 1.5, 0.5)
	var landing_above: Vector3 = Vector3(_lights.stairwell.get_center().x, 6.0, 0.5)
	assert_int(_lights.storey_seen(beside_stairs, landing_above)).is_equal(StoreyLights.Storey.ALL_LIT)
	var landing: Vector3 = Vector3(2.0, 5.0, 0.0)
	var down_through_floor: Vector3 = Vector3(2.5, 1.0, 0.0)
	assert_int(_lights.storey_seen(landing, down_through_floor)).is_equal(StoreyLights.Storey.UPSTAIRS)


func test_looking_across_a_floor_at_the_stairs_keeps_everything_lit() -> void:
	var kitchen: Vector3 = Vector3(3.0, 1.5, 0.0)
	var towards_stairs: Vector3 = Vector3(_lights.stairwell.get_center().x, 1.5, 0.0)
	assert_int(_lights.storey_seen(kitchen, towards_stairs)).is_equal(StoreyLights.Storey.ALL_LIT)


# --- Putting lights out -------------------------------------------------------

func test_downstairs_puts_out_only_the_upstairs_lights() -> void:
	_lights.set_storey(StoreyLights.Storey.DOWNSTAIRS)
	assert_bool(_is_out(_upstairs)).is_true()
	assert_bool(_is_out(_downstairs)).is_false()
	_lights.set_storey(StoreyLights.Storey.UPSTAIRS)
	assert_bool(_is_out(_upstairs)).is_false()
	assert_bool(_is_out(_downstairs)).is_true()


func test_every_light_comes_back_with_its_own_fade() -> void:
	_lights.set_storey(StoreyLights.Storey.UPSTAIRS)
	_lights.set_storey(StoreyLights.Storey.DOWNSTAIRS)
	_lights.set_storey(StoreyLights.Storey.ALL_LIT)
	assert_bool(_upstairs.distance_fade_enabled).is_false()
	assert_bool(_downstairs.distance_fade_enabled).is_true()
	assert_float(_downstairs.distance_fade_begin).is_equal(12.0)
	assert_float(_downstairs.distance_fade_length).is_equal(3.0)
	assert_float(_downstairs.distance_fade_shadow).is_equal(9.0)


func test_switching_a_light_on_and_off_still_works_while_it_is_put_out() -> void:
	_lights.set_storey(StoreyLights.Storey.DOWNSTAIRS)
	_upstairs.visible = false
	_lights.set_storey(StoreyLights.Storey.ALL_LIT)
	assert_bool(_upstairs.visible).is_false()
	assert_bool(_is_out(_upstairs)).is_false()


# --- Following the camera -----------------------------------------------------

func test_follows_the_camera_once_the_house_has_settled() -> void:
	_camera.position = Vector3(2.0, 1.5, 0.0)
	_camera.look_at(Vector3(3.0, 1.0, 1.0))
	await _show_afresh()
	assert_int(_lights.storey()).is_equal(StoreyLights.Storey.ALL_LIT)
	await _frames(_lights.settle_frames + 1)
	assert_int(_lights.storey()).is_equal(StoreyLights.Storey.DOWNSTAIRS)
	assert_bool(_is_out(_upstairs)).is_true()
	_camera.position = Vector3(2.0, 5.0, 0.0)
	await _frames(1)
	assert_int(_lights.storey()).is_equal(StoreyLights.Storey.UPSTAIRS)
	_camera.position = _lights.house_bounds.end + Vector3.ONE
	await _frames(1)
	assert_bool(_is_out(_upstairs) or _is_out(_downstairs)).is_false()


func test_a_hidden_house_keeps_every_light_lit_and_settles_again_when_shown() -> void:
	_camera.position = Vector3(2.0, 1.5, 0.0)
	_camera.look_at(Vector3(3.0, 1.0, 1.0))
	await _frames(_lights.settle_frames + 2)
	assert_bool(_is_out(_upstairs)).is_true()
	_lights.visible = false
	await _frames(1)
	assert_bool(_is_out(_upstairs)).is_false()
	_lights.visible = true
	await _frames(1)
	assert_bool(_is_out(_upstairs)).is_false()
	await _frames(_lights.settle_frames + 1)
	assert_bool(_is_out(_upstairs)).is_true()


func test_leaving_the_tree_puts_every_light_back() -> void:
	_lights.set_storey(StoreyLights.Storey.DOWNSTAIRS)
	_house.remove_child(_lights)
	assert_bool(_is_out(_upstairs)).is_false()
	_lights.free()


func _is_out(light: Light3D) -> bool:
	return light.distance_fade_enabled and light.distance_fade_begin == 0.0 \
			and light.distance_fade_length < 0.1


## Hides and shows the house, so it starts settling from the next frame.
func _show_afresh() -> void:
	_lights.visible = false
	await _frames(1)
	_lights.visible = true
	await _frames(1)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame
