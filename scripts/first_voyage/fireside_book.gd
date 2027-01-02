extends "res://scripts/reading/held_journal.gd"
## Bind the journal directly to the easel. Only the ink needs offscreen rendering.
signal seen(key: StringName)

const Session = preload("res://scripts/cooking/cooking_session.gd")
const Recipes = preload("res://scripts/reading/recipe_notes.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
var reading: BookReading
var _food: Session
var unread: Array[StringName] = []
var _ids: Array[StringName] = []
var _listed: int = 0
var _known: Array[Recipe]
var _progress: int = -1
var _start: int
var _badge: UnreadBadge = UnreadBadge.make("RecipeNews", JournalNews.RECIPE_BADGE)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_book = Node3D.new()
	add_child(_badge)
	_badge.position = Vector2(22, 64)


func mount(stand: Node3D) -> void:
	stand.add_child(_book)
	_book.scale = Vector3.ONE * 0.257
	_bind()


func open(food: Session, discoveries: Array[StringName], voyage: DayPages) -> void:
	_food = food
	var journal := Book.new()
	journal.title = "Journal"
	if voyage != null:
		for key: StringName in voyage.to_read():
			# Recipes have a section of their own, below.
			if DayPages.RECIPES.has(key):
				continue
			var lines: PackedStringArray = DayPages.WORDS[key].split("\n")
			journal.pages.append(BookPage.make(lines[0], lines.slice(1)))
			journal.pages.append(BookPage.new())
	if journal.pages.is_empty():
		journal.pages.append(BookPage.make("Woodland Bay", DayPages.WORDS[DayPages.LUNCH].split("\n")))
	_ids = discoveries
	_listed = _ids.size()
	if food.setup == null:
		_known = Broth.recipes(discoveries)
	else:
		_known.append(food.setup.introduction)
		for key: StringName in discoveries:
			_known.append(food.setup.by_id(key))
	for entry: Recipe in Recipes.learned(Game.dialogue):
		if not _known.has(entry):
			_known.append(entry)
	Recipes.append_known(journal, Game.dialogue, _known)
	journal.opens_at = journal.recipes_at
	_start = journal.recipes_at >> 1
	var art: Texture2D = preload("res://assets/journal/recipe_stew.png")
	for i: int in _known.size():
		if food.setup != null and i == 0:
			for side: int in 2:
				var intro: BookPage = journal.pages[journal.recipes_at + side]
				intro.illustration = null
				intro.kitchen_sketch = AtlasTexture.new()
				intro.kitchen_sketch.atlas = _known[i].spread
				var size: Vector2 = _known[i].spread.get_size()
				intro.kitchen_sketch.region = Rect2(side * size.x * 0.5, size.y * 0.14, size.x * 0.5, size.y * 0.455)
				if side == 1:
					intro.heading = "At the fire"
			continue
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
				page.lines = PackedStringArray(["Drink from the flask.", "50% more air for 5 min.",
						_known[i].note if i > 0 else "Stir in slow circles."])
	reading = BookReading.new(journal)
	_tick()
	show_spread(reading)


func _tick() -> void:
	var leaf: BookPage = reading.left_page()
	if leaf.kitchen_sketch == null:
		return
	var recipe: Recipe = _known[reading.spread() - _start]
	var flags: Array[bool] = []
	if _food is Broth:
		var broth := _food as Broth
		flags = [broth.fish_added and broth.water >= 1.0 and
				(recipe == Broth.RECIPE or recipe.id == broth.preparation()), broth.seasoned, broth.golden()]
	leaf.pencil_ticks.clear()
	for i: int in flags.size():
		if flags[i]:
			leaf.pencil_ticks.append(Vector2(52, 538 + i * 71))


func refresh(viewing: bool) -> void:
	if _listed < _ids.size():
		_badge.flash()
	_badge.visible = not unread.is_empty()
	while _listed < _ids.size():
		var key: StringName = _ids[_listed]
		_listed += 1
		var recipe: Recipe = _food.setup.by_id(key) if _food.setup != null else Broth.recipes([key])[1]
		if not _known.has(recipe):
			_known.append(recipe)
			reading.book.pages.append_array(Recipes.leaves(recipe, Game.dialogue))
	if viewing and reading.in_recipes() and (_turning == null or not _turning.is_running()):
		var opened: StringName = _known[reading.spread() - _start].id
		if unread.has(opened):
			seen.emit(opened)
	if not _food is Broth:
		return
	var broth := _food as Broth
	var value: int = int(broth.fish_added) + 2 * int(broth.water >= 1.0) \
			+ 4 * int(broth.seasoned) + 8 * int(broth.golden())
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
		return "Recipes   %d / %d%s" % [reading.spread() - _start + 1, _known.size(), "   · New" if not unread.is_empty() else ""]
	return "Voyage   %d / %d" % [reading.spread() + 1, _start]
