extends GameTestSuite
## Portal rendering follows output pixels and stays live if any corner can still be seen.


func test_window_resolution_follows_the_output_instead_of_the_ui_canvas() -> void:
	var pane: PortalWindow = PortalWindow.new()
	auto_free(pane)
	var surface: Window = Window.new()
	auto_free(surface)
	surface.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	surface.content_scale_size = Vector2i(320, 180)
	surface.size = surface.content_scale_size * 3
	pane.resolution = 1.0
	assert_vector(pane.render_size(surface)).is_equal(surface.size)
	pane.resolution = 0.5
	assert_vector(pane.render_size(surface)).is_equal(surface.size / 2)


func test_a_partial_obstruction_keeps_the_view_live() -> void:
	var pane: PortalWindow = PortalWindow.new()
	auto_free(pane)
	add_child(pane)
	var wall: StaticBody3D = StaticBody3D.new()
	auto_free(wall)
	add_child(wall)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(2, 2, 0.1)
	shape.shape = box
	wall.add_child(shape)
	pane.blocker = shape
	var eye: Vector3 = Vector3(0, 0, 4)
	wall.position = eye * 0.5
	assert_bool(pane.is_obscured_from(eye)).is_true()
	wall.position.x = 0.9
	assert_bool(pane.is_obscured_from(eye)).is_false()
	wall.position = -eye
	assert_bool(pane.is_obscured_from(eye)).is_false()
