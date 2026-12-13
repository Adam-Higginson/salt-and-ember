class_name InventoryScreen
extends Control
## The inventory screen (#546): you, standing in 3D in the middle, the frames
## of what you're wearing around you, and rows of boxes for what you carry
## along the bottom. Row one is the [Toolbar]; the other two are a bag that
## doesn't exist yet, drawn strapped shut.
##
## Display only: nothing is moved, worn or taken off here.

signal opened
signal closed

## The painted backing (ChatGPT, kept in the private art repo). Without it the
## panel and its recesses are drawn here.
const ART_PATH: String = "res://assets/third_party/ui/inventory_panel.png"
## The group the screen is in, so the player can find it.
const GROUP: StringName = &"inventory_screen"
const COLUMNS: int = Toolbar.SLOT_COUNT
const PURSE_FONT: Font = preload("res://assets/fonts/title_font.tres")
const ROWS: int = 3
const GAP: float = 2.0
const WOOD: Texture2D = preload("res://assets/placeholder/textures/weathered_wood.png")
const WOOD_TINT: Color = Color(0.84, 0.62, 0.42)
const EDGE: Color = Color(0.24, 0.14, 0.08)
const BRASS: Color = Color(0.9, 0.7, 0.35)
const RECESS: Color = Color(0.16, 0.11, 0.12, 0.92)
const GLOW: Color = Color(1.0, 0.72, 0.42, 0.34)
const CREAM: Color = Color(0.98, 0.93, 0.82)

var _player: Player3D = null
var _icons: ItemIcons = null
var _slots: Array[InventorySlot] = []
var _glow: GradientTexture2D = null
var _painted: bool = false
## The mouse mode before opening, put back on closing.
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
## The frame it opened on: the press that opened it mustn't close it.
var _opened_frame: int = -1

@onready var _panel: Panel = %Panel
@onready var _niche: Control = %Niche
@onready var _doll: InventoryDoll = %Doll
@onready var _outfit: InventoryFrame = %OutfitFrame
@onready var _boots: InventoryFrame = %BootsFrame
@onready var _keepsake: InventoryFrame = %KeepsakeFrame
@onready var _off_hand: InventoryFrame = %OffHandFrame
@onready var _purse: Label = %Purse
@onready var _grid: Control = %Grid
@onready var _card: InventoryCard = %Card


func _ready() -> void:
	add_to_group(GROUP)
	hide()
	_dress_panel()
	_build_slots()
	if not _painted:
		_panel.draw.connect(_draw_trim)
	_niche.draw.connect(_draw_niche)
	for frame: InventoryFrame in _frames():
		frame.focus_entered.connect(func() -> void: _show_card(frame, frame.note))
		frame.gui_input.connect(_on_frame_input.bind(frame))
	for slot: InventorySlot in _slots:
		slot.focus_entered.connect(func() -> void: _show_card(slot, slot.note))
		slot.pressed.connect(func() -> void: _show_card(slot, slot.note))
	_route_focus()
	# Still until the screen is first opened.
	_doll.set_live(false)


## Reads [param player]'s toolbar and clothes, with pictures from [param icons].
func setup(player: Player3D, icons: ItemIcons) -> void:
	_player = player
	_icons = icons
	_icons.icon_made.connect(func(_key: String) -> void:
		if visible:
			_refresh())
	# The first build of the figure takes long enough to feel, so it's done
	# as the world loads rather than on the first opening.
	_refresh.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	# The press that opened the screen mustn't close it again.
	if not visible or Engine.get_process_frames() == _opened_frame:
		return
	if event.is_action_pressed("inventory") or event.is_action_pressed("ui_cancel"):
		# So nothing else also reacts to this press.
		get_viewport().set_input_as_handled()
		close()


func _exit_tree() -> void:
	# Never leave the game paused behind a screen that's gone.
	if visible:
		get_tree().paused = false


## The world's inventory screen, looked for from [param from], or null if
## there's none.
static func find(from: Node) -> InventoryScreen:
	if from == null or not from.is_inside_tree():
		return null
	return from.get_tree().get_first_node_in_group(GROUP) as InventoryScreen


## Whether [param event] is a press that will open the screen, so that nothing
## else should act on it (Esc also frees the mouse).
static func claims(from: Node, event: InputEvent) -> bool:
	if not event.is_action_pressed("inventory"):
		return false
	var screen: InventoryScreen = find(from)
	return screen != null and screen.can_open()


