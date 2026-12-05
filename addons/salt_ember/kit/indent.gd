@tool
class_name SeIndent
extends MarginContainer
## Rows that belong under the one above (a chapter's moments, a conversation's
## parts), set in a step.


func _init(steps: int = 1) -> void:
	add_theme_constant_override(&"margin_left", SeStyle.px(SeStyle.SPACE_L * steps))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## A row, or anything else, set in [param steps] steps.
static func wrap(child: Control, steps: int = 1) -> SeIndent:
	var indent: SeIndent = SeIndent.new(steps)
	indent.add_child(child)
	return indent
