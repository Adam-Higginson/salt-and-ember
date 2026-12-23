class_name NameEntry
extends VBoxContainer
## "What's your name?": typed on a keyboard, or picked from the letters with a
## controller or the mouse. Until something is written the default name shows
## faintly, and Done takes it.
##
## Display only: [LookChoice] asks it and passes the name on.

## Emitted when the player is done, with a name fit to use.
signal named(called: String)
## Emitted when the player backs out of an empty name.
signal backed_out

const FONT: Font = preload("res://assets/fonts/title_font.tres")
const NAME_FONT: Font = preload("res://assets/fonts/dialogue_font.tres")
const LETTERS: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const LETTERS_IN_A_ROW: int = 13
const WORDS: Color = Color(0.82, 0.78, 0.7)
const LIT: Color = Color(1.0, 0.86, 0.55)
const WRITTEN: Color = Color(1.0, 0.96, 0.85)
const FAINT: Color = Color(0.8, 0.7, 0.62)
const EDGE: Color = Color("131830")

## What has been written so far.
var written: String = ""

var _shown: Label
var _done: Button


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override(&"separation", 1)
	_write_label("What's your name?", FONT, 14)
	# Made here, not above: a screen freed before it was ever shown would leave
	# the label behind.
	_shown = Label.new()
	_dress(_shown, NAME_FONT, 14)
	_shown.name = "Written"
	_shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_shown)
	var row: HBoxContainer = null
	for i: int in LETTERS.length():
		if i % LETTERS_IN_A_ROW == 0:
			row = _row(2)
		_button(row, LETTERS[i], LETTERS[i], add_letter.bind(LETTERS[i], true))
	row = _row(10)
	_button(row, "Hyphen", "-", add_letter.bind("-"))
	_button(row, "Apostrophe", "'", add_letter.bind("'"))
	_button(row, "Space", "Space", add_letter.bind(" "))
	_button(row, "Delete", "Delete", delete_letter)
	_done = _button(row, "Done", "Done", finish)
	hide()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed():
		return
	var key: InputEventKey = event as InputEventKey
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	var used: bool = true
	if key != null and key.keycode == KEY_BACKSPACE:
		delete_letter()
	elif key != null and key.keycode == KEY_ESCAPE:
		_back()
	elif key != null and _typed(key):
		# Whoever is typing can press Enter when they've finished.
		add_letter(char(key.unicode))
		_done.grab_focus()
	elif pad != null and pad.button_index == JOY_BUTTON_B:
		_back()
	elif pad != null and pad.button_index == JOY_BUTTON_START:
		finish()
	else:
		used = false
	if used and is_inside_tree():
		get_viewport().set_input_as_handled()


## Asks for the name, starting again from nothing.
func ask() -> void:
	written = ""
	_show_written()
	show()
	_done.grab_focus()


## Writes [param letter] at the end, if a name can have it and there's room.
## [param picked] letters are all capitals on the screen, so they are made
## small inside a word.
func add_letter(letter: String, picked: bool = false) -> void:
	if not PlayerName.allows(letter) or written.length() >= PlayerName.MAX_LETTERS:
		return
	var begins: bool = written.is_empty() or PlayerName.JOINERS.contains(written.right(1))
	if PlayerName.JOINERS.contains(letter) and begins:
		return
	if picked and not begins:
		letter = letter.to_lower()
	written += letter
	_show_written()


## Takes the last letter off.
func delete_letter() -> void:
	written = written.left(-1)
	_show_written()


## The name as it would be used now: the default if nothing's written.
func called() -> String:
	var name_now: String = PlayerName.clean(written)
	return PlayerName.DEFAULT if name_now.is_empty() else name_now


## Takes the name and closes.
func finish() -> void:
	if not visible:
		return
	hide()
	named.emit(called())


# Escape and B: a letter at a time, so a slip never loses a whole name.
func _back() -> void:
	if written.is_empty():
		backed_out.emit()
	else:
		delete_letter()


# Whether [param key] writes something, rather than being a shortcut or a
# control key. Space writes one only while typing a name: before that, or on a
# letter reached with the arrows, it presses the button like anywhere else.
func _typed(key: InputEventKey) -> bool:
	if key.unicode == KEY_SPACE and (written.is_empty() or not _done.has_focus()):
		return false
	return key.unicode >= 32 and key.unicode != 127 \
			and not (key.ctrl_pressed != key.alt_pressed) and not key.meta_pressed


func _show_written() -> void:
	_shown.text = PlayerName.DEFAULT if written.is_empty() else written + "_"
	_shown.add_theme_color_override(&"font_color", FAINT if written.is_empty() else WRITTEN)


func _row(gap: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", gap)
	add_child(row)
	return row


func _button(row: HBoxContainer, called_node: String, words: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.name = called_node
	button.text = words
	button.flat = true
	button.custom_minimum_size.x = 15.0
	_dress(button, FONT, 11)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_color_override(&"font_color", WORDS)
	button.add_theme_color_override(&"font_focus_color", LIT)
	button.add_theme_color_override(&"font_hover_color", LIT)
	button.pressed.connect(action)
	row.add_child(button)
	return button


func _write_label(words: String, font: Font, font_size: int) -> void:
	var label: Label = Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dress(label, font, font_size)
	add_child(label)


func _dress(control: Control, font: Font, font_size: int) -> void:
	control.add_theme_font_override(&"font", font)
	control.add_theme_font_size_override(&"font_size", font_size)
	control.add_theme_color_override(&"font_outline_color", EDGE)
	control.add_theme_constant_override(&"outline_size", 3)
