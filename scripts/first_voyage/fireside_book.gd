extends "res://scripts/reading/held_journal.gd"
## Bind the journal directly to the easel. Only the ink needs offscreen rendering.
const Recipes = preload("res://scripts/reading/recipe_notes.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
var reading: BookReading
var _food: Broth
var _known: Array[Recipe]
var _progress: int = -1
var _start: int


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_book = Node3D.new()


func mount(stand: Node3D) -> void:
	stand.add_child(_book)
	_book.scale = Vector3.ONE * 0.257
	_bind()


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
	var art: Texture2D = preload("res://assets/journal/recipe_stew.png")
	for i: int in _known.size():
		if _known[i].spread != Broth.RECIPE.spread:
			continue
		for side: int in 2:
			var page: BookPage = journal.pages[journal.recipes_at + 2 * i + side]
			page.illustration = null
			page.kitchen_sketch = AtlasTexture.new()
			page.kitchen_sketch.atlas = art
			var half: float = art.get_width() * 0.5
			var top: float = 0.115 if side == 0 else 0.0
			page.kitchen_sketch.region = Rect2(half * side, top * art.get_height(), half,
					art.get_height() * (0.37 if side == 0 else 0.43))
			if side == 1:
				page.heading = "Before the dive"
				page.lines = PackedStringArray(["Drink from the flask.", "Twice the breath till supper.",
						_known[i].note if i > 0 else "A pinch of salt helps."])
	reading = BookReading.new(journal)
	_tick()
	show_spread(reading)


func _tick() -> void:
	var leaf: BookPage = reading.left_page()
	if leaf.kitchen_sketch == null:
		return
	var recipe: Recipe = _known[reading.spread() - _start]
	var flags: Array[bool] = [_food.fish_added and _food.water >= 1.0 and
			(recipe == Broth.RECIPE or recipe.id == _food.preparation()), _food.seasoned, _food.golden()]
	leaf.pencil_ticks.clear()
	for i: int in flags.size():
		if flags[i]:
			leaf.pencil_ticks.append(Vector2(52, 538 + i * 71))


func refresh() -> void:
	var value: int = int(_food.fish_added) + 2 * int(_food.water >= 1.0) \
			+ 4 * int(_food.seasoned) + 8 * int(_food.golden())
	if value == _progress or (_turning != null and _turning.is_running()):
		return
	_progress = value
	if reading.left_page().kitchen_sketch != null:
		_tick()
		_paint(_leaves[0], reading.left_page(), reading.left_index + 1)


func turn(step: int) -> void:
	var moved: bool = false
	if step == 0:
		moved = reading.flip_section()
	elif step < 0 and (not reading.in_recipes() or reading.spread() > _start):
		moved = reading.turn_back()
	elif step > 0 and (reading.in_recipes() or reading.spread() < _start - 1):
		moved = reading.turn_forward()
	if moved:
		_tick()
		show_spread(reading)


func place_label() -> String:
	if reading.in_recipes():
		return "Recipes   %d / %d" % [reading.spread() - _start + 1, _known.size()]
	return "Voyage   %d / %d" % [reading.spread() + 1, _start]
