class_name PauseCraftsPage
extends Control
## Page two of the [PauseScreen], Crafts (#743): one parchment card pinned to
## the board for each craft, with its hand-drawn icon, the level it has
## reached, a brass bar for how far it is to the next, and its abilities: those learned ticked, the next one faint.
##
## Read-only: it shows what [Crafts] holds and changes nothing, so it opens
## wherever Settings does.

## The card and its pin (Codex, our own art). Without them a plain sheet and
## a brass dot are drawn.
const CARD_PATH: String = "res://assets/placeholder/crafts/card.png"
const PIN_PATH: String = "res://assets/placeholder/crafts/pin.png"
## The board the cards are pinned to: a quiet one of its own, so nothing
## painted behind them competes with them.
const BOARD_PATH: String = "res://assets/placeholder/crafts/board.png"
const HAND: Font = preload("res://assets/fonts/Kalam-Regular.ttf")
const TITLE_FONT: Font = preload("res://assets/fonts/title_font.tres")
## Pencil, as in the journal, and the paper's own colour for a missing card.
const GRAPHITE: Color = Color(0.27, 0.24, 0.23)
const PAPER: Color = Color(0.93, 0.84, 0.66)
## A card's size and the gap between cards, in board pixels.
const CARD_SIZE: Vector2 = Vector2(94.0, 190.0)
const CARD_GAP: float = 10.0
## How far down the board the cards are pinned.
const CARD_TOP: float = 28.0
## How askew each card hangs, in degrees, as pinned by hand.
const TILTS: Array[float] = [-1.2, 0.6, 1.0]

var _crafts: Crafts = null
var _cards: Array[Card] = []

@onready var _board: Panel = %CraftsBoard


func _ready() -> void:
	hide()
	_dress()
	_board.draw.connect(_draw_board)


## Shows [param crafts]. The cards are made again for them.
func setup(crafts: Crafts) -> void:
	_crafts = crafts
	for card: Card in _cards:
		card.queue_free()
	_cards.clear()
	if _crafts == null:
		return
	var ids: Array[StringName] = _crafts.ids()
	var across: float = ids.size() * CARD_SIZE.x + (ids.size() - 1) * CARD_GAP
	var card_art: Texture2D = _art(CARD_PATH)
	var pin_art: Texture2D = _art(PIN_PATH)
	for i: int in ids.size():
		var card: Card = Card.new(_crafts.craft(ids[i]), card_art, pin_art)
		card.position = Vector2((_board.size.x - across) / 2.0 + i * (CARD_SIZE.x + CARD_GAP),
				CARD_TOP)
		var tilt: float = TILTS[i % TILTS.size()]
		card.rotation = deg_to_rad(tilt)
		_board.add_child(card)
		_cards.append(card)
	_refresh()


## Shows the page, up to date.
func bring_out() -> void:
	show()
	_refresh()
	# Nothing here takes the D-pad, so nothing on another page keeps it.
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()


## The level each card shows, by craft id.
func levels_shown() -> Dictionary[StringName, int]:
	var shown: Dictionary[StringName, int] = {}
	for card: Card in _cards:
		shown[card.craft.id] = card.level
	return shown


func _refresh() -> void:
	if _crafts == null:
		return
	for card: Card in _cards:
		card.show_progress(_crafts.level(card.craft.id), _crafts.progress(card.craft.id))


