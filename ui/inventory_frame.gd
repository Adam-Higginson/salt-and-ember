class_name InventoryFrame
extends Control
## A frame for one thing the player is wearing (#546): a brass-edged hollow
## with a picture of the piece in cloth and leather, and its name under it. A
## read-out only: nothing is put on or taken off from the screen.

## What the frame draws.
enum Kind { OUTFIT, BOOTS, KEEPSAKE, OFF_HAND }

## The pictures are drawn on a square this big, then shrunk to [constant BOX].
const ART: float = 40.0
const BOX: float = 36.0
const FONT_SIZE: int = 8
const FILL: Color = Color(0.13, 0.08, 0.05, 0.85)
const BRASS: Color = Color(0.9, 0.7, 0.35)
const BRASS_DARK: Color = Color(0.5, 0.35, 0.15)
const LINEN: Color = Color(0.86, 0.79, 0.62)
const OILSKIN: Color = Color(0.2, 0.38, 0.44)
const LEATHER: Color = Color(0.52, 0.3, 0.15)
const SEA_LEATHER: Color = Color(0.2, 0.17, 0.16)
const SHELL: Color = Color(0.96, 0.79, 0.68)
const IRON: Color = Color(0.34, 0.33, 0.36)
const CREAM: Color = Color(0.98, 0.93, 0.82)
const EDGE: Color = Color(0.24, 0.14, 0.08)
const CLOTH: Texture2D = preload("res://assets/placeholder/textures/canvas.png")

@export var kind: Kind = Kind.OUTFIT

## Whether the panel's painting already has a recess here, so only the piece
## and its name are drawn.
var painted: bool = false:
	set(value):
		painted = value
		queue_redraw()

## The name under the frame. Empty shows the frame empty.
var worn: String = "":
	set(value):
		worn = value
		queue_redraw()
## Whether it's the sea version of the piece, for its colour.
var at_sea: bool = false:
	set(value):
		at_sea = value
		queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _draw() -> void:
	var shrink: float = BOX / ART
	draw_set_transform(Vector2((size.x - BOX) / 2.0, 0.0), 0.0, Vector2(shrink, shrink))
	var box: Rect2 = Rect2(0.0, 0.0, ART, ART)
	if not painted:
		draw_rect(box, FILL)
		draw_rect(box.grow(-0.5), BRASS_DARK, false, 1.0)
		for corner: Vector2 in [box.position, Vector2(box.end.x - 4.0, box.position.y),
				Vector2(box.position.x, box.end.y - 4.0), box.end - Vector2(4.0, 4.0)]:
			draw_rect(Rect2(corner, Vector2(4.0, 4.0)), BRASS)
	var at: Vector2 = box.position
	var empty: bool = worn.is_empty()
	match kind:
		Kind.OUTFIT:
			_draw_coat(at, OILSKIN if at_sea else LINEN, empty)
		Kind.BOOTS:
			_draw_boots(at, SEA_LEATHER if at_sea else LEATHER, empty)
		Kind.KEEPSAKE:
			_draw_shell(at, empty)
		Kind.OFF_HAND:
			_draw_pan(at, empty)
	draw_set_transform(Vector2.ZERO)
	var font: Font = get_theme_default_font()
	var text: String = worn if not empty else "Empty"
	var baseline: Vector2 = Vector2(0.0, BOX + 10.0)
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE,
			2, EDGE)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE,
			CREAM if not empty else CREAM.darkened(0.4))


func _draw_coat(at: Vector2, colour: Color, empty: bool) -> void:
	var coat: PackedVector2Array = _moved(at, [Vector2(15, 7), Vector2(20, 11), Vector2(25, 7),
			Vector2(31, 9), Vector2(35, 22), Vector2(30, 24), Vector2(28, 17), Vector2(29, 33),
			Vector2(11, 33), Vector2(12, 17), Vector2(10, 24), Vector2(5, 22), Vector2(9, 9)])
	_piece(at, coat, colour, empty)
	if not empty:
		draw_line(at + Vector2(20, 11), at + Vector2(20, 33), colour.darkened(0.45), 1.0)
		for y: float in [17.0, 23.0]:
			draw_rect(Rect2(at + Vector2(21.5, y), Vector2(2, 2)), BRASS)


func _draw_boots(at: Vector2, colour: Color, empty: bool) -> void:
	for shift: Vector2 in [Vector2(0, 0), Vector2(15, 0)]:
		var boot: PackedVector2Array = _moved(at + shift, [Vector2(10, 9), Vector2(17, 9),
				Vector2(17, 24), Vector2(21, 27), Vector2(21, 31), Vector2(7, 31),
				Vector2(7, 28), Vector2(10, 24)])
		_piece(at, boot, colour, empty)
		if not empty:
			draw_rect(Rect2(at + shift + Vector2(10, 9), Vector2(7, 4)), colour.lightened(0.28))
			draw_rect(Rect2(at + shift + Vector2(7, 30), Vector2(14, 2)), colour.darkened(0.55))


func _draw_shell(at: Vector2, empty: bool) -> void:
	var hinge: Vector2 = Vector2(20, 30)
	var fan: Array[Vector2] = [hinge + Vector2(-4, 1)]
	for i: int in 9:
		var angle: float = PI + PI * (0.06 + 0.11 * i)
		var reach: float = 19.0 if i % 2 == 0 else 17.0
		fan.append(hinge + Vector2(cos(angle), sin(angle)) * reach)
	fan.append(hinge + Vector2(4, 1))
	_piece(at, _moved(at, fan), SHELL, empty)
	if not empty:
		for i: int in range(1, 9, 2):
			draw_line(at + hinge, at + hinge.lerp(fan[i + 1], 0.85), SHELL.darkened(0.3), 1.0)


func _draw_pan(at: Vector2, empty: bool) -> void:
	var colour: Color = Color(1.0, 0.9, 0.75, 0.1) if empty else IRON
	var bowl: Vector2 = at + Vector2(16, 23)
	draw_line(bowl, at + Vector2(34, 7), colour if empty else LEATHER, 4.0, true)
	draw_circle(bowl, 11.0, colour, true, -1.0, true)
	if not empty:
		draw_circle(bowl, 11.0, IRON.lightened(0.4), false, 1.0, true)
		draw_circle(bowl, 7.0, IRON.darkened(0.45), true, -1.0, true)



# One piece of clothing: woven cloth in [param colour] with a dark edge, or
# only its faint shape where nothing is worn.
func _piece(at: Vector2, points: PackedVector2Array, colour: Color, empty: bool) -> void:
	if empty:
		draw_colored_polygon(points, Color(1.0, 0.9, 0.75, 0.1))
		return
	var uvs: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		uvs.append((point - at) / ART)
	# The cloth's own weave, lightened so the dye still reads.
	draw_colored_polygon(points, colour)
	draw_colored_polygon(points, Color(1.0, 1.0, 1.0, 0.22), uvs, CLOTH)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, EDGE, 1.0, true)


func _moved(at: Vector2, points: Array[Vector2]) -> PackedVector2Array:
	var moved: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		moved.append(at + point)
	return moved
