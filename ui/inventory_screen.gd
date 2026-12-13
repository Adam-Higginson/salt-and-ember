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
const COLUMNS: int = Toolbar.SLOT_COUNT
const ROWS: int = 3
const GAP: float = 2.0
const WOOD: Texture2D = preload("res://assets/placeholder/textures/weathered_wood.png")
const WOOD_TINT: Color = Color(0.84, 0.62, 0.42)
const EDGE: Color = Color(0.24, 0.14, 0.08)
const BRASS: Color = Color(0.9, 0.7, 0.35)
const RECESS: Color = Color(0.16, 0.11, 0.12, 0.92)
const GLOW: Color = Color(1.0, 0.72, 0.42, 0.34)
const STRAP: Color = Color(0.42, 0.24, 0.12)
const CREAM: Color = Color(0.98, 0.93, 0.82)
## What the frames call each outfit, by [member CharacterModel.outfit_name].
const OUTFIT_NAMES: Dictionary[StringName, String] = {
	&"": "Everyday clothes",
	&"sea": "Sea coat",
}
const BOOT_NAMES: Dictionary[StringName, String] = {
	&"": "Everyday boots",
	&"sea": "Sea boots",
}
## What's worn by someone left in only what their model was made in (the
## castaway).
const UNDRESSED_NAME: String = "Vest and shorts"

var _player: Player3D = null
var _icons: ItemIcons = null
var _slots: Array[InventorySlot] = []
var _glow: GradientTexture2D = null
var _painted: bool = false

@onready var _panel: Panel = %Panel
@onready var _niche: Control = %Niche
@onready var _doll: InventoryDoll = %Doll
@onready var _outfit: InventoryFrame = %OutfitFrame
@onready var _boots: InventoryFrame = %BootsFrame
@onready var _keepsake: InventoryFrame = %KeepsakeFrame
@onready var _off_hand: InventoryFrame = %OffHandFrame
@onready var _purse: Label = %Purse
@onready var _grid: Control = %Grid
@onready var _straps: Control = %Straps


func _ready() -> void:
	hide()
	_dress_panel()
	_build_slots()
	if not _painted:
		_panel.draw.connect(_draw_trim)
	_niche.draw.connect(_draw_niche)
	_straps.draw.connect(_draw_straps)


## Reads [param player]'s toolbar and clothes, with pictures from [param icons].
func setup(player: Player3D, icons: ItemIcons) -> void:
	_player = player
	_icons = icons
	_icons.icon_made.connect(func(_key: String) -> void:
		if visible:
			_refresh_slots())
	# The first build of the figure takes long enough to feel, so it's done
	# as the world loads rather than on the first opening.
	_refresh_worn.call_deferred()


func open() -> void:
	if visible or _player == null:
		return
	show()
	_refresh()
	_doll.set_live(true)
	opened.emit()


func close() -> void:
	if not visible:
		return
	_doll.set_live(false)
	hide()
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


func _refresh_worn() -> void:
	var model: CharacterModel = _player.get_node_or_null("Model/Character") as CharacterModel
	var outfit: StringName = &""
	var undressed: bool = false
	if model != null:
		outfit = model.outfit_name
		undressed = model.undressed
		var parts: CharacterParts = model.chosen_parts(Game.look)
		if parts != null:
			_doll.show_kid(parts, outfit, undressed)
	var at_sea: bool = outfit == &"sea"
	_outfit.at_sea = at_sea
	_boots.at_sea = at_sea
	_outfit.worn = UNDRESSED_NAME if undressed else OUTFIT_NAMES.get(outfit, OUTFIT_NAMES[&""])
	_boots.worn = "" if undressed else BOOT_NAMES.get(outfit, BOOT_NAMES[&""])


# The pan you parry with: today that is any pan you carry.
func _refresh_off_hand() -> void:
	_off_hand.worn = "Frying pan" if _player.toolbar.has_item(Duellist.PAN_ID) else ""


func _refresh_slots() -> void:
	var toolbar: Toolbar = _player.toolbar
	for i: int in COLUMNS:
		var slot: InventorySlot = _slots[i]
		var tool: HandTool = toolbar.get_tool(i)
		var item: ItemInstance = toolbar.get_item(i)
		var picture: Texture2D = null
		var stand_in: Color = Color.TRANSPARENT
		if tool != null:
			picture = _icons.icon_for_tool(tool)
			stand_in = tool.color
		elif item != null:
			picture = _icons.icon_for_item(item)
			stand_in = item.item.color
		slot.picture = picture
		slot.stand_in = stand_in if picture == null else Color.TRANSPARENT
		slot.selected = i == toolbar.selected_index


func _refresh_purse() -> void:
	var coins: int = Game.pockets.coins
	var parts: PackedStringArray = ["%d %s" % [coins, "coin" if coins == 1 else "coins"]]
	var keepsakes: Array[StringName] = Game.pockets.keepsakes()
	for id: StringName in keepsakes:
		parts.append(String(id).capitalize())
	_purse.text = "  ·  ".join(parts)
	var latest: StringName = &"" if keepsakes.is_empty() else keepsakes[keepsakes.size() - 1]
	_keepsake.worn = String(latest).capitalize()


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
	_grid.move_child(_straps, -1)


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
		for frame: InventoryFrame in [_outfit, _boots, _keepsake, _off_hand]:
			frame.painted = true
	_panel.add_theme_stylebox_override(&"panel", back)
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


# Two leather straps, buckled, across the rows of the bag.
func _draw_straps() -> void:
	var top: float = InventorySlot.SIZE + GAP - 1.0
	var bottom: float = _grid.size.y + 4.0
	for x: float in [64.0, _grid.size.x - 74.0]:
		_straps.draw_rect(Rect2(x + 2.0, top + 2.0, 10.0, bottom - top), Color(0, 0, 0, 0.35))
		_straps.draw_rect(Rect2(x, top, 10.0, bottom - top), STRAP)
		_straps.draw_rect(Rect2(x, top, 10.0, bottom - top), EDGE, false, 1.0)
		for y: float in range(top + 3.0, bottom - 2.0, 4.0):
			_straps.draw_rect(Rect2(x + 2.0, y, 1.0, 2.0), STRAP.lightened(0.4))
			_straps.draw_rect(Rect2(x + 7.0, y, 1.0, 2.0), STRAP.lightened(0.4))
		var buckle: Rect2 = Rect2(x - 2.0, top + 19.0, 14.0, 11.0)
		_straps.draw_rect(buckle, EDGE, false, 3.0)
		_straps.draw_rect(buckle, BRASS, false, 1.5)
		_straps.draw_line(Vector2(x + 5.0, buckle.position.y), Vector2(x + 5.0, buckle.end.y - 2.0),
				BRASS, 1.5)
