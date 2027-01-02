extends CanvasLayer
## One spread in the prototype, with a second pencil entry on the right leaf.
const Lens = preload("res://scripts/intro/spyglass_lens.gd")
## Where the words go on the right leaf: under what is on the boat's, or on a clean one.
const BY_THE_BOAT: Vector2 = Vector2(820, 525)
const ON_ITS_OWN: Vector2 = Vector2(835, 290)

## The bearing and distance change throughout one continuous rowing leg.
class Course extends QuestNote:
	func is_same(other: QuestNote) -> bool:
		return other is Course


var rowing := false
var page: TextureRect = TextureRect.new()
var lens: Lens
var badge: UnreadBadge = UnreadBadge.make("BoatNews", JournalNews.BADGE)
var recipe_badge: UnreadBadge = UnreadBadge.make("StockNews", JournalNews.RECIPE_BADGE)
var variations: Array[StringName] = []
var stock_unread: bool = false
var objective: Label
var _slip: ObjectiveSlip
## The rest of what is on the screen, which makes room for what is written here.
var hud: Hud3D
## Whether they are in the middle of a job that takes both hands.
var hands_full: bool = false
var _last_goal: String = ""
## Local instructions temporarily take the place of a longer job.
var checklist: QuestNote
var _shown_list: QuestNote
var prompt: Label
## Somebody is speaking: the hints keep out of the way and come back afterwards.
var talking: bool = false
var note: Label
var _sketch := TextureRect.new()
var _addition: Label
var _turning: Label
var _written: DayPages
var _pages: Array[StringName] = []
var _open: int = 0
var _shelf: String = ""
var _when: String = ""
var _timer: float = 0.0


func _ready() -> void:
	layer = 85
	objective = _line(9, 12)
	prompt = _line(-35, 13)
	note = _line(-61, 12)
	add_child(badge)
	add_child(recipe_badge)
	badge.position = JournalNews.PLACE
	add_child(page)
	page.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	page.stretch_mode = TextureRect.STRETCH_SCALE
	page.hide()
	page.add_child(_sketch)
	_sketch.position = Vector2(70, 208)
	_sketch.hide()
	_addition = Label.new()
	page.add_child(_addition)
	_addition.add_theme_font_override("font", load("res://assets/fonts/Kalam-Regular.ttf") as Font)
	_addition.add_theme_font_size_override("font_size", 39)
	_addition.add_theme_color_override("font_color", Color("443735"))
	page.size = Vector2(1536, 1024)
	_turning = Label.new()
	page.add_child(_turning)
	_turning.add_theme_font_override("font", _addition.get_theme_font("font"))
	_turning.add_theme_font_size_override("font_size", 30)
	_turning.add_theme_color_override("font_color", Color("6b5a55"))
	_turning.position = Vector2(820, 8)
	_turning.size = Vector2(680, 40)
	_turning.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	page.scale = Vector2.ONE * minf(extent.x / 1536.0, extent.y / 1024.0) * 0.96
	page.position = (extent - page.size * page.scale) / 2.0


## Opens the book at the newest of what's been written, to turn through with [method turn].
## [param when] is the day and time, along the head of the page.
func read_pages(written: DayPages, when: String, shelf: String = "") -> void:
	_when = when
	_written = written
	_pages = written.to_read()
	_shelf = shelf
	if not shelf.is_empty():
		_pages.append(&"shelf")
	_open = _pages.size() - 1
	# At the newest, wherever in the book that is.
	if shelf.is_empty() and not written.written.is_empty():
		var newest: int = _pages.find(written.written[-1])
		_open = newest if newest >= 0 else _open
	turn(0)
	badge.hide()


