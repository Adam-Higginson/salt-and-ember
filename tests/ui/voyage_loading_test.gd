extends GameTestSuite


func _panel() -> VoyageLoading:
	var panel: VoyageLoading = VoyageLoading.new()
	auto_free(panel)
	add_child(panel)
	return panel


func test_only_the_painting_is_smoothed() -> void:
	var panel: VoyageLoading = _panel()
	var painting: Control = panel.get_node("Painting") as Control
	assert_int(painting.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_LINEAR)
	assert_bool(painting.show_behind_parent).is_true()
	# The caption and bar are drawn by the panel itself, on the project's filter.
	assert_int(panel.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_PARENT_NODE)


func test_the_painting_layer_stays_the_size_of_the_panel() -> void:
	var panel: VoyageLoading = _panel()
	var painting: Control = panel.get_node("Painting") as Control
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.size = Vector2(480, 300)
	assert_vector(painting.position).is_equal(Vector2.ZERO)
	assert_vector(painting.size).is_equal(Vector2(480, 300))


func test_the_painting_covers_any_shape_of_screen_centred() -> void:
	var source: Vector2 = VoyageLoading.DUSK.get_size()
	for area: Vector2 in [Vector2(480, 270), Vector2(480, 300), Vector2(640, 270)]:
		var shown: Rect2 = VoyageLoading.cover(area)
		assert_bool(shown.grow(0.01).encloses(Rect2(Vector2.ZERO, area))).is_true()
		assert_vector(shown.get_center()).is_equal_approx(area / 2.0, Vector2.ONE * 0.01)
		assert_float(shown.size.aspect()).is_equal_approx(source.aspect(), 0.001)
