@tool
class_name SeChip
extends Button
## A small rounded button for one thing attached to something else ("Wide · cut").
## Clicking it opens whatever changes it. Its tone says what kind of thing it is
## (see [SeEntryStyle]).


func _init(label: String = "", tone: StringName = &"SeChipPlain", chip_icon: Texture2D = null,
		hint: String = "") -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	set_content(label, tone, chip_icon, hint)


func set_content(label: String, tone: StringName = &"SeChipPlain",
		chip_icon: Texture2D = null, hint: String = "") -> void:
	text = label
	theme_type_variation = tone
	icon = chip_icon
	tooltip_text = hint
