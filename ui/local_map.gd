class_name LocalMap
extends CanvasLayer
## A full-screen sheet above the HUD. Only this layer runs while it is open.

signal journal_requested

const INK: Color = Color("493320")
const PAPER: Color = Color("fae7bf")
const TEAL: Color = Color("164745")
const GOLD: Color = Color("efbb58")
const HAND: Font = preload("res://assets/fonts/Kalam-Regular.ttf")
const TYPE: Font = preload("res://assets/fonts/IMFellEnglish-Regular.ttf")
const HOUSE: Texture2D = preload("res://assets/placeholder/map/cottage.png")
const JETTY: Texture2D = preload("res://assets/placeholder/map/jetty.png")
const TREE: Texture2D = preload("res://assets/placeholder/map/tree.png")
const VILLAGE: Texture2D = preload("res://assets/placeholder/map/village.png")
const MAP_SHADER: Shader = preload("res://shaders/home_chart.gdshader")

var _chart: HomeChart
var _page: ColorRect = ColorRect.new()
var _ink: Control = Control.new()
var _paint: ShaderMaterial = ShaderMaterial.new()
var _centre: Vector2
var _scale: float = 6.0
var _previous: Input.MouseMode
var _pad: bool
var _can_read: bool
var _closed: bool = false


func _init(chart: HomeChart, pad: bool, can_read: bool) -> void:
	_chart = chart
	_pad = pad
	_can_read = can_read
	_centre = chart.position
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_previous = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_paint.shader = MAP_SHADER
	_paint.set_shader_parameter("relief", ImageTexture.create_from_image(_chart.relief))
	_paint.set_shader_parameter("wash", ImageTexture.create_from_image(_chart.wash))
	_paint.set_shader_parameter("trail", ImageTexture.create_from_image(_chart.lines))
	_paint.set_shader_parameter("old_wash", ImageTexture.create_from_image(_chart.previous))
	_paint.set_shader_parameter("bloom", 0.0)
	_page.material = _paint
	for sheet: Control in [_page, _ink]:
		add_child(sheet)
		sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ink.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ink.draw.connect(_draw_map)
	_page.resized.connect(_update_page)
	_update_page()
	var spread: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	spread.tween_property(_paint, "shader_parameter/bloom", 1.0, 0.55)


func _exit_tree() -> void:
	if not _closed:
		_resume()


func _process(delta: float) -> void:
	var move: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move.is_zero_approx():
		move = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if not move.is_zero_approx():
		_centre += move * (155.0 * delta / _scale)
		_update_page()


func _input(event: InputEvent) -> void:
	if _closed:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton:
		_pad = event is InputEventJoypadButton
		_ink.queue_redraw()
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("local_map"):
		_close()
	elif _can_read and (event.is_action_pressed("journal") or event.is_action_pressed("map_read")):
		_close()
		journal_requested.emit()
	elif event.is_action_pressed("zoom_in") or event.is_action_pressed("select_slot_next") \
			or event.is_action_pressed("ui_page_up"):
		_scale = minf(14.0, _scale * 1.25)
	elif event.is_action_pressed("zoom_out") or event.is_action_pressed("select_slot_previous") \
			or event.is_action_pressed("ui_page_down"):
		_scale = maxf(2.0, _scale / 1.25)
	elif event.is_action_pressed("ui_accept"):
		_centre = _chart.position
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_centre -= (event as InputEventMouseMotion).relative / _scale
	else:
		return
	_update_page()


func _close() -> void:
	_resume()
	hide()
	queue_free()


func _resume() -> void:
	_closed = true
	get_tree().paused = false
	Input.mouse_mode = _previous


func _update_page() -> void:
	_centre = _centre.clampf(0.0, HomeExploration.SIDE - 1.0)
	_paint.set_shader_parameter("centre", _centre)
	_paint.set_shader_parameter("span", _page.size / _scale)
	_ink.queue_redraw()


func _screen(at: Vector2) -> Vector2:
	return _page.size * 0.5 + (at - _centre) * _scale