## Whether it may open now: not while it's open already, while the tree is
## paused (another panel is up, and closing this one would unpause under it),
## in a conversation or cutscene, over a book, or while the player can't act
## (chopping, asleep, and so on).
func can_open() -> bool:
	if _player == null or visible or get_tree().paused or not _player.controls_enabled:
		return false
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.is_active():
		return false
	var book: BookView = BookView.find(self)
	# Still on screen while it fades shut, and pausing then would leave it there.
	return book == null or not book.visible


## Shows the screen, pauses the game and frees the mouse, if it
## [method can_open].
func open() -> void:
	if not can_open():
		return
	_opened_frame = Engine.get_process_frames()
	show()
	_refresh()
	_doll.set_live(true)
	get_tree().paused = true
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Somewhere for the D-pad to start from: the box you're holding.
	_slots[_player.toolbar.selected_index].grab_focus()
	# The card waits to be asked for.
	_card.hide()
	opened.emit()


func close() -> void:
	if not visible:
		return
	_doll.set_live(false)
	hide()
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before
	closed.emit()


func is_open() -> bool:
	return visible


## The boxes, row by row, the toolbar's first.
func get_slots() -> Array[InventorySlot]:
	return _slots


func _refresh() -> void:
	_refresh_worn()
	_refresh_slots()
	_refresh_purse()
	_refresh_off_hand()


# Where the D-pad goes between the frames and the boxes. Left to Godot, going
# right from the left frames drops into the boxes and never crosses over.
func _route_focus() -> void:
	for frame: InventoryFrame in [_outfit, _boots, _keepsake]:
		frame.focus_neighbor_right = frame.get_path_to(_off_hand)
	_off_hand.focus_neighbor_left = _off_hand.get_path_to(_boots)
	_keepsake.focus_neighbor_bottom = _keepsake.get_path_to(_slots[0])
	_off_hand.focus_neighbor_bottom = _off_hand.get_path_to(_slots[COLUMNS - 1])
	for i: int in COLUMNS:
		var above: InventoryFrame = _keepsake if i < int(COLUMNS / 2.0) else _off_hand
		_slots[i].focus_neighbor_top = _slots[i].get_path_to(above)


func _frames() -> Array[InventoryFrame]:
	return [_outfit, _boots, _keepsake, _off_hand]


func _refresh_worn() -> void:
	var model: CharacterModel = _player.get_node_or_null("Model/Character") as CharacterModel
	var wearing: CharacterOutfit = null
	if model != null:
		var parts: CharacterParts = model.chosen_parts(Game.look)
		if parts != null:
			_doll.show_kid(parts, model.outfit_name, model.undressed)
			wearing = InventoryFacts.worn(
					CharacterModel.outfit_for(parts, model.undressed, model.outfit_name),
					model.undressed, Game.look)
	_outfit.filled = wearing != null
	_boots.filled = wearing != null
	_outfit.picture = null if wearing == null else _shirt_picture(wearing)
	_boots.picture = null if wearing == null else _icons.icon_for_model(wearing.feet)
	_outfit.note = InventoryFacts.for_outfit(wearing)
	_boots.note = InventoryFacts.for_boots(wearing)


# The shirt or coat as an object: its own layer, or cut off the model when the
# outfit is a whole model of its own.
func _shirt_picture(outfit: CharacterOutfit) -> Texture2D:
	if outfit.is_model():
		return _icons.icon_for_shirt(outfit.model)
	return _icons.icon_for_model(outfit.top)


func _refresh_slots() -> void:
	var toolbar: Toolbar = _player.toolbar
	for i: int in COLUMNS:
		var slot: InventorySlot = _slots[i]
		var tool: HandTool = toolbar.get_tool(i)
		var item: ItemInstance = toolbar.get_item(i)
		var picture: Texture2D = null
		var stand_in: Color = Color.TRANSPARENT
		var note: InventoryNote = null
		if tool != null:
			picture = _icons.icon_for_tool(tool)
			stand_in = tool.color
			note = InventoryFacts.for_tool(tool)
		elif item != null:
			picture = _icons.icon_for_item(item)
			stand_in = item.item.color
			note = InventoryFacts.for_item(item)
		slot.picture = picture
		slot.stand_in = stand_in if picture == null else Color.TRANSPARENT
		slot.selected = i == toolbar.selected_index
		slot.note = note


# The pan on your back.
func _refresh_off_hand() -> void:
	var pan: ItemInstance = _player.toolbar.off_hand
	_off_hand.filled = pan != null
	_off_hand.picture = null if pan == null else _icons.icon_for_item(pan)
	_off_hand.note = InventoryFacts.for_off_hand(pan,
			_player.toolbar.has_item(Duellist.PAN_ID))
	var duellist: Duellist = _player.get_node_or_null("Duellist") as Duellist
	if duellist != null:
		_doll.wear_pan(duellist.pan_prop if pan != null else null, duellist.sling)


