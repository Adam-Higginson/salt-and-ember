extends GameTestSuite
## Tests for taking a shot's picture: how long its view keeps drawing. Nothing
## is drawn here (headless), so the frames are announced by hand.


func test_the_view_is_drawn_every_frame_waited_for_then_stops() -> void:
	var picture: ShotPicture = ShotPicture.new()
	auto_free(picture)
	add_child(picture)
	picture.frames_to_wait = 3
	var view: SubViewport = picture.get_node("ShotView") as SubViewport
	var world: World3D = World3D.new()

	picture.take(world, ShotPose.new())

	for frame: int in 2:
		RenderingServer.frame_post_draw.emit()
		assert_int(view.render_target_update_mode).is_equal(SubViewport.UPDATE_ALWAYS)
	RenderingServer.frame_post_draw.emit()
	assert_int(view.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)
