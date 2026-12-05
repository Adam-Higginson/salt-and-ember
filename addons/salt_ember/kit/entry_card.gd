@tool
class_name SeEntryCard
extends PanelContainer
## One entry of a list you write in order, such as a line of a conversation: who
## on the left, what in the middle, a ⋯ menu on the right. Add what it says to
## [member body]; chips go in a row from [method add_chips]. The selected card
## has an ember edge, and the one now playing is filled with it.

## Clicked, anywhere that isn't a control of its own.
signal chosen
## The name on the left was pressed.
signal who_pressed
## The ⋯ button was pressed; [param at] is where to open a menu, on screen.
signal menu_pressed(at: Vector2)

const WHO_WIDTH: int = 108

var body: VBoxContainer
var selected: bool = false:
	set(value):
		selected = value
		_restyle()
## Whether it's what's playing now.
var now: bool = false:
	set(value):
		now = value
		_restyle()

var _hovered: bool = false
var _who: Button
var _menu: Button
var _menu_slot: Control


func _init(who: String = "", who_color: Color = Color.WHITE, who_hint: String = "",
		who_clickable: bool = false) -> void:
	focus_mode = Control.FOCUS_ALL
	theme_type_variation = &"SeEntry"
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(line)
	_who = Button.new()
	_who.theme_type_variation = &"SeFlat"
	_who.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_who.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_who.custom_minimum_size.x = SeStyle.px(WHO_WIDTH)
	_who.clip_text = true
	_who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_who.mouse_filter = Control.MOUSE_FILTER_STOP if who_clickable else Control.MOUSE_FILTER_PASS
	_who.focus_mode = Control.FOCUS_ALL if who_clickable else Control.FOCUS_NONE
	_who.pressed.connect(who_pressed.emit)
	line.add_child(_who)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(body)
	_menu_slot = Control.new()
	_menu_slot.custom_minimum_size = Vector2(SeStyle.px(24), 0)
	_menu_slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_menu_slot.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(_menu_slot)
	_menu = Button.new()
	_menu.theme_type_variation = &"SeFlat"
	_menu.text = "⋯"
	_menu.tooltip_text = "Move, add or remove"
	_menu.focus_mode = Control.FOCUS_NONE
	_menu.visible = false
	_menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_menu.pressed.connect(_on_menu_pressed)
	_menu_slot.add_child(_menu)
	set_who(who, who_color, who_hint)
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))


func set_who(who: String, color: Color = Color.WHITE, hint: String = "") -> void:
	_who.text = who
	# A long name is trimmed on the card, so the hint says it whole.
	_who.tooltip_text = "%s\n%s" % [who, hint] if not hint.is_empty() else who
	for name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_focus_color", &"font_hover_pressed_color"]:
		_who.add_theme_color_override(name, color)


func who_text() -> String:
	return _who.text


## Where a card offers nothing to move or remove.
func hide_menu() -> void:
	_menu_slot.visible = false


## A row for [SeChip]s, added to the body.
func add_chips() -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	row.add_theme_constant_override(&"v_separation", SeStyle.px(SeStyle.SPACE_XS))
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(row)
	return row


func se_report() -> Dictionary:
	var words: PackedStringArray = PackedStringArray()
	var chips: PackedStringArray = PackedStringArray()
	var notes: PackedStringArray = PackedStringArray()
	for node: Node in body.find_children("*", "", true, false):
		if node is SeWordsField:
			words.append((node as SeWordsField).current_text())
		elif node is SeChip:
			chips.append((node as SeChip).text)
		elif node is Label and not node.get_parent() is SeWordsField:
			notes.append((node as Label).text)
	return {"kind": "entry", "who": _who.text, "words": words, "chips": chips,
			"notes": notes, "selected": selected, "now": now}


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		chosen.emit()
	elif click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		chosen.emit()
		menu_pressed.emit(click.global_position + Vector2(get_window().position))
		accept_event()


func _on_menu_pressed() -> void:
	chosen.emit()
	menu_pressed.emit(_menu.get_screen_position() + Vector2(0, _menu.size.y))


func _set_hovered(value: bool) -> void:
	_hovered = value
	_restyle()


func _restyle() -> void:
	if now:
		theme_type_variation = &"SeEntryNow"
	elif selected:
		theme_type_variation = &"SeEntrySelected"
	else:
		theme_type_variation = &"SeEntryHover" if _hovered else &"SeEntry"
	_menu.visible = _hovered or selected
