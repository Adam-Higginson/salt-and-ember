@tool
class_name SeFact
extends HBoxContainer
## One thing that is true now ("Line 3 of 5 · The lantern: ..."): an icon,
## words that wrap, small text under them, and optionally how far along it is
## and one button.
## [method set_content] updates it in place, so it can follow something that
## changes often.

## How it reads: plain, good, something to notice, or wrong.
enum Tone {
	PLAIN,
	GOOD,
	NOTICE,
	BAD,
}

const _LOOKS: Dictionary[Tone, StringName] = {
	Tone.PLAIN: &"Label",
	Tone.GOOD: &"SeOk",
	Tone.NOTICE: &"SeWarn",
	Tone.BAD: &"SeBad",
}

var _icon: TextureRect
var _text: Label
var _secondary: Label
var _progress: ProgressBar
var _action: Button = null


func _init() -> void:
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_icon.custom_minimum_size = Vector2(SeStyle.px(16), SeStyle.px(18))
	add_child(_icon)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override(&"separation", SeStyle.px(2))
	add_child(lines)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_text)
	_secondary = Label.new()
	_secondary.theme_type_variation = &"SeSmall"
	_secondary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_secondary.visible = false
	lines.add_child(_secondary)
	_progress = ProgressBar.new()
	_progress.theme_type_variation = &"SeProgress"
	_progress.show_percentage = false
	_progress.max_value = 1.0
	_progress.step = 0.0
	_progress.custom_minimum_size.y = SeStyle.px(4)
	_progress.visible = false
	lines.add_child(_progress)


## [param progress] from 0 to 1 draws a bar; below 0 there is none.
func set_content(text: String, icon: Texture2D = null, secondary: String = "",
		tone: Tone = Tone.PLAIN, progress: float = -1.0) -> void:
	if _text.text != text:
		_text.text = text
	var look: StringName = _LOOKS[tone]
	if _text.theme_type_variation != look:
		_text.theme_type_variation = look
	_icon.texture = icon
	_secondary.text = secondary
	_secondary.visible = not secondary.is_empty()
	_progress.visible = progress >= 0.0
	if progress >= 0.0:
		_progress.value = progress


## Puts [param button] (or nothing, for null) at the end, replacing the last.
func set_action(button: Button) -> void:
	if _action != null:
		remove_child(_action)
		_action.queue_free()
	_action = button
	if button != null:
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		add_child(button)


func text() -> String:
	return _text.text


func se_report() -> Dictionary:
	return {"kind": "fact", "text": _text.text, "secondary": _secondary.text,
			"progress": _progress.value if _progress.visible else -1.0,
			"action": _action.text if _action != null else ""}
