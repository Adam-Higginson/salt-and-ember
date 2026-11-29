class_name CaptureSheet
extends RefCounted
## A labelled comparison sheet, built with Image alone: a title and a caption
## along the top, a caption over each column, and one row per view with its
## name on the left. The columns are an optional reference, then the shots
## (before and after when the run toggles something).
##
## [method build] draws it. The layout, kept apart so it can be tested without
## pixels, is worked out by the rect functions.

const MARGIN: int = 24
const GAP: int = 16
const BACKGROUND: Color = Color(0.11, 0.11, 0.13)
const PLACEHOLDER: Color = Color(0.2, 0.2, 0.23)
const TEXT: Color = Color(0.93, 0.93, 0.9)
const DIM_TEXT: Color = Color(0.62, 0.62, 0.66)

var row_count: int = 0
var column_count: int = 0
## The size of the box each picture is fitted into.
var cell_size: Vector2i = Vector2i(640, 360)
## How many sheet pixels one font pixel covers.
var text_scale: int = 3
## The width of the column of view names on the left.
var label_width: int = 0


## Returns the height of one line of text, with room around it.
func line_height() -> int:
	return CaptureFont.text_height(text_scale) + text_scale * 3


## Returns the whole sheet's size.
func sheet_size() -> Vector2i:
	var width: int = _grid_left() + column_count * cell_size.x \
			+ maxi(column_count - 1, 0) * GAP + MARGIN
	var height: int = _grid_top() + row_count * cell_size.y \
			+ maxi(row_count - 1, 0) * GAP + MARGIN
	return Vector2i(width, height)


func title_rect() -> Rect2i:
	return Rect2i(MARGIN, MARGIN, sheet_size().x - MARGIN * 2, line_height())


func caption_rect() -> Rect2i:
	return Rect2i(MARGIN, MARGIN + line_height(), sheet_size().x - MARGIN * 2, line_height())


## Returns the strip for the caption over column [param col].
func header_rect(col: int) -> Rect2i:
	return Rect2i(_cell_x(col), _header_top(), cell_size.x, line_height())


## Returns the strip for the name of row [param row].
func label_rect(row: int) -> Rect2i:
	return Rect2i(MARGIN, _cell_y(row), label_width, cell_size.y)


## Returns where the picture for row [param row], column [param col] goes.
func cell_rect(row: int, col: int) -> Rect2i:
	return Rect2i(_cell_x(col), _cell_y(row), cell_size.x, cell_size.y)


## Returns where a picture of [param src] size sits inside [param cell]: as
## large as it can be with its proportions kept, and centred.
static func fit_rect(src: Vector2i, cell: Vector2i) -> Rect2i:
	if src.x <= 0 or src.y <= 0:
		return Rect2i(Vector2i.ZERO, cell)
	var scale: float = minf(float(cell.x) / src.x, float(cell.y) / src.y)
	var size: Vector2i = Vector2i(maxi(roundi(src.x * scale), 1), maxi(roundi(src.y * scale), 1))
	size = Vector2i(mini(size.x, cell.x), mini(size.y, cell.y))
	return Rect2i((cell - size) / 2, size)


## Returns the cell size for pictures of [param shot] size that are
## [param width] wide on the sheet.
static func cell_for(shot: Vector2i, width: int) -> Vector2i:
	if shot.x <= 0 or shot.y <= 0:
		return Vector2i(width, roundi(width * 9.0 / 16.0))
	return Vector2i(width, maxi(roundi(float(width) * shot.y / shot.x), 1))


## Draws the sheet. [param headers] has one caption per column, [param
## row_labels] one name per row, and [param pictures] holds a row of images
## per view, one per column (null leaves "NO IMAGE" in the cell).
func build(title: String, caption: String, headers: PackedStringArray,
		row_labels: PackedStringArray, pictures: Array) -> Image:
	var size: Vector2i = sheet_size()
	var sheet: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(BACKGROUND)
	_text(sheet, title, title_rect(), TEXT)
	_text(sheet, caption, caption_rect(), DIM_TEXT)
	for col: int in column_count:
		_text(sheet, headers[col], header_rect(col), TEXT)
	for row: int in row_count:
		var label: Rect2i = label_rect(row)
		var text_y: int = label.position.y + (label.size.y - line_height()) / 2
		_text(sheet, row_labels[row], Rect2i(label.position.x, text_y, label.size.x,
				line_height()), TEXT)
		var images: Array = pictures[row]
		for col: int in column_count:
			_place(sheet, images[col], cell_rect(row, col))
	return sheet


func _place(sheet: Image, picture: Variant, cell: Rect2i) -> void:
	sheet.fill_rect(cell, PLACEHOLDER)
	if not picture is Image:
		var message: String = "NO IMAGE"
		var pos: Vector2i = cell.position + Vector2i(
				(cell.size.x - CaptureFont.text_width(message, text_scale)) / 2,
				(cell.size.y - CaptureFont.text_height(text_scale)) / 2)
		CaptureFont.draw(sheet, message, pos, text_scale, DIM_TEXT)
		return
	var original: Image = picture
	var source: Image = Image.new()
	source.copy_from(original)
	if source.is_compressed():
		source.decompress()
	source.convert(Image.FORMAT_RGBA8)
	var fit: Rect2i = fit_rect(source.get_size(), cell.size)
	if source.get_size() != fit.size:
		source.resize(fit.size.x, fit.size.y, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(source, Rect2i(Vector2i.ZERO, fit.size), cell.position + fit.position)


func _text(sheet: Image, text: String, rect: Rect2i, color: Color) -> void:
	var shown: String = CaptureFont.fit(text, rect.size.x, text_scale)
	CaptureFont.draw(sheet, shown, rect.position + Vector2i(0, text_scale), text_scale, color)


func _grid_left() -> int:
	return MARGIN + label_width + GAP


func _header_top() -> int:
	return MARGIN + line_height() * 2 + GAP


func _grid_top() -> int:
	return _header_top() + line_height() + GAP


func _cell_x(col: int) -> int:
	return _grid_left() + col * (cell_size.x + GAP)


func _cell_y(row: int) -> int:
	return _grid_top() + row * (cell_size.y + GAP)
