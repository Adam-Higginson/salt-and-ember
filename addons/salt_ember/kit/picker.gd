@tool
class_name SePicker
extends PopupPanel
## The searchable chooser for every name the user would otherwise type: a
## search field over grouped results, arrow keys and Enter, small text holding
## the real id, and a ▶ button where an item can be previewed. Feed it from a
## [SeCatalog] query.

## The user chose the item [param id].
signal picked(id: String)


const WIDTH: int = 340
const HEIGHT: int = 340

var _search: LineEdit
var _tree: Tree
var _items: Array[SePickerItem] = []
var _preview: Callable
var _preview_icon: Texture2D


## The picker open somewhere under [param root], or null: the one way the dock,
## the bottom panels and so the Driver look for it.
static func open_in(root: Node) -> SePicker:
	for node: Node in root.find_children("*", "PopupPanel", true, false):
		var picker: SePicker = node as SePicker
		if picker != null and picker.visible:
			return picker
	return null


func _init() -> void:
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	add_child(lines)
	_search = LineEdit.new()
	_search.clear_button_enabled = true
	_search.placeholder_text = "Search…"
	_search.text_changed.connect(_fill)
	_search.gui_input.connect(_on_search_input)
	lines.add_child(_search)
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.hide_folding = true
	_tree.columns = 2
	_tree.select_mode = Tree.SELECT_ROW
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.focus_mode = Control.FOCUS_NONE
	# The small text takes what it needs; the name gets the rest.
	_tree.set_column_expand(1, false)
	_tree.set_column_clip_content(0, true)
	_tree.set_column_clip_content(1, true)
	_tree.item_mouse_selected.connect(_on_clicked)
	_tree.button_clicked.connect(_on_button_clicked)
	lines.add_child(_tree)


## Replaces what there is to choose from. [param preview] is called with an
## item's id by its ▶ button; leave it out where nothing can be previewed.
func set_items(items: Array[SePickerItem], preview: Callable = Callable(),
		preview_icon: Texture2D = null) -> void:
	_items = items
	_preview = preview
	_preview_icon = preview_icon
	_fill(_search.text)


## Opens under [param anchor], with the search field ready for typing.
func open_under(anchor: Control) -> void:
	_search.text = ""
	_fill("")
	var size_wanted: Vector2i = Vector2i(SeStyle.px(WIDTH), SeStyle.px(HEIGHT))
	var at: Vector2 = anchor.get_screen_position() + Vector2(0, anchor.size.y)
	# Near the bottom of the screen (as in a bottom panel) it opens above instead
	# of covering what it is for.
	var screen: Rect2i = DisplayServer.screen_get_usable_rect(anchor.get_window().current_screen)
	if screen.size.y > 0 and at.y + size_wanted.y > screen.end.y:
		at.y = anchor.get_screen_position().y - size_wanted.y
	popup(Rect2i(Vector2i(at), size_wanted))
	_search.grab_focus()


## Types [param text] into the search field.
func search(text: String) -> void:
	_search.text = text
	_fill(text)


## Chooses the item [param id] as if it were clicked. Returns whether it is one
## of those shown.
func choose(id: String) -> bool:
	for item: SePickerItem in filtered(_items, _search.text):
		if item.id == id:
			_accept(id)
			return true
	return false


## The items whose name, group or detail holds every word of [param query].
static func filtered(items: Array[SePickerItem], query: String) -> Array[SePickerItem]:
	var words: PackedStringArray = query.to_lower().split(" ", false)
	var found: Array[SePickerItem] = []
	for item: SePickerItem in items:
		var said: String = ("%s %s %s" % [item.label, item.group, item.detail]).to_lower()
		var all_found: bool = true
		for word: String in words:
			if not said.contains(word):
				all_found = false
				break
		if all_found:
			found.append(item)
	return found