func _art(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _dress() -> void:
	dress_board(_board)


## Dresses [param board] as the quiet board the cards are pinned to.
static func dress_board(board: Panel) -> void:
	var back: StyleBoxTexture = StyleBoxTexture.new()
	var art: String = BOARD_PATH if ResourceLoader.exists(BOARD_PATH) else InventoryScreen.ART_PATH
	if ResourceLoader.exists(art):
		back.texture = load(art) as Texture2D
		board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		back.texture = InventoryScreen.WOOD
		back.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.modulate_color = InventoryScreen.WOOD_TINT
	board.add_theme_stylebox_override(&"panel", back)


func _draw_board() -> void:
	if not ResourceLoader.exists(BOARD_PATH) and not ResourceLoader.exists(InventoryScreen.ART_PATH):
		InventoryScreen.draw_trim(_board)


## One craft's card: drawn, with its words as labels so they can be read.
class Card:
	extends Control

	var craft: Craft
	var level: int = 1
	var progress: float = 0.0
	## How far the bar is drawn now: it eases towards [member progress].
	var _shown: float = 0.0
	## The level the bar was last drawn for. A new level fills from empty.
	var _shown_level: int = 0
	var _ease: Tween
	var _paper: Texture2D
	var _pin: Texture2D
	var _name: Label
	var _level: Label
	var _next: Label

	func _init(which: Craft, paper: Texture2D, pin: Texture2D) -> void:
		craft = which
		_paper = paper
		_pin = pin
		size = CARD_SIZE
		pivot_offset = Vector2(CARD_SIZE.x / 2.0, 0.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_name = _label(craft.display_name, TITLE_FONT, 8, InventoryScreen.CREAM,
				Rect2(14.0, 13.0, CARD_SIZE.x - 28.0, 12.0))
		_level = _label("", HAND, 13, GRAPHITE, Rect2(10.0, 98.0, CARD_SIZE.x - 20.0, 16.0))
		_next = _label("next: ?", HAND, 9, Color(GRAPHITE, 0.42),
				Rect2(26.0, 140.0, CARD_SIZE.x - 32.0, 12.0))
		_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	## Shows [param reached] and [param along] the way to the next level.
	## The bar eases from where it was last drawn, so XP earned since the
	## page was last open fills in as it opens.
	func show_progress(reached: int, along: float) -> void:
		level = reached
		progress = along
		_level.text = "Level %d" % level
		var from: float = _shown if reached == _shown_level else 0.0
		_shown_level = reached
		if _ease != null:
			_ease.kill()
		if not is_inside_tree() or is_equal_approx(from, along):
			_show_at(along)
			return
		_show_at(from)
		# The game is paused under the pause screen: the bar moves anyway.
		_ease = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_ease.tween_method(_show_at, from, along, 0.7) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _show_at(along: float) -> void:
		_shown = along
		queue_redraw()

	func _label(words: String, font: Font, font_size: int, ink: Color, box: Rect2) -> Label:
		var label: Label = Label.new()
		label.text = words
		label.position = box.position
		label.size = box.size
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override(&"font", font)
		label.add_theme_font_size_override(&"font_size", font_size)
		label.add_theme_color_override(&"font_color", ink)
		# The menu theme rings every label in navy, which smears pencil.
		label.add_theme_constant_override(&"outline_size", 0)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		return label

	func _draw() -> void:
		var sheet: Rect2 = Rect2(Vector2.ZERO, size)
		if _paper != null:
			draw_texture_rect(_paper, sheet, false)
		else:
			draw_rect(sheet, PAPER)
			draw_rect(sheet, Color(GRAPHITE, 0.4), false, 1.0)
		# The name plate under the name, as on the tabs.
		PauseScreen.draw_plate(self, Rect2(_name.position + Vector2(-3.0, 0.0),
				_name.size + Vector2(6.0, 0.0)), Color(0.82, 0.78, 0.74))
		if craft.icon != null:
			draw_texture_rect(craft.icon, Rect2(Vector2(size.x / 2.0 - 32.0, 30.0),
					Vector2(64.0, 64.0)), false)
		_draw_bar(Rect2(14.0, 121.0, size.x - 28.0, 5.0))
		# The next ability: an empty box, faint, until abilities come.
		draw_rect(Rect2(16.0, 142.5, 6.0, 6.0), Color(GRAPHITE, 0.42), false, 0.8)
		var pin_at: Vector2 = Vector2(size.x / 2.0, 2.0)
		if _pin != null:
			draw_texture_rect(_pin, Rect2(pin_at - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), false)
		else:
			draw_circle(pin_at, 3.5, InventoryScreen.BRASS, true, -1.0, true)

	# A rounded brass bar in a dark rim, filled as far as the craft has come,
	# with soft ends and a light along its top as polished brass catches it.
	func _draw_bar(bar: Rect2) -> void:
		_draw_round(bar.grow(1.0), Color(InventoryScreen.EDGE, 0.85))
		_draw_round(bar, InventoryScreen.BRASS.darkened(0.6))
		# Too short to round, a sliver of fill reads as a blot: start it at
		# the width of its own rounded end.
		var reach: float = bar.size.x * clampf(_shown, 0.0, 1.0)
		if reach <= 0.0:
			return
		var fill: Rect2 = Rect2(bar.position, Vector2(maxf(reach, bar.size.y), bar.size.y))
		_draw_round(fill, InventoryScreen.BRASS)
		var shine: Rect2 = Rect2(fill.position + Vector2(1.0, 0.6),
				Vector2(maxf(fill.size.x - 2.0, 0.0), fill.size.y * 0.38))
		_draw_round(shine, Color(InventoryScreen.BRASS.lightened(0.45), 0.7))

	func _draw_round(box: Rect2, colour: Color) -> void:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = colour
		style.set_corner_radius_all(ceili(box.size.y / 2.0))
		style.corner_detail = 8
		style.anti_aliasing = true
		style.anti_aliasing_size = 0.5
		draw_style_box(style, box)
