@tool
class_name SeMessageRow
extends SeListRow
## A list row for a sentence that must be read whole, such as a problem: the
## message wraps, with small text under it saying where. One click opens it.


func _init(message: String = "", where: String = "", icon: Texture2D = null) -> void:
	super(message, where, icon)
	one_click = true
	var line: Node = _title.get_parent()
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var at: int = _title.get_index()
	line.remove_child(_title)
	line.remove_child(_secondary)
	column.add_child(_title)
	column.add_child(_secondary)
	line.add_child(column)
	line.move_child(column, at)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.clip_text = false
	_title.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_secondary.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_secondary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_secondary.clip_text = false
	_secondary.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


## Says [param detail] (such as the exact wording) on hover instead.
func set_hint(detail: String) -> void:
	tooltip_text = detail


# The small text has a line of its own: no room to share.
func _fit_secondary() -> void:
	pass