func _refresh_purse() -> void:
	var coins: int = Game.pockets.coins
	var keepsakes: Array[StringName] = Game.pockets.keepsakes()
	_purse.text = "%d %s" % [coins, "coin" if coins == 1 else "coins"]
	var latest: Keepsake = null
	if not keepsakes.is_empty():
		latest = InventoryFacts.keepsake(keepsakes[keepsakes.size() - 1])
	_keepsake.filled = not keepsakes.is_empty()
	_keepsake.picture = null if latest == null else _icons.icon_for_scene(latest.model)
	_keepsake.note = InventoryFacts.for_keepsakes(keepsakes)


func _on_frame_input(event: InputEvent, frame: InventoryFrame) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if event.is_action_pressed("ui_accept") \
			or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT):
		_show_card(frame, frame.note)


func _show_card(from: Control, note: InventoryNote) -> void:
	if note == null:
		_card.hide()
	else:
		_card.show_note(note, from.get_global_rect())


func _build_slots() -> void:
	for row: int in ROWS:
		for column: int in COLUMNS:
			var slot: InventorySlot = InventorySlot.new()
			slot.name = "Slot%d_%d" % [row, column]
			slot.position = Vector2(column, row) * (InventorySlot.SIZE + GAP)
			_grid.add_child(slot)
			if row > 0:
				slot.lock()
			_slots.append(slot)


func _dress_panel() -> void:
	var back: StyleBoxTexture = StyleBoxTexture.new()
	back.texture = WOOD
	back.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	back.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	back.modulate_color = WOOD_TINT
	_painted = ResourceLoader.exists(ART_PATH)
	if _painted:
		back = StyleBoxTexture.new()
		back.texture = load(ART_PATH) as Texture2D
		_panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for frame: InventoryFrame in _frames():
			frame.painted = true
	_panel.add_theme_stylebox_override(&"panel", back)
	_purse.add_theme_font_override(&"font", PURSE_FONT)
	_purse.add_theme_color_override(&"font_color", CREAM)
	_purse.add_theme_color_override(&"font_outline_color", EDGE)
	_purse.add_theme_constant_override(&"outline_size", 2)
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, GLOW)
	gradient.set_color(1, Color(GLOW, 0.0))
	_glow = GradientTexture2D.new()
	_glow.gradient = gradient
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(0.5, 0.0)


# The panel's edge: a dark rim, a brass line inside it and a pin in each
# corner.
func _draw_trim() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, _panel.size)
	_panel.draw_rect(box.grow(1.5), EDGE, false, 3.0)
	_panel.draw_rect(box.grow(-2.5), BRASS.darkened(0.35), false, 1.0)
	for x: float in [6.0, box.size.x - 6.0]:
		for y: float in [6.0, box.size.y - 6.0]:
			_panel.draw_circle(Vector2(x, y), 2.5, EDGE)
			_panel.draw_circle(Vector2(x, y), 1.7, BRASS, true, -1.0, true)


# The arched alcove they stand in: dark at the edges, lamp-warm behind them,
# with their shadow on its floor.
func _draw_niche() -> void:
	if _painted:
		_draw_shadow()
		return
	var box: Rect2 = Rect2(Vector2.ZERO, _niche.size)
	var radius: float = box.size.x / 2.0
	var arch: PackedVector2Array = PackedVector2Array([Vector2(0.0, box.size.y)])
	for i: int in 17:
		var angle: float = PI + PI * i / 16.0
		arch.append(Vector2(radius + cos(angle) * radius, radius * 0.6 + sin(angle) * radius * 0.6))
	arch.append(box.size)
	_niche.draw_colored_polygon(arch, RECESS)
	_niche.draw_texture_rect(_glow, Rect2(4.0, 14.0, box.size.x - 8.0, box.size.y - 22.0), false)
	_draw_shadow()
	var rim: PackedVector2Array = arch.duplicate()
	rim.append(arch[0])
	_niche.draw_polyline(rim, EDGE, 3.0, true)
	_niche.draw_polyline(rim, BRASS.darkened(0.25), 1.0, true)


# Their shadow on the floor of the alcove.
func _draw_shadow() -> void:
	var floor_at: Vector2 = Vector2(_niche.size.x / 2.0, _niche.size.y - 13.0)
	_niche.draw_set_transform(floor_at, 0.0, Vector2(1.0, 0.24))
	_niche.draw_circle(Vector2.ZERO, 28.0, Color(0.55, 0.38, 0.22, 0.35))
	_niche.draw_circle(Vector2.ZERO, 20.0, Color(0.05, 0.03, 0.02, 0.45))
	_niche.draw_set_transform(Vector2.ZERO)
