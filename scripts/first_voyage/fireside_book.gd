extends Control
## A narrow view of the journal. Page order and section switching belong to BookReading.
const Recipes = preload("res://scripts/reading/recipe_notes.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
const COVER: Texture2D = preload("res://assets/first_voyage/recipe_leaf.png")
const HAND: Font = preload("res://assets/fonts/Kalam-Regular.ttf")
const INK := Color("502c1a")
const SEA := Color("11635f")
const GOLD := Color("ffe6ae")
const PAGE := Vector2(320, 480)

var reading: BookReading
var _food: Broth
var _known: Array[Recipe]
var _sketch := TextureRect.new()
var _waves := TextureRect.new()
var _progress: int = -1
var _start: int


func open(food: Broth, discoveries: Array[StringName], voyage: DayPages) -> void:
	_food = food
	var journal := Book.new()
	journal.title = "Journal"
	if voyage != null:
		for key: StringName in voyage.to_read():
			var lines: PackedStringArray = DayPages.WORDS[key].split("\n")
			journal.pages.append(BookPage.make(lines[0], lines.slice(1)))
			journal.pages.append(BookPage.new())
	if journal.pages.is_empty():
		journal.pages.append(BookPage.make("Woodland Bay", DayPages.WORDS[DayPages.LUNCH].split("\n")))
	_known = Broth.recipes(discoveries)
	_known.append_array(Recipes.learned(Game.dialogue))
	Recipes.append_known(journal, Game.dialogue, _known)
	journal.opens_at = journal.recipes_at
	_start = journal.recipes_at >> 1
	reading = BookReading.new(journal)
	size = PAGE
	mouse_filter = MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/recipe_ink.gdshader")
	for part: TextureRect in [_sketch, _waves]:
		add_child(part)
		part.mouse_filter = MOUSE_FILTER_IGNORE
		part.material = paint
		part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var crop := AtlasTexture.new()
		crop.atlas = Broth.RECIPE.spread
		crop.region = Rect2(30, 36, 964, 932) if part == _sketch else Rect2(40, 1090, 944, 368)
		part.texture = crop
	_sketch.position = Vector2(70, 86)
	_sketch.size = Vector2(183, 168)
	_waves.position = Vector2(95, 345)
	_waves.size = Vector2(132, 49)
	get_viewport().size_changed.connect(_fit)
	_fit()
	refresh()


func _fit() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	scale = Vector2.ONE * minf(view.y / PAGE.y, view.x * 0.35 / PAGE.x)
	position = Vector2(-3, (view.y - PAGE.y * scale.x) * 0.5)


func refresh() -> void:
	var progress: int = int(_food.fish_added) + 2 * int(_food.water >= 1.0) \
			+ 4 * int(_food.seasoned) + 8 * int(_food.golden()) + 16 * _food.cuts
	if progress != _progress:
		_progress = progress
		queue_redraw()


func handle(event: InputEvent) -> bool:
	if event.is_action_pressed(&"journal"):
		visible = not visible
		return true
	# Next page and Interact share a keyboard binding in the full-screen book.
	# At the fire, keep Interact available for every ingredient.
	if event is InputEventKey and event.is_action_pressed(&"interact"):
		return false
	var step: int = 0
	if event is InputEventMouse:
		var point: Vector2 = get_global_transform().affine_inverse() * (event as InputEventMouse).position
		if not visible or not Rect2(Vector2.ZERO, PAGE).has_point(point):
			return false
		if not event is InputEventMouseButton or not event.is_pressed():
			return true
		var button: int = (event as InputEventMouseButton).button_index
		if button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			step = 1 if button == MOUSE_BUTTON_WHEEL_DOWN else -1
		elif point.y < 44:
			if reading.in_recipes() != (point.x >= 145):
				reading.flip_section()
			else:
				hide()
		elif point.y > 405:
			step = 1 if point.x > 160 else -1
	elif event.is_action_pressed(&"journal_recipes"):
		if visible:
			reading.flip_section()
		else:
			show()
	elif visible and (event.is_action_pressed(&"page_previous") or event.is_action_pressed(&"ui_page_up")):
		step = -1
	elif visible and (event.is_action_pressed(&"page_next") or event.is_action_pressed(&"ui_page_down")):
		step = 1
	else:
		return false
	if step > 0 and (reading.in_recipes() or reading.spread() < _start - 1):
		reading.turn_forward()
	elif step < 0 and (not reading.in_recipes() or reading.spread() > _start):
		reading.turn_back()
	queue_redraw()
	return true


func _draw() -> void:
	if reading == null:
		return
	draw_texture_rect(COVER, Rect2(Vector2.ZERO, PAGE), false)
	var recipes: bool = reading.in_recipes()
	_text("Voyage", 43, 29, 93, 19, GOLD if not recipes else Color("e7bd96"))
	_text("Recipes", 149, 29, 91, 19, GOLD if recipes else Color("b5c9b9"))
	var index: int = reading.spread() - _start if recipes else reading.spread()
	var total: int = _known.size() if recipes else _start
	var leaf: BookPage = reading.left_page()
	_text(leaf.heading, 41, 75, 241, 26, INK)
	draw_line(Vector2(74, 81), Vector2(249, 81), Color("9f6739"), 0.8, true)
	var tab: float = 196.0 if recipes else 89.0
	draw_line(Vector2(tab - 26, 34), Vector2(tab + 26, 34), GOLD, 1.4, true)
	var local: bool = recipes and _known[index].spread == Broth.RECIPE.spread
	_sketch.visible = local
	_waves.visible = local
	if local:
		var match_fish: bool = index == 0 or _known[index].id == _food.preparation()
		var ticks: Array[bool] = [_food.fish_added and _food.water >= 1 and match_fish,
				_food.seasoned, _food.golden()]
		for i: int in leaf.lines.size():
			var y: int = 275 + i * 26
			draw_circle(Vector2(55, y - 6), 6, INK, false, 1.3, true)
			if ticks[i]:
				draw_polyline(PackedVector2Array([Vector2(49, y - 7), Vector2(54, y - 1),
						Vector2(64, y - 15)]), SEA, 2.8, true)
			_text(leaf.lines[i], 71, y, 209, 19, INK, true)
		draw_line(Vector2(53, 339), Vector2(272, 339), Color("ae754c"), 0.8, true)
		_text(reading.right_page().lines[0], 37, 410, 248, 17, SEA)
	else:
		var y: int = 115
		for line: String in leaf.lines:
			for row: String in _wrap(line):
				_text(row, 41, y, 240, 17, INK, true)
				y += 23
	_text("%d  /  %d" % [index + 1, total], 116, 439, 90, 18, INK)
	for side: int in [-1, 1]:
		var active: bool = index + side >= 0 and index + side < total
		var color: Color = INK if active else Color("a68054")
		var tip := Vector2(161 + side * 106, 433)
		draw_line(tip, tip - Vector2(side * 24, 0), color, 2.5, true)
		draw_polyline(PackedVector2Array([tip - Vector2(side * 7, 6), tip,
				tip - Vector2(side * 7, -6)]), color, 2.5, true)


func _wrap(line: String) -> PackedStringArray:
	var rows := PackedStringArray()
	var row: String = ""
	for word: String in line.split(" ", false):
		if not row.is_empty() and HAND.get_string_size(row + " " + word, 0, -1, 17).x > 240:
			rows.append(row)
			row = ""
		row = (row + " " + word).strip_edges()
	rows.append(row)
	return rows


func _text(words: String, x: int, y: int, width: int, points: int, color: Color, hand: bool = false) -> void:
	var font: Font = HAND if hand else get_theme_default_font()
	while points > 10 and font.get_string_size(words, 0, -1, points).x > width:
		points -= 1
	draw_string(font, Vector2(x, y), words, HORIZONTAL_ALIGNMENT_LEFT if hand else HORIZONTAL_ALIGNMENT_CENTER,
			width, points, color)
