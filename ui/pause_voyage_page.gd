class_name PauseVoyagePage
extends Control
## The last page of the [PauseScreen], Voyage: save where you are, in one of your
## own numbered saves or the quick one, or go back to any save there is.
##
## Display only: it asks, and [PauseScreen] and [VoyageKeeper] act on it.

## Emitted when the player wants to save in their own save [param number], over
## what's in [param file].
signal save_asked(file: String, number: int)
signal quick_save_asked
## Emitted when the player wants to go back to the save in [param file].
signal load_asked(file: String)

var _saving: bool = true
var _problem: String = ""
var _board: Panel = Panel.new()
var _list: SaveList = SaveList.new()
var _status: Label = Label.new()
var _save_tab: Button = Button.new()
var _load_tab: Button = Button.new()
var _quick_save: Button = Button.new()
var _quick_load: Button = Button.new()


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_board.name = "VoyageBoard"
	add_child(_board)
	_board.set_anchors_preset(PRESET_CENTER)
	_board.offset_left = -170
	_board.offset_top = -126
	_board.offset_right = 170
	_board.offset_bottom = 126
	PauseCraftsPage.dress_board(_board)
	var column: VBoxContainer = VBoxContainer.new()
	column.position = Vector2(58, 24)
	column.size = Vector2(224, 206)
	column.add_theme_constant_override(&"separation", 4)
	_board.add_child(column)
	_row(column, [_save_tab, _load_tab])
	HearthUI.caption(_status)
	_status.add_theme_font_size_override(&"font_size", 9)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_status)
	_list.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(_list)
	_row(column, [_quick_save, _quick_load])
	_set_up(_save_tab, "SaveTab", "Save", show_saves.bind(true))
	_set_up(_load_tab, "LoadTab", "Load", show_saves.bind(false))
	_set_up(_quick_save, "QuickSave", "Quick save", quick_save_asked.emit)
	_set_up(_quick_load, "QuickLoad", "Quick load", func() -> void:
		load_asked.emit(VoyageKeeper.quick_file()))
	_list.picked.connect(func(file: String, number: int) -> void:
		if _saving:
			save_asked.emit(file, number)
		else:
			load_asked.emit(file))


## Adds the shortcut keys' pictures to the quick buttons. A controller has no
## shortcut for either, so there they say only what they do.
func refresh_glyphs() -> void:
	_quick_save.text = "Quick save" + _shortcut(&"quick_save")
	_quick_load.text = "Quick load" + _shortcut(&"quick_load")


## Shows the page. [param problem] is why you can't save now, or "" if you can.
func bring_out(problem: String) -> void:
	_problem = problem
	show()
	show_saves(problem.is_empty())


## Brings the lists up to date, with the cursor on the save in [param file].
func refresh(file: String = "") -> void:
	show_saves(_saving)
	var all: Array[Button] = _list.rows()
	for i: int in all.size():
		if String(all[i].name) == file.get_file().get_basename().validate_node_name():
			_list.focus_row(i)


## Lists where to save, if [param saving], or what there is to load.
func show_saves(saving: bool) -> void:
	_saving = saving
	_save_tab.modulate.a = 1.0 if saving else 0.55
	_load_tab.modulate.a = 0.55 if saving else 1.0
	_list.fill(VoyageSlots.current, saving, saving and not _problem.is_empty())
	_list.scroll_vertical = 0
	if saving:
		_status.text = _problem if not _problem.is_empty() else "Save where you are now"
	else:
		_status.text = "Nothing saved yet" if _list.is_empty() else "Go back to a save"
	_allow(_quick_save, _problem.is_empty())
	_allow(_quick_load, VoyageKeeper.has_quick_save())
	if not _list.focus_row():
		(_save_tab if saving else _load_tab).grab_focus()


func _shortcut(action: StringName) -> String:
	return "" if InputGlyphs.on_pad() else " %s" % InputGlyphs.name_of(action)


func _row(column: VBoxContainer, buttons: Array[Button]) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	column.add_child(row)
	for button: Button in buttons:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(button)


func _set_up(button: Button, called: String, words: String, action: Callable) -> void:
	button.name = called
	button.text = words
	button.custom_minimum_size = Vector2(0, 16)
	button.add_theme_font_size_override(&"font_size", 9)
	VoyageCards.dress(button, HearthUI.SLATE)
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			button.grab_focus())
	button.pressed.connect(action)


func _allow(button: Button, allowed: bool) -> void:
	button.disabled = not allowed
	button.focus_mode = FOCUS_ALL if allowed else FOCUS_NONE
	button.modulate.a = 1.0 if allowed else 0.5