func _draw_map() -> void:
	var size: Vector2 = _page.size
	for rock: Vector2 in _chart.rocks:
		var base: Vector2 = _screen(rock)
		var radius: float = minf(_scale * 0.53, 6.0)
		var turn: float = sin(rock.x * 7.0 + rock.y) * 0.65
		_ink.draw_set_transform(base, turn, Vector2.ONE * radius)
		_ink.draw_colored_polygon(PackedVector2Array([Vector2(-1.3, 0.3), Vector2(-0.7, -0.6),
				Vector2(0.4, -0.8), Vector2(1.2, 0.4), Vector2(0.6, 0.8), Vector2(-0.8, 0.8)]),
				Color("765939c0"))
		_ink.draw_colored_polygon(PackedVector2Array([Vector2(-1.3, 0.3), Vector2(-0.7, -0.6),
				Vector2(0.4, -0.8), Vector2(0.2, 0.1)]), Color("e2d0a6"))
		_ink.draw_set_transform(Vector2.ZERO)
	for tree: Vector2 in _chart.trees:
		var extent: float = clampf(3.4 * _scale, 7.0, 31.0)
		var box: Rect2 = Rect2(_screen(tree) - Vector2(0.5, 0.8) * extent, Vector2.ONE * extent)
		_ink.draw_texture_rect(TREE, box, false)
	var player: Vector2 = _screen(_chart.position)
	var labels: Array[Rect2] = [Rect2(player - Vector2(8, 8), Vector2(16, 16)),
			Rect2(5, 6, 41, 47)]
	var visible_places: Array[HomeChart.Place] = []
	for place: HomeChart.Place in _chart.places:
		var at: Vector2 = _screen(place.at)
		if not Rect2(Vector2(6, 12), size - Vector2(12, 40)).has_point(at):
			continue
		_symbol(at, place)
		visible_places.append(place)
		var width: float = _extent(place)
		labels.append(Rect2(at - Vector2.ONE * width * 0.5, Vector2.ONE * width))
	for place: HomeChart.Place in visible_places:
		if not place.caption.is_empty():
			_caption(place, _screen(place.at), labels)
	_arrow(player, _chart.heading, GOLD)
	_frame(size)


func _extent(place: HomeChart.Place) -> float:
	return place.extent * clampf(_scale / 6.0, 0.5, 1.45)


