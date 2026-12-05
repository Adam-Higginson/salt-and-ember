@tool
class_name SeBrowser
extends VBoxContainer
## A library of things with pictures: a heading chooser, a search field and a
## grid of tiles. A tile can be dragged out of the dock in whatever form
## [member drag_data] gives (Godot's own, for the 3D view and the Inspector).
## Pictures are asked for as tiles are shown, through [member pictures].

## A heading was chosen from the chooser.
signal category_chosen(id: String)
## One click on a tile.
signal chosen(id: String)
## Double click, or Enter, on a tile.
signal activated(id: String)

## The grid's least height; it takes whatever more there is.
const HEIGHT: int = 190
const PICTURE: int = 60
const TILE: int = 88
## About as many letters as one line under a tile holds.
const LINE: int = 11

## Called with a tile's id and a callable taking its [Texture2D].
var pictures: Callable
## Called with a tile's id; returns what a drag of it carries, or null.
var drag_data: Callable
## Called with a tile's id; returns when what it pictures last changed. Not set
## means pictures are never asked for again.
var stamp: Callable

var _category: Button
var _picker: SePicker
var _search: LineEdit
var _grid: ItemList
var _empty: Label
var _categories: Array[SePickerItem] = []
var _current: String = ""
var _items: Array[SePickerItem] = []
var _icon: Texture2D
var _found: Dictionary[String, Texture2D] = {}
var _asked: Dictionary[String, bool] = {}
var _stamps: Dictionary[String, int] = {}
var _selected: String = ""


func _init() -> void:
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	add_child(bar)
	_category = Button.new()
	_category.theme_type_variation = &"SeChip"
	_category.clip_text = true
	_category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_category.pressed.connect(open_chooser)
	bar.add_child(_category)
	_search = LineEdit.new()
	_search.placeholder_text = "Search…"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: _fill())
	bar.add_child(_search)
	_grid = ItemList.new()
	_grid.icon_mode = ItemList.ICON_MODE_TOP
	_grid.max_columns = 0
	_grid.same_column_width = true
	_grid.fixed_column_width = SeStyle.px(TILE)
	_grid.fixed_icon_size = Vector2i(SeStyle.px(PICTURE), SeStyle.px(PICTURE))
	_grid.max_text_lines = 2
	_grid.custom_minimum_size.y = SeStyle.px(HEIGHT)
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.item_selected.connect(_on_selected)
	_grid.item_activated.connect(_on_activated)
	_grid.set_drag_forwarding(_drag_from_grid, Callable(), Callable())
	add_child(_grid)
	_empty = Label.new()
	_empty.theme_type_variation = &"SeSmall"
	_empty.text = "Nothing matches."
	_empty.visible = false
	add_child(_empty)
	_picker = SePicker.new()
	_picker.picked.connect(choose_category)
	add_child(_picker)


## The headings to choose from, and the one shown.
func set_categories(categories: Array[SePickerItem], current: String) -> void:
	_categories = categories
	_picker.set_items(categories)
	_current = current
	for each: SePickerItem in categories:
		if each.id == current:
			_category.text = "%s ▾" % each.label
			_category.tooltip_text = each.label


func category() -> String:
	return _current


## The tiles, each with [param icon] until its picture arrives.
func set_items(items: Array[SePickerItem], icon: Texture2D) -> void:
	_items = items
	_icon = icon
	_fill()


## Opens the heading chooser.
func open_chooser() -> void:
	_picker.set_items(_categories)
	if _category.is_visible_in_tree():
		_picker.open_under(_category)


## Chooses the heading [param id], as if it were picked.
func choose_category(id: String) -> void:
	category_chosen.emit(id)


func search(text: String) -> void:
	_search.text = text
	_fill()


## Selects the tile [param id], or the one titled so. Returns whether there is
## one on screen.
func select(id: String) -> bool:
	for index: int in _grid.item_count:
		var item: SePickerItem = _grid.get_item_metadata(index)
		if item.id == id or item.label == id:
			_grid.select(index)
			_grid.ensure_current_is_visible()
			_on_selected(index)
			return true
	return false


