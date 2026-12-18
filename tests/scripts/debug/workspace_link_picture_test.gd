extends GameTestSuite
## A saved picture can still be no use to look at: a camera inside geometry
## fills the frame with one flat colour and the reply would call it fine (#616).


func _filled(colour: Color, wide: int = 320, high: int = 180) -> Image:
	var image: Image = Image.create(wide, high, false, Image.FORMAT_RGBA8)
	image.fill(colour)
	return image


## Half flat, half a spread of colours, so the flat share is measurable.
func _part_flat(share: float) -> Image:
	var wide: int = 320
	var high: int = 180
	var image: Image = Image.create(wide, high, false, Image.FORMAT_RGBA8)
	var flat_to: int = int(float(high) * share)
	for y: int in range(high):
		for x: int in range(wide):
			if y < flat_to:
				image.set_pixel(x, y, Color(0.05, 0.08, 0.2))
			else:
				image.set_pixel(x, y, Color(float(x) / float(wide), float(y) / float(high), 0.5))
	return image


func test_a_frame_of_one_colour_is_doubted() -> void:
	var said: String = WorkspaceLink.doubt_about(_filled(Color(0.05, 0.08, 0.2)))
	assert_str(said).is_not_empty()


func test_an_empty_image_is_doubted() -> void:
	assert_str(WorkspaceLink.doubt_about(null)).is_not_empty()
	assert_str(WorkspaceLink.doubt_about(Image.new())).is_not_empty()


func test_a_black_frame_is_doubted() -> void:
	assert_str(WorkspaceLink.doubt_about(_filled(Color(0, 0, 0)))).is_not_empty()


func test_a_frame_with_plenty_in_it_is_not_doubted() -> void:
	# A quarter flat is under the threshold: a wide sky must not cry wolf.
	assert_str(WorkspaceLink.doubt_about(_part_flat(0.25))).is_empty()


func test_a_mostly_blocked_frame_is_doubted() -> void:
	assert_str(WorkspaceLink.doubt_about(_part_flat(0.6))).is_not_empty()


func test_measuring_reports_the_flat_share() -> void:
	var read: Vector2 = WorkspaceLink.measure(_filled(Color(0.05, 0.08, 0.2)))
	assert_float(read.x).is_greater(0.9)
	var mixed: Vector2 = WorkspaceLink.measure(_part_flat(0.25))
	assert_float(mixed.x).is_less(0.35)


func test_light_tells_black_from_bright() -> void:
	var dark: Vector2 = WorkspaceLink.measure(_filled(Color(0, 0, 0)))
	var bright: Vector2 = WorkspaceLink.measure(_filled(Color(1, 1, 1)))
	assert_float(dark.y).is_less(bright.y)


func test_a_picture_answer_carries_the_doubt() -> void:
	var said: Dictionary = LinkMessages.picture("res://a.png", "", "looks flat")
	assert_str(str(said["warning"])).is_equal("looks flat")
	# Nothing to warn about leaves the field out, so every other picture
	# answers exactly as it did before this.
	assert_bool(LinkMessages.picture("res://a.png").has("warning")).is_false()
	assert_bool(LinkMessages.picture("res://a.png", "went wrong").has("warning")).is_false()
