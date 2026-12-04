@tool
class_name SeSectionHeader
extends HBoxContainer
## A heading in an area ("Shots here"), with an optional action on the right.

var _label: Label


func _init(title: String, action: Button = null) -> void:
	_label = Label.new()
	_label.theme_type_variation = &"SeHeading"
	_label.text = title
	_label.uppercase = true
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.clip_text = true
	custom_minimum_size.y = SeStyle.px(SeStyle.ROW_HEIGHT - 6)
	add_child(_label)
	if action != null:
		add_child(action)


func se_report() -> Dictionary:
	return {"kind": "section", "title": _label.text}
