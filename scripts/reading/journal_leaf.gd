extends Control
## Ink drawn once per leaf at print resolution, independent of the HUD scale.

const PEN: Font = preload("res://assets/fonts/Kalam-Regular.ttf")
const INK: Color = Color("422f23")
const RED: Color = Color("904227")
const BLUE: Color = Color("31536a")
const PAPER: Color = Color("f5e3b9")
const SIZE: Vector2i = Vector2i(640, 840)
const WIDTH: float = 494.0

var page: BookPage
var number: int


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), PAPER)
	if page == null:
		return
	if page.kitchen_sketch != null:
		draw_texture_rect(page.kitchen_sketch, Rect2(0, 0, 640, 410), false)
		draw_string(PEN, Vector2(59, 470), page.heading, HORIZONTAL_ALIGNMENT_LEFT, 530, 46, RED)
		draw_line(Vector2(60, 480), Vector2(485, 476), INK, 2.0, true)
		for i: int in page.lines.size():
			var words: String = page.lines[i]
			var point_size: int = 39
			while point_size > 26 and PEN.get_string_size(words, 0, -1, point_size).x > 510:
				point_size -= 1
			draw_string(PEN, Vector2(81, 550 + i * 71), words, HORIZONTAL_ALIGNMENT_LEFT, 510, point_size, INK)
		draw_ticks(self, page, Vector2.ZERO, 1.0)
		return
	if page.illustration != null:
		draw_texture_rect(page.illustration, Rect2(Vector2.ZERO, size), false)
		draw_ticks(self, page, Vector2.ZERO, 1.0)
		return
	var x: float = 72.0
	if not page.heading.is_empty():
		draw_string(PEN, Vector2(x, 106), page.heading, HORIZONTAL_ALIGNMENT_LEFT, WIDTH, 51, RED)
		var end: float = minf(WIDTH, PEN.get_string_size(page.heading, 0, -1, 51).x)
		draw_line(Vector2(x, 121), Vector2(x + end, 116), RED, 2.0, true)
	var y: float = 157.0
	var point: int = 42
	var bottom: float = 492.0 if page.pennant else 736.0
	while point > 28 and y + _height(point) > bottom:
		point -= 1
	for words: String in page.lines:
		draw_multiline_string(PEN, Vector2(x, y + PEN.get_ascent(point)), words,
				HORIZONTAL_ALIGNMENT_LEFT, WIDTH, point, -1, INK)
		y += PEN.get_multiline_string_size(words, 0, WIDTH, point).y + 16.0
	if page.pennant:
		_flag()
	var label: String = str(number)
	draw_string(PEN, Vector2(290, 790), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 28, RED)
	draw_line(Vector2(239, 782), Vector2(277, 780), RED, 1.5)
	draw_line(Vector2(364, 781), Vector2(401, 780), RED, 1.5)


## The held leaf draws at full resolution. The flat scan fits the screen.
static func draw_ticks(canvas: CanvasItem, leaf: BookPage, origin: Vector2, scale_factor: float) -> void:
	for centre: Vector2 in leaf.pencil_ticks:
		var at: Vector2 = origin + centre * scale_factor
		var rise: float = 21.0 + fmod(centre.x + centre.y, 6.0)
		var stroke: PackedVector2Array = PackedVector2Array([
			at + Vector2(-12, -2) * scale_factor,
			at + Vector2(-4, 10) * scale_factor,
			at + Vector2(6, -5) * scale_factor,
			at + Vector2(22, -rise) * scale_factor])
		canvas.draw_polyline(stroke, Color("41372ee0"), 4.2 * scale_factor, true)
		canvas.draw_line(stroke[1], stroke[3] + Vector2(4, -2) * scale_factor,
				Color("58473799"), 1.6 * scale_factor, true)


func _height(point: int) -> float:
	var total: float = 0
	for words: String in page.lines:
		total += PEN.get_multiline_string_size(words, 0, WIDTH, point).y + 16.0
	return total


# A salt-stained pennant copied from the spyglass. The arch is bare paper.
func _flag() -> void:
	var outline: PackedVector2Array = []
	var wash: Color = BLUE
	wash.a = 0.55
	for i: int in 141:
		var u: float = float(i) / 140.0
		var a: Vector2 = Vector2(174 + u * 302, 522 - 13 * sin(u * TAU) + 16 * u)
		var b: Vector2 = a + Vector2(-5, 147 - 26 * u)
		draw_line(a, b + Vector2(0, sin(i * 1.7) * 3), wash, 3.6, true)
		outline.append(a)
	draw_polyline(outline, BLUE, 3.0, true)
	draw_line(Vector2(171, 492), Vector2(160, 721), INK, 5.0, true)
	draw_circle(Vector2(171, 493), 7.0, INK, true, -1, true)
	for i: int in 2:
		var x: float = 274 + i * 88
		draw_line(Vector2(x, 598), Vector2(x - 2, 631), PAPER, 16.0, true)
	draw_arc(Vector2(318, 599), 44, PI, TAU, 32, PAPER, 16.0, true)
	draw_line(Vector2(252, 638), Vector2(382, 638), PAPER, 5.0, true)
	for i: int in 3:
		var at: Vector2 = Vector2(390 + 23 * i, 698 + 11 * i)
		draw_line(at, at + Vector2(91 - 18 * i, -6), BLUE, 2.0, true)
