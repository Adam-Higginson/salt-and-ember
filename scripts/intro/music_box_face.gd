class_name MusicBoxFace
extends Control
## The comb and its keys, tower bells or the five finger holes of the pocket flute.
## Arrows and a moving marker convey the phrase even when the sound is muted.

const FONT: Font = preload("res://assets/fonts/dialogue_font.tres")
const INK: Color = Color("182832")
const BRASS: Color = Color("d99b54")
const IVORY: Color = Color("ffedc5")
const LIT: Color = Color("ffe497")
const NOTES: Array[String] = ["A", "C", "B", "G", "E"]

var bells: bool = false
var flute: bool = false
var _next: int = 0
var _struck: int = -1
var _demo: bool = false
var _pulse: float = 0.0


## Light the key just heard, with a separate pointer for the next note to play.
func display(next: int, struck: int = -1, demo: bool = false) -> void:
	_next = next
	_struck = struck
	_demo = demo
	_pulse = 1.0 if struck >= 0 else 0.0
	set_process(_pulse > 0.0)
	queue_redraw()


func _process(delta: float) -> void:
	_pulse = maxf(0.0, _pulse - delta * 2.6)
	set_process(_pulse > 0.0)
	queue_redraw()


func _ready() -> void:
	InputGlyphs.smooth(self)
	add_to_group(InputGlyphs.USERS)


func refresh_glyphs() -> void:
	queue_redraw()


func _draw() -> void:
	var title: String = "The summit bells" if bells else "Grandmother's music box"
	if flute:
		title = "Pocket flute"
	elif _demo:
		title = "Listen to the tune"
	_slab(Rect2(0, 3, 240, 104), Color("15202754"), 12)
	_slab(Rect2(0, 0, 240, 104), Color("44281f"), 12)
	_slab(Rect2(2, 2, 236, 97), BRASS, 10)
	_slab(Rect2(3, 3, 234, 95), INK, 9)
	for x: float in [12.0, 228.0]:
		for y: float in [12.0, 89.0]:
			draw_circle(Vector2(x, y), 2, BRASS)
	_label(title, 120, 18, IVORY, 12)
	if flute:
		_flute()
	else:
		_comb()
	var press: String = InputGlyphs.name_of(&"interact", true)
	var back: String = InputGlyphs.name_of(&"back")
	var hint: String = "%s   Replay       %s   Back" % [press, back]
	if flute:
		var notes: String = InputGlyphs.dpad_name() if InputGlyphs.on_pad() \
				else InputGlyphs.name_of(InputGlyphs.WALK)
		hint = "%s + %s      %s   Back" % [notes, press, back]
	_label(hint, 120, 91, IVORY, 9)


func _comb() -> void:
	_slab(Rect2(29, 27, 182, 8), BRASS.darkened(0.2), 3)
	draw_line(Vector2(32, 29), Vector2(208, 29), IVORY, 1)
	for i: int in 3:
		var x: float = 64.0 + 56.0 * i
		var light: float = _pulse if i == _struck else 0.0
		var y: float = 30.0 + light * 3.0
		var colour: Color = (BRASS if i < _next else IVORY).lerp(LIT, light)
		if bells:
			draw_circle(Vector2(x, y + 26), 4, BRASS)
			_slab(Rect2(x - 13, y, 26, 25), colour, 9)
			_slab(Rect2(x - 17, y + 19, 34, 6), colour, 3)
		else:
			_slab(Rect2(x - 16, y, 32, 29), BRASS, 4)
			_slab(Rect2(x - 16, y, 32, 26), colour, 4)
			draw_circle(Vector2(x, y + 4), 1.5, BRASS.darkened(0.3))
		_label(NOTES[i], x, y + 19, INK, 13)
		if (_demo and _struck == i) or (not _demo and _next == i):
			_slab(Rect2(x - 16, 63, 32, 15), LIT, 7)
			_arrow(i, Vector2(x, 70), INK)
		else:
			_arrow(i, Vector2(x, 70), IVORY)


func _flute() -> void:
	_slab(Rect2(8, 40, 222, 16), BRASS, 6)
	_slab(Rect2(17, 34, 214, 28), Color("9a4c32"), 12)
	_slab(Rect2(20, 36, 208, 5), Color("de9255"), 2)
	for x: float in [24.0, 218.0]:
		_slab(Rect2(x, 34, 5, 28), BRASS, 2)
		draw_line(Vector2(x + 1, 36), Vector2(x + 1, 58), IVORY, 1)
	for i: int in 5:
		var x: float = 44.0 + 38.0 * i
		var light: float = _pulse if i == _struck else 0.0
		draw_circle(Vector2(x, 48), 11, BRASS)
		draw_circle(Vector2(x, 48), 9, INK.lerp(LIT, light))
		_label(NOTES[i], x, 52, IVORY.lerp(INK, light), 11)
		if i == 4:
			_label(InputGlyphs.name_of(&"interact", true), x, 76, IVORY, 9)
		else:
			_arrow(i, Vector2(x, 72), IVORY)


func _arrow(index: int, centre: Vector2, colour: Color) -> void:
	var dir: Vector2 = Vector2.LEFT.rotated(index * PI / 2.0)
	var tip: Vector2 = centre + dir * 4.0
	draw_line(centre - dir * 4.0, tip, colour, 1.5, true)
	for side: float in [-1.0, 1.0]:
		draw_line(tip, centre + dir.orthogonal() * side * 4.0, colour, 1.5, true)


func _label(text: String, x: float, y: float, colour: Color, height: int) -> void:
	draw_string(FONT, Vector2(x - 120, y), text, HORIZONTAL_ALIGNMENT_CENTER, 240, height, colour)


func _slab(rect: Rect2, colour: Color, radius: int) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)
