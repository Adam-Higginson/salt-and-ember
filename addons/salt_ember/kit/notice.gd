@tool
class_name SeNotice
extends PanelContainer
## The plain-language state for something empty, missing or broken: an icon,
## one sentence, and one button that fixes it.

var _icon: TextureRect
var _text: Label
var _button_holder: HBoxContainer


func _init(text: String = "", icon: Texture2D = null, action: Button = null) -> void:
	theme_type_variation = &"SeNotice"
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	add_child(lines)
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	lines.add_child(line)
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(_icon)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_text)
	_button_holder = HBoxContainer.new()
	lines.add_child(_button_holder)
	set_content(text, icon, action)


func set_content(text: String, icon: Texture2D = null, action: Button = null) -> void:
	_text.text = text
	_icon.texture = icon
	_icon.visible = icon != null
	for child: Node in _button_holder.get_children():
		_button_holder.remove_child(child)
		child.queue_free()
	if action != null:
		_button_holder.add_child(action)
	_button_holder.visible = action != null


func se_report() -> Dictionary:
	var action: String = ""
	if _button_holder.get_child_count() > 0:
		action = (_button_holder.get_child(0) as Button).text
	return {"kind": "notice", "text": _text.text, "action": action}
