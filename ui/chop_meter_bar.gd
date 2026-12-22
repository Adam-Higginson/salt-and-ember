class_name ChopMeterBar
extends Control
## The chop meter while you chop at a board (#152, #207): a small brass-rimmed
## bar, held still below the middle of the screen, with the sweet spot in its
## middle (bright gold for a perfect cut, a paler band either side for a good
## one) and a marker sweeping across it. Cut while the marker's in the gold.
## Facing food to cut without the knife in hand, it says so instead.
##
## Display only: the meter itself is the board's [ChopMeter], ticked by its
## [Counter3D]. This finds the board whose meter is up and draws it there.

const BACKGROUND: Color = Color(0.04, 0.1, 0.13, 0.88)
const BRASS: Color = Color(0.8, 0.6, 0.26)
const GOOD: Color = Color(0.62, 0.45, 0.2)
const PERFECT: Color = Color(1.0, 0.8, 0.36)
const MARKER: Color = Color(1.0, 0.97, 0.9)
const TEXT: Color = Color(0.95, 0.9, 0.8)
const PIP_EMPTY: Color = Color(0.1, 0.2, 0.23, 0.9)
## The bar's size, in the HUD's pixels.
const BAR: Vector2 = Vector2(64, 6)
## How far down the screen the bar's middle sits, as a share of its height.
const HEIGHT_SHARE: float = 0.7

## The board being drawn, or null.
var counter: Counter3D:
	get:
		return _counter

var _counter: Counter3D = null
var _needs_knife: bool = false
var _rail: StyleBoxFlat = HearthUI.panel(BACKGROUND, BRASS, 3, 2)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = BAR + Vector2(4, 12)


func _process(_delta: float) -> void:
	_counter = null
	_needs_knife = false
	for node: Node in get_tree().get_nodes_in_group(Counter3D.GROUP):
		var board: Counter3D = node as Counter3D
		if board != null and (board.is_meter_up() or board.needs_knife()):
			_counter = board
			_needs_knife = not board.is_meter_up()
			break
	visible = _counter != null
	if visible:
		position = pinned_position(get_viewport_rect().size, size)
		queue_redraw()


## Where the bar sits on a screen of [param screen] pixels: held still in the
## middle, a little below centre, above the toolbar. It used to follow the
## board on screen, and shook as the ship rocked the board (#207).
static func pinned_position(screen: Vector2, bar_size: Vector2) -> Vector2:
	return (Vector2(screen.x / 2.0, screen.y * HEIGHT_SHARE) - bar_size / 2.0).round()


func _draw() -> void:
	if _counter == null:
		return
	if _needs_knife:
		_draw_words(_counter.knife_hint())
		return
	var meter: ChopMeter = _counter.meter
	var bar: Rect2 = Rect2(Vector2(2, 6), BAR)
	# A cut lights the rim up a moment: gold and wider for a perfect one.
	var flash: float = _counter.flash_left / Counter3D.FLASH_SECONDS
	if flash > 0.0:
		var perfect: bool = _counter.last_grade == ChopMeter.Grade.PERFECT
		var glow: Color = PERFECT if perfect else MARKER
		glow.a = flash * (0.9 if perfect else 0.45)
		draw_rect(bar.grow(3 if perfect else 2), glow)
	draw_style_box(_rail, bar.grow(1))
	_draw_zone(bar, meter.good_width, GOOD)
	_draw_zone(bar, meter.perfect_width, PERFECT)
	var x: float = bar.position.x + meter.position * bar.size.x
	var tip: Vector2 = Vector2(x, bar.position.y - 1)
	var end: Vector2 = Vector2(x, bar.end.y + 1)
	draw_line(tip, end, HearthUI.INK, 2.5, true)
	draw_line(tip, end, MARKER, 1.15, true)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-2.5, -3),
			tip + Vector2(2.5, -3), tip + Vector2(0, 0.5)]), MARKER)
	_draw_pips(bar, _counter.cut_progress())


# One pip under the bar for each cut the cut under way takes, filled for
# each made.
func _draw_pips(bar: Rect2, progress: Vector2i) -> void:
	if progress.y <= 0:
		return
	var step: float = 5.0
	var left: float = bar.get_center().x - (progress.y - 1) * step * 0.5
	for pip: int in progress.y:
		var at: Vector2 = Vector2(left + pip * step, bar.end.y + 4.5)
		draw_circle(at, 2.0, BRASS, true, -1, true)
		draw_circle(at, 1.5, PERFECT if pip < progress.x else PIP_EMPTY, true, -1, true)
		if pip < progress.x:
			HearthUI.ember(self, at, 0.9)


# A band of [param width] (a share of the bar) round the meter's centre.
func _draw_zone(bar: Rect2, width: float, colour: Color) -> void:
	var centre: float = bar.position.x + _counter.meter.centre * bar.size.x
	var half: float = width * bar.size.x / 2.0
	draw_rect(Rect2(centre - half, bar.position.y, half * 2.0, bar.size.y), colour)


func _draw_words(words: String) -> void:
	var font: Font = HearthUI.BODY
	var font_size: int = 9
	var width: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at: Vector2 = Vector2(roundf(size.x / 2.0 - width / 2.0), 10)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, HearthUI.INK)
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TEXT)