func se_report() -> Dictionary:
	var shown: Array[Dictionary] = []
	for item: SePickerItem in filtered(_items, _search.text):
		shown.append({"id": item.id, "label": item.label, "group": item.group,
				"detail": item.detail})
	return {"kind": "picker", "open": visible, "search": _search.text, "items": shown}


func _fill(query: String) -> void:
	_tree.clear()
	var root: TreeItem = _tree.create_item()
	var groups: Dictionary[String, TreeItem] = {}
	var first: TreeItem = null
	for item: SePickerItem in filtered(_items, query):
		var parent: TreeItem = root
		if not item.group.is_empty():
			if not groups.has(item.group):
				var heading: TreeItem = _tree.create_item(root)
				heading.set_text(0, item.group.to_upper())
				# A heading says more than half the width has room for.
				heading.set_expand_right(0, true)
				heading.set_selectable(0, false)
				heading.set_selectable(1, false)
				heading.set_custom_color(0, Color(SeStyle.EMBER, 0.8))
				groups[item.group] = heading
			parent = groups[item.group]
		var line: TreeItem = _tree.create_item(parent)
		line.set_text(0, item.label)
		line.set_text(1, item.detail)
		line.set_text_alignment(1, HORIZONTAL_ALIGNMENT_RIGHT)
		line.set_custom_color(1, Color(1, 1, 1, 0.45))
		line.set_tooltip_text(0, item.label)
		line.set_tooltip_text(1, item.detail)
		line.set_metadata(0, item.id)
		if _preview.is_valid() and _preview_icon != null:
			line.add_button(1, _preview_icon, 0, false, "Preview")
		if first == null:
			first = line
	_size_details(query)
	if first != null:
		first.select(0)


# The second column is as wide as its widest small text, up to half the picker.
func _size_details(query: String) -> void:
	var font: Font = _tree.get_theme_font(&"font")
	var font_size: int = _tree.get_theme_font_size(&"font_size")
	var widest: float = 0.0
	for item: SePickerItem in filtered(_items, query):
		widest = maxf(widest, font.get_string_size(
				item.detail, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
	widest += SeStyle.px(SeStyle.SPACE_S) * 2
	if _preview.is_valid() and _preview_icon != null:
		widest += _preview_icon.get_width() + SeStyle.px(SeStyle.SPACE_S)
	_tree.set_column_custom_minimum_width(1, mini(ceili(widest), floori(SeStyle.px(WIDTH) / 2.0)))


# Moves the highlight by one, skipping headings.
func _move(step: int) -> void:
	var lines: Array[TreeItem] = []
	var item: TreeItem = _tree.get_root()
	while item != null:
		if item.get_metadata(0) != null:
			lines.append(item)
		item = item.get_next_in_tree()
	if lines.is_empty():
		return
	var at: int = lines.find(_tree.get_selected())
	var next: TreeItem = lines[clampi(at + step, 0, lines.size() - 1)]
	next.select(0)
	_tree.scroll_to_item(next)


func _on_search_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_down", true):
		_move(1)
	elif event.is_action_pressed(&"ui_up", true):
		_move(-1)
	elif event.is_action_pressed(&"ui_accept"):
		var selected: TreeItem = _tree.get_selected()
		if selected != null:
			var id: String = selected.get_metadata(0)
			_accept(id)
	elif event.is_action_pressed(&"ui_cancel"):
		hide()
	else:
		return
	_search.accept_event()


func _on_clicked(_at: Vector2, button: int) -> void:
	var selected: TreeItem = _tree.get_selected()
	if button == MOUSE_BUTTON_LEFT and selected != null:
		var id: String = selected.get_metadata(0)
		_accept(id)


func _on_button_clicked(item: TreeItem, _column: int, _id: int, button: int) -> void:
	if button == MOUSE_BUTTON_LEFT and _preview.is_valid():
		var id: String = item.get_metadata(0)
		_preview.call(id)


func _accept(id: String) -> void:
	hide()
	picked.emit(id)
