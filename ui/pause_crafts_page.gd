class_name PauseCraftsPage
extends Control
## Page two of the [PauseScreen], Crafts (#743): one parchment card pinned to
## the board for each craft, with its hand-drawn icon, the level it has
## reached, a pencilled tally against a brass bar for how far it is to the
## next, and its abilities: those learned ticked, the next one faint.
##
## Read-only: it shows what [Crafts] holds and changes nothing, so it opens
## wherever Settings does.

## The card and its pin (Codex, our own art). Without them a plain sheet and
## a brass dot are drawn.
const CARD_PATH: String = "res://assets/placeholder/crafts/card.png"
const PIN_PATH: String = "res://assets/placeholder/crafts/pin.png"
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
	var back: StyleBoxTexture = StyleBoxTexture.new()
	if ResourceLoader.exists(InventoryScreen.ART_PATH):
		back.texture = load(InventoryScreen.ART_PATH) as Texture2D
		_board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		back.texture = InventoryScreen.WOOD
		back.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.modulate_color = InventoryScreen.WOOD_TINT
	_board.add_theme_stylebox_override(&"panel", back)


func _draw_board() -> void:
	if not ResourceLoader.exists(InventoryScreen.ART_PATH):
		InventoryScreen.draw_trim(_board)


## One craft's card: drawn, with its words as labels so they can be read.
class Card:
	extends Control

	## How many pencil strokes make a full tally to the next level.
	const STROKES: int = 10

	var craft: Craft
	var level: int = 1
	var progress: float = 0.0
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
	func show_progress(reached: int, along: float) -> void:
		level = reached
		progress = along
		_level.text = "Level %d" % level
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
		_draw_tally(Rect2(14.0, 119.0, size.x - 28.0, 9.0))
		# The next ability: an empty box, faint, until abilities come.
		draw_rect(Rect2(16.0, 142.5, 6.0, 6.0), Color(GRAPHITE, 0.42), false, 0.8)
		var pin_at: Vector2 = Vector2(size.x / 2.0, 2.0)
		if _pin != null:
			draw_texture_rect(_pin, Rect2(pin_at - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), false)
		else:
			draw_circle(pin_at, 3.5, InventoryScreen.BRASS, true, -1.0, true)

	# A brass bar filled as far as the craft has come, with a pencil stroke
	# above it for every tenth of the way, a five-bar gate at a time.
	func _draw_tally(box: Rect2) -> void:
		var bar: Rect2 = Rect2(box.position + Vector2(0.0, box.size.y - 3.0),
				Vector2(box.size.x, 3.0))
		draw_rect(bar.grow(0.5), Color(InventoryScreen.EDGE, 0.8))
		draw_rect(bar, InventoryScreen.BRASS.darkened(0.5))
		if progress > 0.0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)),
					InventoryScreen.BRASS)
		var strokes: int = floori(progress * STROKES + 0.001)
		var step: float = box.size.x / (STROKES + 1.0)
		var pencil: Color = Color(GRAPHITE, 0.85)
		for i: int in strokes:
			var x: float = box.position.x + step * (i + 0.5 + floorf(i / 5.0) * 0.3)
			if i % 5 == 4:
				# The fifth stroke crosses the four before it.
				var start: float = box.position.x + step * (i - 4 + 0.3 + floorf(i / 5.0) * 0.3)
				draw_line(Vector2(start, box.position.y + 4.0), Vector2(x, box.position.y),
						pencil, 0.8, true)
			else:
				draw_line(Vector2(x, box.position.y + 5.0), Vector2(x + 0.6, box.position.y),
						pencil, 0.8, true)
