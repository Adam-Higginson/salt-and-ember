class_name BeaconSight
extends Control
## The brass sight pivots across the horizon. The sight follows the mast vertically
## so only one axis needs steering, even on a moving boat.

const TOLERANCE: float = 0.032
const GOLD: Color = Color("ffd68b")
const MILK: Color = Color("fff6dc")
const INK: Color = Color("112131ec")
## The book face: the hints are sentences.
const HINT_FONT: Font = preload("res://assets/fonts/book_font.tres")
const HINT_SIZE: int = 10

var bearing: float = 0.23
var assisted: bool = false
var _mast: Vector2
var _hold: float = 0.0


func _ready() -> void:
	InputGlyphs.smooth(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func track(point: Vector2, delta: float) -> void:
	_mast = point
	var push: float = Input.get_axis("move_left", "move_right")
	# The D-pad, which doesn't walk.
	if is_zero_approx(push):
		push = Input.get_axis("ui_left", "ui_right")
	turn(push * 0.4 * delta)
	if assisted and Input.is_action_pressed("interact"):
		_hold += delta
		if _hold >= 0.35:
			bearing = move_toward(bearing, _target(), 0.55 * delta)
	else:
		_hold = 0.0
	queue_redraw()


func turn(amount: float) -> void:
	bearing = clampf(bearing + amount, 0.05, 0.95)


func aligned() -> bool:
	return absf(bearing - _target()) <= TOLERANCE


func _target() -> float:
	return _mast.x / maxf(size.x, 1.0)


func _draw() -> void:
	var rim: Color = MILK if aligned() else GOLD
	var centre: Vector2 = Vector2(bearing * size.x, _mast.y)
	var radius: float = size.x * TOLERANCE
	for side: float in [-1.0, 1.0]:
		var mark: Vector2 = _mast + Vector2(side * (radius + 6.0), 0.0)
		draw_line(mark, mark + Vector2(side * 17.0, 0.0), MILK, 2.0, true)
		draw_line(mark + Vector2.UP * 5.0, mark + Vector2.DOWN * 5.0, MILK, 2.0, true)
	draw_arc(centre, radius, 0.0, TAU, 64, INK, 5.0, true)
	draw_arc(centre, radius, 0.0, TAU, 64, rim, 2.0, true)
	draw_line(centre + Vector2.DOWN * radius, centre + Vector2.DOWN * (radius + 18.0), rim, 3.0)
	var press: String = InputGlyphs.name_of(&"interact", true)
	var aim: String = InputGlyphs.name_of(InputGlyphs.WALK) if InputGlyphs.on_pad() \
			else "%s / %s" % [InputGlyphs.name_of(&"move_left"),
					InputGlyphs.name_of(&"move_right")]
	var hint: String = "%s   Line up Vale's mast     %s   Steady" % [aim, press]
	if aligned():
		hint = "Send the harbour signal     %s" % press
	elif assisted:
		hint = "Hold %s to steady the sight, then tap to signal" % press
	var font: Font = HINT_FONT
	var width: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, HINT_SIZE).x
	var origin: Vector2 = Vector2((size.x - width) / 2.0, size.y * 0.8)
	draw_rect(Rect2(origin - Vector2(8, 12), Vector2(width + 16, 17)), INK)
	draw_string(font, origin, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, HINT_SIZE, MILK)
