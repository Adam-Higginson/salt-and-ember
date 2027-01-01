extends GameTestSuite


func _panel() -> VoyageLoading:
	var panel: VoyageLoading = VoyageLoading.new()
	auto_free(panel)
	add_child(panel)
	return panel


func test_only_the_painting_is_smoothed() -> void:
	var panel: VoyageLoading = _panel()
	var painting: Control = panel.get_node("Painting") as Control
	assert_int(painting.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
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
	var source: Vector2 = Vector2(3840, 2160)
	for area: Vector2 in [Vector2(480, 270), Vector2(480, 300), Vector2(640, 270)]:
		var shown: Rect2 = VoyageLoading.cover(area, source)
		assert_bool(shown.grow(0.01).encloses(Rect2(Vector2.ZERO, area))).is_true()
		assert_vector(shown.get_center()).is_equal_approx(area / 2.0, Vector2.ONE * 0.01)
		assert_float(shown.size.aspect()).is_equal_approx(source.aspect(), 0.001)


func test_it_takes_over_from_the_picture_the_engine_starts_with() -> void:
	# Or the picture jumps as the game begins to load.
	assert_str(str(ProjectSettings.get_setting("application/boot_splash/image"))) \
			.is_equal(VoyageLoading.PICTURE)


func test_the_lit_part_and_its_tip_follow_the_progress_without_a_redraw() -> void:
	var panel: VoyageLoading = _panel()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.size = Vector2(480, 300)
	var lit: Node2D = panel.get_node("Lit") as Node2D
	var tip: Node2D = panel.get_node("Tip") as Node2D
	panel.progress = 0.0
	assert_bool(lit.visible).is_false()
	var reached: float = panel.size.x * VoyageLoading.BAR_LEFT.x
	for done: float in [0.2, 0.6, 1.0]:
		panel.progress = done
		assert_bool(lit.visible).is_true()
		assert_float(tip.position.x).is_greater(reached)
		assert_float(lit.position.x + lit.scale.x).is_equal_approx(tip.position.x, 0.01)
		reached = tip.position.x
	assert_float(reached).is_equal_approx(panel.size.x * VoyageLoading.BAR_RIGHT.x, 0.01)


func test_the_game_can_be_drawn_and_played_once_a_place_is_built() -> void:
	var panel: VoyageLoading = _panel()
	var place: Node = auto_free(Node3D.new())
	BuildWatch.always = true
	panel.watch(place, 0.5)
	BuildWatch.always = false
	# Half a place can't be drawn or answer a click.
	assert_bool(get_tree().root.disable_3d).is_true()
	assert_bool(get_tree().root.gui_disable_input).is_true()
	add_child(place)
	panel.settle()
	assert_bool(get_tree().root.disable_3d).is_false()
	assert_bool(get_tree().root.gui_disable_input).is_false()


func test_long_set_up_lets_frames_be_drawn_only_while_a_place_is_built() -> void:
	var drawn: Array[int] = [0]
	var watch: BuildWatch = BuildWatch.new(get_tree().root,
			func(_share: float, _delta: float) -> void: drawn[0] += 1)
	BuildWatch.breathe()
	var place: Node = auto_free(Node3D.new())
	BuildWatch.always = true
	watch.watch(place)
	BuildWatch.always = false
	BuildWatch.breathe()
	assert_int(drawn[0]).override_failure_message("drew before one was due").is_equal(0)
	watch._drawn_at -= BuildWatch.FRAME_MS * 2
	BuildWatch.breathe()
	assert_int(drawn[0]).is_equal(1)
	watch.settle()
	watch._drawn_at -= BuildWatch.FRAME_MS * 2
	BuildWatch.breathe()
	assert_int(drawn[0]).is_equal(1)


func test_what_a_place_makes_for_itself_lets_frames_be_drawn_until_it_is_settled() -> void:
	var drawn: Array[int] = [0]
	var watch: BuildWatch = BuildWatch.new(get_tree().root,
			func(_share: float, _delta: float) -> void: drawn[0] += 1)
	var place: Node = auto_free(Node3D.new())
	BuildWatch.always = true
	watch.watch(place)
	BuildWatch.always = false
	watch.watch_what_it_makes()
	add_child(place)
	watch._drawn_at -= BuildWatch.FRAME_MS * 2
	place.add_child(Node3D.new())
	assert_int(drawn[0]).is_equal(1)
	watch.settle()
	watch._drawn_at -= BuildWatch.FRAME_MS * 2
	place.add_child(Node3D.new())
	assert_int(drawn[0]).is_equal(1)


func test_a_slow_part_is_noted_without_the_time_spent_drawing() -> void:
	var watch: BuildWatch = BuildWatch.new(get_tree().root,
			func(_share: float, _delta: float) -> void: OS.delay_msec(150))
	var place: Node = auto_free(Node3D.new())
	var slow: Node = Node.new()
	slow.name = "Slow"
	place.name = "Place"
	var quick: Node = Node.new()
	quick.name = "Quick"
	place.add_child(slow)
	place.add_child(quick)
	# Before the watch hears it, so it counts as this part's own.
	slow.ready.connect(func() -> void: OS.delay_msec(BuildWatch.SLOW_MS + 50))
	BuildWatch.always = true
	watch.watch(place)
	BuildWatch.always = false
	add_child(place)
	watch.settle()
	assert_array(watch.slow_parts.keys()).contains_exactly(["Place/Slow"])
	assert_int(watch.slowest_frame).is_greater_equal(150)


func test_slow_frames_leave_most_of_the_time_for_building() -> void:
	var drawing: Array[int] = [0]
	var watch: BuildWatch = BuildWatch.new(get_tree().root,
			func(_share: float, _delta: float) -> void:
				OS.delay_msec(60)
				drawing[0] += 60)
	var place: Node = auto_free(Node3D.new())
	BuildWatch.always = true
	watch.watch(place)
	BuildWatch.always = false
	var began: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 900:
		OS.delay_msec(2)
		BuildWatch.breathe()
	watch.settle()
	assert_int(drawing[0]).is_greater(0)
	assert_int(drawing[0]).is_less((Time.get_ticks_msec() - began) / 2)


func test_the_bar_moves_on_while_a_place_is_being_built() -> void:
	var panel: VoyageLoading = _panel()
	panel.progress = 0.5
	var place: Node3D = auto_free(Node3D.new())
	for _part: int in 4:
		place.add_child(Node3D.new())
	BuildWatch.always = true
	panel.watch(place, 0.5)
	BuildWatch.always = false
	# As if each part had taken long enough for a frame.
	panel._watch._drawn_at -= BuildWatch.FRAME_MS * 2
	add_child(place)
	assert_float(panel.progress).is_greater(0.5)
	assert_float(panel.progress).is_less_equal(1.0)
	panel.settle()
