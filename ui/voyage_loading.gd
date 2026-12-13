class_name VoyageLoading
extends Control
## Shows progress across the four scenes kept resident by the opening flow.

const DUSK: Texture2D = preload("res://assets/placeholder/voyage/dusk.png")
const FONT: Font = preload("res://assets/fonts/title_font.tres")
const GOLD: Color = Color("#ffca78")

var progress: float = 0.0
var failed: bool = false
var _time: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var extent: Vector2 = DUSK.get_size()
	extent *= maxf(size.x / extent.x, size.y / extent.y)
	draw_texture_rect(DUSK, Rect2((size - extent) / 2.0, extent), false)
	var caption: String = "Loading" if not failed else "Load failed · Press Enter to retry"
	var baseline: Vector2 = Vector2(0, size.y * 0.84)
	draw_string(FONT, baseline, caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color.FLORAL_WHITE)
	var left: Vector2 = size * Vector2(0.21, 0.9)
	var right: Vector2 = size * Vector2(0.79, 0.9)
	var tip: Vector2 = left.lerp(right, progress)
	draw_line(left, right, GOLD, 9.0, true)
	draw_line(left, right, Color("#07192b"), 7.6, true)
	for end: Vector2 in [left, right]:
		var x: Vector2 = Vector2(5, 0)
		var y: Vector2 = Vector2(0, 6)
		draw_polyline(PackedVector2Array([end - x, end - y, end + x, end + y, end - x]), GOLD, 0.8, true)
		draw_circle(end, 2.0, GOLD, true, -1.0, true)
	if progress > 0.0:
		draw_line(left, tip, Color("#ef8125"), 5.0, true)
		draw_line(left, tip, GOLD, 2.0, true)
		for radius: int in range(12, 1, -2):
			draw_circle(tip, radius + sin(_time * 5.0), Color(1, 0.5, 0.1, 0.14))
		draw_circle(tip, 2.2, Color.WHITE, true, -1.0, true)


func _unhandled_input(event: InputEvent) -> void:
	if failed and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		get_tree().reload_current_scene()
