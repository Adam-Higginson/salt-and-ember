class_name ShopPanel
extends CanvasLayer
## A small shop window (#shops): the shop's name, a row for each thing on the
## shelf (its model, its name, its price and a Buy button), the
## purse and a line saying how the last purchase went. Dressed like the purse
## chip: dark warm panel, brass edge, cream writing.
##
## Display only. The [ShopSession] holds every rule: this reads its
## [method ShopSession.offers], tells it to [method ShopSession.buy] and shows
## the words it gives back. While it's open the game is paused and the mouse
## is free; Esc or Leave closes it.

## Emitted after the panel has closed.
signal closed

const BRASS: Color = Color(0.93, 0.74, 0.35, 1.0)
const CREAM: Color = Color(1.0, 0.92, 0.7, 1.0)
const DIM: Color = Color(1.0, 0.92, 0.7, 0.45)
const FONT_SIZE: int = 12

var _session: ShopSession = null
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
## The item whose Buy button had focus, so a redraw gives it back.
var _focused_item: StringName = &""
## The purse chips hidden while the window is open (it shows the purse itself).
var _hidden_chips: Array[CanvasLayer] = []

var _icons: ItemIcons
var _waiting: Dictionary[String, InventorySlot] = {}
var _samples: Dictionary[String, ItemInstance] = {}
var _shelf: ScrollContainer = ScrollContainer.new()
var _panel: PanelContainer = PanelContainer.new()
var _title: Label = Label.new()
var _rows: VBoxContainer = VBoxContainer.new()
var _purse: Label = Label.new()
var _message: Label = Label.new()
var _leave: Button = Button.new()


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dress()
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Whether the panel is open.
func is_open() -> bool:
	return visible


## The line saying how the last purchase went (what a test reads).
func message_text() -> String:
	return _message.text


## Opens the shop of [param session], pausing the game and freeing the mouse.
func open(session: ShopSession) -> void:
	if visible:
		return
	if _icons == null:
		_icons = ItemIcons.new()
		add_child(_icons)
		_icons.icon_made.connect(_develop)
	_session = session
	_session.changed.connect(_refresh)
	_title.text = session.shop.title if session.shop.title != "" else String(session.shop.id)
	_message.text = ""
	show()
	for chip: Node in get_tree().get_nodes_in_group(PurseChip.GROUP):
		var layer_node: CanvasLayer = chip as CanvasLayer
		if layer_node != null and layer_node.visible:
			layer_node.hide()
			_hidden_chips.append(layer_node)
	get_tree().paused = true
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	_focus_first()


## Closes it, resuming the game and putting the mouse back as it was.
func close() -> void:
	if not visible:
		return
	_session.changed.disconnect(_refresh)
	_session.close()
	for chip: CanvasLayer in _hidden_chips:
		if is_instance_valid(chip):
			chip.show()
	_hidden_chips.clear()
	hide()
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before
	closed.emit()


func _dress() -> void:
	var box: StyleBoxFlat = HearthUI.panel(HearthUI.SLATE, HearthUI.BRASS, 8, 4)
	box.set_content_margin_all(12)
	_panel.add_theme_stylebox_override(&"panel", box)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(420.0, 0.0)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override(&"font_color", BRASS)
	_title.add_theme_font_size_override(&"font_size", FONT_SIZE + 6)
	_title.add_theme_font_override(&"font", preload("res://assets/fonts/title_font.tres"))
	_rows.add_theme_constant_override(&"separation", 4)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shelf.follow_focus = true
	_shelf.add_child(_rows)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_color_override(&"font_color", CREAM)
	_message.add_theme_font_size_override(&"font_size", FONT_SIZE - 2)
	_message.custom_minimum_size = Vector2(0.0, 28.0)
	var foot: HBoxContainer = HBoxContainer.new()
	_purse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_purse.add_theme_color_override(&"font_color", CREAM)
	_purse.add_theme_font_size_override(&"font_size", FONT_SIZE)
	ContainerPanel.dress_shelf(_leave)
	_leave.text = "Leave"
	_leave.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_leave.pressed.connect(close)
	foot.add_child(_purse)
	foot.add_child(_leave)
	column.add_child(_title)
	column.add_child(_shelf)
	column.add_child(_message)
	column.add_child(foot)
	_panel.add_child(column)
	add_child(_panel)


