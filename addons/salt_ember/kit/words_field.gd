@tool
class_name SeWordsField
extends MarginContainer
## Words that wrap, which become a box to type in when clicked. Enter or clicking
## away keeps what was typed; Esc puts it back. [method pending] says whether
## there is typing not yet taken, so it can count as unsaved.

## The user wants to keep [param text].
signal committed(text: String)
## The box closed without a change.
signal closed
## Something was typed: [method pending] may now say otherwise.
signal typed

var words: String = ""
## Whether it can be typed into.
var editable: bool = true

var _label: Label
var _edit: TextEdit = null


func _init(text: String = "", hint: String = "Click to change the words") -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label = Label.new()
	_label.theme_type_variation = &"SeWords"
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_label.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	_label.tooltip_text = hint
	_label.gui_input.connect(_on_label_input)
	add_child(_label)
	set_words(text)


func set_words(text: String) -> void:
	words = text
	_label.text = text


func is_editing() -> bool:
	return _edit != null


## What is in the box, or the words if there is none.
func current_text() -> String:
	return _edit.text if _edit != null else words


## Whether something typed hasn't been taken yet.
func pending() -> bool:
	return _edit != null and _edit.text.strip_edges() != words


## Opens the box to type in, with the words selected.
func begin_edit() -> void:
	if not editable or _edit != null:
		return
	_edit = TextEdit.new()
	_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_edit.scroll_fit_content_height = true
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.text = words
	_edit.gui_input.connect(_on_edit_input)
	_edit.focus_exited.connect(_on_focus_exited)
	_edit.text_changed.connect(typed.emit)
	add_child(_edit)
	_label.visible = false
	_take_keyboard.call_deferred()


## Takes what has been typed, if it differs, and closes the box.
func commit() -> void:
	if _edit == null:
		return
	var typed: String = _edit.text.replace("\r", "").replace("\n", " ").strip_edges()
	_close()
	if typed != words and not typed.is_empty():
		committed.emit(typed)
	else:
		closed.emit()


## Closes the box, keeping the words as they were.
func cancel() -> void:
	if _edit == null:
		return
	_close()
	closed.emit()


## Puts text in the box without committing, as typing does (for tests).
func type(text: String) -> void:
	begin_edit()
	_edit.text = text
	typed.emit()


# Later in the frame, by which time the box may have gone again.
func _take_keyboard() -> void:
	if _edit != null and _edit.is_inside_tree():
		_edit.grab_focus()
		_edit.select_all()


func _close() -> void:
	var box: TextEdit = _edit
	_edit = null
	box.focus_exited.disconnect(_on_focus_exited)
	remove_child(box)
	box.queue_free()
	_label.visible = true


func _on_label_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
		# The card sees the click too, so it is selected: not accepted.
		begin_edit.call_deferred()


func _on_edit_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		_edit.accept_event()
		commit.call_deferred()
	elif key.keycode == KEY_ESCAPE:
		_edit.accept_event()
		cancel.call_deferred()


func _on_focus_exited() -> void:
	commit.call_deferred()
