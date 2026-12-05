@tool
class_name SeWordsField
extends MarginContainer
## Words that wrap, which become a box to type in when clicked. Enter or clicking
## away keeps what was typed; Esc puts it back. [method pending] says whether
## there is typing not yet taken, so it can count as unsaved.

## The user wants to keep [param text]. A listener that can't take it calls
## [method refuse] before returning.
signal committed(text: String)
## The box closed, whether or not the words changed.
signal closed
## Something was typed: [method pending] may now say otherwise.
signal typed
## Undo or redo was pressed with nothing typed to take back or put back, so it
## means whatever holds these words.
signal history_asked(redo: bool)

var words: String = ""
## Whether it can be typed into.
var editable: bool = true

var _label: Label
var _edit: TextEdit = null
var _refused: bool = false
# While [signal committed] is being told, so that it isn't told twice.
var _asking: bool = false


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
	# Or the first undo would empty the box: filling it counts as a step.
	_edit.clear_undo_history()
	_edit.gui_input.connect(_on_edit_input)
	_edit.focus_exited.connect(_on_focus_exited)
	_edit.text_changed.connect(typed.emit)
	add_child(_edit)
	_label.visible = false
	_take_keyboard.call_deferred()


## Takes what has been typed, if it differs, and closes the box. False if it was
## refused: the box stays as it was, so that nothing typed is lost.
func commit() -> bool:
	if _edit == null or _asking:
		return true
	var typed: String = _edit.text.replace("\r", "").replace("\n", " ").strip_edges()
	if typed == words or typed.is_empty():
		_close()
		closed.emit()
		return true
	_asking = true
	_refused = false
	committed.emit(typed)
	_asking = false
	if _refused:
		return false
	if _edit != null:
		set_words(typed)
		_close()
		closed.emit()
	return true


## Says, while [signal committed] is being told, that the words can't be taken.
func refuse() -> void:
	_refused = true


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
	if key == null or not key.pressed:
		return
	var redo: bool = key.is_action_pressed(&"ui_redo", true, true)
	var undo: bool = key.is_action_pressed(&"ui_undo", true, true)
	if (redo and not _edit.has_redo()) or (undo and not _edit.has_undo()):
		_edit.accept_event()
		history_asked.emit.call_deferred(redo)
	elif key.echo:
		return
	elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		_edit.accept_event()
		_finish.call_deferred(true)
	elif key.keycode == KEY_ESCAPE:
		_edit.accept_event()
		_finish.call_deferred(false)


# Closing from the keyboard leaves the keyboard on whatever holds these words,
# so that the next key (Ctrl+Z, say) still means this place.
func _finish(keep: bool) -> void:
	var holder: Control = get_parent() as Control
	while holder != null and holder.focus_mode == Control.FOCUS_NONE:
		holder = holder.get_parent() as Control
	if keep:
		# Refused words keep their box, and the keyboard stays in it.
		if not commit():
			return
	else:
		cancel()
	if holder != null and holder.is_inside_tree():
		holder.grab_focus()


func _on_focus_exited() -> void:
	commit.call_deferred()
