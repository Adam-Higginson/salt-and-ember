class_name LocalMap
extends CanvasLayer
## A full-screen sheet above the HUD. Only this layer runs while it is open.

signal journal_requested

const INK: Color = Color("493320")
const PAPER: Color = Color("fae7bf")
const TEAL: Color = Color("164745")
const GOLD: Color = Color("efbb58")
const BOOK_FONT: Font = preload("res://assets/fonts/book_font.tres")
const TITLE_FONT: Font = preload("res://assets/fonts/title_font.tres")
const PENCIL: Color = Color("7a2f24")
## How far apart the dots of a pencilled way are on the page.
const DOTS: float = 6.5
const OVERVIEW: float = 1.5
const CLOUD: Texture2D = preload("res://assets/placeholder/map/cloud.png")
const HOUSE: Texture2D = preload("res://assets/placeholder/map/cottage.png")
const JETTY: Texture2D = preload("res://assets/placeholder/map/jetty.png")
const TREE: Texture2D = preload("res://assets/placeholder/map/tree.png")
const VILLAGE: Texture2D = preload("res://assets/placeholder/map/village.png")
const MAP_SHADER: Shader = preload("res://shaders/home_chart.gdshader")
const FOG_SHADER: Shader = preload("res://shaders/map_fog.gdshader")
## The clear water the fog leaves round home, in projected map metres.
const FOG_CLEARING: Vector2 = Vector2(96, 104)
const FOG_RADII: Vector2 = Vector2(100, 86)

var _chart: HomeChart
var _sea: ShaderMaterial = ShaderMaterial.new()
var _page: ColorRect = ColorRect.new()
var _fog: ColorRect = ColorRect.new()
var _mist: ShaderMaterial = ShaderMaterial.new()
var _clouds: Control = Control.new()
var _parted: float = 0.0
var _ink: Control = Control.new()
var _relief: MapRelief
var _centre: Vector2
var _scale: float = 4.5
var _previous: Input.MouseMode
var _can_read: bool
var _closed: bool = false


func _init(chart: HomeChart, can_read: bool) -> void:
	_chart = chart
	_can_read = can_read
	_centre = chart.project(chart.position)
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_to_group(InputGlyphs.USERS)
	_previous = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_sea.shader = MAP_SHADER
	_sea.set_shader_parameter("ship", MapRelief.SHIP)
	_sea.set_shader_parameter("balloon", MapRelief.BALLOON)
	_page.material = _sea
	_mist.shader = FOG_SHADER
	_mist.set_shader_parameter("clearing_centre", FOG_CLEARING)
	_mist.set_shader_parameter("clearing_radii", FOG_RADII)
	_mist.set_shader_parameter("ship", MapRelief.SHIP)
	_mist.set_shader_parameter("balloon", MapRelief.BALLOON)
	_mist.set_shader_parameter("beacon", _chart.project(_chart.beacon))
	_mist.set_shader_parameter("beacon_light", 1.0 if _chart.has_beacon and _chart.beacon_lit else 0.0)
	_fog.material = _mist
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_relief = MapRelief.new(_chart)
	_relief.clouds_parted.connect(_part_clouds)
	_clouds.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_clouds.draw.connect(_draw_clouds)
	for sheet: Control in [_page, _clouds, _relief, _fog, _ink]:
		add_child(sheet)
		sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ink.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ink.draw.connect(_draw_map)
	_page.resized.connect(_update_page)
	_show_told()
	_update_page()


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
	# A tap of the pad's View shuts whichever is open. Holding it here changes nothing.
	if ViewButton.is_raw(event) or ViewButton.is_hold(event):
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu_back") \
			or event.is_action_pressed("local_map") \
			or ViewButton.is_tap(event) and event.is_pressed():
		_close()
	elif _can_read and (event.is_action_pressed("journal") or event.is_action_pressed("map_read")):
		_close()
		journal_requested.emit()
	elif event.is_action_pressed("zoom_in") or event.is_action_pressed("select_slot_next") \
			or event.is_action_pressed("ui_page_up"):
		_scale = minf(14.0, _scale * 1.25)
	elif event.is_action_pressed("zoom_out") or event.is_action_pressed("select_slot_previous") \
			or event.is_action_pressed("ui_page_down"):
		_scale = maxf(OVERVIEW, _scale / 1.25)
		if _scale == OVERVIEW:
			_centre = Vector2(96, 115 * cos(HomeChart.TILT))
	elif event.is_action_pressed("ui_accept"):
		_centre = _chart.project(_chart.position)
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
	_centre.x = clampf(_centre.x, MapRelief.BALLOON.x, MapRelief.SHIP.x)
	_centre.y = clampf(_centre.y, -50.0 * HomeChart.LIFT * sin(HomeChart.TILT),
			(HomeExploration.SIDE - 1) * cos(HomeChart.TILT))
	_sea.set_shader_parameter("centre", _centre)
	_sea.set_shader_parameter("span", _page.size / _scale)
	_mist.set_shader_parameter("centre", _centre)
	_mist.set_shader_parameter("span", _page.size / _scale)
	_relief.frame(_centre, _scale, _page.size)
	_clouds.queue_redraw()
	_ink.queue_redraw()


