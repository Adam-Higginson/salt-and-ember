@tool
class_name SeButtonGrid
extends GridContainer
## A block of an area's main actions (Play, Stop, ...), two to a row, each as
## wide as its half. Give it [SeCommandButton]s and [SeToggle]s.


func _init(buttons: Array[Control] = []) -> void:
	columns = 2
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 2))
	add_theme_constant_override(&"v_separation", SeStyle.px(SeStyle.SPACE_XS + 2))
	for button: Control in buttons:
		add(button)


func add(button: Control) -> void:
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = SeStyle.px(SeStyle.ROW_HEIGHT)
	var as_button: Button = button as Button
	if as_button != null:
		# A narrow dock wraps a long label: it is never cut off, and never
		# pushes the others out.
		as_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(button)


func se_report() -> Dictionary:
	var shown: Array[Dictionary] = []
	for child: Node in get_children():
		var button: Button = child as Button
		if button == null or not button.visible:
			continue
		var said: Dictionary = {"label": button.text, "enabled": not button.disabled,
				"hint": button.tooltip_text}
		if button.toggle_mode:
			said["on"] = button.button_pressed
		shown.append(said)
	return {"kind": "buttons", "buttons": shown}
