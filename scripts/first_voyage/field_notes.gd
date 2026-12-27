extends CanvasLayer
## One spread in the prototype, with a second pencil entry on the right leaf.
const Lens = preload("res://scripts/intro/spyglass_lens.gd")
const PAPER: String = "res://assets/first_voyage/boat.png"

var page: TextureRect = TextureRect.new()
var lens: Lens
var badge: UnreadBadge = UnreadBadge.make("BoatNews", JournalNews.BADGE)
var objective: Label
var prompt: Label
var note: Label
var _addition: Label
var _timer: float = 0.0


func _ready() -> void:
	layer = 85
	objective = _line(9, 12)
	prompt = _line(-35, 13)
	note = _line(-61, 12)
	add_child(badge)
	badge.position = JournalNews.PLACE
	add_child(page)
	page.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	page.stretch_mode = TextureRect.STRETCH_SCALE
	page.texture = load(PAPER) as Texture2D
	page.hide()
	_addition = Label.new()
	page.add_child(_addition)
	_addition.add_theme_font_override("font", load("res://assets/fonts/Kalam-Regular.ttf") as Font)
	_addition.add_theme_font_size_override("font_size", 39)
	_addition.add_theme_color_override("font_color", Color("443735"))
	_addition.position = Vector2(820, 525)
	page.size = Vector2(1536, 1024)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	page.scale = Vector2.ONE * minf(extent.x / 1536.0, extent.y / 1024.0) * 0.96
	page.position = (extent - page.size * page.scale) / 2.0


func read(rowed: bool, visited: bool = false, discovery: String = "") -> void:
	page.show()
	_addition.visible = rowed or not discovery.is_empty()
	if not discovery.is_empty():
		_addition.text = discovery
	elif visited:
		_addition.text = "We found the golden shoal!\n\nThey dance in our wake when\nwe turn. There’s a high rock\nbeyond them. Gull’s Rest!"
	else:
		_addition.text = "We’re afloat! Clem’s on watch.\n\nI pull to go ahead, back water\nto stop, and ease off on one side\nto turn. Look for our teal\nflag on the west beach."
	badge.hide()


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


func _process(delta: float) -> void:
	_timer = maxf(_timer - delta, 0.0)
	note.visible = _timer > 0.0 and not page.visible
	objective.visible = not page.visible and lens == null
	prompt.visible = not page.visible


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