func _screen(at: Vector2) -> Vector2:
	return _page.size * 0.5 + (_chart.project(at) - _centre) * _scale


func _part_clouds(amount: float) -> void:
	_parted = amount
	_clouds.queue_redraw()


# Overlap the banks behind the relief so their curls never obscure a
# discovered path. Stagger and mirror them in world space as the map pans.
func _draw_clouds() -> void:
	var page: Rect2 = Rect2(Vector2.ZERO, _page.size)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 563
	for row: int in range(1, 15):
		for column: int in 10:
			var cell: Vector2i = Vector2i(column * 19 + (row % 2) * 9, row * 13)
			var drift: Vector2 = Vector2(rng.randf_range(-5, 5), rng.randf_range(-3, 3))
			var variation: float = rng.randf_range(-1, 1)
			var width: float = rng.randf_range(42.0, 66.0)
			if _chart.relief.get_pixelv(cell).g < 0.35:
				continue
			var clear: bool = _chart.wash.get_pixelv(cell).r > 0.5
			if clear and (_parted >= 1.0 or _chart.previous.get_pixelv(cell).r > 0.5):
				continue
			var part: float = _parted if clear else 0.0
			drift.x += part * variation * 15.0
			var centre: Vector2 = _screen(Vector2(cell)) + drift * _scale
			var extent: Vector2 = Vector2(width, width * (0.48 + variation * 0.1)) * _scale
			var box: Rect2 = Rect2(centre - extent * 0.5, extent)
			if not page.intersects(box):
				continue
			if variation < 0.0:
				box.size.x *= -1.0
			var shadow: Rect2 = Rect2(box.position + Vector2.DOWN * _scale * 1.4, box.size)
			var tint: Color = Color(0.23, 0.38, 0.45, 0.23 * (1.0 - part))
			_clouds.draw_texture_rect(CLOUD, shadow, false, tint)
			_clouds.draw_texture_rect(CLOUD, box, false, Color(1, 1, 1, 1.0 - part))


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
		_pencil(place.way)
	for place: HomeChart.Place in _chart.places:
		var at: Vector2 = _screen(place.at)
		if not Rect2(Vector2(6, 12), size - Vector2(12, 40)).has_point(at):
			continue
		_symbol(at, place)
		visible_places.append(place)
		var width: float = _extent(place)
		labels.append(Rect2(at - Vector2.ONE * width * 0.5, Vector2.ONE * width))
	# Names that don't fit are left off, so the places you've been told about
	# choose their spots first.
	for told: bool in [true, false]:
		for place: HomeChart.Place in visible_places:
			if place.told == told and not place.caption.is_empty():
				_caption(place, _screen(place.at), labels)
	_arrow(player, _chart.heading, GOLD)
	_frame(size)


func _extent(place: HomeChart.Place) -> float:
	return place.extent * clampf(_scale / 6.0, 0.5, 1.45)