## Runs the main action of the tile [param id] or titled so.
func activate(id: String) -> bool:
	if not select(id):
		return false
	_on_activated(_grid.get_selected_items()[0])
	return true


func selected_id() -> String:
	return _selected


## The middle of the tile [param id] or titled so, in its window, or
## (-1, -1). For the driver, which drags with the mouse.
func tile_centre(id: String) -> Vector2:
	for index: int in _grid.item_count:
		var item: SePickerItem = _grid.get_item_metadata(index)
		if item.id == id or item.label == id:
			var scrolled: Vector2 = Vector2(0.0, _grid.get_v_scroll_bar().value)
			return _grid.global_position + _grid.get_item_rect(index).get_center() - scrolled
	return -Vector2.ONE


## The picture of the tile [param id] has arrived (null leaves its icon).
func set_picture(id: String, picture: Texture2D) -> void:
	if picture == null:
		return
	_found[id] = picture
	for index: int in _grid.item_count:
		var item: SePickerItem = _grid.get_item_metadata(index)
		if item.id == id:
			_grid.set_item_icon(index, picture)


## Asks again for the picture of every tile shown whose source has changed.
func refresh_pictures() -> void:
	for index: int in _grid.item_count:
		var item: SePickerItem = _grid.get_item_metadata(index)
		_ask_if_needed(item.id)


func se_report() -> Dictionary:
	var tiles: Array[Dictionary] = []
	for index: int in _grid.item_count:
		var item: SePickerItem = _grid.get_item_metadata(index)
		tiles.append({"id": item.id, "title": item.label, "detail": item.detail,
				"picture": _found.has(item.id)})
	return {
		"kind": "browser", "category": _category.text, "search": _search.text,
		"selected": _selected, "tiles": tiles,
		"chooser_open": _picker.visible,
	}


## A tile's name, broken between words if it's long: left to itself the grid
## breaks inside one.
static func tile_text(title: String) -> String:
	if title.length() <= LINE:
		return title
	var middle: int = title.length() >> 1
	var best: int = -1
	for at: int in title.length():
		if title[at] == " " and (best < 0 or absi(at - middle) < absi(best - middle)):
			best = at
	return title if best < 0 else "%s\n%s" % [title.left(best), title.substr(best + 1)]


func _fill() -> void:
	_grid.clear()
	var wanted: Array[SePickerItem] = SePicker.filtered(_items, _search.text)
	for item: SePickerItem in wanted:
		var picture: Texture2D = _found.get(item.id, _icon)
		var index: int = _grid.add_item(tile_text(item.label), picture)
		_grid.set_item_metadata(index, item)
		_grid.set_item_tooltip(index,
				item.label if item.detail.is_empty() else "%s\n%s" % [item.label, item.detail])
		if item.id == _selected:
			_grid.select(index)
		_ask_if_needed(item.id)
	_empty.visible = wanted.is_empty() and not _items.is_empty()


# The old picture stays on the tile until the new one arrives.
func _ask_if_needed(id: String) -> void:
	if not pictures.is_valid():
		return
	var changed: bool = false
	if stamp.is_valid():
		var now: int = stamp.call(id)
		changed = _stamps.get(id, now) != now
		_stamps[id] = now
	if _asked.has(id) and not changed:
		return
	_asked[id] = true
	pictures.call(id, func(picture: Texture2D) -> void: set_picture(id, picture))


func _on_selected(index: int) -> void:
	var item: SePickerItem = _grid.get_item_metadata(index)
	_selected = item.id
	chosen.emit(item.id)


func _on_activated(index: int) -> void:
	var item: SePickerItem = _grid.get_item_metadata(index)
	activated.emit(item.id)


func _drag_from_grid(at: Vector2) -> Variant:
	var index: int = _grid.get_item_at_position(at, true)
	if index < 0 or not drag_data.is_valid():
		return null
	var item: SePickerItem = _grid.get_item_metadata(index)
	var data: Variant = drag_data.call(item.id)
	if data == null:
		return null
	var label: Label = Label.new()
	label.text = item.label
	_grid.set_drag_preview(label)
	return data
