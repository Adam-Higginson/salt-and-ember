class_name InventoryCard
extends Control
## The card that opens beside the slot you pick in the inventory screen
## (#546): a paper label with the thing's name, its facts and a little lore.

const WIDTH: float = 118.0
const PAD: float = 6.0
const GAP: float = 3.0
## The game's own faces: the signs' capitals for the name, the books' old print
## for the rest.
const TITLE_FONT: Font = preload("res://assets/fonts/title_font.tres")
const BODY_FONT: Font = preload("res://assets/fonts/book_font.tres")
const TITLE_SIZE: int = 9
const TEXT_SIZE: int = 9
const PAPER: Color = Color(0.93, 0.87, 0.72)
const INK: Color = Color(0.3, 0.18, 0.1)
const RUBRIC: Color = Color(0.48, 0.14, 0.08)
const BRASS: Color = Color(0.7, 0.5, 0.22)

var _note: InventoryNote = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


## Shows [param note] beside [param slot] (a rectangle on the screen), on
## whichever side has room, and never off the screen.
func show_note(note: InventoryNote, slot: Rect2) -> void:
	_note = note
	size = Vector2(WIDTH, _height())
	var screen: Vector2 = get_viewport_rect().size
	var at: Vector2 = Vector2(slot.end.x + GAP, slot.position.y)
	if at.x + size.x > screen.x:
		at.x = slot.position.x - GAP - size.x
	# Over the boxes along the bottom it sits above, leaving them in sight.
	if at.y + size.y > screen.y - GAP:
		at = Vector2(slot.get_center().x - size.x / 2.0, slot.position.y - GAP - size.y)
	position = Vector2(clampf(at.x, GAP, screen.x - size.x - GAP),
			clampf(at.y, GAP, screen.y - size.y - GAP)).round()
	show()
	queue_redraw()


## What it says, or null while it's away.
func note() -> InventoryNote:
	return _note if visible else null


func _draw() -> void:
	if _note == null:
		return
	var box: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(Vector2(2.0, 2.0), size), Color(0.0, 0.0, 0.0, 0.4))
	draw_rect(box, PAPER)
	draw_rect(box.grow(-0.5), INK, false, 1.0)
	draw_rect(box.grow(-2.5), BRASS, false, 1.0)
	var y: float = _write(_note.title, TITLE_FONT, TITLE_SIZE, RUBRIC, PAD)
	if not _note.stats.is_empty():
		y += GAP
		for stat: String in _note.stats:
			y = _write(stat, BODY_FONT, TEXT_SIZE, INK, y)
	if not _note.lore.is_empty():
		y += GAP
		draw_line(Vector2(PAD, y), Vector2(size.x - PAD, y), BRASS, 1.0)
		_write(_note.lore, BODY_FONT, TEXT_SIZE, INK.lightened(0.12), y + GAP)


# Writes [param text] from [param top] down and returns where it ends.
func _write(
		text: String, font: Font, font_size: int, colour: Color, top: float
) -> float:
	var width: float = WIDTH - 2.0 * PAD
	draw_multiline_string(font, Vector2(PAD, top + font.get_ascent(font_size)), text,
			HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1, colour)
	return top + _text_height(text, font, font_size)


func _text_height(text: String, font: Font, font_size: int) -> float:
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT,
			WIDTH - 2.0 * PAD, font_size).y


func _height() -> float:
	var height: float = 2.0 * PAD + _text_height(_note.title, TITLE_FONT, TITLE_SIZE)
	if not _note.stats.is_empty():
		height += GAP
		for stat: String in _note.stats:
			height += _text_height(stat, BODY_FONT, TEXT_SIZE)
	if not _note.lore.is_empty():
		height += 2.0 * GAP + _text_height(_note.lore, BODY_FONT, TEXT_SIZE)
	return height
