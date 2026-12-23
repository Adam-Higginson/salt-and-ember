class_name SaveList
extends ScrollContainer
## One voyage's saves in a list that scrolls: the player's own numbered ones to
## save over, or every save there is, newest first, to go back to. The pause
## screen's Voyage page and the title screen both use it.
##
## Display only: it says what was picked.

## Emitted when the player picks the save in [param file], the player's own
## [param number] when saving.
signal picked(file: String, number: int)

const ROW: Vector2 = Vector2(214, 25)

var _rows: VBoxContainer = VBoxContainer.new()


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = true
	custom_minimum_size = Vector2(ROW.x + 10, 0)
	_rows.add_theme_constant_override(&"separation", 2)
	add_child(_rows)


## Lists [param slot]'s own saves to save over, if [param to_save], or all there
## are to load. None can be picked while [param locked].
func fill(slot: int, to_save: bool, locked: bool = false) -> void:
	for old: Node in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	if to_save:
		for number: int in range(1, VoyageSlots.HOLDS[VoyageSlots.Kind.MANUAL] + 1):
			var file: String = VoyageSlots.file_of(slot, VoyageSlots.Kind.MANUAL, number)
			_add(file, number, "Save %d" % number, VoyageSummary.read(file), locked)
		return
	var held: Array[Entry] = []
	for kind: VoyageSlots.Kind in VoyageSlots.HOLDS:
		for number: int in range(1, VoyageSlots.HOLDS[kind] + 1):
			var file: String = VoyageSlots.file_of(slot, kind, number)
			var entry: Entry = Entry.new()
			entry.file = file
			entry.number = number
			entry.called = _name_of(kind, number)
			entry.held = VoyageSummary.read(file)
			if not entry.held.is_empty():
				held.append(entry)
	held.sort_custom(func(a: Entry, b: Entry) -> bool: return a.held.turn > b.held.turn)
	for entry: Entry in held:
		_add(entry.file, entry.number, entry.called, entry.held, not entry.held.can_continue())


func is_empty() -> bool:
	return _rows.get_child_count() == 0


## The rows, in order.
func rows() -> Array[Button]:
	var found: Array[Button] = []
	for row: Node in _rows.get_children():
		found.append(row as Button)
	return found


## Puts the cursor on row [param index], or the first that can be picked. Returns
## false if none can.
func focus_row(index: int = 0) -> bool:
	var all: Array[Button] = rows()
	if index >= 0 and index < all.size() and not all[index].disabled:
		all[index].grab_focus()
		return true
	for row: Button in all:
		if not row.disabled:
			row.grab_focus()
			return true
	return false


static func _name_of(kind: VoyageSlots.Kind, number: int) -> String:
	match kind:
		VoyageSlots.Kind.QUICK:
			return "Quick save"
		VoyageSlots.Kind.AUTO:
			return "Autosave"
	return "Save %d" % number


func _add(file: String, number: int, called: String, held: VoyageSummary, locked: bool) -> void:
	var row: Button = Button.new()
	row.name = file.get_file().get_basename().validate_node_name()
	row.custom_minimum_size = ROW
	row.disabled = locked
	row.focus_mode = FOCUS_NONE if locked else FOCUS_ALL
	VoyageCards.dress(row, HearthUI.SLATE)
	row.mouse_entered.connect(func() -> void:
		if not row.disabled:
			row.grab_focus())
	row.pressed.connect(func() -> void: picked.emit(file, number))
	_rows.add_child(row)
	_write(row, "Name", called, 10, HORIZONTAL_ALIGNMENT_LEFT, 0.0, locked)
	_write(row, "When", held.when(), 8, HORIZONTAL_ALIGNMENT_RIGHT, 0.0, locked)
	var about: String = "Empty" if held.is_empty() else held.moment()
	_write(row, "Detail", about.left(1).to_upper() + about.substr(1), 8,
			HORIZONTAL_ALIGNMENT_LEFT, 11.0, locked)


func _write(row: Button, called: String, text: String, font_size: int,
		side: HorizontalAlignment, down: float, faint: bool) -> void:
	var label: Label = Label.new()
	label.name = called
	HearthUI.caption(label)
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.horizontal_alignment = side
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.position = Vector2(7, down)
	label.size = Vector2(ROW.x - 14, 13)
	label.modulate.a = 0.6 if faint else 1.0
	row.add_child(label)


# A save there is, and what to call it.
class Entry:
	var file: String = ""
	var number: int = 1
	var called: String = ""
	var held: VoyageSummary
