@tool
class_name SeChipSlot
extends Container
## Holds a chip at the right of whatever room a row has left. It never asks for
## width itself, so a long name can't widen the dock: the name is cut instead,
## and keeps its ▾.

const ARROW: String = " ▾"
const CUT: String = "…"

var chip: Button = Button.new()

var _full: String = ""


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.theme_type_variation = &"SeChip"
	chip.clip_text = true
	add_child(chip)


## Shows [param title] on the chip, as much of it as there's room for.
func show_title(title: String) -> void:
	_full = title
	chip.text = title + ARROW
	queue_sort()


## The whole title, however much of it the chip has room for.
func title() -> String:
	return _full


func _get_minimum_size() -> Vector2:
	return Vector2(0.0, chip.get_combined_minimum_size().y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_fit()


func _fit() -> void:
	var text: String = _full + ARROW
	var letters: int = _full.length()
	while letters > 1 and _width_of(text) > size.x:
		letters -= 1
		text = _full.left(letters).strip_edges() + CUT + ARROW
	chip.text = text
	var wide: float = minf(_width_of(text), size.x)
	fit_child_in_rect(chip, Rect2(size.x - wide, 0.0, wide, size.y))


func _width_of(text: String) -> float:
	var font: Font = chip.get_theme_font(&"font")
	var letters: Vector2 = font.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, chip.get_theme_font_size(&"font_size"))
	# A pixel to spare, or rounding clips the last letter.
	return ceilf(letters.x + chip.get_theme_stylebox(&"normal").get_minimum_size().x) + 1.0