func _caption(place: HomeChart.Place, at: Vector2, labels: Array[Rect2]) -> void:
	var width: float = HAND.get_string_size(place.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var half: float = _extent(place) * 0.5 + 2.0
	var vertical: Vector2 = Vector2.DOWN * (half + 6.0)
	var side: Vector2 = Vector2.RIGHT * (half + width * 0.5)
	for offset: Vector2 in [vertical, -vertical, side, -side]:
		var box: Rect2 = Rect2(at + offset - Vector2(width / 2, 6), Vector2(width, 12))
		if not Rect2(Vector2(8, 24), _page.size - Vector2(16, 51)).encloses(box):
			continue
		if labels.any(func(other: Rect2) -> bool: return other.intersects(box.grow(1))):
			continue
		labels.append(box)
		var pen: Vector2 = box.position + Vector2(0, 9)
		_ink.draw_string_outline(HAND, pen, place.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, PAPER)
		_ink.draw_string(HAND, pen, place.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, INK)
		return


func _symbol(at: Vector2, place: HomeChart.Place) -> void:
	var width: float = _extent(place)
	var rect: Rect2 = Rect2(-Vector2.ONE * width / 2, Vector2.ONE * width)
	var picture: MapLandmark.Picture = place.picture
	var flat: bool = picture in [MapLandmark.Picture.JETTY, MapLandmark.Picture.BRIDGE,
			MapLandmark.Picture.GARDEN, MapLandmark.Picture.CHAIN]
	# Keep roofs upright. A small doorstep points towards the building's front.
	if not flat and place.oriented and place.illustration == null:
		var front: Vector2 = Vector2.DOWN.rotated(place.angle)
		for i: int in 3:
			var step: Vector2 = at + front * width * (0.39 + 0.08 * i)
			_ink.draw_circle(step, width * 0.048, Color("efcf89"), true, -1, true)
	var rotate: bool = flat or place.illustration != null
	_ink.draw_set_transform(at, place.angle if rotate else 0.0)
	if place.illustration != null:
		_ink.draw_texture_rect(place.illustration, rect, false)
	elif picture == MapLandmark.Picture.CHAIN:
		for i: int in range(-1, 2):
			_ink.draw_arc(Vector2(0.12, 0.12) * i * width, width * 0.12, 0, TAU, 16, INK, 1.6, true)
	elif picture == MapLandmark.Picture.ENTRANCE:
		_ink.draw_circle(Vector2.ZERO, width * 0.32, Color("907048"), true, -1, true)
		_ink.draw_circle(Vector2.DOWN * width * 0.1, width * 0.23, INK, true, -1, true)
	elif picture == MapLandmark.Picture.JETTY or picture == MapLandmark.Picture.COTTAGE:
		_ink.draw_texture_rect(JETTY if flat else HOUSE, rect, false)
	else:
		var index: int = picture - MapLandmark.Picture.SHOP
		var cell: Vector2 = VILLAGE.get_size() / 2.0
		var origin: Vector2 = Vector2(index % 2, floori(float(index) / 2)) * cell
		_ink.draw_texture_rect_region(VILLAGE, rect, Rect2(origin, cell))
	_ink.draw_set_transform(Vector2.ZERO)


func _arrow(at: Vector2, angle: float, tint: Color) -> void:
	_ink.draw_set_transform(at, angle)
	var points: PackedVector2Array = PackedVector2Array([Vector2(0,-7), Vector2(5,5),
			Vector2(0,3), Vector2(-5,5)])
	_ink.draw_colored_polygon(points, tint)
	points.append(points[0])
	_ink.draw_polyline(points, INK, 0.85, true)
	_ink.draw_set_transform(Vector2.ZERO)


func _frame(size: Vector2) -> void:
	var mid: float = size.x / 2.0
	_ink.draw_rect(Rect2(Vector2.ZERO, size), PAPER, false, 10)
	for margin: float in [4.0, 6.0]:
		_ink.draw_rect(Rect2(Vector2.ZERO, size).grow(-margin), INK, false, 0.6)
	_ink.draw_rect(Rect2(mid - 42, 0, 84, 20), TEAL)
	_ink.draw_string(TYPE, Vector2(mid - 42, 14), "Home Island", HORIZONTAL_ALIGNMENT_CENTER,
			84, 12, PAPER)
	_compass()
	var help: String = "Drag / WASD   Pan      Wheel   Zoom      Space   Centre"
	if _pad:
		help = "D-pad   Pan      LB / RB   Zoom      A   Centre"
	if _can_read:
		help += "      Y   Journal" if _pad else "      J   Journal"
	help += "      B   Close" if _pad else "      Esc   Close"
	_ink.draw_rect(Rect2(mid - 164, size.y - 24, 328, 18), TEAL)
	_ink.draw_string(TYPE, Vector2(mid - 164, size.y - 12), help,
			HORIZONTAL_ALIGNMENT_CENTER, 328, 9, PAPER)




func _compass() -> void:
	var centre: Vector2 = Vector2(26, 34)
	_ink.draw_circle(centre, 13, PAPER, true, -1, true)
	for radius: float in [11.0, 13.0]:
		_ink.draw_arc(centre, radius, 0, TAU, 48, INK, 0.45, true)
	for i: int in 8:
		_ink.draw_set_transform(centre, i * PI / 4)
		var tip: Vector2 = Vector2.UP * (15 if i % 2 == 0 else 9)
		_ink.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(-2.5, -2.5), tip]), TEAL)
		_ink.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(2.5, -2.5), tip]), GOLD)
	_ink.draw_set_transform(Vector2.ZERO)
	_ink.draw_circle(centre, 2, INK, true, -1, true)
	_ink.draw_string(TYPE, Vector2(23, 17), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, INK)
