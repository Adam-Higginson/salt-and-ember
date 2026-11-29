extends GameTestSuite
## Tests for tools/capture/capture_sheet.gd and capture_font.gd: the layout of
## the comparison sheet, and that it draws. No rendering is needed; Image
## works headless.


func _sheet(rows: int, cols: int) -> CaptureSheet:
	var sheet: CaptureSheet = CaptureSheet.new()
	sheet.row_count = rows
	sheet.column_count = cols
	sheet.cell_size = Vector2i(320, 180)
	sheet.label_width = 100
	return sheet


## Colours stored in 8 bits come back a hair off, so compare loosely.
func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


func test_the_grid_has_one_cell_per_row_and_column() -> void:
	var sheet: CaptureSheet = _sheet(3, 2)
	var rects: Array[Rect2i] = []
	for row: int in 3:
		for col: int in 2:
			var rect: Rect2i = sheet.cell_rect(row, col)
			assert_vector(rect.size).is_equal(Vector2i(320, 180))
			rects.append(rect)
	for i: int in rects.size():
		for j: int in range(i + 1, rects.size()):
			assert_bool(rects[i].intersects(rects[j])).is_false()


func test_cells_step_by_the_cell_size_and_the_gap() -> void:
	var sheet: CaptureSheet = _sheet(2, 2)
	var first: Rect2i = sheet.cell_rect(0, 0)
	assert_int(sheet.cell_rect(0, 1).position.x - first.position.x).is_equal(
			320 + CaptureSheet.GAP)
	assert_int(sheet.cell_rect(1, 0).position.y - first.position.y).is_equal(
			180 + CaptureSheet.GAP)
	assert_int(first.position.x).is_equal(CaptureSheet.MARGIN + 100 + CaptureSheet.GAP)


func test_the_sheet_is_just_big_enough_for_its_last_cell() -> void:
	var sheet: CaptureSheet = _sheet(3, 3)
	var size: Vector2i = sheet.sheet_size()
	var last: Rect2i = sheet.cell_rect(2, 2)
	assert_int(size.x).is_equal(last.end.x + CaptureSheet.MARGIN)
	assert_int(size.y).is_equal(last.end.y + CaptureSheet.MARGIN)


func test_headers_sit_above_the_cells_and_labels_beside_the_rows() -> void:
	var sheet: CaptureSheet = _sheet(2, 2)
	var header: Rect2i = sheet.header_rect(1)
	var cell: Rect2i = sheet.cell_rect(0, 1)
	assert_int(header.position.x).is_equal(cell.position.x)
	assert_int(header.end.y).is_less(cell.position.y)
	assert_int(sheet.title_rect().end.y).is_less_equal(sheet.caption_rect().position.y)
	assert_int(sheet.caption_rect().end.y).is_less(header.position.y)
	var label: Rect2i = sheet.label_rect(1)
	assert_int(label.position.y).is_equal(sheet.cell_rect(1, 0).position.y)
	assert_int(label.end.x).is_less(sheet.cell_rect(1, 0).position.x)


func test_a_picture_is_fitted_to_its_cell_with_its_proportions_kept() -> void:
	var wide: Rect2i = CaptureSheet.fit_rect(Vector2i(1600, 900), Vector2i(320, 180))
	assert_vector(wide.size).is_equal(Vector2i(320, 180))
	var tall: Rect2i = CaptureSheet.fit_rect(Vector2i(500, 1000), Vector2i(320, 180))
	assert_vector(tall.size).is_equal(Vector2i(90, 180))
	assert_int(tall.position.x).is_equal(115)
	var small: Rect2i = CaptureSheet.fit_rect(Vector2i(160, 90), Vector2i(320, 180))
	assert_vector(small.size).is_equal(Vector2i(320, 180))


func test_the_cell_follows_the_shots_proportions() -> void:
	assert_vector(CaptureSheet.cell_for(Vector2i(1600, 900), 640)).is_equal(Vector2i(640, 360))
	assert_vector(CaptureSheet.cell_for(Vector2i(1000, 1000), 400)).is_equal(Vector2i(400, 400))
	assert_vector(CaptureSheet.cell_for(Vector2i.ZERO, 640)).is_equal(Vector2i(640, 360))


func test_build_makes_an_image_of_the_laid_out_size_with_the_pictures_in_place() -> void:
	var sheet: CaptureSheet = _sheet(2, 2)
	var red: Image = Image.create(160, 90, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	var pictures: Array = [[red, null], [null, red]]
	var image: Image = sheet.build("TITLE", "caption", ["BEFORE", "AFTER"],
			["one", "two"], pictures)
	assert_vector(image.get_size()).is_equal(sheet.sheet_size())
	var in_first: Rect2i = sheet.cell_rect(0, 0)
	var middle: Vector2i = in_first.get_center()
	assert_bool(_close(image.get_pixel(middle.x, middle.y), Color.RED)).is_true()
	var empty: Rect2i = sheet.cell_rect(0, 1)
	var corner: Color = image.get_pixel(empty.position.x + 2, empty.position.y + 2)
	assert_bool(_close(corner, CaptureSheet.PLACEHOLDER)).is_true()
	var gap: Vector2i = Vector2i(sheet.cell_rect(0, 0).end.x + 4, in_first.get_center().y)
	assert_bool(_close(image.get_pixel(gap.x, gap.y), CaptureSheet.BACKGROUND)).is_true()


func test_text_is_measured_and_cut_to_fit() -> void:
	assert_int(CaptureFont.text_width("", 3)).is_equal(0)
	assert_int(CaptureFont.text_width("AB", 2)).is_equal((2 * 6 - 1) * 2)
	assert_str(CaptureFont.fit("SHORT", 1000, 3)).is_equal("SHORT")
	var cut: String = CaptureFont.fit("A VERY LONG LABEL INDEED", 120, 2)
	assert_str(cut).ends_with("...")
	assert_int(CaptureFont.text_width(cut, 2)).is_less_equal(120)


func test_drawing_text_marks_pixels_and_stays_inside_the_image() -> void:
	var image: Image = Image.create(40, 20, false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	CaptureFont.draw(image, "Hi |", Vector2i(2, 2), 2, Color.WHITE)
	# The top of the H's left stem.
	assert_bool(_close(image.get_pixel(2, 2), Color.WHITE)).is_true()
	# Drawing off the edge must not fail.
	CaptureFont.draw(image, "OVERFLOWING TEXT", Vector2i(30, 15), 3, Color.WHITE)
	assert_vector(image.get_size()).is_equal(Vector2i(40, 20))
