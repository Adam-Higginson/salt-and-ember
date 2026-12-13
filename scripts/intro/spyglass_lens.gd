extends Control
## A brass eyepiece. The inner ring fills while the pennant is in the centre.

const HINT_FONT: Font = preload("res://assets/fonts/book_font.tres")

var focus: float = 0.0:
	set(value):
		focus = clampf(value, 0.0, 1.0)
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var radius: float = size.y * 0.43
	var brass: Color = Color("f4cd84")
	var width: float = size.length()
	draw_arc(centre, radius + width * 0.5, 0, TAU, 192, Color("101921"), width)
	draw_arc(centre, radius, 0, TAU, 192, brass, 3.0, true)
	draw_arc(centre, radius * 0.21, 0, TAU, 64, Color(1, 1, 1, 0.55), 1.0, true)
	if focus > 0.0:
		draw_arc(centre, radius * 0.21, -PI / 2, TAU * focus - PI / 2, 64, brass, 4.0, true)
	var hint: String = "Centre the flag    •    Move to aim    •    E / X to steady    •    Esc / B to lower"
	draw_string(HINT_FONT, Vector2(0, size.y * 0.97), hint,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, clampi(int(size.y * 0.03), 11, 24), brass)
