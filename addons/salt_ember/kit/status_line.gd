@tool
class_name SeStatusLine
extends PanelContainer
## The dock's footer: whether everything is saved, then whatever else the areas
## add (checkpoint, backup), and short messages that fade after a while. This
## is where feedback goes; never a popup.

## How long a message stays, in seconds.
const MESSAGE_SECONDS: float = 8.0

var _line: HFlowContainer
var _saved: Label
var _message: Label
var _segments: Dictionary[StringName, Label] = {}
var _timer: Timer
var _action: Button = null


func _init() -> void:
	theme_type_variation = &"SeFooter"
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", SeStyle.px(2))
	add_child(lines)
	_message = Label.new()
	_message.theme_type_variation = &"SeSmall"
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.visible = false
	lines.add_child(_message)
	_line = HFlowContainer.new()
	_line.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_S))
	lines.add_child(_line)
	_saved = Label.new()
	_line.add_child(_saved)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = MESSAGE_SECONDS
	_timer.timeout.connect(func() -> void: _message.visible = false)
	add_child(_timer)
	set_saved(PackedStringArray(), false)


## [param unsaved] names the unsaved documents; [param scenes] says whether any
## open scene has unsaved changes.
func set_saved(unsaved: PackedStringArray, scenes: bool) -> void:
	var waiting: PackedStringArray = unsaved.duplicate()
	if scenes:
		waiting.append("the scene")
	if waiting.is_empty():
		_saved.theme_type_variation = &"SeOk"
		_saved.text = "✓ All saved"
		_saved.tooltip_text = ""
	else:
		_saved.theme_type_variation = &"SeUnsaved"
		_saved.text = "● %d unsaved: %s" % [waiting.size(), ", ".join(waiting)]
		_saved.tooltip_text = "Ctrl+S saves the scene; Save All saves everything."
	_saved.mouse_filter = Control.MOUSE_FILTER_PASS


## Shows or removes (empty [param text]) a further part of the line, such as
## "checkpoint 6 min ago".
func set_segment(id: StringName, text: String) -> void:
	if text.is_empty():
		if _segments.has(id):
			_segments[id].queue_free()
			_segments.erase(id)
		return
	if not _segments.has(id):
		var label: Label = Label.new()
		label.theme_type_variation = &"SeSmall"
		_segments[id] = label
		_line.add_child(label)
		if _action != null:
			_line.move_child(_action, -1)
	_segments[id].text = "· " + text


## Puts [param button] (or nothing, for null) after the line's parts.
func set_action(button: Button) -> void:
	if _action != null:
		_line.remove_child(_action)
		_action.queue_free()
	_action = button
	if button != null:
		_line.add_child(button)


## Says [param text] for a few seconds.
func say(text: String, bad: bool = false) -> void:
	_message.text = text
	_message.theme_type_variation = &"SeBad" if bad else &"SeSmall"
	_message.visible = true
	if _timer.is_inside_tree():
		_timer.start()


func se_report() -> Dictionary:
	var parts: PackedStringArray = PackedStringArray([_saved.text])
	for label: Label in _segments.values():
		parts.append(label.text)
	return {"kind": "status", "text": " ".join(parts),
			"message": _message.text if _message.visible else "",
			"action": _action.text if _action != null else ""}
