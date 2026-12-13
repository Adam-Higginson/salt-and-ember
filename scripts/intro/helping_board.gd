extends Control
## The work held between two neighbours. All cues are untimed.

const Hands: GDScript = preload("res://scripts/intro/helping_hands.gd")
const FONT: Font = preload("res://assets/fonts/dialogue_font.tres")
const INK: Color = Color("182832")
const GOLD: Color = Color("edb661")
const CREAM: Color = Color("ffedc5")
const BLUE: Color = Color("6fbed3")
const WOOD: Color = Color("ab6138")
const TITLES: Array[String] = [
	"", "A place for the coat", "Fern's garland", "A view for Ada", "Two little eels", "Ash's window",
]
const DIRECTIONS: Array[String] = ["Left", "Up", "Right", "Down"]

var _job: int
var _step: int
var _hold: float


func display(job: int, progress: int, held: float) -> void:
	_job = job
	_step = progress
	_hold = held
	queue_redraw()


func _draw() -> void:
	var paper: StyleBoxFlat = StyleBoxFlat.new()
	paper.bg_color = INK
	paper.border_color = GOLD
	paper.set_border_width_all(2)
	paper.set_corner_radius_all(10)
	draw_style_box(paper, Rect2(Vector2.ZERO, size))
	_label(TITLES[_job], 24, CREAM, 15)
	match _job:
		Hands.Job.FLAGS:
			_flags()
		Hands.Job.GARLAND:
			_garland()
		Hands.Job.TABLE:
			_table()
		Hands.Job.FLOUR:
			_flour()
		Hands.Job.SHUTTERS:
			_shutters()
	_label("Arrows / D-pad       Esc / B to leave", 152, BLUE, 11)


func _flags() -> void:
	draw_line(Vector2(37, 44), Vector2(253, 44), CREAM, 2)
	for side: int in 2:
		var x: int = 80 if side == 0 else 210
		var cloth: Color = BLUE if side == 0 else GOLD
		if _step & (1 << side):
			draw_colored_polygon(PackedVector2Array([
				Vector2(x - 17, 44), Vector2(x + 17, 44), Vector2(x, 82)]), cloth)
		else:
			draw_arc(Vector2(x, 44), 7, 0, TAU, 16, GOLD, 2)
	draw_rect(Rect2(130, 44, 30, 51), WOOD)
	for x: int in [124, 166]:
		draw_line(Vector2(x, 45), Vector2(x, 76), WOOD, 9)
	for y: int in [53, 65, 77]:
		draw_circle(Vector2(145, y), 2, GOLD)
	_label("Left and right to tie the flags")


func _garland() -> void:
	draw_line(Vector2(34, 71), Vector2(256, 71), CREAM, 2)
	for i: int in 6:
		var x: int = 55 + 36 * i
		var sign_y: int = -1 if i % 2 == 0 else 1
		if i >= _step:
			draw_circle(Vector2(x, 71 + 22 * sign_y), 3, GOLD if i == _step else WOOD)
			continue
		var end: Vector2 = Vector2(x, 71 + 22 * sign_y)
		draw_line(Vector2(x - 10, 71), end, Color("83ae73"), 3)
		draw_circle(end, 7, CREAM)
		draw_circle(end, 3, GOLD)
		draw_circle(Vector2(x + 7, 71 + 12 * sign_y), 5, Color("83ae73"))
	if _step < 6:
		_label("Up to weave over" if _step % 2 == 0 else "Down to weave under")


func _table() -> void:
	draw_line(Vector2(25, 100), Vector2(265, 100), WOOD, 2)
	draw_rect(Rect2(227, 93, 16, 6), BLUE)
	var origin: Vector2 = Vector2(32 + clampi(_step - 1, 0, 3) * 44, 63)
	if _step in [1, 2, 3, 4]:
		origin.y -= 19
	draw_rect(Rect2(origin, Vector2(85, 9)), GOLD)
	draw_rect(Rect2(origin + Vector2(9, 9), Vector2(8, 27)), WOOD)
	draw_rect(Rect2(origin + Vector2(67, 9), Vector2(8, 21)), WOOD)
	if _step == 0:
		_label("Up to lift your end")
	elif _step < 4:
		_label("Right to carry it to the blue tile")
	else:
		_label("Down to rest the short leg")


func _flour() -> void:
	draw_rect(Rect2(50, 36, 190, 69), CREAM)
	draw_string(FONT, Vector2(63, 87), "TE", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, WOOD)
	for i: int in 2:
		var start: Vector2 = Vector2(171 + i * 49, 50)
		for j: int in Hands.STROKES.size():
			var turn: int = Hands.STROKES[j]
			var end: Vector2 = start + Vector2.LEFT.rotated(turn * PI / 2.0) * 22
			var index: int = i * 5 + j
			draw_line(start, end, WOOD if index < _step else GOLD, 5, true)
			if index == _step:
				draw_circle(start, 5, INK)
			start = end
	if _step < 10:
		_label(DIRECTIONS[Hands.STROKES[_step % 5]] + " to trace the S in flour")


func _shutters() -> void:
	draw_rect(Rect2(84, 39, 122, 65), BLUE)
	for side: int in 2:
		var x: float = 84 + side * 61 + (side * 2 - 1) * 46 * (1.0 - _hold)
		draw_rect(Rect2(x, 39, 61, 65), WOOD)
		for plank: int in 3:
			draw_rect(Rect2(x + plank * 20, 39, 20, 65), INK, false, 1)
	draw_rect(Rect2(125, 67, 40 * _hold, 8), GOLD)
	_label("Hold E / X to close the shutters")


func _label(words: String, y: int = 127, colour: Color = GOLD, height: int = 13) -> void:
	draw_string(FONT, Vector2(0, y), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, height, colour)