func _refresh() -> void:
	_waiting.clear()
	_samples.clear()
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for offer: ShopSession.Offer in _session.offers():
		_rows.add_child(_row_for(offer))
	# Keep the purse and Leave in view even when the shop gains stock.
	_shelf.custom_minimum_size.y = minf(132, _rows.get_child_count() * 28.0)
	var coins: int = _session.pockets.coins
	_purse.text = "Purse: %d %s" % [coins, "coin" if coins == 1 else "coins"]
	_focus_remembered()


func _row_for(offer: ShopSession.Offer) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 12)
	var swatch: InventorySlot = InventorySlot.new()
	swatch.focus_mode = Control.FOCUS_NONE
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if offer.item != null:
		var sample: ItemInstance = ItemInstance.new(offer.item)
		swatch.stand_in = offer.item.color
		swatch.picture = _icons.icon_for_item(sample)
		if swatch.picture == null:
			var key: String = ItemIcons.key_of(sample)
			_waiting[key] = swatch
			_samples[key] = sample
	var name_label: Label = Label.new()
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text = _name_of(offer)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_override(&"font", HearthUI.BODY)
	var price: Label = Label.new()
	price.text = "%d %s" % [offer.row.price, "coin" if offer.row.price == 1 else "coins"]
	var buy: Button = Button.new()
	ContainerPanel.dress_shelf(buy)
	buy.custom_minimum_size = Vector2(84.0, 0.0)
	buy.text = "Sold out" if offer.sold_out() else "Buy"
	buy.disabled = offer.sold_out()
	buy.pressed.connect(_on_buy.bind(offer.row.item))
	buy.focus_entered.connect(func() -> void: _focused_item = offer.row.item)
	buy.name = String(offer.row.item)
	var quiet: bool = offer.sold_out() or not offer.affordable
	for label: Label in [name_label, price]:
		label.add_theme_font_size_override(&"font_size", FONT_SIZE)
		label.add_theme_color_override(&"font_color", DIM if quiet else CREAM)
	buy.add_theme_font_size_override(&"font_size", FONT_SIZE)
	swatch.modulate.a = 0.4 if offer.sold_out() else 1.0
	line.add_child(swatch)
	line.add_child(name_label)
	line.add_child(price)
	line.add_child(buy)
	return line


# Refresh only the photograph. Rebuilding the row here would steal focus.
func _develop(key: String) -> void:
	if _waiting.has(key):
		_waiting[key].picture = _icons.icon_for_item(_samples[key])
		_waiting.erase(key)
		_samples.erase(key)


func _name_of(offer: ShopSession.Offer) -> String:
	var text: String = offer.item.display_name if offer.item != null \
			else String(offer.row.item)
	if offer.left > 0:
		text += "  (%d left)" % offer.left
	return text


func _on_buy(item_id: StringName) -> void:
	_focused_item = item_id
	var result: ShopSession.Result = _session.buy(item_id)
	# The sale redraws the rows (through changed); a refusal changes nothing,
	# so the words alone are new.
	_message.text = _session.describe(result, item_id)
	_focus_remembered()


func _focus_remembered() -> void:
	if _focused_item == &"":
		return
	_grab.call_deferred(_focused_item)


func _focus_first() -> void:
	for row: Node in _rows.get_children():
		var buy: Button = row.get_child(row.get_child_count() - 1) as Button
		if buy != null and not buy.disabled:
			buy.grab_focus()
			return
	_leave.grab_focus()


func _grab(item_id: StringName) -> void:
	for row: Node in _rows.get_children():
		var buy: Button = row.get_child(row.get_child_count() - 1) as Button
		if buy != null and buy.name == String(item_id) and not buy.disabled:
			buy.grab_focus()
			return
	if visible:
		_leave.grab_focus()
