class_name ToolbarBar
extends Control
## The toolbar shows photographs of the models, including the contents of
## vessels. The selected slot lifts immediately and settles as its light fades.
## Draw a silhouette while [ItemIcons] is still taking a picture.

const SLOT_SIZE: int = 18
const GAP: int = 2
const SETTLE: float = 0.18
## How far in from a slot's edge its picture is drawn, in canvas pixels.
const ICON_INSET: float = 1.0

var _selected: int = -1
var _lift: float = 0.0
var _player: Player3D = null
var _icons: ItemIcons = null
var _leather: AudioStreamPlayer


func _ready() -> void:
	_leather = HearthUI.voice(self, preload("res://assets/audio/ui/leather.wav"))
	add_to_group(&"interface_preferences")
	custom_minimum_size = Vector2(
		Toolbar.SLOT_COUNT * (SLOT_SIZE + GAP) - GAP, SLOT_SIZE
	)
	set_process(false)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icons = ItemIcons.new()
	_icons.name = "Icons"
	add_child(_icons)
	_icons.icon_made.connect(func(_key: String) -> void: queue_redraw())


func _on_selection() -> void:
	if _selected == _player.toolbar.selected_index:
		return
	_selected = _player.toolbar.selected_index
	if is_visible_in_tree() and not _leather.playing:
		_leather.play()
	if not GameSettings.steady_hud:
		_lift = SETTLE
		set_process(true)


func refresh_interface() -> void:
	_lift = 0.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	_lift = maxf(0.0, _lift - delta)
	queue_redraw()
	if _lift == 0.0:
		set_process(false)


func _draw() -> void:
	if _player == null:
		return
	var toolbar: Toolbar = _player.toolbar
	for i: int in Toolbar.SLOT_COUNT:
		var slot: Rect2 = slot_rect(i)
		var equipped: bool = i == toolbar.selected_index
		if equipped:
			slot.position.y -= 0.65 + 0.85 * pow(_lift / SETTLE, 2.0)
			slot = slot.grow(0.5)
		var tool: HandTool = toolbar.get_tool(i)
		var item: ItemInstance = toolbar.get_item(i)
		HearthUI.slot(self, slot, tool != null or item != null, equipped)
		var picture: Texture2D = null
		if tool != null:
			picture = _icons.icon_for_tool(tool)
		elif item != null:
			picture = _icons.icon_for_item(item)
		if picture != null:
			draw_texture_rect(picture, slot.grow(-ICON_INSET), false)
		elif tool != null:
			_draw_tool(slot, tool)
		elif item != null:
			_draw_item(slot, item)
		HearthUI.stack_count(self, slot, toolbar.count(i))


## Starts showing [param player]'s toolbar.
func setup(player: Player3D) -> void:
	_player = player
	_selected = player.toolbar.selected_index
	_player.toolbar.changed.connect(_on_selection)
	_player.toolbar.changed.connect(queue_redraw)
	_player.toolbar.vessel_contents_changed.connect(queue_redraw)
	queue_redraw()


## What takes the slots' pictures.
func icons() -> ItemIcons:
	return _icons


## Where slot [param index] is drawn, in the bar's own space.
func slot_rect(index: int) -> Rect2:
	return Rect2(index * (SLOT_SIZE + GAP), 0, SLOT_SIZE, SLOT_SIZE)


func _draw_tool(slot: Rect2, tool: HandTool) -> void:
	var at: Vector2 = slot.get_center()
	draw_line(at + Vector2(-5, 5), at, HearthUI.BRASS, 2.0, true)
	draw_line(at, at + Vector2(5, -5), tool.color, 3.5, true)
	draw_line(at + Vector2(1, 1), at + Vector2(6, -4), HearthUI.IVORY, 0.6, true)


func _draw_item(slot: Rect2, instance: ItemInstance) -> void:
	var at: Vector2 = slot.get_center()
	if not instance.is_vessel():
		draw_circle(at, 4.5, instance.item.color, true, -1, true)
		draw_arc(at, 3.0, -2.8, -1.65, 8, HearthUI.IVORY, 0.7, true)
		return
	var food: Array[ItemInstance] = instance.contents.get_contents()
	if not food.is_empty():
		draw_circle(at, 3.5, food[0].item.color, true, -1, true)
	draw_arc(at, 4.5, 0.0, PI, 16, instance.item.color, 2.0, true)
	draw_line(at - Vector2(6, 0), at + Vector2(6, 0), HearthUI.IVORY, 1.0, true)
