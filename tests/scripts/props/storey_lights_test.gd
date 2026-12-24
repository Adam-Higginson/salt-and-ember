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


func test_a_view_away_from_the_stairwell_keeps_to_its_floor() -> void:
	var kitchen: Vector3 = Vector3(2.0, 1.5, 0.0)
	assert_int(_lights.storey_seen(_view(kitchen, Vector3(3.5, 1.0, 1.0)))) \
			.is_equal(StoreyLights.Storey.DOWNSTAIRS)
	var landing: Vector3 = Vector3(2.0, 5.0, 0.0)
	assert_int(_lights.storey_seen(_view(landing, Vector3(3.5, 4.5, 1.0)))) \
			.is_equal(StoreyLights.Storey.UPSTAIRS)


func test_seeing_the_opening_from_anywhere_keeps_everything_lit() -> void:
	var opening: Vector3 = _opening_centre()
	var below: Vector3 = Vector3(1.0, 1.5, 1.0)
	assert_int(_lights.storey_seen(_view(below, opening))).is_equal(StoreyLights.Storey.ALL_LIT)
	var above: Vector3 = Vector3(1.0, 5.5, 1.0)
	assert_int(_lights.storey_seen(_view(above, opening))).is_equal(StoreyLights.Storey.ALL_LIT)
	# From the far corner of the kitchen, the stairs and the opening above them
	# fill the far side of a wide view.
	var corner: Vector3 = Vector3(3.5, 1.5, -3.5)
	assert_int(_lights.storey_seen(_view(corner, Vector3(-3.2, 2.0, 3.0)))) \
			.is_equal(StoreyLights.Storey.ALL_LIT)


func test_the_opening_at_the_edge_of_a_view_still_counts() -> void:
	var opening: Vector3 = _opening_centre()
	var below: Vector3 = Vector3(1.0, 1.5, 1.0)
	# Turned away until the opening is just inside the edge of the view.
	var aside: Vector3 = below + (opening - below).rotated(Vector3.UP, deg_to_rad(_camera.fov * 0.6))
	assert_bool(_lights.opening_in_view(_view(below, aside))).is_true()
	var behind: Vector3 = below + (below - opening)
	assert_bool(_lights.opening_in_view(_view(below, behind))).is_false()


# --- Putting lights out -------------------------------------------------------

func test_downstairs_puts_out_only_the_upstairs_lights() -> void:
	_lights.set_storey(StoreyLights.Storey.DOWNSTAIRS)
	assert_bool(_is_out(_upstairs)).is_true()
	assert_bool(_is_out(_downstairs)).is_false()
	_lights.set_storey(StoreyLights.Storey.UPSTAIRS)
	assert_bool(_is_out(_upstairs)).is_false()
	assert_bool(_is_out(_downstairs)).is_true()


func test_a_light_never_seen_from_the_other_floor_goes_out_with_the_opening_in_view() -> void:
	_lights.never_seen_from_downstairs = [_upstairs]
	_lights.upstairs_only = []
	_view(Vector3(2.0, 1.5, 0.0), _opening_centre())
	await _frames(_lights.settle_frames + 2)
	assert_int(_lights.storey()).is_equal(StoreyLights.Storey.ALL_LIT)
	assert_bool(_is_out(_upstairs)).is_true()
	assert_bool(_is_out(_downstairs)).is_false()
	_camera.position = _lights.stairwell.get_center()
	await _frames(1)
	assert_bool(_is_out(_upstairs)).is_false()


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


func test_turning_back_and_forth_at_the_stairs_does_not_flash_the_lights() -> void:
	var eye: Vector3 = Vector3(2.0, 1.5, 0.0)
	var away: Vector3 = Vector3(3.0, 1.0, 1.0)
	_view(eye, away)
	await _frames(_lights.settle_frames + 2)
	assert_bool(_is_out(_upstairs)).is_true()
	for turn: int in 4:
		_view(eye, _opening_centre())
		await _frames(1)
		assert_bool(_is_out(_upstairs)).is_false()
		_view(eye, away)
		await _frames(1)
		assert_bool(_is_out(_upstairs)).is_false()
	await _frames(20)
	assert_bool(_is_out(_upstairs)).is_true()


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


# --- Room for the shadows ------------------------------------------------------

func test_every_lamp_has_the_same_sized_shadow_place_while_the_house_is_shown() -> void:
	var view: Viewport = _lights.get_viewport()
	_lights.visible = false
	await _frames(2)
	var own_map: int = view.positional_shadow_atlas_size
	var own_places: Array[int] = _places(view)
	_lights.visible = true
	await _frames(2)
	var places: Array[int] = _places(view)
	assert_int(places.min()).is_equal(places.max())
	_lights.visible = false
	await _frames(2)
	assert_int(view.positional_shadow_atlas_size).is_equal(own_map)
	assert_array(_places(view)).is_equal(own_places)


func test_leaving_the_tree_gives_the_view_its_own_shadow_map_back() -> void:
	var view: Viewport = _lights.get_viewport()
	_lights.visible = false
	await _frames(2)
	var own_map: int = view.positional_shadow_atlas_size
	var own_places: Array[int] = _places(view)
	_lights.visible = true
	await _frames(2)
	_house.remove_child(_lights)
	assert_int(view.positional_shadow_atlas_size).is_equal(own_map)
	assert_array(_places(view)).is_equal(own_places)
	_lights.free()


func _places(view: Viewport) -> Array[int]:
	var places: Array[int] = []
	for quarter: int in 4:
		places.append(view.get_positional_shadow_atlas_quadrant_subdiv(quarter))
	return places


func _opening_centre() -> Vector3:
	var centre: Vector2 = _lights.opening.get_center()
	return Vector3(centre.x, _lights.floor_height, centre.y)


func _view(eye: Vector3, target: Vector3) -> Camera3D:
	_camera.position = eye
	_camera.look_at(target)
	return _camera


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