func turn(by: int) -> void:
	_open = clampi(_open + by, 0, _pages.size() - 1)
	var spread: String = _written.spread(_pages[_open])
	var leaf: StringName = _pages[_open]
	_sketch.scale = Vector2.ONE
	_sketch.visible = leaf == DayPages.REPAIRS or leaf == DayPages.ROCKS or leaf in DayPages.LEADS
	if _sketch.visible:
		var ink := AtlasTexture.new()
		ink.atlas = load(DayPages.BOAT_SPREAD) as Texture2D
		ink.region = Rect2(50, 110, 655, 400)
		if leaf == DayPages.ROCKS:
			ink.region = Rect2(450, 139, 225, 89)
		_sketch.texture = ink
		_sketch.size = ink.get_size()
		_sketch.position = Vector2(377, 440) - _sketch.size * 0.5
	page.texture = load(spread) as Texture2D
	_addition.position = BY_THE_BOAT if spread == DayPages.BOAT_SPREAD else ON_ITS_OWN
	_addition.add_theme_font_size_override("font_size", 33 if leaf == DayPages.LUNCH else 39)
	_addition.text = _shelf if leaf == &"shelf" else DayPages.WORDS.get(leaf, "")
	if DayPages.RECIPES.has(leaf):
		Game.dialogue.set_flag(DayPages.RECIPES[leaf].unread_flag, 0)
	if leaf == DayPages.LUNCH:
		var broth := preload("res://data/recipes/grans_broth.tres")
		_sketch.texture = broth.spread
		if not variations.is_empty():
			_addition.text = broth.title + "\n\n" + "\n".join(broth.steps) + "\n50% more air for 5 minutes\nafter drinking.\n"
			for recipe: Recipe in preload("res://scripts/first_voyage/camp_broth.gd").recipes(variations).slice(1):
				_addition.text += "\n" + recipe.title + "\n" + recipe.note
		_sketch.scale = Vector2.ONE * 0.42
		_sketch.size = _sketch.texture.get_size()
		_sketch.position = Vector2(377, 475) - _sketch.size * 0.21
		_sketch.show()
		stock_unread = false
	page.show()


func glass(on: bool) -> void:
	if on:
		lens = Lens.new()
		add_child(lens)
		lens.focus = 1.0
		lens.hide_hint()
		move_child(lens, 0)
	elif lens != null:
		lens.queue_free()
		lens = null


func tell(words: String, seconds: float = 4.0) -> void:
	_timer = seconds
	note.text = words


## Whether something is still being said.
func is_telling() -> bool:
	return _timer > 0.0


func use_hud(with: Hud3D) -> void:
	hud = with
	_slip = ObjectiveSlip.new()
	hud.add_child(_slip)
	hud.objective_wanted.connect(_slip.remind)
	objective.hide()


func _process(delta: float) -> void:
	recipe_badge.visible = (stock_unread or DayPages.has_new_recipe()) and not talking \
			and not page.visible and not hands_full
	recipe_badge.position = JournalNews.PLACE + (JournalNews.STEP if badge.visible else Vector2.ZERO)
	if not talking:
		_timer = maxf(_timer - delta, 0.0)
	note.visible = _timer > 0.0 and not page.visible and not talking
	var exploring := not page.visible and lens == null and not talking
	objective.visible = _slip == null and exploring
	if _slip != null:
		var current := checklist if objective.text.is_empty() else null
		if _last_goal != objective.text or current != _shown_list:
			var finished := _shown_list != null and checklist == null
			_shown_list = current
			_last_goal = objective.text
			var next := current
			if rowing and not _last_goal.is_empty():
				next = Course.new(&"first_voyage", &"rowing", "First voyage",
						[QuestNote.Step.new(_last_goal)])
			elif not _last_goal.is_empty():
				next = QuestNote.new(&"first_voyage", &"journey", "First voyage",
						[QuestNote.Step.new(_last_goal)])
			_slip.show_note(next, finished)
		_slip.step(visible and exploring and (current != null or not _last_goal.is_empty()), delta)
	prompt.visible = not page.visible and not talking
	if hud != null:
		hud.hides_toolbar = hands_full
		hud.hides_held_name = prompt.visible and not prompt.text.is_empty()
	_turning.text = "%s%s%s" % ["◂   " if _open > 0 else "", _when,
			"   ▸" if _open < _pages.size() - 1 else ""]


func _line(y: int, font_size: int) -> Label:
	var label: Label = Label.new()
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if y > 0 else Control.PRESET_BOTTOM_WIDE)
	label.offset_top = y
	label.offset_bottom = y + 19
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color("fff2cc"))
	label.add_theme_color_override("font_outline_color", Color("271f29"))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## A quiet line in the top corner, for what's being carried.
func corner_line() -> Label:
	var label: Label = _line(27, 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.offset_right = -10.0
	return label
