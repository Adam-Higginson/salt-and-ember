@tool
class_name SeListRow
extends PanelContainer
## One line of a list: an icon, a title, small secondary text, and up to two
## inline actions. Hovering highlights it, the selected row has an ember bar,
## and double-clicking (or Enter) runs its main action.

## The main action: double-click, or Enter.
signal activated
## Clicked once.
signal chosen

const MAX_ACTIONS: int = 2

## For a row that only does one thing: a single click runs the main action.
var one_click: bool = false
var selected: bool = false:
	set(value):
		selected = value
		_restyle()

var _hovered: bool = false
var _icon: TextureRect
var _title: Label
var _secondary: Label
var _actions: HBoxContainer


func _init(title: String = "", secondary: String = "", icon: Texture2D = null) -> void:
	custom_minimum_size.y = SeStyle.px(SeStyle.ROW_HEIGHT)
	focus_mode = Control.FOCUS_ALL
	theme_type_variation = &"SeRow"
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(_icon)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.clip_text = true
	line.add_child(_title)
	_secondary = Label.new()
	_secondary.theme_type_variation = &"SeSmall"
	_secondary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_secondary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_secondary.clip_text = true
	line.add_child(_secondary)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override(&"separation", 0)
	_actions.visible = false
	line.add_child(_actions)
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	set_content(title, secondary, icon)


func set_content(title: String, secondary: String = "", icon: Texture2D = null) -> void:
	_title.text = title
	_secondary.text = secondary
	_secondary.visible = not secondary.is_empty()
	_icon.texture = icon
	_icon.visible = icon != null
	tooltip_text = title if secondary.is_empty() else "%s\n%s" % [title, secondary]
	_fit_secondary()


func title() -> String:
	return _title.text


func secondary() -> String:
	return _secondary.text


## Adds an inline action (such as ▶ or ⋯), up to [constant MAX_ACTIONS].
func add_action(icon: Texture2D, hint: String, action: Callable) -> Button:
	if _actions.get_child_count() >= MAX_ACTIONS:
		push_warning("Salt & Ember: a row takes at most %d actions." % MAX_ACTIONS)
		return null
	var button: Button = Button.new()
	button.icon = icon
	button.tooltip_text = hint
	button.theme_type_variation = &"SeFlat"
	button.pressed.connect(action)
	_actions.add_child(button)
	_actions.visible = true
	return button


func se_report() -> Dictionary:
	var actions: PackedStringArray = PackedStringArray()
	for button: Button in _actions.get_children():
		actions.append(button.tooltip_text)
	return {
		"kind": "row", "title": _title.text, "secondary": _secondary.text,
		"selected": selected, "actions": actions,
	}


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
		grab_focus()
		chosen.emit()
		# A one-click row acts on the first press, any other on the double.
		if click.double_click != one_click:
			activated.emit()
		accept_event()
		return
	if event.is_action_pressed(&"ui_accept"):
		activated.emit()
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_THEME_CHANGED:
		# Deferred: the labels get the new theme after the row does.
		_fit_secondary.call_deferred()


# The small text takes the room it needs, up to a limit; the title has the rest.
func _fit_secondary() -> void:
	if _secondary == null or not is_inside_tree():
		return
	var wanted: float = _secondary.get_theme_font(&"font").get_string_size(_secondary.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, _secondary.get_theme_font_size(&"font_size")).x
	var most: float = minf(size.x * 0.5, SeStyle.px(140))
	_secondary.custom_minimum_size.x = ceilf(minf(wanted + 2.0, most))


func _set_hovered(value: bool) -> void:
	_hovered = value
	_restyle()


func _restyle() -> void:
	if selected:
		theme_type_variation = &"SeRowSelected"
	else:
		theme_type_variation = &"SeRowHover" if _hovered else &"SeRow"
