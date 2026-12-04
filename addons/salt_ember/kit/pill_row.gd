@tool
class_name SePillRow
extends HFlowContainer
## A row of pills to switch between a few named parts (the sections of a
## conversation), with an optional "+" pill at the end. Right-clicking a pill asks
## for its menu.

## A pill was clicked.
signal picked(id: String)
## A pill was right-clicked; [param at] is where to open a menu, on screen.
signal menu_asked(id: String, at: Vector2)
## The "+" pill was clicked.
signal add_pressed

var _current: String = ""
var _ids: PackedStringArray = PackedStringArray()


func _init() -> void:
	add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS))
	add_theme_constant_override(&"v_separation", SeStyle.px(SeStyle.SPACE_XS))


## Replaces the pills. [param ids] and [param labels] run alongside;
## [param hints] (tooltips) may be shorter. [param adding] is the "+" pill's
## label, or "" for none.
func set_pills(ids: PackedStringArray, labels: PackedStringArray, current: String,
		hints: PackedStringArray = PackedStringArray(), adding: String = "") -> void:
	_current = current
	_ids = ids
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for index: int in ids.size():
		var pill: Button = _pill(labels[index], ids[index] == current)
		pill.tooltip_text = hints[index] if index < hints.size() else ""
		pill.pressed.connect(picked.emit.bind(ids[index]))
		pill.gui_input.connect(_on_pill_input.bind(ids[index]))
		add_child(pill)
	if not adding.is_empty():
		var add: Button = _pill(adding, false)
		add.pressed.connect(add_pressed.emit)
		add_child(add)


func se_report() -> Dictionary:
	var shown: PackedStringArray = PackedStringArray()
	for button: Button in get_children():
		shown.append(button.text)
	return {"kind": "pills", "pills": shown, "ids": _ids, "current": _current}


func _pill(label: String, on: bool) -> Button:
	var pill: Button = Button.new()
	pill.text = label
	pill.theme_type_variation = &"SePillOn" if on else &"SePill"
	pill.focus_mode = Control.FOCUS_ALL
	return pill


func _on_pill_input(event: InputEvent, id: String) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		menu_asked.emit(id, click.global_position + Vector2(get_window().position))
