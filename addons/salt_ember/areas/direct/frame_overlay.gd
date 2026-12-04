@tool
class_name SeFrameOverlay
extends Control
## The game's 16:9 frame drawn over the 3D view: what's outside it is dimmed,
## with an ember edge, and a line says what you're looking through. Clicks go
## through to the view.

## How dark the part the game won't show is.
const OUTSIDE: Color = Color(0.0, 0.0, 0.0, 0.45)

var _badge: String = ""
var _hint: String = ""
var _frame: bool = true


func _init() -> void:
	name = "SaltEmberGameFrame"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## [param badge] is said in the frame's top corner and [param hint] along its
## bottom ("" for neither). Leave out [param draw_frame] while Godot's own
## Preview draws the frame.
func say(badge: String, hint: String, draw_frame: bool) -> void:
	_badge = badge
	_hint = hint
	_frame = draw_frame
	queue_redraw()


func badge() -> String:
	return _badge


func draws_frame() -> bool:
	return _frame


func _draw() -> void:
	var frame: Rect2 = GameFrame.rect_in(size)
	if not frame.has_area():
		return
	if _frame:
		draw_rect(Rect2(0, 0, size.x, frame.position.y), OUTSIDE)
		draw_rect(Rect2(0, frame.end.y, size.x, size.y - frame.end.y), OUTSIDE)
		draw_rect(Rect2(0, frame.position.y, frame.position.x, frame.size.y), OUTSIDE)
		draw_rect(Rect2(frame.end.x, frame.position.y, size.x - frame.end.x, frame.size.y), OUTSIDE)
		draw_rect(frame, SeStyle.EMBER, false, SeStyle.px(2))
	# Below Godot's own buttons at the top left of the view.
	_label(_badge, Vector2(frame.position.x, frame.position.y + SeStyle.px(40)), frame.size.x)
	_label(_hint, Vector2(frame.position.x, frame.end.y - SeStyle.px(36)), frame.size.x)


# [param text] in a dark pill, centred [param width] across from [param at].
func _label(text: String, at: Vector2, width: float) -> void:
	if text.is_empty():
		return
	var font: Font = get_theme_default_font()
	var font_size: int = get_theme_default_font_size()
	var wide: float = minf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x,
			width - SeStyle.px(SeStyle.SPACE_L) * 2.0)
	var box: Rect2 = Rect2(at.x + (width - wide) / 2.0 - SeStyle.px(SeStyle.SPACE_S), at.y,
			wide + SeStyle.px(SeStyle.SPACE_S) * 2.0, font.get_height(font_size) + SeStyle.px(6))
	draw_rect(box, Color(0.08, 0.09, 0.11, 0.82))
	draw_string(font, Vector2(box.position.x + SeStyle.px(SeStyle.SPACE_S),
			box.position.y + SeStyle.px(3) + font.get_ascent(font_size)), text,
			HORIZONTAL_ALIGNMENT_LEFT, wide, font_size, SeStyle.EMBER_TEXT)