func _caption(place: HomeChart.Place, at: Vector2, labels: Array[Rect2]) -> void:
	var width: float = BOOK_FONT.get_string_size(place.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var half: float = _extent(place) * 0.5 + 2.0
	var vertical: Vector2 = Vector2.DOWN * (half + 6.0)
	var side: Vector2 = Vector2.RIGHT * (half + width * 0.5)
	var offsets: Array[Vector2] = [vertical, -vertical, side, -side]
	if place.told:
		offsets.append_array([vertical + side * 0.6, vertical - side * 0.6, vertical * 1.7])
	for offset: Vector2 in offsets:
		var box: Rect2 = Rect2(at + offset - Vector2(width / 2, 6), Vector2(width, 12))
		if not Rect2(Vector2(8, 24), _page.size - Vector2(16, 51)).encloses(box):
			continue
		if labels.any(func(other: Rect2) -> bool: return other.intersects(box.grow(1))):
			continue
		labels.append(box)
		var pen: Vector2 = box.position + Vector2(0, 9)
		_ink.draw_string_outline(BOOK_FONT, pen, place.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, PAPER)
		_ink.draw_string(BOOK_FONT, pen, place.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, INK)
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
			_ink.draw_arc(Vector2(0.12, 0.12) * i * width, width * 0.14, 0, TAU, 16,
					INK, clampf(width * 0.055, 0.85, 1.6), true)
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


# The way somebody has pencilled in for you, dotted along the footpaths.
func _pencil(way: PackedVector2Array) -> void:
	var gone: float = 0.0
	var last: Vector2 = Vector2.INF
	for point: Vector2 in way:
		var at: Vector2 = _screen(point)
		gone += at.distance_to(last) if last.is_finite() else DOTS
		last = at
		if gone < DOTS:
			continue
		gone = 0.0
		_ink.draw_circle(at, 2.5, PAPER, true, -1, true)
		_ink.draw_circle(at, 1.4, PENCIL, true, -1, true)


# Opens with you and wherever you've been told about both on the page.
func _show_told() -> void:
	var seen: Rect2 = Rect2(_centre, Vector2.ZERO)
	for place: HomeChart.Place in _chart.places:
		if place.pointed_out:
			seen = seen.expand(_chart.project(place.at))
	if seen.has_area():
		var room: Vector2 = _page.size - Vector2(150, 130)
		_scale = clampf(minf(room.x / seen.size.x, room.y / seen.size.y), OVERVIEW, _scale)
		_centre = seen.get_center()


func _arrow(at: Vector2, angle: float, tint: Color) -> void:
	_ink.draw_set_transform(at, angle)
	var points: PackedVector2Array = PackedVector2Array([Vector2(0,-7), Vector2(5,5),
			Vector2(0,3), Vector2(-5,5)])
	_ink.draw_colored_polygon(points, tint)
	points.append(points[0])
	_ink.draw_polyline(points, INK, 0.85, true)
	_ink.draw_set_transform(Vector2.ZERO)


func refresh_glyphs() -> void:
	if _ink != null:
		_ink.queue_redraw()


func _frame(size: Vector2) -> void:
	var mid: float = size.x / 2.0
	_ink.draw_rect(Rect2(mid - 58, 0, 116, 20), TEAL)
	_ink.draw_string(TITLE_FONT, Vector2(mid - 58, 14), "Home Island", HORIZONTAL_ALIGNMENT_CENTER,
			116, 12, PAPER)
	_compass()
	var help: String = "Drag / %s   Pan      %s   Zoom      %s   Centre" % [
			InputGlyphs.name_of(InputGlyphs.WALK),
			InputGlyphs.mouse_button_name(MOUSE_BUTTON_WHEEL_UP), InputGlyphs.name_of(&"jump")]
	if InputGlyphs.on_pad():
		help = "%s   Pan      %s / %s   Zoom      %s   Centre" % [InputGlyphs.dpad_name(),
				InputGlyphs.name_of(&"select_slot_previous"),
				InputGlyphs.name_of(&"select_slot_next"), InputGlyphs.name_of(&"ui_accept")]
	if _can_read:
		help += "      %s   Journal" % InputGlyphs.name_of(&"map_read")
	var close: String = InputGlyphs.name_of(&"back")
	if InputGlyphs.on_pad():
		close = "%s / %s" % [InputGlyphs.name_of(&"journal"), close]
	help += "      %s   Close" % close
	# As wide as its words: keys take more room than a pad's buttons.
	var wide: float = maxf(328.0, ceilf(BOOK_FONT.get_string_size(help,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x) + 8)
	_ink.draw_rect(Rect2(mid - wide / 2, size.y - 24, wide, 18), TEAL)
	_ink.draw_string(BOOK_FONT, Vector2(mid - wide / 2, size.y - 12), help,
			HORIZONTAL_ALIGNMENT_CENTER, wide, 9, PAPER)


func _compass() -> void:
	var centre: Vector2 = Vector2(26, 34)
	_ink.draw_circle(centre, 13, PAPER, true, -1, true)
	for radius: float in [11.0, 13.0]:
		_ink.draw_arc(centre, radius, 0, TAU, 48, INK, 0.45, true)
	var north: float = HomeChart.page_angle(HomeChart.NORTH)
	for i: int in 8:
		_ink.draw_set_transform(centre, north + i * PI / 4)
		var tip: Vector2 = Vector2.UP * (15 if i % 2 == 0 else 9)
		_ink.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(-2.5, -2.5), tip]), TEAL)
		_ink.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(2.5, -2.5), tip]), GOLD)
	_ink.draw_set_transform(Vector2.ZERO)
	_ink.draw_circle(centre, 2, INK, true, -1, true)
	# The letter rides just beyond the north point, upright.
	var letter: Vector2 = centre + Vector2.UP.rotated(north) * 20 + Vector2(-3, 3)
	_ink.draw_string_outline(TITLE_FONT, letter, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 2, PAPER)
	_ink.draw_string(TITLE_FONT, letter, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, INK)
