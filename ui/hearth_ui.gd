class_name HearthUI
extends RefCounted
## Shared materials for the HUD. Amber marks the equipped item. Ivory tracks
## navigation separately, even when both sit on the same slot.

const WELL: Texture2D = preload("res://assets/placeholder/hud/saddle.svg")
const LIT: Texture2D = preload("res://assets/placeholder/hud/kindled.svg")
const BODY: Font = preload("res://assets/fonts/dialogue_font.tres")
const GOLD: Color = Color("ffb450")
const IVORY: Color = Color("fff1cc")
const INK: Color = Color("171319")
const BRASS: Color = Color("c1935e")
const SLATE: Color = Color("142730f5")


static func panel(fill: Color, edge: Color, radius: int, shadow: int = 0) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(0)
	style.shadow_size = shadow
	style.shadow_color = Color(0.04, 0.02, 0.04, 0.46)
	style.anti_aliasing_size = 0.5
	return style


static func ember(canvas: CanvasItem, at: Vector2, radius: float) -> void:
	canvas.draw_circle(at, radius * 2.3, Color(1, 0.4, 0.04, 0.21), true, -1, true)
	canvas.draw_circle(at, radius * 1.35, Color(1, 0.48, 0.08, 0.65), true, -1, true)
	canvas.draw_circle(at, radius * 0.74, IVORY, true, -1, true)


static func slot(canvas: CanvasItem, box: Rect2, occupied: bool, equipped: bool,
		locked: bool = false) -> void:
	if equipped:
		canvas.draw_texture_rect(LIT, box, false)
		ember(canvas, Vector2(box.get_center().x, box.end.y - 0.25), 1.0)
		return
	var tint: Color = Color.WHITE
	if locked:
		tint = Color(0.45, 0.39, 0.38, 0.48)
	elif not occupied and GameSettings.high_contrast:
		tint = Color(0.72, 0.75, 0.8)
	elif not occupied:
		tint = Color(0.63, 0.68, 0.74, 0.64)
	canvas.draw_texture_rect(WELL, box, false, tint)


## How many a slot holds, in its bottom right corner. Nothing for one.
static func stack_count(canvas: CanvasItem, box: Rect2, count: int) -> void:
	if count < 2:
		return
	var at: Vector2 = Vector2(box.position.x, box.end.y - 1.0)
	canvas.draw_string_outline(BODY, at, str(count), HORIZONTAL_ALIGNMENT_RIGHT,
			box.size.x - 1.0, 8, 3, INK)
	canvas.draw_string(BODY, at, str(count), HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 1.0, 8, IVORY)


static func backing(inset: float) -> StyleBox:
	var style: StyleBox = StyleBoxEmpty.new()
	if GameSettings.high_contrast:
		var dark: StyleBoxFlat = panel(INK, INK, 3)
		dark.expand_margin_left = 2.0
		dark.expand_margin_right = 2.0
		style = dark
	style.content_margin_left = inset
	return style


static func caption(label: Label) -> void:
	label.add_theme_font_override(&"font", BODY)
	label.add_theme_color_override(&"font_color", IVORY)
	label.add_theme_color_override(&"font_outline_color", Color("171319df"))
	label.add_theme_color_override(&"font_shadow_color", Color("110e13c8"))
	label.add_theme_constant_override(&"shadow_offset_x", 0)
	label.add_theme_constant_override(&"shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Each control owns its sound. It follows the control's pause mode, and
## repeated input replaces the previous touch instead of stacking voices.
static func voice(parent: Node, sound: AudioStream) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = sound
	parent.add_child(player)
	return player
